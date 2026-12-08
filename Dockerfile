FROM ubuntu:26.04

RUN apt-get update && apt-get install -y \
    build-essential \
    openmpi-bin \
    libopenmpi-dev \
    && rm -rf /var/lib/apt/lists/*

COPY ./PCP-2026-Final-Project /app

WORKDIR /app

RUN make

RUN useradd -m mpiuser
USER mpiuser
WORKDIR /home/mpiuser

ENV NUM_MPI_PROCESSES=1
ENV MATRIX_FILE_PATH="/matrices/10x10.mat"
ENV OUTPUT_FILE_PATH="/matrices/10x10_upper.mat"
ENV MATRIX_SIZE=10

ENTRYPOINT ["mpirun", "-np", "--bind-to", "core", "${NUM_MPI_PROCESSES}", "/app/build/mpi-lu-serial-IO.bin", "${MATRIX_FILE_PATH}", "${OUTPUT_FILE_PATH}", "${MATRIX_SIZE}"]

    
