# Instructions for Running MPI Locally

These instructions assume that you are running a debian-based OS, for other OSes these instructions may not apply.

## Installing Dependencies

To install the OpenMPI compiler and runtime, use apt:

    sudo apt install -y libopenmpi-dev openmpi-bin

To verify that everything is installed, run: 

    mpicc --version
    mpirun --version

You should see something like:
```
❯ mpicc --version
gcc (GCC) 16.2.0
Copyright (C) 2026 Free Software Foundation, Inc.
This is free software; see the source for copying conditions.  There is NO
warranty; not even for MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

❯ mpirun --version
mpirun (Open MPI) 4.1.6

Report bugs to http://www.open-mpi.org/community/help/
```

## Compiling the MPI Code

1. Clone the repository:

        git clone --recursive https://github.com/CooperW824/CSCI-6962-Cloud-Computing-Final-Project.git
    
    If you have already cloned the repository without using the `--recursive` flag run the following command inside the project root:
    
        git submmodule update --init --recursive

1. Then you can build the project
    1. cd into the `CSCI-6962-Cloud-Computing-Final-Project/PCP-2026-Final-Project` directory and run:
    
            make build && make

1. Generate the random input matrices. The matrices are just lists of doubles in files.
    1. `chmod +x ./Utils/generate_all_matrices.sh`
    1. `./Utils/generate_all_matrices.sh`

1. Then you can run the program using `mpirun`
        
        mpirun -np 8 --bind-to core ./build/mpi-lu-decomposition.bin path/to/input/matrix.mat path/to/output/matrix.mat <matrix_size> 

    Where matrix size is one of `n = 1..15` the length of each column / row = $2^n$ 