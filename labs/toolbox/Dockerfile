# DevOps lab toolbox: one Ubuntu image with every CLI tool the labs use.
# Works the same on Windows, macOS and Linux.
FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive TZ=UTC

RUN apt-get update && apt-get install -y --no-install-recommends \
      # core / text processing
      bash-completion ca-certificates curl wget less vim nano file tree man-db \
      sudo locales tzdata gnupg lsb-release unzip zip xz-utils bzip2 \
      # process + performance
      procps psmisc htop sysstat stress-ng strace lsof util-linux \
      # networking
      iproute2 iputils-ping traceroute dnsutils net-tools tcpdump netcat-openbsd \
      iptables nftables openssl ipcalc socat nmap \
      # dev
      git jq python3 python3-pip python3-venv python3-requests python3-yaml \
      shellcheck make openssh-client sshpass \
      # config management
      ansible \
    && rm -rf /var/lib/apt/lists/*

# Terraform (HashiCorp apt repo, works on amd64 + arm64)
RUN curl -fsSL https://apt.releases.hashicorp.com/gpg | gpg --dearmor -o /usr/share/keyrings/hashicorp.gpg \
 && echo "deb [signed-by=/usr/share/keyrings/hashicorp.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" \
      > /etc/apt/sources.list.d/hashicorp.list \
 && apt-get update && apt-get install -y --no-install-recommends terraform \
 && rm -rf /var/lib/apt/lists/*

# yq + AWS CLI (pinned via pip, isolated in a venv)
RUN ARCH=$(dpkg --print-architecture) \
 && curl -fsSL -o /usr/local/bin/yq "https://github.com/mikefarah/yq/releases/latest/download/yq_linux_${ARCH}" \
 && chmod +x /usr/local/bin/yq \
 && python3 -m venv /opt/aws && /opt/aws/bin/pip install --no-cache-dir awscli \
 && ln -s /opt/aws/bin/aws /usr/local/bin/aws

# Docker CLI + compose plugin (talks to your host engine via the mounted socket)
RUN install -m 0755 -d /etc/apt/keyrings \
 && curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc \
 && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" \
      > /etc/apt/sources.list.d/docker.list \
 && apt-get update && apt-get install -y --no-install-recommends docker-ce-cli docker-compose-plugin \
 && rm -rf /var/lib/apt/lists/*

# IaC linters/scanners: tflint (Terraform linter) + checkov (policy/security scanner)
RUN ARCH=$(dpkg --print-architecture) \
 && curl -fsSL -o /tmp/tflint.zip "https://github.com/terraform-linters/tflint/releases/latest/download/tflint_linux_${ARCH}.zip" \
 && unzip -q /tmp/tflint.zip -d /usr/local/bin && rm /tmp/tflint.zip \
 && python3 -m venv /opt/checkov && /opt/checkov/bin/pip install --no-cache-dir checkov \
 && ln -s /opt/checkov/bin/checkov /usr/local/bin/checkov

# Non-root user with sudo, like a real server login
RUN useradd -m -s /bin/bash devops && echo "devops ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/devops \
 && git config --system init.defaultBranch main \
 && git config --system user.name "Lab User" && git config --system user.email "lab@example.com" \
 && echo 'PS1="\[\e[32m\]\u@toolbox\[\e[0m\]:\[\e[34m\]\w\[\e[0m\]\$ "' >> /home/devops/.bashrc

USER devops
WORKDIR /labs
CMD ["bash", "-l"]
