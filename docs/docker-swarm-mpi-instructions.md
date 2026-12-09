# Running the MPI Code on Docker Swarm

This guide takes the four VMs built in [setup.md](setup.md) and turns them into a Docker Swarm that runs the LU decomposition MPI code in containers.

It assumes that you have completed every step in `setup.md` up to and including:

- Installing `docker.io` and running `sudo usermod -aG docker $USER` on all four VMs
- Cloning the repository with `--recursive` into `/mnt/hgfs/mpi-shared-filesystem` on `mpi-node1`

## How the Cluster Works

| VM | Hostname | IP Address | Swarm Role | Containers Started |
|----|----------|------------|------------|--------------------|
| 1 | mpi-node1 | 10.0.50.11 | Manager | `mpi-master` (1) and `mpi-worker` (1) |
| 2 | mpi-node2 | 10.0.50.12 | Worker | `mpi-worker` (1) |
| 3 | mpi-node3 | 10.0.50.13 | Worker | `mpi-worker` (1) |
| 4 | mpi-node4 | 10.0.50.14 | Worker | `mpi-worker` (1) |

- Every container runs an SSH server. The `mpi-master` container is where you run `mpirun`, and it uses SSH to start the MPI processes in the `mpi-worker` containers.
- `docker-compose.yaml` deploys `mpi-worker` in `global` mode, so Swarm runs exactly one worker on each of the four nodes.
- Every container mounts the shared folder at `/workspace`. On each VM, `/mnt/hgfs/mpi-shared-filesystem` is that folder, so the repository, the compiled binaries, and the matrices are visible to every container.

Run all of the commands in this guide from the locations shown. Each code block states which VM it runs on.

## 1. Check Each VM

Run these checks on **all four VMs** before you create the swarm.

1. Confirm that the shared folder is mounted and contains the repository:

        ls /mnt/hgfs/mpi-shared-filesystem/CSCI-6962-Cloud-Computing-Final-Project

   If the folder is empty or missing, the VMware shared folder is not enabled for that VM. Enable it in the VM's settings, then reboot the VM. Each VM must have the folder mounted at the same path, because the compose file bind-mounts that path.

1. Confirm that the cluster interface has the correct static IP:

        ip -br addr show ens34

   Replace `ens34` with the interface name you used in the netplan file. The address should be `10.0.50.11`, `10.0.50.12`, `10.0.50.13`, or `10.0.50.14`, depending on the VM.

1. Confirm that Docker works without `sudo`. Log out and back in if this fails right after the group change:

        docker info --format '{{.ServerVersion}}'

1. If the firewall is enabled, open the ports that Swarm needs. If `sudo ufw status` says `inactive`, skip this step.

        sudo ufw allow 2377/tcp
        sudo ufw allow 7946/tcp
        sudo ufw allow 7946/udp
        sudo ufw allow 4789/udp

## 2. Initialize the Swarm on mpi-node1

Run this on **mpi-node1 (10.0.50.11)** only.

1. Create the swarm. Pass the cluster IP explicitly. Each VM has two network interfaces, and Docker cannot choose between them on its own.

        docker swarm init --advertise-addr 10.0.50.11

   The output includes a `docker swarm join` command with a token. Keep that output for the next step.

1. If you lose the token, print the worker join command again:

        docker swarm join-token worker

## 3. Join the Other Three VMs

Run this on **mpi-node2, mpi-node3, and mpi-node4**. Use the join command from step 2, and set `--advertise-addr` to that VM's own IP.

- On **mpi-node2 (10.0.50.12)**:

        docker swarm join --token <worker-token> --advertise-addr 10.0.50.12 10.0.50.11:2377

- On **mpi-node3 (10.0.50.13)**:

        docker swarm join --token <worker-token> --advertise-addr 10.0.50.13 10.0.50.11:2377

- On **mpi-node4 (10.0.50.14)**:

        docker swarm join --token <worker-token> --advertise-addr 10.0.50.14 10.0.50.11:2377

## 4. Verify the Swarm

Run this on **mpi-node1**:

    docker node ls

