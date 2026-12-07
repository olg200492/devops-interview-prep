# Getting Started

## What you need

| Tool | Why | Install |
|---|---|---|
| **Docker** (Desktop on Windows/macOS, Engine on Linux) | Runs every lab | [docs.docker.com/get-docker](https://docs.docker.com/get-docker/) |
| **Git** | Clone the labs | [git-scm.com](https://git-scm.com/) |
| **kind** + **kubectl** | Kubernetes days (9, 10, 12, 13) | [kind quick start](https://kind.sigs.k8s.io/docs/user/quick-start/#installation), [kubectl](https://kubernetes.io/docs/tasks/tools/) |
| A GitHub account | Day 10 runs a real pipeline in your repo | [github.com](https://github.com) |

Give Docker at least **4 CPUs and 8 GB RAM** (Docker Desktop → Settings → Resources). Days 11 and 13 run many containers.

Everything else (Terraform, Ansible, the AWS CLI, `jq`/`yq`, `tcpdump`, `strace`, tflint, checkov...) lives in the **toolbox** container, so you don't install it on your machine.

```bash
git clone https://github.com/olg200492/devops-interview-prep.git
cd devops-interview-prep
```

## The toolbox

One Ubuntu 24.04 image with every CLI tool the labs use. It mounts the `labs/` folder at `/labs`, has `sudo`, and can drive your Docker engine (for Terraform's Docker provider).

```bash
# from the repo root: build once (~5 min), then start a shell
docker compose -f labs/toolbox/compose.yaml run --rm toolbox
```

??? note "What's inside: `labs/toolbox/Dockerfile`"
    ```dockerfile
    --8<-- "labs/toolbox/Dockerfile"
    ```

Labs that need extra services (mock AWS, Vault, SSH servers, load balancers) have their own `compose.yaml`, which **includes** the toolbox, so everything shares one network:

```bash
docker compose -f labs/<day>/compose.yaml up -d --build      # start the lab
docker compose -f labs/<day>/compose.yaml exec toolbox bash  # shell into the toolbox
docker compose -f labs/<day>/compose.yaml down               # stop it
```

## Platform notes

=== "Windows"
    - Use **PowerShell** or **Windows Terminal** for host commands. Inside the toolbox it's always Linux/bash.
    - In **Git Bash**, prefix Docker commands that contain Linux paths with `MSYS_NO_PATHCONV=1`, or Git Bash rewrites `/var/run/docker.sock` into a Windows path.
    - Day 7: bind-mounted folders look world-writable, so set `export ANSIBLE_CONFIG=$PWD/ansible.cfg` (the lab tells you when).
    - Day 9+: `kind` and `kubectl` via `winget install Kubernetes.kind Kubernetes.kubectl`.

=== "macOS"
    - Docker Desktop, OrbStack or Colima all work.
    - `brew install kind kubectl`.

=== "Linux"
    - Let the toolbox use the Docker socket: `export DOCKER_GID=$(stat -c %g /var/run/docker.sock)` before `docker compose ... run toolbox`.
    - kind needs `fs.inotify.max_user_watches` raised if you run many clusters.

## Suggested pace

- **Full plan:** one lab per day, as in the [14-day plan](plan.md).
- **Short on time?** Do Day 1, then the labs for the JD's top keywords (Day 1 shows you how to map them), then Days 13 and 14.
- **Every lab:** tick the checkboxes as you go. Before peeking at a `??? question` answer, **say your answer out loud**.

## Cleanup cheat sheet

```bash
docker compose -f labs/<day>/compose.yaml down -v   # a lab's containers + volumes
kind delete cluster --name lab                      # the Kubernetes cluster
docker system prune                                  # dangling images/containers (asks first)
```

## Run this site locally

```bash
pip install -r requirements.txt
mkdocs serve          # http://127.0.0.1:8000, reloads as you edit
# or without Python:
docker run --rm -it -p 8000:8000 -v "$PWD:/docs" squidfunk/mkdocs-material
```

The site deploys to GitHub Pages automatically on every push to `main` (`.github/workflows/pages.yml`).
