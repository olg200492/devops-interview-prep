# A minimal "server": SSH + Python (all Ansible needs on a managed node: it's agentless).
FROM ubuntu:24.04
RUN apt-get update \
 && apt-get install -y --no-install-recommends openssh-server python3 sudo \
 && rm -rf /var/lib/apt/lists/* \
 && mkdir -p /run/sshd \
 && useradd -m -s /bin/bash ansible \
 && echo 'ansible:ansible' | chpasswd \
 && echo 'ansible ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/ansible
EXPOSE 22 80
CMD ["/usr/sbin/sshd", "-D", "-e"]
