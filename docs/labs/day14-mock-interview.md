# Day 14 · Behavioural Prep, Final Review & Mock Interview

!!! abstract "Goal"
    Polish your stories, review everything out loud, run a mock interview under time pressure, and arrive calm and logistically ready.

**Time:** 4–5 hours, plus a real rest in the evening.

---

## Part A · Rapid-fire technical drill

Click the button. A random question gets highlighted. **Answer it out loud in under 2 minutes**, then compare with the answer, which opens automatically.

<button id="random-question" class="md-button md-button--primary">🎲 Random question</button> <span id="answer-timer"></span>

- [ ] Do at least 15 random questions. Write down any you fumbled and re-do that day's lab section.

### Linux & networking

??? question "What happens when you run `ls -l` in a shell?"
    The shell reads and parses the line, expands aliases and globs, finds `ls` in `$PATH`, then `fork()`s and the child calls `execve("/usr/bin/ls")`. `ls` makes syscalls (`openat`, `getdents64`, `statx` for each entry, `write` to fd 1). The parent `wait()`s and stores the exit code in `$?`.

??? question "A server is slow. What are your first 60 seconds?"
    `uptime` (load trend) → `dmesg -T | tail` (OOM, I/O errors) → `vmstat 1` (run queue, swap, iowait) → `mpstat -P ALL 1` (CPU imbalance) → `pidstat 1` (which process) → `iostat -xz 1` (disk saturation) → `free -m` → `sar -n DEV 1` / `sar -n TCP,ETCP 1` (network, retransmits) → `top`. That's USE for each resource.

??? question "Explain the TCP 3-way handshake and the TLS handshake"
    TCP: SYN → SYN-ACK → ACK, which agrees on sequence numbers. Teardown is FIN/ACK in each direction (or RST). TLS 1.3: ClientHello (versions, ciphers, key share, SNI) → ServerHello + certificate + Finished → the client verifies the chain and hostname (SAN) and derives keys via ECDHE → encrypted application data. That's 1 RTT, and it gives forward secrecy.

??? question "What happens when you type a URL and press Enter?"
    DNS (browser/OS cache, then the recursive resolver iterating root → TLD → authoritative) → TCP handshake → TLS handshake → HTTP request → CDN/LB → reverse proxy → app → DB/cache → response → render and fetch the remaining assets.

??? question "Disk is full but `du` doesn't add up. Why?"
    A deleted file is still held open (`lsof +L1`), files are hidden under a mount point, or you're out of inodes (`df -i`). Fix: restart or signal the holder, or truncate through `/proc/<pid>/fd/<n>`.

### Git & scripting

??? question "Merge vs rebase? How do you undo a pushed bad commit?"
    Merge keeps history and adds a merge commit. Rebase rewrites commits into a linear history, so never rebase shared branches. Undo a pushed commit with `git revert <sha>`, which adds a new commit and is safe for others. `reset` is for local history only.

??? question "Write a one-liner for the top 10 IPs in an access log"
    `awk '{print $1}' access.log | sort | uniq -c | sort -rn | head -10`

??? question "What makes a script production-ready?"
    `set -euo pipefail` (or proper try/except), input validation, clear errors on stderr, meaningful exit codes, idempotency, logging, timeouts and retries for network calls, no hardcoded secrets, `shellcheck`/linting, tests, and it's versioned in Git.

### IaC & configuration management

??? question "What's Terraform state, and how do you manage it on a team?"
    State maps resources to real IDs and caches attributes. On a team: a remote backend (S3, GCS, Azure Blob, TF Cloud) with **locking** (`use_lockfile` or DynamoDB), versioning and encryption, least-privilege access (it contains secrets), one state per environment/component to limit blast radius, and applies only from CI.

??? question "Terraform vs Ansible?"
    Terraform: declarative **provisioning** with state, best for creating cloud resources. Ansible: procedural-ish, agentless **configuration** over SSH, no state, best for configuring OS and apps on existing hosts. They're often used together: Terraform creates, Ansible configures. Immutable images (Packer) reduce the need for Ansible.

??? question "How do you handle secrets in IaC?"
    Never in code or tfvars. Pull them from Vault or a cloud secrets manager at apply time. Mark them `sensitive`. Use ephemeral resources and write-only arguments (TF ≥ 1.10/1.11) to keep them out of state where possible. Encrypt and restrict the state backend. Rotate regularly. Scan for leaks in CI.

