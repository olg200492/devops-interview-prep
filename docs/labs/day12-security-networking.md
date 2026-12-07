# Day 12 · Security (DevSecOps) & Advanced Networking

!!! abstract "Goal"
    Shift security left into the pipeline (scanning, SBOMs, signing, secret detection), lock down Kubernetes (RBAC, NetworkPolicies) and get hands-on with the networking concepts interviewers love: L4 vs L7 load balancing, algorithms, health checks, CDN caching, TLS, stateful vs stateless firewalls and bastion hosts.

**Time:** 5 hours (split it up) · **Where:** host + toolbox + kind cluster from Day 9 · **Files:** [`labs/day12-security-networking/`](https://github.com/olg200492/devops-interview-prep/tree/main/labs/day12-security-networking)

```bash
docker compose -f labs/day12-security-networking/compose.yaml up -d --build
docker compose -f labs/day12-security-networking/compose.yaml exec toolbox bash
```

---

## Part A · DevSecOps: secure the supply chain

### A1. Vulnerability scanning (SCA for images)

- [ ] Scan the Day 8 images. Compare the bad (full `python:latest`) and good (`slim`) images.
- [ ] Re-run with `--only-fixed` and explain why that's what you gate CI on.

=== "Grype (host)"
    ```bash
    docker run --rm -v /var/run/docker.sock:/var/run/docker.sock anchore/grype:latest visit-counter:bad  | tail -3
    docker run --rm -v /var/run/docker.sock:/var/run/docker.sock anchore/grype:latest visit-counter:good --only-fixed
    docker run --rm -v /var/run/docker.sock:/var/run/docker.sock anchore/grype:latest visit-counter:good --fail-on high --only-fixed; echo "exit=$?"
    ```
=== "Trivy (host)"
    ```bash
    docker run --rm -v /var/run/docker.sock:/var/run/docker.sock aquasec/trivy:latest image --severity HIGH,CRITICAL --ignore-unfixed visit-counter:good
    ```

!!! tip "Pin your scanners"
    Security tools are supply-chain targets too. In CI, pin scanner images by digest and third-party GitHub Actions by full commit SHA, not by a moving tag like `latest` or `v1`.

### A2. SBOM: what's actually inside?

```bash
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock anchore/syft:latest visit-counter:good | grep -iE "flask|gunicorn|openssl"
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock anchore/syft:latest visit-counter:good -o spdx-json > sbom.spdx.json
```

- [ ] Explain how an SBOM speeds up response to the next Log4Shell: *"which of our 400 images contain library X at version Y?"*

### A3. Secret scanning

- [ ] Build a repo where a dev committed keys and then "removed" them in a later commit. Scan it.

```bash
bash labs/day12-security-networking/secrets-scan/plant-secrets.sh "$PWD/labs/day12-security-networking/secrets-scan/out/leaky"
docker run --rm -v "$PWD/labs/day12-security-networking/secrets-scan/out/leaky:/repo" zricethezav/gitleaks:latest git /repo -v
```

??? question "Interview: a developer pushed an AWS key to GitHub. What do you do?"
    1. **Revoke/rotate the key immediately.** Assume it's compromised: bots scrape GitHub within seconds. Deleting the commit is *not* remediation.
    2. Check CloudTrail for activity by that key, and contain any damage.
    3. Purge it from history (`git filter-repo`, BFG) and force-push, coordinated with the team. Forks and caches may still have it.
    4. Prevent a repeat: pre-commit hooks (gitleaks), GitHub push protection, secrets in a manager, and short-lived credentials (OIDC/roles) so there's no long-lived key to leak.
    5. Run a blameless postmortem.

### A4. Sign & verify images (cosign)

- [ ] Push an image to a local registry, sign it by digest, verify it, and show that an unsigned image fails verification.

```bash
docker run -d --rm --name reg -p 5001:5000 registry:2
docker tag visit-counter:good localhost:5001/visit-counter:1.0 && docker push localhost:5001/visit-counter:1.0
docker tag visit-counter:bad  localhost:5001/visit-counter:evil && docker push localhost:5001/visit-counter:evil
DIGEST=$(docker inspect --format '{{index .RepoDigests 0}}' localhost:5001/visit-counter:1.0 | cut -d@ -f2)

# cosign runs inside the registry's network namespace, so the registry is "localhost" (plain HTTP is OK there)
mkdir -p keys && cd keys
COSIGN="docker run --rm --network container:reg -v $PWD:/keys -w /keys -e COSIGN_PASSWORD= ghcr.io/sigstore/cosign/cosign:latest"
$COSIGN generate-key-pair
$COSIGN sign   --key cosign.key --tlog-upload=false -y localhost:5000/visit-counter@$DIGEST
$COSIGN verify --key cosign.pub --insecure-ignore-tlog=true localhost:5000/visit-counter@$DIGEST   # ✓ verified
$COSIGN verify --key cosign.pub --insecure-ignore-tlog=true localhost:5000/visit-counter:evil      # ✗ no signatures
cd .. && docker rm -f reg
```

!!! info "In production"
    Use **keyless** signing in CI (GitHub OIDC identity → Fulcio certificate → Rekor transparency log), and enforce it at deploy time with an admission controller (Kyverno / Sigstore policy-controller): *only images signed by our CI workflow on `main` may run*. Add **SLSA provenance** attestations to prove how an artifact was built.

### A5. IaC & manifest scanning (SAST for infrastructure)

```bash
# inside the toolbox
checkov -d /labs/day09-kubernetes/manifests --compact --quiet
checkov -d /labs/day12-security-networking/k8s --compact --quiet
checkov -d /labs/day06-terraform-intermediate --compact --quiet
```

- [ ] Pick two findings. Fix one, and **suppress** one with a justification comment (`# checkov:skip=CKV_...: reason`).

| Type | What it tests | Examples | Where in the pipeline |
|---|---|---|---|
| **SAST** | Your source code, statically | Semgrep, CodeQL, SonarQube | PR |
| **SCA** | Your dependencies / image packages | Grype, Trivy, Snyk, Dependabot | PR + registry + continuously |
| **Secrets** | Credentials in code / history | gitleaks, GitHub push protection | pre-commit + PR |
| **IaC scanning** | Terraform / K8s / Dockerfile misconfig | Checkov, Trivy config, tfsec, kube-score | PR |
| **DAST** | The *running* app, from outside | OWASP ZAP, Burp | Staging |

### A6. Pipeline security & hardening checklist

- [ ] Go through this list against your Day 10 pipeline and mark what it already does.
    - Least-privilege `permissions:` per job; no long-lived cloud keys (OIDC)
    - Third-party actions pinned to a commit SHA; Dependabot keeps them updated
    - Protected branches + required reviews + required status checks
    - PRs from forks can't read secrets; ephemeral, isolated runners
    - Artifacts are immutable, scanned, signed, and promoted by digest
    - Hosts: CIS Benchmarks, minimal images, automatic patching, no SSH (use SSM / bastion), audit logging

---

## Part B · Kubernetes security (needs the Day 9 cluster with the `shop` app)

### B1. RBAC: least privilege for a CI deployer

```yaml title="k8s/rbac.yaml"
--8<-- "labs/day12-security-networking/k8s/rbac.yaml"
```

```bash
kubectl apply -f labs/day12-security-networking/k8s/rbac.yaml
SA=system:serviceaccount:shop:ci-deployer
kubectl auth can-i patch deployments -n shop --as=$SA      # yes
kubectl auth can-i delete deployments -n shop --as=$SA     # no
kubectl auth can-i get secrets -n shop --as=$SA            # no
kubectl auth can-i patch deployments -n default --as=$SA   # no (Role is namespaced)
kubectl auth can-i --list -n shop --as=$SA
```

- [ ] Explain Role vs ClusterRole and RoleBinding vs ClusterRoleBinding, and why `get secrets` is effectively admin in many clusters.

### B2. NetworkPolicies: default deny, then allow

```yaml title="k8s/network-policies.yaml"
--8<-- "labs/day12-security-networking/k8s/network-policies.yaml"
```

- [ ] **Before:** from a random pod, both `redis` and `web` are reachable.
- [ ] Apply the policies. **After:** a random pod can reach neither, a `role=debug` pod can reach `web`, and `web` can still reach `redis`.

```bash
kubectl -n shop run probe --rm -it --restart=Never --image=busybox:1.36 -- sh -c 'nc -zv -w 3 redis 6379; wget -qO- -T 3 web | head -c 60'
kubectl apply -f labs/day12-security-networking/k8s/network-policies.yaml
kubectl -n shop run probe --rm -it --restart=Never --image=busybox:1.36 -- sh -c 'nc -zv -w 3 redis 6379; wget -qO- -T 3 web | head -c 60'   # both time out
kubectl -n shop run probe --rm -it --restart=Never -l role=debug --image=busybox:1.36 -- wget -qO- -T 3 web    # allowed
kubectl -n shop exec deploy/web -- python -c "import socket; socket.create_connection(('redis',6379),3); print('web → redis OK')"
```

!!! note "Policies need a CNI that enforces them"
    kind's default CNI (kindnet) enforces NetworkPolicies on kind ≥ 0.24. Calico and Cilium do too. On a CNI that doesn't (old flannel), policies are silently ignored, which is a great interview gotcha.

### B3. Ingress: one L7 entry point

```bash
# the ingress-nginx controller, kind flavour (runs on the node labelled ingress-ready; ports 80/443 are mapped to your host)
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml
kubectl -n ingress-nginx wait --for=condition=ready pod -l app.kubernetes.io/component=controller --timeout=180s
kubectl apply -f labs/day12-security-networking/k8s/ingress.yaml
curl http://shop.localtest.me/          # *.localtest.me resolves to 127.0.0.1
```

!!! info "Ingress → Gateway API"
    The community **ingress-nginx** project was retired in March 2026 (no more fixes). It still works for this lab, but new clusters use another Ingress controller (Traefik, HAProxy, NGINX Inc.'s controller, Contour) or the **Gateway API** (`Gateway` + `HTTPRoute`, implemented by Envoy Gateway, Istio, Cilium and others). Gateway API adds role separation (platform team owns Gateways, app teams own Routes) and features like traffic splitting and header matching without annotations.

??? question "Interview: what's a service mesh and when is it worth it?"
    A mesh (Istio, Linkerd, Cilium) adds a proxy (sidecar or node-level/ambient) that handles service-to-service traffic. It gives you **mTLS everywhere** (identity + encryption), **traffic management** (retries, timeouts, circuit breaking, % canaries) and uniform **telemetry**, without changing app code. The cost is operational complexity, extra latency and resources. It's worth it with many services, zero-trust or compliance requirements, or advanced traffic shaping. Otherwise it's overkill.

---

## Part C · Load balancing (toolbox)

??? note "`lb/nginx.conf`"
    ```nginx
    --8<-- "labs/day12-security-networking/lb/nginx.conf"
    ```

### C1. Algorithms

- [ ] Run each one and explain the distribution you see.

```bash
for i in $(seq 6); do curl -s lb:8001 | grep Name; done                         # round robin: web1 web2 web3 web1...
for i in $(seq 20); do curl -s lb:8004 | grep -o 'web[0-9]'; done | sort | uniq -c # weighted 80/20
for i in $(seq 4); do curl -s lb:8003 | grep Name; done                         # ip_hash: always the same backend
# least_conn: tie up 2 backends with slow requests, and new requests go to the idle one
for i in 1 2; do curl -s "lb:8002/?wait=5s" >/dev/null & done; sleep 0.5
for i in $(seq 3); do curl -s lb:8002 | grep Name; done; wait
```

### C2. Health checks & failover

- [ ] Stop a backend (host terminal) and watch traffic route around it.

```bash
docker compose -f labs/day12-security-networking/compose.yaml stop web2      # host
for i in $(seq 6); do curl -s lb:8001 | grep Name; done                      # toolbox: only web1/web3
docker compose -f labs/day12-security-networking/compose.yaml start web2
```

- [ ] Explain **passive** checks (nginx `max_fails`: mark down after real requests fail) vs **active** checks (the LB probes `/health` every N seconds: HAProxy, ALB target groups, Kubernetes readiness probes).

### C3. Layer 4 vs Layer 7

```bash
curl -s lb:8005/api/orders | grep Name    # L7: path /api → api pool
curl -s lb:8005/           | grep Name    # L7: everything else → web pool
curl -s lb:9000            | grep Name    # L4: raw TCP proxied; nginx never parsed the HTTP
```

| | Layer 4 (NLB, nginx `stream`) | Layer 7 (ALB, Ingress, nginx `http`) |
|---|---|---|
| Sees | IPs, ports, TCP/UDP | HTTP: host, path, headers, cookies |
| Can do | Fast pass-through, any protocol, static IPs, TLS pass-through | Path/host routing, TLS termination, redirects, auth, WAF, retries, sticky cookies |
| Cost | Very low latency | More CPU; terminates connections |

### C4. CDN concepts: edge caching

```bash
for i in 1 2 3; do curl -sI lb:8006/page | grep -i x-cache; done     # MISS, HIT, HIT
curl -s lb:8006/page | grep Name; curl -s lb:8006/page | grep Name     # same backend: it's cached!
curl -sI "lb:8006/page?v=2" | grep -i x-cache                          # cache-busting: new key → MISS
```

- [ ] Explain TTLs, cache keys, `Cache-Control` headers, invalidation (purge vs versioned URLs), and why CDNs also absorb DDoS and terminate TLS near users.

---

## Part D · TLS from scratch

```bash
bash /labs/day12-security-networking/tls/make-certs.sh      # toolbox: CA + server cert with SANs
exit
docker compose -f labs/day12-security-networking/compose.yaml --profile tls up -d tls
docker compose -f labs/day12-security-networking/compose.yaml exec toolbox bash
curl https://tls/                                                          # ✗ unknown CA (exit 60)
curl --cacert /labs/day12-security-networking/tls/certs/ca.crt https://tls/   # ✓
openssl s_client -connect tls:443 -servername tls -CAfile /labs/day12-security-networking/tls/certs/ca.crt </dev/null 2>/dev/null | grep -E "subject=|issuer=|Verify return|Protocol"
curl -s --tls-max 1.1 https://tls/ -k || echo "TLS 1.1 refused ✓"
```

??? question "Interview: explain the TLS 1.3 handshake and certificate validation"
    The client sends **ClientHello** (supported versions and ciphers, a key share, SNI). The server replies with **ServerHello** (chosen cipher and its key share), then its **Certificate** and a signature proving it holds the private key. Both derive the session keys via (EC)DHE, so you get **forward secrecy**. That's 1 RTT, or 0-RTT on resumption. The client validates the cert: chain up to a trusted root CA, not expired, the hostname matches a **SAN**, not revoked (OCSP/CRL). **mTLS** adds a client certificate so the server authenticates the client too, as service meshes do.

---

## Part E · Firewalls: stateful vs stateless

```bash
sudo bash /labs/day12-security-networking/firewall/stateful-vs-stateless.sh    # toolbox
```

??? note "The script"
    ```bash
    --8<-- "labs/day12-security-networking/firewall/stateful-vs-stateless.sh"
    ```

| | Security Group / NSG | Network ACL |
|---|---|---|
| Level | Instance / ENI | Subnet |
| State | **Stateful**: replies allowed automatically | **Stateless**: you must allow return traffic (ephemeral ports 1024–65535) |
| Rules | Allow only | Allow **and deny**, evaluated in number order |
| Typical use | Primary control | Coarse subnet guardrails, blocking bad IP ranges |

**WAF** (AWS WAF, Azure WAF, Cloudflare) works at L7: SQL injection/XSS rules, rate limiting, bot control, in front of an ALB or CDN.

---

## Part F · Secure access: bastion / jump host

`private-db` lives on an **internal** network that only the `bastion` can reach, like a private subnet.

```bash
ssh-keygen -t ed25519 -N "" -f ~/.ssh/id_ed25519
sshpass -p ansible ssh-copy-id -o StrictHostKeyChecking=no ansible@bastion
sshpass -p ansible ssh-copy-id -o StrictHostKeyChecking=no -o ProxyJump=ansible@bastion ansible@private-db
getent hosts private-db || echo "not reachable directly ✓"
ssh -J ansible@bastion ansible@private-db hostname          # ProxyJump through the bastion
```

- [ ] Compare: bastion host vs VPN vs **SSM Session Manager / IAP** (no inbound port at all) vs **Zero Trust** (identity- and device-aware proxy per request, e.g. Cloudflare Access, Tailscale, BeyondCorp).

---

## Part G · Cloud networking (whiteboard)

- [ ] Draw and explain each one:

```mermaid
flowchart LR
  subgraph VPC_A[VPC A 10.0.0.0/16]
    A1[app]
  end
  subgraph VPC_B[VPC B 10.1.0.0/16]
    B1[db]
  end
  subgraph VPC_C[VPC C 10.2.0.0/16]
    C1[shared svc]
  end
  TGW{{Transit Gateway<br/>hub & spoke}}
  VPC_A <-- peering: 1:1, non-transitive --> VPC_B
  VPC_A --- TGW
  VPC_B --- TGW
  VPC_C --- TGW
  ONPREM[On-prem DC] == Direct Connect / ExpressRoute<br/>private, dedicated link ==> TGW
  A1 -. PrivateLink / Private Endpoint<br/>one service, no route tables .-> SAAS[(S3 / partner SaaS)]
```

| Concept | Key points |
|---|---|
| **VPC / VNet peering** | Private routing between 2 networks. **Non-transitive**, CIDRs can't overlap |
| **Transit Gateway / Virtual WAN** | Hub-and-spoke for many VPCs plus on-prem; central routing tables |
| **PrivateLink / Private Endpoint** | Exposes **one service** privately via an ENI in your subnet. No CIDR coordination, one-directional |
| **Direct Connect / ExpressRoute** | Dedicated private circuit to the cloud: consistent latency, no internet. Use a VPN as backup |
| **NAT Gateway** | Private subnets reach out; nothing reaches in |

## Cleanup

```bash
docker compose -f labs/day12-security-networking/compose.yaml --profile tls down
kubectl delete -f labs/day12-security-networking/k8s/ --ignore-not-found
```

## Check yourself

- [ ] I can explain SAST / SCA / DAST / secret scanning / IaC scanning and where each belongs in a pipeline.
- [ ] I can design least-privilege RBAC and a default-deny NetworkPolicy set.
- [ ] I can compare L4/L7 LBs, LB algorithms, active/passive health checks, SG/NACL, bastion/VPN/zero trust, and peering/TGW/PrivateLink.
