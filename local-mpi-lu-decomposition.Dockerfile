FROM ubuntu:resolute

RUN apt-get update && \
    echo "path-include=/usr/share/doc/libprrte-dev/help-*" >> /etc/dpkg/dpkg.cfg.d/excludes && \
     DEBIAN_FRONTEND=noninteractive apt-get install --no-install-recommends -y \
         build-essential \
         cmake \
        gzip \
        libprrte-dev \
         libopenmpi-dev \
         openmpi-bin \
         python3 \
         python3-dev \
         sudo && \
    if [ ! -f /usr/lib/x86_64-linux-gnu/prrte3/share/prte/help-prun.txt ]; then \
        # fix a packaging issue: https://bugs.launchpad.net/ubuntu/+source/openmpi/bug/2155666
        mkdir -p /usr/lib/x86_64-linux-gnu/prrte3/share/prte && \
        cp /usr/share/doc/libprrte-dev/help-schizo-ompi.txt /usr/lib/x86_64-linux-gnu/prrte3/share/prte/ && \
        cp /usr/share/doc/libprrte-dev/help-prun.txt.gz /usr/lib/x86_64-linux-gnu/prrte3/share/prte/ && \
        gzip -d /usr/lib/x86_64-linux-gnu/prrte3/share/prte/help-prun.txt.gz ; \
    fi && \
     apt-get clean && \
     rm -rf /var/lib/apt/lists/*



COPY ./PCP-2026-Final-Project /app
WORKDIR /app
RUN make

RUN mkdir /matrices
VOLUME ["/matrices"]

USER ubuntu
WORKDIR /home/ubuntu

ENV NUM_MPI_PROCESSES=1


ENTRYPOINT ["mpirun", "-np", "${NUM_MPI_PROCESSES}", "/app/build/mpi-lu-decomposition.bin"]
CMD ["/matrices/10x10.mat", "/matrices/10x10_upper.mat", "10"]

    
