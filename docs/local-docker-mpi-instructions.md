# Instructions for Running the MPI Code Via Docker

This document describes instructions for running the MPI code using Docker. 

## Dependencies

This guide assumes that you have docker installed. If you don't have it installed, follow the instructions on [Docker's Website](https://docs.docker.com/engine/install/ubuntu/). There are no other dependencies other than Docker.

## Building the Image
1. Clone the repository:

        git clone --recursive https://github.com/CooperW824/CSCI-6962-Cloud-Computing-Final-Project.git
    
    If you have already cloned the repository without using the `--recursive` flag run the following command inside the project root:
    
        git submmodule update --init --recursive
2. Build Docker Image
    1. `cd` into the project's directory: `cd CSCI-6962-Cloud-Computing-Final-Project` directory
    1. Run `docker build  -f ./Dockerfile  -t mpi-serial-io:latest .`


## Running the Image
1. Create the folder which stores all the matrices for the container 
    1. `mkdir matrices`
1. Create the input matrices:
    1. Build the matrix generator: `mkdir build && gcc -Wall -Wextra -O3 -o build/matrix-generator.bin Utils/matrix-generator.c `
    1. Run the matrix generation utility: `./build/matrix-generator.bin ./matrices/matrix.mat <10|11|12|13|14|15>` This will create a square matrix with row / column length of $2^n$ where n is the specified size.
1. Use docker to run the LU solver:

        docker run -v ./matrices:/matrices/ -e NUM_MPI_PROCESSES=8 mpi-serial-io:latest /matrices/14x14.mat /matrices/14x14_upper.mat 14

    Use the `NUM_MPI_PROCESSES` environment variable to specify the number of CPU cores to run with and then specify the path to the matrices within the volume. **REMEMBER** this is the path within the container, not the path relative to your current working directory.
 
