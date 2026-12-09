#!/usr/bin/env bash
# Strong and weak scaling of the LU decomposition using native MPI across the VM cluster.
# Run from mpi-node1 inside the shared folder (/mnt/hgfs/mpi-shared-filesystem).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
PCP_DIR="$REPO_ROOT/PCP-2026-Final-Project"
BIN="$PCP_DIR/build/mpi-lu-decomposition.bin"
GENERATOR="$PCP_DIR/build/matrix-generator.bin"

ENV_NAME="vm-mpi"
HOSTFILE="${HOSTFILE:-$REPO_ROOT/mpi_hosts}"
NET_IF="${NET_IF:-ens34}"
MATRIX_DIR="${MATRIX_DIR:-$REPO_ROOT/matrices}"
OUTPUT_DIR="$MATRIX_DIR/output"
RESULTS_DIR="${RESULTS_DIR:-$SCRIPT_DIR/results/$ENV_NAME-$(date +%Y%m%d-%H%M%S)}"

TRIALS=3
STRONG_SIZE=12
STRONG_PROCS=(1 2 4 8)
WEAK_SIZES=(10 11 12 13)

ensure_matrix() {
  local n=$1
  local file="$MATRIX_DIR/${n}x${n}.mat"
  if [[ ! -f "$file" ]]; then
    "$GENERATOR" "$file" "$n"
  fi
}

run_lu() {
  local n=$1 procs=$2
  mpirun --mca btl_tcp_if_include "$NET_IF" --mca oob_tcp_if_include "$NET_IF" \
    -np "$procs" --bind-to core --hostfile "$HOSTFILE" "$BIN" \
    "$MATRIX_DIR/${n}x${n}.mat" "$OUTPUT_DIR/${n}x${n}_upper.mat" "$n"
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
  if [[ ! -f "$HOSTFILE" ]]; then
    echo "Hostfile not found: $HOSTFILE" >&2
    exit 1
  fi

  mkdir -p "$RESULTS_DIR/logs" "$OUTPUT_DIR"
  echo "environment,experiment,trial,matrix_exponent,processes,read_distribute_s,gaussian_elimination_s,gather_write_s,wall_s,status" > "$RESULTS_DIR/results.csv"

  make -C "$PCP_DIR"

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
