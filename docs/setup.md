# CSCI-6962 Cloud Computing Setup Documentation

1. Download Ubuntu Server 26.04 from the the [official channels](https://ubuntu.com/download/server).
1. Using VMWare's Virtual Network Editor, create a new `vmnet` for all of the virtual machines to connect to.
    1. This should be a `host-only` network
    1. Disable `Use local DHCP` so that you can assign static IP addresses for each VM
    1. Ensure that `Connect a host virtual adapter` is checked
    1. Set the `Subnet IP` to `10.0.50.0` and the `Subnet Mask` to `255.255.255.0`
    1. Set the MTU to `9000` this enables greater data throughput
![Virtual Network Editor Config](./images/virtual-network-editor.png)
1. Create the First VM
    1. Configure the VM to use the Ubuntu Server image downloaded in step 1.
    1. Allocate enough disk space (20GB should be enough)
    1. Allocate 3 vCPUs (1 for OS, 2 for MPI) and 2-6 GB of RAM for each VM. 
    1. **[SCREEENSHOT NEEDED]** In the hardware config make sure that the VM has both the NAT network interface, and the host-only network you created in step 2.
1. Work through the Ubuntu Server Setup Process
    1. Select your language, keyboard layout, 
    1. **[SCREENSHOT NEEDED]** There should be two network interface cards identified, one should be autoconfigured to connect to the internet. **DO NOT MODIFY THAT ONE**. 
    1. The network interface that could not be autoconfigured needs to be configured by you. **[SCREENSHOT NEEDED]** This should be configured for `Manual` DHCP resolution with the subnet set to `10.0.50.0\24` and the IP Address: `10.0.50.11`. The other fields can be left blank.
1.  Finish the setup by setting up your user credentials, the hostname for the node should be **mpi-node1** and selecting `[Continue]` for the rest of the prompts.
1. Install and Setup SSH:
    
        sudo apt update && sudo apt upgrade
        sudo apt install -y openssh-server
        sudo systemctl enable ssh
        sudo systemctl start ssh

1. Now you can ssh & scp files on to the machine which makes copy-pasting commands and data easier. On your host machine:

        ssh <username>@10.0.50.11

1. From VMWare setup a shared-folder, this will act as our shared filesystem for our MPI nodes.
    1. Shutdown the VM `sudo shutdown now`
    1. **[SCREENSHOT NEEDED]** Create a shared folder for the VM, **[Important]** it can point to any folder on your host OS, but it should be named `mpi-shared-filesystem`
    1. Start the VM
    1. Ssh into the VM: `ssh <username>@10.0.50.11`
    1. On the guest, Make the shared folder mount point: `sudo mkdir /mnt/hgfs`
    1. On the guest, edit the filesystem table (`/etc/fstab`) to contain the line: `vmhgfs-fuse /mnt/hgfs fuse defaults,allow_other 0 0` 
    1. Reboot the VM: `sudo reboot`
    1. Ssh back into the VM: `ssh <username>@10.0.50.11`
    1. Verify that the shared filesystem is there: `ls /mnt/hgfs`
1. Setup Networking:
    1. We need to disable Ubuntu Server's cloud-init functionality since it can break netplan: 
    
            echo 'network: {config: disabled}' | sudo tee /etc/cloud/cloud.cfg.d/99-disable-network-config.cfg 

    2. Then run `ip a` to identify the two network interfaces, the output will look like this:
    
    ```
    1: lo: <LOOPBACK,UP,LOWER_UP> mtu 65536 qdisc noqueue state UNKNOWN group default qlen 1000
    link/loopback 00:00:00:00:00:00 brd 00:00:00:00:00:00
    inet 127.0.0.1/8 scope host lo
       valid_lft forever preferred_lft forever
    inet6 ::1/128 scope host noprefixroute
       valid_lft forever preferred_lft forever
    2: ens33: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc pfifo_fast state UP group default qlen 1000
        link/ether 00:0c:29:33:62:18 brd ff:ff:ff:ff:ff:ff
        altname enp2s1
        altname enx000c29336218
        inet 192.168.110.134/24 metric 1024 brd 192.168.110.255 scope global dynamic ens33
           valid_lft 1490sec preferred_lft 1490sec
        inet6 fe80::20c:29ff:fe33:6218/64 scope link proto kernel_ll
           valid_lft forever preferred_lft forever
    3: ens34: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc pfifo_fast state UP group default qlen 1000
        link/ether 00:0c:29:33:62:22 brd ff:ff:ff:ff:ff:ff
        altname enp2s2
        altname enx000c29336222
        inet 10.0.50.11/24 brd 10.0.50.255 scope global ens34
           valid_lft forever preferred_lft forever
        inet6 fe80::20c:29ff:fe33:6222/64 scope link proto kernel_ll
           valid_lft forever preferred_lft forever
    ```
    The interface that has the IPv4 address `10.0.50.11` is the vmnet network and the other one is the NAT network.

    3. So now we want to set a static netplan so that we can control the static IP address for each node.
    1. Run `sudo nano /etc/netplan/01-cluster.yaml`
        1. Enter the following code replacing the interface names (ens33/en34) with the interface names from `ip a`
    
    ```yaml
    network:
      version: 2
      ethernets:
        ens33:               # NAT, internet only
          dhcp4: true
        ens34:               # cluster network, static
          dhcp4: false
          addresses: [10.0.50.11/24]   # .12 on node 2, .13 on node 3, .14 for node 4
          optional: true
    ``` 
1. Install required dependencies

        sudo apt install -y build-essential openmpi-bin libopenmpi-dev docker.io
        sudo usermod -aG docker $USER

1. Clone the GitHub repository onto the VM:
    1. First, cd into the `/mnt/hgfs/mpi-shared-filesystem` folder and then clone the repository there so that each of the VMs will have access to it
    
            git clone --recursive https://github.com/CooperW824/CSCI-6962-Cloud-Computing-Final-Project.git

1. Add all of the other nodes to the `/etc/hosts/` file. (Yes we have not setup the other nodes yet, we will do that in a bit.)
    
    1. On the guest, `cd` into the git repository.
    1. Run `cat ./vm_hostnames | sudo tee /etc/hosts`

1. Create the other MPI nodes
    1. Shutdown the current node by running `sudo shutdown now`
    1. Clone the first node 3 more times, creating node-2, node-3, and node-4

1. Update the IP addresses for each node. Since each node is a clone of the other nodes, they currently all have the static IP address of `10.0.50.11` we want to make sure that all nodes have different IP addresses. **IMPORTANT:** Since currently all nodes have the same IP, you can perform this step on one node at a time. This must be applied to node 2, node 3, and node 4.
    1. Start the node you will be modifying
    2. ssh into the node using `ssh <username>@10.0.50.11`
    3. Then run the following code, changing the hostname to the node's unique name and `10.0.50.12` IP address to `10.0.50.13` for node 3, and `10.0.50.14` for node 4. 

        ```bash
        sudo hostnamectl set-hostname mpi-node<2 | 3 | 4>
        sudo sed -i 's/10.0.50.11/10.0.50.12/' /etc/netplan/*.yaml
        sudo chmod 600 /etc/netplan/*.yaml
        sudo netplan apply
        
        # unique identity
        sudo truncate -s0 /etc/machine-id
        sudo rm -f /var/lib/dbus/machine-id && sudo ln -s /etc/machine-id /var/lib/dbus/machine-id
        sudo rm /etc/ssh/ssh_host_* && sudo dpkg-reconfigure openssh-server
        sudo reboot
        ```

    This code will change the static IP address assigned to the node and restart it.

    4. Verify that the node is now accessible from its IP address: `ssh <username>@<node ip address>`

1. With all of the VMs spun up, SSH into the first node. This will be our controller node for both MPI and docker swarm. We need to distribute a passwordless SSH key so that MPI can access each of the nodes.
    1. `ssh-keygen -t ed25519 -N "" -f ~/.ssh/id_ed25519`
    
            ssh-copy-id <username>@mpi-node1
            ssh-copy-id <username>@mpi-node2
            ssh-copy-id <username>@mpi-node3
            ssh-copy-id <username>@mpi-node4

1. To run the project using purely MPI follow the instructions for compiling and running the MPI project in [Virtualized MPI Instructions](virtualized-mpi-instructions.md)
1. To run the project with MPI and Docker Swarm follow the instructions in [Docker Swarm MPI Instructions](docker-swarm-mpi-instructions.md)