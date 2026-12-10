# CSCI-6962 Virtualized & Containerized MPI Cluster

The goal for this project was to demonstrate my understanding of containerization and virtualization by setting up MPI in a number of different environments including:

1. Running on a local linux machine
1. Running within docker on one node
1. Running on multiple nodes (represented as VMs on a computer) connected via virtual networks
1. Running on multiple nodes (represented as VMs on a computer) using Docker Swarm

## How to Run This on Your Machine

### Native MPI
Instructions for installing OpenMPI and running the code directly on your local linux installation can be found in the [Local MPI Setup Guide](./docs/local-mpi-instructions.md)

### Containerized MPI 

Instructions for building a Docker image and running the MPI code inside docker cna be found in [Local Docker Setup Guide](./docs/local-docker-mpi-instructions.md) 

### MPI & Docker Swarm Setup Steps:

Setup Steps can be found in ["Distributed" MPI Setup Document](/docs/setup.md).
    

## Architecture Diagrams

### Native MPI

![Native MPI Architecture](/docs/images/Native-MPI-Architecture.png)

With native MPI, rank 0 reads the matrix from disk, scatters it to the other ranks. The other ranks each perform their own computations using shared memory to share data when needed. The results are then gathered back to rank 0 and saved to disk.

### Docker MPI   

![Docker MPI Architecture](/docs/images/Docker-MPI-Architecture.png)

The overall structure for how data gets between ranks is similar to the native MPI architecture. The only major difference is the containerization and that now we need a Docker Volume to be able to access data that is on disk.

### Multi-VM MPI

![Multi-VM MPI Architecture](/docs/images/VM-MPI-Architecture.png)

To run the multi-VM MPI, I spun up 4 VMs on my local computer and connected them with two NICs. One NIC connected each VM to the wider internet so that I could install the required packages, while the other NIC connected each of the VMs together on a host only network with static IP addresses so that each VM could easily find one another. Each VM was spun up with 3 vCPUs, 6GiB of RAM, and 20 GiB of storage. The "parallel filesystem" that is required by MPI was emulated using a one shared folder that connected to each of the VMs.

### Multi-VM Docker Swarm MPI

![Multi-VM Docker Swarm MPI Architecture](/docs/images/MPI-Docker-Swarm-Architecture.png)

In this setup the VMs are the same as the Multi-VM architecture with the same network setup and shared folder as a "parallel filesystem". This time each node was connected to a docker swarm with node-1 having both a master service and a worker service. Each of the worker services communicate over the host-only vnet to distribute tasks over MPI. The containers are able to access the "parallel filesystem" through a docker volume that mounts the shared folder.

## Performance Results and Analysis

### Strong Scaling

![Strong Scaling Results](/results/plots/strong_scaling.png)

This plot shows the average time to perform LU decomposition on a 4096 x 4096 matrix with varying numbers of processes on each of the methods. 

The strong scaling performance results demonstrate there is virtually no difference in the performance of MPI running directly on the host computer vs in a docker container on the host computer. This is a really interesting result to me, I would have expected at least some difference in the performance of MPI when its containerized vs when running on the native OS, but there was no statistically significant difference. This may be due to the fact that the host OS is a Linux based OS, meaning that docker doesn't have to virtualize a linux kernel like it would on MacOS or Windows. This is a really positive result because this means that for code that requires MPI you could run it on your own machine with no performance penalty and without having to install the MPI dependencies.

The results for the versions running on the VMs show a different story, looking at the performance for one and two processes, the VM versions are slightly slower than the docker version, however for the 4 and 8 processes the virtualized versions show a significant slowdown. This slowdown is likely due to the fact that now multiple VMs need to be involved with the computation. This means that shared memory is no longer sufficient and instead the virtual network needs to be used. This shows that the overhead from virtualization itself is minimal, albeit greater than that of containerization, however virtualization forces the network to be used which induces significant latency even from VMs on the same computer. I measured the network latency using PING and iperf3, the latency was around 400 microseconds and the peak bandwidth around 6 Gbps. This was still causing a significant uptick in computation and data scatter and gather times.

### Weak Scaling

![Weak Scaling Results](/results/plots/weak_scaling.png)

This plot shows the average time to perform LU decomposition on 2^n x 2^n matrices with different number of processors.

The results were similar with weak scaling, native mpi and containerized saw almost no performance difference from one another. Meanwhile the VM based solutions had similar performance to one another but with overall worse performance than the solutions running directly on the host computer. As noted by the strong scaling results this is likely due to network overhead worsening performance. Its important to note that since LU Decomposition is an O(n^3) algorithm, doubling the problem size and resources will result in an increase in computation time that resembles O(n^2) which is what was found from this experiment.

### Computational Performance

![Time Required To Perform Gaussian Elimination on a 4096 x 4096 Matrix with 8 processes](/results/plots/bar_gaussian_elimination.png)

This graph shows the average time required to perform LU decomposition on a 4096 x 4096 Matrix with 8 processes. The results here are fairly similar to above, the implementations running directly on my computer run fastest, with the VM based solutions performing similarly. Interestingly, the docker swarm implementation is slightly slower than the VM MPI implementation which indicates to me that Docker Swarm is adding its own overhead that must also be accounted for.

### IO Performance

![Average time required to read and distribute the matrix to each of the ranks.](/results/plots/bar_read_distribute.png)
![Average time required to gather the result matrix from each of the ranks and write it to disk. ](/results/plots/bar_gather_write.png)

The graphs above show the time required to scatter and gather to / from a 4096 x 4096 matrix to / from 8 different MPI ranks for each of the implementation methods.

In my code, the matrix is read fully by rank 0 and then scattered to each of the ranks. Similarly for collecting the results, a gather operation gathers the matrix to rank 0 before saving to disk. This means that load/save are very IO intensive. The gap in performance between the VM based implementations and the implementations that run natively on my computer confirm to me that much of the performance overhead from the VM based implementation comes from networking rather than the virtualization itself since the IO portion is far more intensive on networking than it is on the CPU.

## Conclusions

Overall this project was a useful demonstration of how to containerize MPI programs, how to setup a "cluster" with MPI, and the latency that virtualization and virtual networks introduce into a project.

### When would you use any of these setups?

1. The MPI directly on your computer: If you are developing code utilizing MPI, being able to run directly on your computer even without all the processing power of a supercomputer can be very useful for debugging logic and race-condition bugs.
1. Containerized MPI: This provides a user with the ability to run MPI code on any computer with limited performance penalty which can be useful for programs designed for other OSes or environments.
1. VM Based MPI: If you have many virtual or physical machines all with the same OS, you could use this to run compute-intensive applications with limited need for inter-rank communication as that would reduce the performance penalty from networking.
1. Docker Swarm MPI: If you have many virtual or physical machines with different OSes, this could allow you to run MPI jobs across all of those machines without needing to consider the runtime environment, however this comes with a significant performance overhead.
