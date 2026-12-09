# Instructions for Running the MPI Code Via Docker

This document describes instructions for running the MPI code using Docker. 

## Dependencies

This guide assumes that you have docker installed. If you don't have it installed, follow the instructions on [Docker's Website](https://docs.docker.com/engine/install/ubuntu/). There are no other dependencies other than Docker.

## Running the Image
1. Create the folder which stores all the matrices for the container 
    1. `mkdir matrices`
1. Create the input matrices:
    
        docker run -v ./matrices:/matrices/ cooperw0824/matrix-generator:latest /matrices/matrix_name.mat <matrix_size>

    Where matrix_size = n creates a matrix of size $2^n$ x $2^n$

1. Use docker to run the LU solver:

        docker run -v ./matrices:/matrices/ -e NUM_MPI_PROCESSES=8 cooperw0824/mpi-lu-decomposition:latest /matrices/input_matrix_name.mat /matrices/output_matrix_name.mat <matrix_size>

    Use the `NUM_MPI_PROCESSES` environment variable to specify the number of CPU cores to run with and then specify the path to the matrices within the volume. **REMEMBER** this is the path within the container, not the path relative to your current working directory.


## Building the Images

1. Clone the repository:

        git clone --recursive https://github.com/CooperW824/CSCI-6962-Cloud-Computing-Final-Project.git
    
    If you have already cloned the repository without using the `--recursive` flag run the following command inside the project root:
    
        git submmodule update --init --recursive
2. Build the Matrix Generator
    1. `cd` into the project's directory: `cd CSCI-6962-Cloud-Computing-Final-Project` directory
    1. Run `docker build  -f ./matrix-generator.Dockerfile -t matrix-generator:latest .`
3. Build the LU Decomposition Container
    1. Run `docker build  -f ./local-mpi-lu-decomposition.Dockerfile -t mpi-lu-decomposition:latest .`



 
