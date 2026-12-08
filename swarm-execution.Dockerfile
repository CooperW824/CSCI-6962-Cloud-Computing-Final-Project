FROM ubuntu:24.04

# Install OpenMPI and OpenSSH
RUN apt-get update && apt-get install -y \
    openmpi-bin \
    libopenmpi-dev \
    openssh-server \
    openssh-client \
    build-essential \
    && rm -rf /var/lib/apt/lists/*

# Configure SSH for passwordless root login
RUN mkdir -p /var/run/sshd /root/.ssh && \
    ssh-keygen -t rsa -N "" -f /root/.ssh/id_rsa && \
    cat /root/.ssh/id_rsa.pub >> /root/.ssh/authorized_keys && \
    chmod 600 /root/.ssh/authorized_keys && \
    echo "StrictHostKeyChecking no" >> /etc/ssh/ssh_config && \
    echo "UserKnownHostsFile=/dev/null" >> /etc/ssh/ssh_config

# Set up workspace
WORKDIR /workspace
EXPOSE 22

# Keep the SSH daemon running in the foreground
CMD ["/usr/sbin/sshd", "-D"]
