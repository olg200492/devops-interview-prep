# Day 8 · Containers with Docker

!!! abstract "Goal"
    Build, ship and run containers like a pro: image layers and caching, multi-stage builds, non-root images, networking, volumes and Compose. Explain what a container *really* is (namespaces + cgroups).

**Time:** 4 hours · **Where:** your host terminal (Docker Desktop / Docker Engine) · **Files:** [`labs/day08-docker/`](https://github.com/olg200492/devops-interview-prep/tree/main/labs/day08-docker)

```bash
cd labs/day08-docker
```

---

## Exercise 1 · Images vs containers: the lifecycle

- [ ] Run, list, inspect, exec into, view logs of, stop and remove a container.
- [ ] Prove that changes inside a container vanish when it's removed (the writable layer).

```bash
docker run -d --name web -p 8080:80 nginx:1.27-alpine     # image → container
docker ps                                                 # running containers
docker images                                             # local images
docker logs -f web                                        # Ctrl-C to stop following
docker exec -it web sh                                    # shell inside; try: ps, hostname, cat /etc/os-release
docker inspect web --format '{{.NetworkSettings.IPAddress}} {{.State.Status}}'
docker exec web sh -c 'echo changed > /usr/share/nginx/html/index.html'; curl localhost:8080
docker stop web && docker rm web
docker run -d --name web -p 8080:80 nginx:1.27-alpine && curl -s localhost:8080 | head -4   # change is gone
docker rm -f web
docker rmi nginx:1.27-alpine
```

??? question "Interview: image vs container?"
    An **image** is an immutable, layered filesystem plus metadata (entrypoint, env, ports), identified by a content digest. A **container** is a running (or stopped) instance of an image: the image's read-only layers plus a thin **writable layer**, isolated with namespaces and limited by cgroups. Many containers can share one image.

## Exercise 2 · Dockerfile anti-patterns vs best practices

=== "Dockerfile.bad ❌"
    ```dockerfile
    --8<-- "labs/day08-docker/Dockerfile.bad"
    ```
=== "Dockerfile ✅"
    ```dockerfile
    --8<-- "labs/day08-docker/Dockerfile"
    ```
=== ".dockerignore"
    ```text
    --8<-- "labs/day08-docker/.dockerignore"
    ```

- [ ] Build both and compare sizes (expect roughly **1.8 GB vs 200 MB**).
- [ ] List every problem in `Dockerfile.bad` before reading the answer.
- [ ] Look at the layers of each image.

```bash
docker build -t visit-counter:bad -f Dockerfile.bad .
docker build -t visit-counter:good .
docker images visit-counter
docker history visit-counter:good
docker run --rm visit-counter:bad whoami     # root 😬
docker run --rm --entrypoint whoami visit-counter:good   # app
```

??? success "What's wrong with `Dockerfile.bad`"
    1. `python:latest`: unpinned (non-reproducible) and the huge full image. Use `python:3.12-slim` and pin it, ideally by digest.
    2. `COPY . /app` **before** installing dependencies, so any code change busts the pip cache layer. Copy `requirements.txt` first.
    3. No `.dockerignore`, so `.git`, venvs and secrets end up in the build context.
    4. `apt-get update` in its own layer means a stale cache later. Combine it with `install` and clean `/var/lib/apt/lists`.
    5. Installs `vim`/`curl` that the runtime doesn't need, which adds attack surface.
    6. Runs as **root**.
    7. Shell-form `CMD python ...`: PID 1 is `/bin/sh`, so SIGTERM doesn't reach Python and graceful shutdown breaks. Use exec form `["..."]`.
    8. A dev server instead of a production WSGI server, and no `HEALTHCHECK`.

## Exercise 3 · Layer caching

- [ ] Edit `app/app.py` (change the message), rebuild **both** images and compare the time and which steps say `CACHED`.

```bash
time docker build -t visit-counter:good .              # only the final COPY reruns
time docker build -t visit-counter:bad -f Dockerfile.bad .   # pip install reruns. Why?
```

## Exercise 4 · Multi-stage to the extreme

- [ ] Build the Go example: a compiler image of about 800 MB, a final image under 10 MB on `scratch`.
- [ ] Try `docker run --rm -it go-hello sh`. Why does it fail? What are the debugging trade-offs of `scratch` and distroless images?

```bash
docker build -t go-hello go-hello && docker images go-hello
docker run -d --rm -p 8081:8080 --name gohello go-hello && curl localhost:8081 && docker stop gohello
```

## Exercise 5 · `CMD` vs `ENTRYPOINT`

```bash
docker run --rm visit-counter:good --version                 # replaces CMD → gunicorn --bind ... --version
docker run --rm --entrypoint python visit-counter:good -c "print('entrypoint overridden')"
docker run --rm alpine echo hi                               # alpine has CMD ["/bin/sh"], no ENTRYPOINT
```

- [ ] Explain: `ENTRYPOINT` is the executable, `CMD` gives its default arguments, and `docker run IMAGE args` replaces `CMD` only.

## Exercise 6 · Namespaces & cgroups: what a container really is

- [ ] **PID namespace:** inside a container, your process is PID 1.
- [ ] **Network/UTS namespaces:** its own interfaces and hostname.
- [ ] **cgroups:** limit memory and CPU, then watch the OOM kill and the throttling.

```bash
docker run --rm alpine ps aux                                  # PID 1 = ps itself
docker run --rm --hostname demo alpine sh -c 'hostname; ip addr'
docker run --rm --pid=host alpine ps aux | head                # share the host's PID namespace

docker run --rm -m 50m python:3.12-slim python -c "x = bytearray(200*1024*1024)"; echo "exit code $?"  # 137 = OOM killed
docker run -d --name cpu --cpus 0.5 alpine sh -c 'while :; do :; done'
docker stats --no-stream cpu        # ~50% CPU: throttled by the cgroup
docker rm -f cpu
docker run --rm -m 64m alpine cat /sys/fs/cgroup/memory.max     # the limit, seen from inside
```

??? question "Interview: containers vs VMs?"
    A VM virtualizes **hardware** and runs a full guest kernel, which gives strong isolation but is heavy (GBs, boots in minutes). A container is just **processes on the host kernel**, isolated by **namespaces** (pid, net, mnt, uts, ipc, user) and limited by **cgroups** (cpu, memory, io). It's lightweight (MBs, starts in milliseconds) but shares the host kernel, so a kernel exploit can escape it. Sandboxes like gVisor, Kata and Firecracker bridge the gap.

## Exercise 7 · Networking

- [ ] On the default `bridge`, containers **can't** resolve each other by name. On a user-defined network, they can.
- [ ] Try port mapping, `host` mode and `none`.

```bash
docker network create appnet
docker run -d --name api --network appnet nginx:1.27-alpine
docker run --rm --network appnet alpine wget -qO- api | head -4        # DNS by container name ✓
docker run -d --name api2 nginx:1.27-alpine
docker run --rm alpine wget -qO- -T 2 api2 || echo "default bridge: no DNS ✗"
docker run --rm --network none alpine ip addr                          # only loopback
docker run -d --name pm -p 127.0.0.1:9090:80 nginx:1.27-alpine && docker port pm
docker network inspect appnet --format '{{range .Containers}}{{.Name}} {{.IPv4Address}}{{"\n"}}{{end}}'
docker rm -f api api2 pm && docker network rm appnet
```

| Driver | What it does | Use |
|---|---|---|
| `bridge` | Private network on the host + NAT; `-p` publishes ports | Default for single-host |
| `host` | Shares the host's network stack (no isolation, no `-p`) | Max performance, Linux only |
| `overlay` | Spans multiple hosts (VXLAN) | Swarm; Kubernetes uses CNI instead |
| `none` | No network | Batch jobs, security |

## Exercise 8 · Volumes & bind mounts

- [ ] Write data to a **named volume**, delete the container, and show the data survives.
- [ ] Use a **bind mount** for live-editing files from your host.

```bash
docker volume create pgdata
docker run -d --name pg -e POSTGRES_PASSWORD=pw -v pgdata:/var/lib/postgresql/data postgres:16-alpine
sleep 5; docker exec pg psql -U postgres -c "create table t(x int); insert into t values (42);"
docker rm -f pg
docker run -d --name pg -e POSTGRES_PASSWORD=pw -v pgdata:/var/lib/postgresql/data postgres:16-alpine
sleep 5; docker exec pg psql -U postgres -c "select * from t;"          # 42 survived
docker rm -f pg && docker volume rm pgdata

mkdir -p site && echo "<h1>live edit</h1>" > site/index.html
docker run -d --name dev -p 8082:80 -v "$(pwd)/site:/usr/share/nginx/html:ro" nginx:1.27-alpine
curl localhost:8082; echo "<h1>edited on host</h1>" > site/index.html; curl localhost:8082
docker rm -f dev
```

## Exercise 9 · Docker Compose

```yaml title="compose.yaml"
--8<-- "labs/day08-docker/compose.yaml"
```

- [ ] Bring the stack up, hit the counter a few times, restart everything, and confirm the count persists (named volume + Redis AOF).
- [ ] Scale `web` to 3. Why does that fail with a fixed host port? Remove the port and use a proxy instead, or use `ports: ["8000-8002:8000"]`.
- [ ] Kill Redis and see how the app degrades (`visits: unavailable`).

```bash
docker compose up -d --build
for i in 1 2 3; do curl -s localhost:8000; echo; done
docker compose ps; docker compose logs web --tail 5
docker compose restart && curl -s localhost:8000
docker compose stop redis && curl -s localhost:8000 && docker compose start redis
docker compose exec redis redis-cli get visits
docker compose down          # keeps the volume.   down -v also deletes it
```

## Exercise 10 · Hygiene

```bash
docker system df                 # what's using space
docker image prune -f            # dangling images
docker builder prune -f          # build cache
docker scout quickview visit-counter:good 2>/dev/null || echo "image scanning: see Day 12 (Trivy)"
```

## Check yourself

- [ ] I can write a multi-stage, non-root, cache-efficient Dockerfile from memory.
- [ ] I can explain layers, the writable layer, `CMD` vs `ENTRYPOINT`, and exec vs shell form.
- [ ] I can explain namespaces/cgroups, the bridge/host/overlay/none drivers, and volumes vs bind mounts.