You should see four nodes, all with `STATUS` set to `Ready`. `mpi-node1` shows `Leader` in the `MANAGER STATUS` column. The other three nodes show a blank `MANAGER STATUS`.

If a node is missing or not `Ready`, check that it can reach `10.0.50.11` on ports 2377, 7946, and 4789, then run `docker swarm join` again on that node.

## 5. Get the Swarm Image onto Every Node

The compose file uses the image `cooperw0824/swarm-mpi-runner:latest`. This image is built from `swarm-execution.Dockerfile`. The Dockerfile generates a new SSH key pair each time the image is built, and the containers rely on sharing that key so that `mpirun` can SSH between them.

**Every node must run the same image.** If you build the image separately on each VM, each VM gets its own key, and `mpirun` fails with `Permission denied (publickey)`. Use one of these options:

**Option A: Use the published image (simplest).** Do nothing in this step. Swarm pulls `cooperw0824/swarm-mpi-runner:latest` on each node when you deploy the stack.

**Option B: Build your own image once and push it to a registry.** Use this if you want to change the Dockerfile or use your own Docker Hub account.

1. On **mpi-node1**, log in to Docker Hub and build the image from the repository root. Replace `<your-dockerhub-user>` with your username:

        cd /mnt/hgfs/mpi-shared-filesystem/CSCI-6962-Cloud-Computing-Final-Project
        docker login
        docker build -f swarm-execution.Dockerfile -t <your-dockerhub-user>/swarm-mpi-runner:latest .
        docker push <your-dockerhub-user>/swarm-mpi-runner:latest

1. Edit `docker-compose.yaml` in the repository root and change both `image:` lines to `<your-dockerhub-user>/swarm-mpi-runner:latest`.

**Do not** run `docker build` on the other VMs. Only the image that is pulled from the registry should be used.

## 6. Deploy the Stack

Run this on **mpi-node1**, from the repository root:

    cd /mnt/hgfs/mpi-shared-filesystem/CSCI-6962-Cloud-Computing-Final-Project
    docker stack deploy -c docker-compose.yaml mpi

The stack name `mpi` is added as a prefix to the service names, so the services are `mpi_mpi-master` and `mpi_mpi-worker`.

Check the services:

    docker service ls

Wait until both services are fully running:

- `mpi_mpi-master` shows `1/1`
- `mpi_mpi-worker` shows `4/4`

If the replica count stays below the target, inspect the tasks:

    docker stack ps mpi --no-trunc
    docker service logs mpi_mpi-worker

## 7. Confirm That the Containers Can Reach Each Other

1. Find the master container on **mpi-node1**:

        docker ps --filter name=mpi_mpi-master

1. Open a shell in the master container. Replace `<container-id>` with the ID from the previous step:

        docker exec -it <container-id> bash

   Every command from here on runs **inside the `mpi-master` container** unless noted otherwise.

1. Check the network interface that the containers use for MPI traffic:

        ip -br addr

   You should see `eth0` with an address in the overlay subnet, which is usually `10.0.x.x`. `eth1` is the Docker gateway network, and MPI should not use it. The later `mpirun` commands restrict MPI to `eth0`.

1. Ask Swarm DNS for the IP address of every worker container:

        getent ahostsv4 tasks.mpi-worker

   You should see four unique IP addresses, one for each worker.

1. Test SSH to each worker. Replace `<worker-ip>` with one of the addresses from the previous step:

        ssh root@<worker-ip> hostname

   The command should return a container hostname without asking for a password. Repeat this for each worker IP. If you are asked for a password or see `Permission denied (publickey)`, go back to step 5 and check that every node runs the same image.

## 8. Build the MPI Code

Still in the **`mpi-master` container**:

    cd /workspace/CSCI-6962-Cloud-Computing-Final-Project/PCP-2026-Final-Project
    make -B

The `-B` flag forces a rebuild. The repository includes prebuilt binaries in `build/`, and the build may skip them because of file timestamps after a clone. The build uses the container's Open MPI, so the binaries match the MPI version on every node.

