FROM ubuntu:resolute

RUN apt-get update && apt install -y build-essential

COPY ./PCP-2026-Final-Project/Utils /app
WORKDIR /app
RUN mkdir build && gcc -Wall -Wextra -O3 -o ./build/matrix-generator.bin /app/matrix-generator.c 

RUN mkdir /matrices
VOLUME ["/matrices"]

USER ubuntu
WORKDIR /home/ubuntu

ENTRYPOINT ["/app/build/matrix-generator.bin"]
CMD ["/matrices/10x10.mat", "10"]

    
