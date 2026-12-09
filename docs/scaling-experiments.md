# Running the Scaling Experiments

The scripts in `scaling-experiments/` run strong and weak scaling experiments for the LU decomposition in four environments:

| Script | Environment | Run from |
|--------|-------------|----------|
| `native-mpi.sh` | Native MPI on this machine | Host |
| `native-docker.sh` | MPI inside Docker on this machine | Host |
| `vm-mpi.sh` | Native MPI across the VM cluster | `mpi-node1`, inside the shared folder |
| `vm-docker-swarm.sh` | MPI inside Docker Swarm across the VM cluster | `mpi-node1`, after the stack is deployed |

Each script runs the same experiments:

- **Strong scaling:** matrix size `2^12` (12x12 exponent, 4096 x 4096) at 1, 2, 4, and 8 processes.
- **Weak scaling:** matrix sizes `2^10`, `2^11`, `2^12`, and `2^13` at 1, 2, 4, and 8 processes. The process count doubles at each size step (size 10 uses 1 process, size 13 uses 8).
- Every configuration is run **3 times** (trials).

Each script runs 24 experiments in total (3 trials x 4 strong + 4 weak configurations).

## Prerequisites

Complete the setup for the environment you want to test first:

- **Native MPI:** Install `libopenmpi-dev` and `openmpi-bin`, plus `build-essential`. See [local-mpi-instructions.md](local-mpi-instructions.md).
- **Native Docker:** Install Docker. The script builds the required images if they are missing. See [local-docker-mpi-instructions.md](local-docker-mpi-instructions.md).
- **VM MPI:** The four VMs must be set up with passwordless SSH between them, the shared folder mounted at `/mnt/hgfs/mpi-shared-filesystem`, and the repository cloned there. See [virtualized-mpi-instructions.md](virtualized-mpi-instructions.md) and [setup.md](setup.md).
- **VM Docker Swarm:** The swarm must be initialized and the stack deployed with `docker stack deploy -c docker-compose.yaml mpi`. The `mpi_mpi-master` container must be running. See [docker-swarm-mpi-instructions.md](docker-swarm-mpi-instructions.md).

The scripts are executable. If they are not, run `chmod +x scaling-experiments/*.sh`.

## Running the Experiments

### Native MPI

From anywhere in the repository:

```bash
./scaling-experiments/native-mpi.sh
```

The script builds the MPI binaries in `PCP-2026-Final-Project/build/` and generates any missing input matrices in `matrices/`.

### Native Docker

```bash
./scaling-experiments/native-docker.sh
```

The script builds `matrix-generator:latest` and `mpi-lu-decomposition:latest` if they do not already exist. It runs each container with `--entrypoint mpirun` and `--bind-to none`. The image's built-in entrypoint does not expand `NUM_MPI_PROCESSES`, and `--bind-to core` segfaults inside the container.

### VM MPI

Run this on `mpi-node1`, inside the shared folder:

```bash
cd /mnt/hgfs/mpi-shared-filesystem/CSCI-6962-Cloud-Computing-Final-Project
./scaling-experiments/vm-mpi.sh
```