This creates:

- `build/mpi-lu-decomposition.bin`, the MPI LU decomposition program
- `build/matrix-generator.bin`, the matrix generator

The binaries are written to the shared folder, so the worker containers can run them too.

## 9. Generate the Input Matrices

Still in the **`mpi-master` container**, create a folder for the matrices in the shared folder. Then generate a matrix. The last argument is the exponent `n`, which creates a matrix of size `2^n × 2^n`. For example, `10` creates a 1024 × 1024 matrix:

    mkdir -p /workspace/matrices
    ./build/matrix-generator.bin /workspace/matrices/10x10.mat 10

To generate every size used by the project (`10x10` through `14x14`), run the helper script from the PCP folder. It writes the `.mat` files into the folder it runs from, so the files are created in the repository's `PCP-2026-Final-Project` folder:

    ./Utils/generate-all-matrices.sh
    mv ./*.mat /workspace/matrices/

The `mv` command moves the files into `/workspace/matrices`, where the run commands below expect them. Each of these files is about 2^n × 2^n doubles, so the larger sizes take up noticeably more disk space.

## 10. Create the Hostfile

The `mpi_hosts` file in the repository root lists the VM hostnames, which only applies to the native VM setup. In Swarm, the workers are containers with changing IP addresses. Build a hostfile from the current worker IPs each time you start a new master container:

    getent ahostsv4 tasks.mpi-worker | awk '{print $1}' | sort -u | sed 's/$/ slots=2/' > /tmp/swarm_hosts
    cat /tmp/swarm_hosts

The output should show four lines, one for each worker, each with `slots=2`. That gives 8 MPI slots in total, which matches the `-np 8` used below.

## 11. Smoke Test MPI Across the Cluster

Before running the real program, check that `mpirun` can start processes on all four workers:

    mpirun --allow-run-as-root \
      --mca btl_tcp_if_include eth0 --mca oob_tcp_if_include eth0 \
      -np 8 --bind-to core --hostfile /tmp/swarm_hosts hostname

You should see eight lines of output. Each worker container prints its own hostname, so each one should appear twice. If the command hangs, see the troubleshooting section below.

## 12. Run the LU Decomposition

Still in the **`mpi-master` container**, run the program on the 10 × 10 matrix. Replace the arguments with other matrices as needed:

    mpirun --allow-run-as-root \
      --mca btl_tcp_if_include eth0 --mca oob_tcp_if_include eth0 \
      -np 8 --bind-to core --hostfile /tmp/swarm_hosts \
      /workspace/CSCI-6962-Cloud-Computing-Final-Project/PCP-2026-Final-Project/build/mpi-lu-decomposition.bin \
      /workspace/matrices/10x10.mat \
      /workspace/matrices/10x10_upper.mat \
      10

The arguments are:

1. The input matrix file
1. The output file for the decomposed matrix
1. The exponent `n`, which must match the size of the input matrix. The program computes the size as `2^n`.

The flags are:

- `--allow-run-as-root`: The containers run as root, and Open MPI refuses to run as root unless you pass this flag.
- `--mca btl_tcp_if_include eth0 --mca oob_tcp_if_include eth0`: These tell Open MPI to use the overlay network interface for MPI traffic.
- `-np 8`: Start eight processes. This matches the eight slots in the hostfile.

When the program finishes, the output matrix is in `/mnt/hgfs/mpi-shared-filesystem/matrices/` on every VM. You can read the output from any VM or from your host machine.

To run a larger matrix, generate it with a bigger exponent and update the input and output names and the final argument. For example, use `11` for a 2048 × 2048 matrix.

## 13. Shut Down the Cluster

To stop the stack and remove its containers, run this on **mpi-node1**:

    docker stack rm mpi

To remove a VM from the swarm, run this on the VM itself:

    docker swarm leave              # on mpi-node2, mpi-node3, mpi-node4
    docker swarm leave --force      # on mpi-node1, which is the manager

The VMs keep the repository and matrices in the shared folder, so you can start the stack again with step 6 without repeating the earlier steps.
