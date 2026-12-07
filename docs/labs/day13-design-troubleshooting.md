# Day 13 · System Design & Troubleshooting

!!! abstract "Goal"
    Practise the two interview formats that decide senior DevOps offers: **live troubleshooting** (fix broken things while thinking out loud) and **system design** (whiteboard an architecture and defend its trade-offs).

**Time:** 5 hours · **Where:** kind cluster + toolbox + a whiteboard (paper, Excalidraw, draw.io) · **Files:** [`labs/day13-troubleshooting/`](https://github.com/olg200492/devops-interview-prep/tree/main/labs/day13-troubleshooting)

## The method (say it out loud every time)

```mermaid
flowchart LR
  A[Observe symptoms<br/>who/what/since when?] --> B[Gather data<br/>metrics, logs, traces, events]
  B --> C[Hypothesis<br/>most likely + cheapest to test]
  C --> D[Test it]
  D -- wrong --> C
  D -- right --> E[Mitigate first<br/>rollback / scale / failover]
  E --> F[Fix root cause]
  F --> G[Verify]
  G --> H[Document<br/>postmortem, Five Whys, action items]
```

!!! tip "What interviewers grade"
    Not whether you know the answer instantly, but whether you're **systematic** (outside-in, layer by layer), **narrate** your reasoning, **mitigate before you investigate** in production, and **communicate** (status updates, asking about blast radius and recent changes).

---

## Part A · Kubernetes break-fix (8 incidents)

```bash
kubectl apply -f labs/day13-troubleshooting/k8s/broken.yaml
kubectl -n trouble get pods
bash labs/day13-troubleshooting/k8s/check.sh        # Score: 0/8 → your goal is 8/8
```

!!! warning "Rules"
    Don't open `broken.yaml`. Diagnose using only `kubectl get / describe / logs / events / exec / explain`, then fix with `kubectl edit`, `set`, `patch` or `scale`. Time-box yourself to **5 minutes per incident**, as in an interview.

Your toolkit:

```bash
kubectl -n trouble get pods -o wide
kubectl -n trouble describe pod <pod>              # Events at the bottom: the #1 most useful command
kubectl -n trouble logs <pod> [--previous]         # --previous = the crashed container's logs
kubectl -n trouble get events --sort-by=.lastTimestamp | tail -20
kubectl -n trouble get endpointslices               # does the Service have backends?
kubectl -n trouble get svc,deploy -o wide          # compare selectors with pod labels
kubectl get pods -n trouble --show-labels
kubectl -n trouble run dbg --rm -it --image=nicolaka/netshoot -- bash   # curl/dig from inside
```

- [ ] **1 · storefront**: Pod status `ErrImagePull` / `ImagePullBackOff`
- [ ] **2 · payments**: `CrashLoopBackOff`
- [ ] **3 · reports**: restarts constantly; look at *Last State*
- [ ] **4 · analytics**: stuck in `Pending`
- [ ] **5 · catalog**: pods are healthy, but the Service returns nothing
- [ ] **6 · search**: pods `Running` but `0/1 READY`
- [ ] **7 · checkout**: `CreateContainerConfigError`
- [ ] **8 · inventory**: pods ready, Service has endpoints, but requests are refused

??? success "Hints & answers (try first!)"
    | # | Symptom → evidence | Root cause | Fix |
    |---|---|---|---|
    | 1 | `describe` → *Failed to pull image "nginx:1.27-alpinee": not found* | Typo in the image tag | `kubectl -n trouble set image deploy/storefront web=nginx:1.27-alpine` |
    | 2 | `logs --previous` → *FATAL: PAYMENT_GATEWAY_URL not set*, exit 1 | Missing required config | `kubectl -n trouble set env deploy/payments PAYMENT_GATEWAY_URL=https://pay.example.com` |
    | 3 | `describe` → *Last State: Terminated, Reason: OOMKilled, Exit Code: 137* | Allocates 150 MiB, limit 64 MiB | `kubectl -n trouble set resources deploy/reports --limits=memory=256Mi` (or fix the memory use) |
    | 4 | Event → *0/3 nodes are available: Insufficient cpu* | Requests 64 CPUs | `kubectl -n trouble set resources deploy/analytics --requests=cpu=100m,memory=64Mi` |
    | 5 | `get endpointslices` → no endpoints; Service selector `app=catalog-api` ≠ pod label `app=catalog` | Selector mismatch | `kubectl -n trouble patch svc catalog -p '{"spec":{"selector":{"app":"catalog"}}}'` |
    | 6 | `describe` → *Readiness probe failed: connect: connection refused* on :8080; nginx listens on 80 | Wrong probe port | `kubectl -n trouble edit deploy search` → probe port 80 |
    | 7 | `describe` → *configmap "checkout-config" not found*; `get cm` shows `checkout-cfg` | Wrong ConfigMap name | `kubectl -n trouble edit deploy checkout` → `checkout-cfg` |
    | 8 | `dbg` pod: `curl inventory` refused; Service `targetPort: 8080` but container port 80 | Wrong targetPort | `kubectl -n trouble patch svc inventory --type=json -p='[{"op":"replace","path":"/spec/ports/0/targetPort","value":80}]'` |

??? question "Interview: Pod troubleshooting cheat sheet"
    | Status | Usually means | Look at |
    |---|---|---|
    | `Pending` | Can't schedule: resources, taints, node selector/affinity, unbound PVC | `describe` events, `kubectl describe node` |
    | `ImagePullBackOff` | Wrong image/tag, private registry without `imagePullSecrets`, rate limit | `describe` events |
    | `CrashLoopBackOff` | The app exits: bad config, missing env/secret, failed dependency, bad command | `logs --previous`, exit code |
    | `OOMKilled` / exit 137 | Memory limit exceeded | `describe` Last State, memory metrics |
    | `CreateContainerConfigError` | Missing ConfigMap/Secret/key, `runAsNonRoot` problems | `describe` events |
    | Running, not Ready | Readiness probe failing | `describe` probe events, `exec` + curl localhost |
    | Service has no endpoints | Selector ≠ labels, or no ready pods | `get endpointslices`, `--show-labels` |
    | Exit code 1 / 126 / 127 / 139 | App error / not executable / command not found / segfault | logs, the image's entrypoint |

---

## Part B · Linux incidents (toolbox)

```bash
docker compose -f labs/toolbox/compose.yaml run --rm toolbox
I=/labs/day13-troubleshooting/linux/incident.sh
bash $I list
bash $I start 1      # then investigate, fix, and:
bash $I verify 1
bash $I reset        # between incidents
```

- [ ] **1** · Port 8080 already in use
- [ ] **2** · DNS resolution fails
- [ ] **3** · "Too many open files"
- [ ] **4** · Box is slow, load climbing
- [ ] **5** · "Permission denied" writing logs
- [ ] **6** · Disk filling up, `du` can't find it

??? success "Hints & answers"
    1. `sudo ss -tlnp | grep 8080` or `sudo lsof -i :8080` shows `legacy-agent` holding the port → decide whether it's safe to stop (`kill <pid>`), or move the app to another port.
    2. `cat /etc/resolv.conf` shows nameserver `192.0.2.53` (a TEST-NET address that doesn't exist). `dig example.com` times out, `dig @1.1.1.1 example.com` works → restore the resolver (`incident.sh reset` puts the original back). In real life, check `systemd-resolved`, `/etc/nsswitch.conf`, and VPC DNS settings.
    3. `cat /tmp/incident/leaker.log`, then `ls /proc/$(pgrep -f fd-leaker)/fd | wc -l` and `cat /proc/$(pgrep -f fd-leaker)/limits | grep "open files"`. The limit is 64 and it hit it. The fix is in the code (close files) or the limit (`ulimit -n`, `LimitNOFILE=` in the systemd unit). Kill the process to verify.
    4. `uptime` → `top` / `pidstat 1` → 4× `report-gen` at 100% CPU, `iostat -xz 1` → `backup-job` hammering the disk → `renice` or `kill`. Then ask *why* they run during business hours (cron schedule? missing limits?).
    5. `ls -ld /tmp/incident/logs` → owned by root, mode 755; the app runs as `devops` → `sudo chown devops /tmp/incident/logs` (or a group + `g+w`). Never "fix" this with `chmod 777`.
    6. `df -h` keeps rising while `du -sh /tmp` doesn't → `sudo lsof +L1` shows `huge.log (deleted)` held by `log-writer` → restart/kill the writer (or truncate via `: > /proc/<pid>/fd/<n>`). Prevent it with logrotate `copytruncate` or by signalling the app to reopen its logs.

### Packet capture basics

```bash
sudo tcpdump -i any -nn port 80 -c 20                 # who's talking to port 80?
sudo tcpdump -i any -nn 'tcp[tcpflags] & tcp-rst != 0' # connection resets
sudo tcpdump -i any -nn -w /tmp/cap.pcap port 443     # save it for Wireshark
```

- [ ] Explain what you'd conclude from: SYN sent, no SYN-ACK (firewall/SG dropping, or the host is down) vs SYN → RST (host reachable, nothing listening on that port).

### On a real VM (no containers): `systemd` / `journalctl`

```bash
systemctl status nginx                       # active? last log lines? main PID?
journalctl -u nginx --since "15 min ago" -f  # unit logs
journalctl -p err -b                         # all errors this boot
systemctl list-units --failed
dmesg -T | grep -iE "oom|error|fail" | tail
```

---

## Part C · Scenario drills (talk through them out loud)

- [ ] For each one, write your first 5 commands or checks, and your mitigation.

??? question "CI/CD: the pipeline passed but production is broken after deploy"
    Mitigate first: **roll back** to the previous image digest, or flip blue/green. Then: what changed (diff the commits, config and infra)? Did staging differ from prod (config, data volume, feature flags)? Were the smoke tests too shallow? Check error rates and logs by version label. Afterwards, add a canary step with automated analysis, and close the test gap.

??? question "IaC: `terraform apply` failed halfway / state lock is stuck"
    Read the error and **don't panic-retry**. A partial apply means the state already holds what was created, so re-run `plan` to see the delta. For a stuck lock: confirm no one is running (CI jobs, teammates), then `terraform force-unlock <ID>`. For a corrupted state: restore the previous version from the versioned bucket. For drift: `plan -refresh-only`, then import or fix.

??? question "Kubernetes: a node is `NotReady`"
    `kubectl describe node` (conditions: MemoryPressure/DiskPressure/PIDPressure, last heartbeat). On the node: `systemctl status kubelet containerd`, `journalctl -u kubelet`, `df -h` (image GC), certificate expiry, network to the API server. Mitigate: `cordon` + `drain` (pods reschedule elsewhere), then replace the node (immutable infrastructure).

??? question "Users say 'the site is slow'. Where do you start?"
    Narrow it down: everyone or some users (region, ISP, endpoint)? Since when (deploy, traffic spike)? Use RED per service/route → find the slow hop with traces → USE on that component (CPU throttling, DB connections, locks, GC pauses, disk I/O) → dependencies (DNS, third-party APIs). Check the CDN hit ratio, LB 5xx and surge queue, and autoscaling events.

??? question "Root cause analysis: Five Whys example"
    The site was down → the DB ran out of connections → a new release opened a connection per request → the connection pool config was removed in a refactor → no test covers pool behaviour → **the review checklist doesn't include resource-usage changes**. The action items target the *system* (a test, an alert on connection saturation, a checklist item), not "be more careful". Keep it blameless.

---

## Part D · System design practice

For each prompt: **clarify requirements** (users, traffic, SLOs, budget, compliance) → **sketch** the components and data flow → **dive deep** into 2–3 areas → **name the trade-offs** (cost, complexity, consistency, blast radius) → **operate it** (monitoring, deploys, DR).

### D1. Design a CI/CD platform for 50 microservices

- [ ] Sketch it, then compare with the reference.

??? success "Reference sketch"
    ```mermaid
    flowchart LR
      Dev[Developer PR] --> GH[GitHub<br/>branch protection, CODEOWNERS]
      GH --> CI[CI runners<br/>ephemeral, autoscaled]
      CI --> T[lint · unit · SAST · SCA · secrets]
      T --> B[build once · SBOM · sign]
      B --> R[(Registry<br/>immutable tags, scanning)]
      R --> GitOps[GitOps repo<br/>env overlays]
      GitOps --> Argo[Argo CD]
      Argo --> Stg[staging cluster] --> Tests[integration · e2e · DAST]
      Tests --> Prom{Promotion PR<br/>+ approval for prod}
      Prom --> Argo2[Argo CD] --> Prod[prod clusters<br/>canary via Argo Rollouts]
      Prod --> Obs[metrics/logs/traces → auto-rollback]
    ```
    Talking points: reusable pipeline templates (paved road) so 50 teams don't copy-paste YAML. Monorepo vs polyrepo. Build caching. OIDC to the cloud. Secrets in a vault. Separate *build* (CI) from *deploy* (CD/GitOps) for auditability. DORA metrics.

### D2. Highly available web app on AWS (or Azure/GCP)

- [ ] Requirements: 99.95% availability, survive an AZ failure, traffic spikes 10× during sales, RPO 5 min / RTO 30 min.

??? success "Reference sketch"
    ```mermaid
    flowchart TB
      U[Users] --> R53[Route 53<br/>health-checked DNS]
      R53 --> CF[CloudFront CDN + WAF]
      CF --> ALB[ALB · multi-AZ]
      subgraph VPC
        subgraph AZa[AZ a]
          A1[app ASG / EKS nodes]
          DB1[(Aurora writer)]
        end
        subgraph AZb[AZ b]
          A2[app ASG / EKS nodes]
          DB2[(Aurora replica)]
        end
        ALB --> A1 & A2
        A1 & A2 --> Cache[(ElastiCache Redis)]
        A1 & A2 --> DB1
        DB1 -. sync replication .-> DB2
        A1 & A2 --> Q[SQS] --> W[workers]
      end
      DB1 -. snapshots + PITR .-> S3[(S3 backups, cross-region)]
    ```
    Talking points: stateless app tier + autoscaling on request count/CPU, with pre-warming or scheduled scaling for sales. Cache reads, queue writes (smooth spikes). Multi-AZ DB with automatic failover (RTO in minutes). PITR gives RPO ≈ 5 min. Cross-region backups for regional DR (pilot light / warm standby trade-offs). IaC for everything. Cost: reserved/savings plans for the baseline, spot for workers.

### D3. Monitoring & alerting for that architecture

- [ ] Define the SLOs, top dashboards, the 5 alerts that page, and how you prevent alert fatigue (see Day 11).

### D4. Zero-downtime database migration during a deploy

- [ ] Explain **expand → migrate → contract**: add the new column (nullable) → deploy code that writes both → backfill → switch reads → remove the old column in a later release. Why can't a rolling or blue/green deploy work without it?

## Cleanup

```bash
kubectl delete namespace trouble
```

## Check yourself

- [ ] I fixed 8/8 Kubernetes incidents and 6/6 Linux incidents while narrating.
- [ ] I can run a structured incident (mitigate → root cause → postmortem) and do a blameless Five Whys.
- [ ] I can design, draw and defend a CI/CD platform and an HA web architecture with explicit trade-offs.
