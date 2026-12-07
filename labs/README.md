# Labs

Runnable code for every day of the plan. The step-by-step instructions are on the
**[lab website](https://olg200492.github.io/devops-interview-prep/)** (source in [`../docs/labs`](../docs/labs)).

| Folder | Day | Runs on |
|---|---|---|
| [`toolbox/`](toolbox/) | all | Docker: Ubuntu image with every CLI tool the labs use |
| [`day01-research/`](day01-research/) | 1 | Worksheet template |
| [`day02-linux-networking/`](day02-linux-networking/) | 2 | toolbox |
| [`day03-git-cloud/`](day03-git-cloud/) | 3 | toolbox + mock AWS (moto) |
| [`day04-scripting/`](day04-scripting/) | 4 | toolbox |
| [`day05-terraform-basics/`](day05-terraform-basics/) | 5 | toolbox → Docker provider |
| [`day06-terraform-intermediate/`](day06-terraform-intermediate/) | 6 | toolbox + S3 backend (moto) + Vault |
| [`day07-ansible/`](day07-ansible/) | 7 | toolbox + 3 SSH nodes |
| [`day08-docker/`](day08-docker/) | 8 | host Docker |
| [`day09-kubernetes/`](day09-kubernetes/) | 9 | kind |
| [`day10-cicd/`](day10-cicd/) | 10 | GitHub Actions + kind |
| [`day11-observability/`](day11-observability/) | 11 | Docker Compose (Prometheus, Grafana, Loki, Jaeger...) |
| [`day12-security-networking/`](day12-security-networking/) | 12 | toolbox + nginx LBs + kind |
| [`day13-troubleshooting/`](day13-troubleshooting/) | 13 | kind + toolbox |
| [`ats/`](ats/) | Resume | Python 3 (stdlib only) |

Quick start (from the repo root):

```bash
docker compose -f labs/toolbox/compose.yaml run --rm toolbox
```
