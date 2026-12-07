# Day 10 · CI/CD Pipelines & Deployment Strategies

!!! abstract "Goal"
    Build a real pipeline that runs on every push: test → build → scan → push → deploy to staging → smoke test → gated production. Then run **rolling**, **blue/green** and **canary** deployments yourself and argue their trade-offs.

**Time:** 4 hours · **Where:** your GitHub repo (Actions) + the kind cluster from Day 9 · **Files:** [`labs/day10-cicd/`](https://github.com/olg200492/devops-interview-prep/tree/main/labs/day10-cicd)

```mermaid
flowchart LR
  A[git push / PR] --> B[Test<br/>lint + unit]
  B --> C[Build image<br/>tag = commit SHA]
  C --> D[Scan<br/>CVEs]
  D -->|main only| E[Push to registry]
  E --> F[Deploy staging<br/>ephemeral kind]
  F --> G[Smoke test]
  G --> H{Manual approval}
  H --> I[Deploy prod]
  I --> J[Monitor / rollback]
```

## Concepts

| Term | Meaning |
|---|---|
| **Continuous Integration** | Merge small changes often. Every change is built and tested automatically, and a broken main branch gets fixed first |
| **Continuous Delivery** | Every green build is *releasable*. Production deploys are one click, with a human approving |
| **Continuous Deployment** | Every green build *is released* automatically, with no human gate |
| **Build once, deploy many** | The same immutable artifact (image digest) is promoted dev → staging → prod. Only config differs |

---

## Exercise 1 · Run the GitHub Actions pipeline in your repo

```yaml title="labs/day10-cicd/pipelines/github-actions.yml"
--8<-- "labs/day10-cicd/pipelines/github-actions.yml"
```

- [ ] Activate it: copy it into `.github/workflows/`, commit and push.
- [ ] In **Settings → Environments**, create `staging` and `production`. Add yourself as a **required reviewer** on `production`.
- [ ] Make a change to `labs/day08-docker/app/app.py` on a branch and open a PR. Only `test` and `build` run, and nothing is pushed.
- [ ] Merge it. Watch the image appear under your profile → **Packages**, staging deploy into a throwaway kind cluster, and production wait for your approval.
- [ ] Break a test on purpose (`assert r.status_code == 201`) and push. The pipeline stops at `test` and nothing ships.

```bash
mkdir -p .github/workflows
cp labs/day10-cicd/pipelines/github-actions.yml .github/workflows/app-ci-cd.yml
git checkout -b ci/add-pipeline && git add .github/workflows/app-ci-cd.yml
git commit -m "ci: add app pipeline" && git push -u origin ci/add-pipeline
```

??? question "Interview: walk me through what each design choice in this pipeline buys you"
    - **Path filters**: the pipeline only runs when the app changes.
    - **`concurrency` + cancel-in-progress**: a newer push supersedes an older run, so no wasted minutes and no out-of-order deploys.
    - **`permissions: contents: read`** by default, widened per job (`packages: write` only where it pushes).
    - **Immutable SHA tag**: you always know exactly what's running, and rollback means redeploying the previous SHA. Never deploy `:latest`.
    - **Build cache (`type=gha`)**: fast rebuilds.
    - **Scan before push**: vulnerable images never reach the registry.
    - **Staging deploy of the *same* image** + smoke test, with diagnostics dumped on failure.
    - **Environment protection**: an auditable manual gate for prod (Continuous *Delivery*).
    - Next steps: OIDC to the cloud instead of stored keys, signed images (cosign) with admission verification, and GitOps (Argo CD) for prod.

## Exercise 2 · Read the same pipeline in Jenkins & GitLab

=== "Jenkinsfile (declarative)"
    ```groovy
    --8<-- "labs/day10-cicd/pipelines/Jenkinsfile"
    ```
=== ".gitlab-ci.yml"
    ```yaml
    --8<-- "labs/day10-cicd/pipelines/gitlab-ci.yml"
    ```

- [ ] Map the concepts across all three: *trigger, stage/job, runner/agent, artifact, secret, manual gate, environment*.

| Concept | GitHub Actions | GitLab CI | Jenkins |
|---|---|---|---|
| Pipeline file | `.github/workflows/*.yml` | `.gitlab-ci.yml` | `Jenkinsfile` |
| Unit of work | job → steps | job (in a stage) | stage → steps |
| Where it runs | runner (`runs-on`) | runner (tags) | agent / node |
| Secrets | `secrets.X`, environments, OIDC | CI/CD variables (masked/protected) | Credentials plugin |
| Manual gate | Environment required reviewers | `when: manual` | `input` step |
| Reuse | Reusable workflows, composite actions | `include:`, `extends:` | Shared libraries |

## Exercise 3 · Artifact management & versioning

- [ ] Pull your pipeline-built image and inspect its tag and digest.
- [ ] Explain: tag vs digest, SemVer (`v1.4.2`), why `:latest` is dangerous, retention policies.

```bash
docker pull ghcr.io/<you>/visit-counter:sha-<7chars>       # make the package public, or docker login ghcr.io first
docker inspect --format '{{index .RepoDigests 0}}' ghcr.io/<you>/visit-counter:sha-<7chars>
```

!!! info "Registries"
    Docker Hub, GHCR, **ECR** (AWS), **ACR** (Azure), **Artifact Registry** (GCP, which replaced GCR), plus Nexus/Artifactory for everything else (jars, npm, pip, Helm charts). Look for immutable tags, vulnerability scanning, replication, retention/cleanup policies, and pull-through caches.

---

## Exercise 4 · Deployment strategies on Kubernetes

You need the Day 9 kind cluster.

```bash
kind get clusters | grep -q lab || kind create cluster --name lab --config labs/day09-kubernetes/kind-config.yaml
```

### 4a · Rolling update (the Kubernetes default)

You did this on Day 9 (`maxSurge`/`maxUnavailable`). Pods are replaced gradually, so v1 and v2 serve **at the same time** for a while.

- [ ] Explain why that means your API and DB schema must be backward compatible (expand → migrate → contract).

### 4b · Blue/Green

```yaml title="strategies/blue-green.yaml"
--8<-- "labs/day10-cicd/strategies/blue-green.yaml"
```

- [ ] Deploy both colours. Live traffic goes to blue, and you test green on the preview service.
- [ ] Switch all traffic to green in one step, then roll back instantly.

```bash
kubectl apply -f labs/day10-cicd/strategies/blue-green.yaml
kubectl -n deploy rollout status deploy/app-green
kubectl -n deploy run c --rm -it --restart=Never --image=curlimages/curl -- sh -c 'curl -s app; curl -s app-preview'
kubectl -n deploy patch svc app -p '{"spec":{"selector":{"app":"app","color":"green"}}}'    # cut over
kubectl -n deploy run c --rm -it --restart=Never --image=curlimages/curl -- curl -s app
kubectl -n deploy patch svc app -p '{"spec":{"selector":{"app":"app","color":"blue"}}}'     # instant rollback
```

### 4c · Canary

```yaml title="strategies/canary.yaml"
--8<-- "labs/day10-cicd/strategies/canary.yaml"
```

- [ ] Deploy it and measure the split over 200 requests (about 10% canary).
- [ ] Promote in steps: canary 3 / stable 7 → 10 / 0. Or abort: delete the canary.

```bash
kubectl apply -f labs/day10-cicd/strategies/canary.yaml
kubectl -n deploy rollout status deploy/checkout-canary
kubectl -n deploy run c --rm -i --restart=Never --image=curlimages/curl --command -- \
  sh -c 'for i in $(seq 200); do curl -s checkout; done | sort | uniq -c'
kubectl -n deploy scale deploy/checkout-canary --replicas=3 && kubectl -n deploy scale deploy/checkout-stable --replicas=7
kubectl -n deploy delete deploy/checkout-canary            # abort
```

### Compare

| Strategy | How | Pros | Cons | Rollback |
|---|---|---|---|---|
| **Recreate** | Stop v1, start v2 | Simple; never two versions at once | Downtime | Redeploy v1 |
| **Rolling** | Replace pods gradually | No downtime, no extra infra | Mixed versions; slow rollback | `rollout undo` (another rolling update) |
| **Blue/Green** | Two full environments, switch the router | Instant cutover and rollback; test prod-like env first | 2× resources; DB migrations are tricky | Flip back |
| **Canary** | Small % of real traffic to v2, watch metrics, increase | Smallest blast radius; data-driven | Needs good metrics and traffic control; slower | Scale canary to 0 |
| **A/B testing** | Route by user attribute (header, cookie, region) | Measures business impact | Needs L7 routing + analytics | Change rules |

??? question "Interview: how would you automate canary analysis?"
    Use a progressive-delivery controller (**Argo Rollouts** or **Flagger**) with traffic shifting through an Ingress/Gateway API or a service mesh: 5% → 25% → 50% → 100%. At each step, query Prometheus for error rate and p99 latency against SLO thresholds. If a threshold is breached, it aborts and shifts back automatically. Pair it with **feature flags** to decouple *deploy* from *release*.

## Cleanup

```bash
kubectl delete namespace deploy
```

## Check yourself

- [ ] I can design a pipeline on a whiteboard and justify each stage, gate and security control.
- [ ] I can explain CI vs Continuous Delivery vs Continuous Deployment, and "build once, deploy many".
- [ ] I can compare rolling, blue/green, canary and A/B, including rollback and DB-migration concerns.
