---
hide:
  - navigation
---

# DevOps Interview Prep: Hands-on Labs

A **14-day plan** for DevOps Engineer interviews, with a **runnable lab for every concept**. Everything runs locally in Docker and [kind](https://kind.sigs.k8s.io/): no cloud account, no bill. You get to *do* it, break it and fix it, not just read about it.

[Get started :material-rocket-launch:](getting-started.md){ .md-button .md-button--primary } [Read the 14-day plan :material-calendar:](plan.md){ .md-button }

!!! quote "Credits"
    The 14-day plan comes from [techiescamp/devops-interview-prep](https://github.com/techiescamp/devops-interview-prep) by [TechiesCamp](https://github.com/techiescamp), with the ATS section by [Alex Philip](https://github.com/alexphilipjames). This fork adds the hands-on labs and this site.

!!! tip "Your progress is saved"
    Every exercise has a checkbox. Tick it and it's remembered in this browser, with a progress bar at the top of each lab.

## Week 1: Foundations & core technologies

<div class="grid cards" markdown>

-   :material-magnify: **Day 1 · Company research**

    ---
    Decode the JD into a study plan; infer a company's stack from DNS and HTTP headers.

    [:octicons-arrow-right-24: Lab](labs/day01-research.md)

-   :material-penguin: **Day 2 · Linux, OS & networking**

    ---
    `find/grep/awk/sed`, permissions, processes, `/proc`, `strace`, the 60-second triage, a captured TCP handshake, DNS, TLS, subnetting.

    [:octicons-arrow-right-24: Lab](labs/day02-linux-networking.md)

-   :material-git: **Day 3 · Git & cloud fundamentals**

    ---
    Team Git simulation (conflicts, rebase, reflog rescue, bisect); build a VPC, SGs, S3 and IAM against mock AWS.

    [:octicons-arrow-right-24: Lab](labs/day03-git-cloud.md)

-   :material-language-python: **Day 4 · Scripting**

    ---
    Log parsing, API health checks, `jq`, `subprocess`, idempotent config edits, in Python **and** Bash, with tests.

    [:octicons-arrow-right-24: Lab](labs/day04-scripting.md)

-   :material-terraform: **Day 5 · Terraform basics**

    ---
    `init/plan/apply/destroy`, state, drift, dependencies, variables, data sources, against real Docker resources.

    [:octicons-arrow-right-24: Lab](labs/day05-terraform-basics.md)

-   :material-layers-triple: **Day 6 · Terraform intermediate**

    ---
    Modules, S3 remote state with locking, workspaces, Vault secrets, tflint and checkov: a 3-tier LB → app → DB stack.

    [:octicons-arrow-right-24: Lab](labs/day06-terraform-intermediate.md)

-   :material-ansible: **Day 7 · Ansible**

    ---
    Configure 3 SSH servers: static and dynamic inventory, roles, templates, handlers, idempotency, drift, vault.

    [:octicons-arrow-right-24: Lab](labs/day07-ansible.md)

</div>

## Week 2: Orchestration, pipelines, operations & practice

<div class="grid cards" markdown>

-   :material-docker: **Day 8 · Docker**

    ---
    1.8 GB → 200 MB → 7 MB images, layer caching, CMD vs ENTRYPOINT, namespaces/cgroups, networks, volumes, Compose.

    [:octicons-arrow-right-24: Lab](labs/day08-docker.md)

-   :material-kubernetes: **Day 9 · Kubernetes**

    ---
    3-node kind cluster: architecture tour, Deployments, Services, self-healing, scaling, rolling updates and rollbacks.

    [:octicons-arrow-right-24: Lab](labs/day09-kubernetes.md)

-   :material-source-branch-sync: **Day 10 · CI/CD**

    ---
    A real GitHub Actions pipeline (test → build → scan → push → staging on kind → gated prod), plus blue/green and canary.

    [:octicons-arrow-right-24: Lab](labs/day10-cicd.md)

-   :material-chart-line: **Day 11 · Observability**

    ---
    Prometheus, Alertmanager, Grafana, Loki and Jaeger. RED/USE dashboards, PromQL, LogQL, traces, and chaos-triggered alerts.

    [:octicons-arrow-right-24: Lab](labs/day11-observability.md)

-   :material-shield-lock: **Day 12 · Security & networking**

    ---
    Scanning, SBOMs, cosign, gitleaks, RBAC, NetworkPolicies, L4/L7 LB algorithms, CDN caching, TLS, firewalls, bastion.

    [:octicons-arrow-right-24: Lab](labs/day12-security-networking.md)

-   :material-wrench: **Day 13 · Design & troubleshooting**

    ---
    Fix 8 broken K8s workloads and 6 Linux incidents against an auto-scorer; whiteboard CI/CD and HA designs.

    [:octicons-arrow-right-24: Lab](labs/day13-design-troubleshooting.md)

-   :material-account-voice: **Day 14 · Mock interview**

    ---
    Random-question drill with a 2-minute timer, STARR stories, elevator pitch, and a mock interview script.

    [:octicons-arrow-right-24: Lab](labs/day14-mock-interview.md)

-   :material-file-account: **Resume & ATS**

    ---
    Score your resume against a JD with a keyword checker, then rewrite bullets for impact.

    [:octicons-arrow-right-24: Lab](labs/ats-resume.md)

</div>

## How each lab works

1. **Goal & setup**: one or two commands start everything you need.
2. **Exercises** for each concept, with the real files embedded and explained.
3. **Interview questions** in collapsible boxes: answer out loud first, then compare.
4. **Check yourself**: what you should now be able to explain without notes.