### Containers & Kubernetes

??? question "Container vs VM? What isolates a container?"
    A VM has its own kernel on a hypervisor. A container is a set of host processes isolated by **namespaces** (pid, net, mnt, uts, ipc, user) and limited by **cgroups**. Containers are lighter and faster but share the host kernel.

??? question "How do you make a Docker image small and secure?"
    Multi-stage builds, a slim/distroless/scratch base pinned by digest, dependency files copied before code (layer cache), a `.dockerignore`, a non-root numeric `USER`, exec-form `ENTRYPOINT`, no secrets in layers (BuildKit secrets), scanning in CI, and signing.

??? question "Explain Kubernetes Service types and Ingress"
    ClusterIP (internal VIP + DNS), NodePort (port on every node), LoadBalancer (cloud LB → NodePort), ExternalName (DNS CNAME). Ingress / Gateway API = L7 routing by host or path through a controller, one LB for many services, TLS termination.

??? question "A pod is in CrashLoopBackOff. What do you do?"
    `kubectl describe pod` (events, last state, exit code) → `kubectl logs --previous` → check config (env, ConfigMaps, Secrets), the command/entrypoint, dependencies (DB reachable?), probes (a liveness probe killing a slow starter → add a startupProbe), and resources (OOMKilled = 137).

??? question "Readiness vs liveness vs startup probes?"
    **Readiness** failing removes the pod from Service endpoints (no restart). **Liveness** failing restarts the container. **Startup** holds off the other probes until the app has started (for slow boots). A common bug is a liveness probe that checks dependencies, so a DB outage restarts every pod.

??? question "How does a rolling update work, and how do you roll back?"
    The Deployment creates a new ReplicaSet and scales it up while scaling the old one down, within `maxSurge`/`maxUnavailable`, gated by readiness. Rollback: `kubectl rollout undo` (re-activates the previous ReplicaSet), or redeploy the previous image digest via GitOps.

### CI/CD & observability

??? question "Design a CI/CD pipeline for a microservice"
    Trigger on PR/merge → lint + unit tests + SAST + secret scan → build the image once (tag = SHA) → SCA scan + SBOM + sign → push → deploy to staging (GitOps) → integration/e2e/smoke tests → approval → canary in prod with automated metric analysis → full rollout, with auto-rollback on SLO breach. Use OIDC instead of keys and keep pipeline-as-code in the repo.

??? question "Blue/green vs canary?"
    Blue/green: two full environments, switch all traffic at once, instant rollback, 2× cost, DB changes need care. Canary: a small % of traffic to the new version, watch metrics, ramp up. Smallest blast radius, but it needs traffic control and good metrics.

??? question "Monitoring vs observability; metrics vs logs vs traces"
    Monitoring watches known failure modes. Observability lets you ask new questions of the system. Metrics: cheap aggregates for alerting and trends. Logs: detailed events. Traces: a request's path and timing across services. Correlate them through trace IDs.

??? question "What should page a human at 3 a.m.?"
    Only urgent, actionable, user-impacting **symptoms**: SLO burn rate, error rate, availability, latency. Each page has a runbook. Causes (CPU high, disk 80%) go to tickets or dashboards. Group, deduplicate and inhibit alerts.

### Security, networking & design

??? question "Security group vs NACL?"
    A security group is at the instance/ENI level, **stateful**, allow-only. A NACL is at the subnet level, **stateless** (return traffic must be allowed explicitly), with allow and deny rules evaluated in order.

??? question "How do you give a CI pipeline access to AWS securely?"
    OIDC federation: the CI's identity token → `AssumeRoleWithWebIdentity` into a least-privilege role scoped to that repo and branch. That gives short-lived credentials and no stored keys.

??? question "Design a highly available web app on AWS"
    Route 53 → CloudFront + WAF → ALB across ≥ 2 AZs → stateless app in ASG/EKS with autoscaling → ElastiCache → Multi-AZ Aurora/RDS with PITR backups → SQS for async work. Everything as code, observability built in, and a DR strategy (backup/restore → pilot light → warm standby → active/active) chosen to meet the RPO/RTO and budget.

