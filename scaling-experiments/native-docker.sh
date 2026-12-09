#!/usr/bin/env bash
# Strong and weak scaling of the LU decomposition using MPI inside Docker on this machine.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

ENV_NAME="native-docker"
MPI_IMAGE="${MPI_IMAGE:-mpi-lu-decomposition:latest}"
GENERATOR_IMAGE="${GENERATOR_IMAGE:-matrix-generator:latest}"
MATRIX_DIR="${MATRIX_DIR:-$REPO_ROOT/matrices}"
OUTPUT_DIR="$MATRIX_DIR/output"
RESULTS_DIR="${RESULTS_DIR:-$SCRIPT_DIR/results/$ENV_NAME-$(date +%Y%m%d-%H%M%S)}"

TRIALS=3
STRONG_SIZE=12
STRONG_PROCS=(1 2 4 8)
WEAK_SIZES=(10 11 12 13)

build_images() {
  if ! docker image inspect "$GENERATOR_IMAGE" >/dev/null 2>&1; then
    docker build -f "$REPO_ROOT/matrix-generator.Dockerfile" -t "$GENERATOR_IMAGE" "$REPO_ROOT"
  fi
  if ! docker image inspect "$MPI_IMAGE" >/dev/null 2>&1; then
    docker build -f "$REPO_ROOT/local-mpi-lu-decomposition.Dockerfile" -t "$MPI_IMAGE" "$REPO_ROOT"
  fi
}

ensure_matrix() {
  local n=$1
  if [[ ! -f "$MATRIX_DIR/${n}x${n}.mat" ]]; then
    docker run --rm -v "$MATRIX_DIR:/matrices" "$GENERATOR_IMAGE" "/matrices/${n}x${n}.mat" "$n"
  fi
}

run_lu() {
  local n=$1 procs=$2
  # The image's ENTRYPOINT does not expand NUM_MPI_PROCESSES, so mpirun is invoked directly.
  # --bind-to core segfaults inside this container (hwloc cannot read the restricted topology), so binding is disabled.
  docker run --rm --entrypoint mpirun -v "$MATRIX_DIR:/matrices" "$MPI_IMAGE" \
    -np "$procs" --bind-to none /app/build/mpi-lu-decomposition.bin \
    "/matrices/${n}x${n}.mat" "/matrices/output/${n}x${n}_upper.mat" "$n"
}

phase_time() {
  awk -F': ' -v label="$1" 'index($0, label) == 1 { sub(/\(s\).*/, "", $2); print $2 }' "$2"
}

run_experiment() {
  local experiment=$1 n=$2 procs=$3 trial=$4
  local log="$RESULTS_DIR/logs/${experiment}_n${n}_p${procs}_t${trial}.log"
  local start end status=ok

  start=$(date +%s%N)
  run_lu "$n" "$procs" > "$log" 2>&1 || status=failed
  end=$(date +%s%N)
  rm -f "$OUTPUT_DIR/${n}x${n}_upper.mat"

  echo "$ENV_NAME,$experiment,$trial,$n,$procs,$(phase_time 'Read & Distribute' "$log"),$(phase_time 'Gaussian Elimination' "$log"),$(phase_time 'Gather & Write' "$log"),$(awk -v a="$start" -v b="$end" 'BEGIN { printf "%.6f", (b - a) / 1e9 }'),$status" >> "$RESULTS_DIR/results.csv"
  echo "[$status] $experiment n=$n procs=$procs trial=$trial"
}

main() {
  mkdir -p "$RESULTS_DIR/logs" "$OUTPUT_DIR"
  echo "environment,experiment,trial,matrix_exponent,processes,read_distribute_s,gaussian_elimination_s,gather_write_s,wall_s,status" > "$RESULTS_DIR/results.csv"

  build_images

  for n in "$STRONG_SIZE" "${WEAK_SIZES[@]}"; do
    ensure_matrix "$n"
  done

  for ((trial = 1; trial <= TRIALS; trial++)); do
    for procs in "${STRONG_PROCS[@]}"; do
      run_experiment strong "$STRONG_SIZE" "$procs" "$trial"
    done
    for n in "${WEAK_SIZES[@]}"; do
      run_experiment weak "$n" $((1 << (n - 10))) "$trial"
    done
  done

  echo "Results written to $RESULTS_DIR/results.csv"
}

main "$@"