The script uses `mpi_hosts` in the repository root, which lists the four nodes with 2 slots each (8 slots total). It passes `--mca btl_tcp_if_include` and `--mca oob_tcp_if_include` set to `ens34`. If your host-only interface has a different name, see [Configuration](#configuration).

### VM Docker Swarm

Run this on `mpi-node1`, after the stack is deployed:

```bash
cd /mnt/hgfs/mpi-shared-filesystem/CSCI-6962-Cloud-Computing-Final-Project
./scaling-experiments/vm-docker-swarm.sh
```

The script:

1. Finds the running `mpi_mpi-master` container.
2. Rebuilds the MPI binaries inside the container with `make -B`.
3. Writes a hostfile to `/tmp/swarm_hosts` inside the container, from the current `tasks.mpi-worker` addresses, with 2 slots per worker.
4. Runs `mpirun` inside the container with `--allow-run-as-root` and `eth0` for MPI traffic.

The repository must be under `/mnt/hgfs/mpi-shared-filesystem`, because the containers see that folder as `/workspace`. The script exits with an error otherwise.

## Output

Each run creates a timestamped results directory:

```
scaling-experiments/results/<environment>-<YYYYMMDD-HHMMSS>/
├── results.csv
└── logs/
    ├── strong_n12_p1_t1.log
    ├── weak_n10_p1_t1.log
    └── ...
```

`results.csv` has one row per run:

| Column | Meaning |
|--------|---------|
| `environment` | `native-mpi`, `native-docker`, `vm-mpi`, or `vm-docker-swarm` |
| `experiment` | `strong` or `weak` |
| `trial` | 1 to 3 |
| `matrix_exponent` | `n`, where the matrix is `2^n x 2^n` |
| `processes` | Number of MPI processes |
| `read_distribute_s` | Time to read and scatter the input matrix (from the program's timer) |
| `gaussian_elimination_s` | Time for the LU decomposition (from the program's timer) |
| `gather_write_s` | Time to gather and write the output matrix (from the program's timer) |
| `wall_s` | Wall-clock time for the whole `mpirun` (or `docker exec`) call, including launch overhead |
| `status` | `ok`, or `failed` if the run exited with an error |

A failed run is recorded and the script continues. Check the matching file in `logs/` to see the error.

The phase times are empty for failed runs. The output matrix from each run is deleted after the run finishes.

## Configuration

Each script has these settings at the top. Edit them directly to change the experiment:

| Variable | Default | Purpose |
|----------|---------|---------|
| `TRIALS` | `3` | Number of repetitions per configuration |
| `STRONG_SIZE` | `12` | Matrix exponent for strong scaling |
| `STRONG_PROCS` | `(1 2 4 8)` | Process counts for strong scaling |
| `WEAK_SIZES` | `(10 11 12 13)` | Matrix exponents for weak scaling |

The weak-scaling process count for each size is `2^(n - 10)`. To change it, edit the `$((1 << (n - 10)))` expression in the weak-scaling loop.

Most paths and host settings can also be overridden with environment variables, without editing the script:

| Variable | Used by | Default | Purpose |
|----------|---------|---------|---------|
| `MATRIX_DIR` | All | `<repo>/matrices` | Location of input matrices and the `output/` scratch folder |
| `RESULTS_DIR` | All | `scaling-experiments/results/<env>-<timestamp>` | Where results and logs are written |
| `MPI_IMAGE` | `native-docker.sh` | `mpi-lu-decomposition:latest` | Image used for the MPI runs |
| `GENERATOR_IMAGE` | `native-docker.sh` | `matrix-generator:latest` | Image used to generate matrices |
| `HOSTFILE` | `vm-mpi.sh` | `<repo>/mpi_hosts` | MPI hostfile |
| `NET_IF` | `vm-mpi.sh` | `ens34` | Host-only network interface used for MPI traffic |
| `SHARED_ROOT` | `vm-docker-swarm.sh` | `/mnt/hgfs/mpi-shared-filesystem` | Shared folder mount point on the VM |
| `SWARM_NET_IF` | `vm-docker-swarm.sh` | `eth0` | Overlay network interface inside the containers |

For example:

```bash
NET_IF=ens33 RESULTS_DIR=$HOME/scaling-run-1 ./scaling-experiments/vm-mpi.sh
```

## Notes

- **Disk space:** The 13x13 matrix is 512 MB, and the output matrix for each run is the same size. Each script writes one output matrix at a time and deletes it after the run. Make sure there is enough free space for the input matrices (about 0.7 GB for sizes 10 to 13) and one output matrix.
- **Matrix generation:** Missing input matrices are generated automatically. Matrices already present in `matrices/` are reused.
- **Timing:** Use `read_distribute_s`, `gaussian_elimination_s`, and `gather_write_s` to compare the LU computation itself. Use `wall_s` when you want the end-to-end cost, including process launch, SSH, and `docker exec` overhead.
- **Shared resources:** Do not run two scripts at the same time on the same machine or cluster. The runs compete for CPU cores and network bandwidth, and the timings will not be valid.