??? question "L4 vs L7 load balancer?"
    L4 (NLB) routes on IP and port: very fast, any protocol, can pass TLS through. L7 (ALB) understands HTTP: routing by host, path or header, TLS termination, WAF, sticky cookies, retries.

---

## Part B · Behavioural: STARR stories

**STARR** = Situation, Task, Action, Result, **Reflection** (what you learned or would do differently).

- [ ] Write 6–8 stories, one or more per theme. Keep each to **2 minutes** spoken.

| Theme | Prompt it answers | My story (title) |
|---|---|---|
| Incident / outage | "Tell me about a production incident you handled" | |
| Automation win | "Something you automated that had big impact" | |
| Conflict / collaboration | "Disagreement with a developer or team" | |
| Failure / mistake | "A time you broke something" | |
| Influence without authority | "Drove adoption of a practice or tool" | |
| Learning fast | "Had to learn a technology quickly" | |
| Prioritization | "Too many urgent things at once" | |
| Leadership / mentoring | "Helped others grow" | |

??? example "Template + example"
    ```text
    S: Our checkout service had 3–4 failed deploys a month causing ~20 min outages.
    T: As the platform engineer, I owned making deploys safe without slowing teams down.
    A: Added readiness probes + PodDisruptionBudgets, moved to canary releases with
       automated Prometheus analysis (error rate, p99), and a one-click rollback.
       Ran a brown-bag session so all 6 teams could adopt it.
    R: Failed-deploy impact went from ~20 min to < 2 min (auto-rollback); deploy frequency
       up 3x in a quarter; zero deploy-related pages in the following 2 months.
    R: I'd involve the dev teams earlier — adoption was slow until they co-owned the
       analysis thresholds.
    ```

- [ ] Map each story to one of the company's values (Day 1 worksheet).
- [ ] Practise each story **out loud**, and record yourself once.

## Part C · Elevator pitch (< 60 s)

- [ ] Write and rehearse: *who you are* → *2–3 strongest areas with one proof point each* → *why this role or company*.

??? example "Example"
    "I'm a DevOps engineer with five years building cloud platforms on AWS. Most recently I moved 25 services onto Kubernetes and rebuilt our delivery pipeline, so deploys went from two hours to fifteen minutes and infra costs dropped 30%. I like the intersection of reliability and developer experience: paved roads that make the safe way the easy way. That's why this platform role caught my eye, especially your move to GitOps."

## Part D · Explain it out loud (final review)

- [ ] Set a 90-second timer for each, and explain it to an imaginary junior engineer:
    - IaC state and locking
    - Kubernetes Service types
    - TCP 3-way handshake
    - Git branching strategies
    - Blue/green vs canary
    - The three pillars of observability
    - Stateful vs stateless firewalls
    - Containers vs VMs

## Part E · Mock interview (crucial!)

Ask a friend or colleague (or use an AI interviewer), and give them this script:

| Time | Segment | Interviewer instructions |
|---|---|---|
| 0–5 min | Intro + elevator pitch | "Tell me about yourself." |
| 5–20 min | Fundamentals | 5 random questions from Part A. Push with "why?" and "what if it fails?" |
| 20–35 min | Live troubleshooting | Run `kubectl apply -f labs/day13-troubleshooting/k8s/broken.yaml` and pick 2 incidents. The candidate shares their screen and narrates |
| 35–50 min | System design | "Design CI/CD for 50 microservices" or "HA web app with 10× spikes" |
| 50–55 min | Behavioural | 2 STARR stories |
| 55–60 min | Candidate's questions | |

- [ ] Do at least one full mock. Collect feedback on technical depth, structure, communication and nerves.
- [ ] Fix the top 2 weaknesses tonight with a 30-minute targeted lab session, and no more than that.

## Part F · Logistics checklist

- [ ] Interview date and time confirmed, **timezone double-checked**
- [ ] Video link tested; camera, mic and screen share work; IDE/terminal ready for live coding
- [ ] Interviewer names looked up on LinkedIn
- [ ] Quiet space, stable internet (with a phone hotspot as backup), water, charged laptop
- [ ] Resume, worksheet, STARR stories and questions open in one window
- [ ] Kind cluster and toolbox already pulled and built, in case they ask you to share a terminal

## Part G · Rest

- [ ] No cramming after dinner. Light review only, then sleep. You've built real infrastructure for 13 days, so trust that. 🚀
