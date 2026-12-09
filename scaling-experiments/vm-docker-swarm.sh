#!/usr/bin/env bash
# Strong and weak scaling of the LU decomposition using MPI across the Docker Swarm workers.
# Run from mpi-node1 (the swarm manager) after `docker stack deploy -c docker-compose.yaml mpi`.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
PCP_DIR="$REPO_ROOT/PCP-2026-Final-Project"

ENV_NAME="vm-docker-swarm"
SHARED_ROOT="${SHARED_ROOT:-/mnt/hgfs/mpi-shared-filesystem}"
SWARM_NET_IF="${SWARM_NET_IF:-eth0}"
RESULTS_DIR="${RESULTS_DIR:-$SCRIPT_DIR/results/$ENV_NAME-$(date +%Y%m%d-%H%M%S)}"

# The compose file bind-mounts the shared folder at /workspace inside the containers.
CONTAINER_REPO="/workspace/${REPO_ROOT#"$SHARED_ROOT"/}"
CONTAINER_PCP="$CONTAINER_REPO/PCP-2026-Final-Project"
CONTAINER_BIN="$CONTAINER_PCP/build/mpi-lu-decomposition.bin"
CONTAINER_GENERATOR="$CONTAINER_PCP/build/matrix-generator.bin"
MATRIX_DIR="$CONTAINER_REPO/matrices"
OUTPUT_DIR="$MATRIX_DIR/output"
HOSTFILE="/tmp/swarm_hosts"

TRIALS=3
STRONG_SIZE=12
STRONG_PROCS=(1 2 4 8)
WEAK_SIZES=(10 11 12 13)

MASTER=""

ensure_matrix() {
  local n=$1
  local file="$MATRIX_DIR/${n}x${n}.mat"
  if ! docker exec "$MASTER" test -f "$file"; then
    docker exec "$MASTER" "$CONTAINER_GENERATOR" "$file" "$n"
  fi
}

run_lu() {
  local n=$1 procs=$2
  docker exec "$MASTER" mpirun --allow-run-as-root \
    --mca btl_tcp_if_include "$SWARM_NET_IF" --mca oob_tcp_if_include "$SWARM_NET_IF" \
    -np "$procs" --bind-to core --hostfile "$HOSTFILE" "$CONTAINER_BIN" \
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
  docker exec "$MASTER" rm -f "$OUTPUT_DIR/${n}x${n}_upper.mat"

  echo "$ENV_NAME,$experiment,$trial,$n,$procs,$(phase_time 'Read & Distribute' "$log"),$(phase_time 'Gaussian Elimination' "$log"),$(phase_time 'Gather & Write' "$log"),$(awk -v a="$start" -v b="$end" 'BEGIN { printf "%.6f", (b - a) / 1e9 }'),$status" >> "$RESULTS_DIR/results.csv"
  echo "[$status] $experiment n=$n procs=$procs trial=$trial"
}

main() {
  if [[ "$REPO_ROOT" != "$SHARED_ROOT"/* ]]; then
    echo "Repository must live under $SHARED_ROOT so the swarm containers can see it." >&2
    exit 1
  fi

  MASTER="$(docker ps --filter name=mpi_mpi-master --filter status=running -q | head -n 1)"
  if [[ -z "$MASTER" ]]; then
    echo "No running mpi_mpi-master container found. Deploy the stack first." >&2
    exit 1
  fi

  mkdir -p "$RESULTS_DIR/logs"
  echo "environment,experiment,trial,matrix_exponent,processes,read_distribute_s,gaussian_elimination_s,gather_write_s,wall_s,status" > "$RESULTS_DIR/results.csv"

  docker exec "$MASTER" make -B -C "$CONTAINER_PCP"
  docker exec "$MASTER" mkdir -p "$OUTPUT_DIR"
  docker exec "$MASTER" bash -c 'getent ahostsv4 tasks.mpi-worker | awk "{print \$1}" | sort -u | sed "s/\$/ slots=2/" > /tmp/swarm_hosts'
  docker exec "$MASTER" cat "$HOSTFILE"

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
