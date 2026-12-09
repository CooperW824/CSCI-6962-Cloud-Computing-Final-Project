# Instructions for Building and Running the MPI Code across VMs

These instructions guide you through building and running the LU decomposition code with MPI on multiple VMs.

## Building the Application

1. `cd` into the the directory containing the MPI code:
    1. `cd /mnt/hgfs/mpi-shared-filesystem/CSCI-6962-Cloud-Computing-Final-Project/PCP-2026-Final-Project`
1. Run make to build the executable and matrix generator
    
        make build && make 

## Generating the Matrices

1. Generate the random input matrices. The matrices are just lists of doubles in files.
    1. `chmod +x ./Utils/generate_all_matrices.sh`
    1. `./Utils/generate_all_matrices.sh`

## Running the MPI Code

This is slightly different than the local MPI build since we need to tell MPI where to find the other nodes, you also have to tell MPI to use the vmnet that you setup. If you don't it will try to use docker's network and fail.

    mpirun --mca btl_tcp_if_include <host-only vmnet interface id> --mca oob_tcp_if_include <host-only vmnet interface id> -np <num cores> --bind-to core --hostfile ../mpi_hosts ./build/mpi-lu-decomposition.bin path/to/input/matrix.mat path/to/output/matrix.mat <matrix size>
