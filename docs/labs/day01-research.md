# Day 1 · Strategic Planning & Company Research

!!! abstract "Goal"
    Understand the company, the role and the likely interview format, and turn the job description into a **prioritized study plan** for the next 13 days.

**Time:** 2–3 hours · **Where:** browser + toolbox · **Files:** [`labs/day01-research/`](https://github.com/olg200492/devops-interview-prep/tree/main/labs/day01-research)

## Exercise 1 · Fill in the research worksheet

- [ ] Copy [`research-worksheet.md`](https://github.com/olg200492/devops-interview-prep/blob/main/labs/day01-research/research-worksheet.md) and fill in sections 1, 2 and 4: products, scale, business drivers, values.

??? note "Worksheet template"
    ```markdown
    --8<-- "labs/day01-research/research-worksheet.md"
    ```

## Exercise 2 · Decode the job description into a study plan

Use the [ATS checker](ats-resume.md) with an **empty resume** to list every DevOps keyword in the JD:

```bash
docker compose -f labs/toolbox/compose.yaml run --rm toolbox
cd /labs/ats
cat > /tmp/jd.txt            # paste the job description, then Ctrl-D
python3 ats_check.py /dev/null /tmp/jd.txt | sed -n '1,4p'     # "missing" = everything the JD asks for
```

- [ ] Rate yourself 1–5 on each keyword and map each one to a lab:

| JD keyword | Lab |
|---|---|
| Linux, networking, DNS, TCP/IP, load balancing | [Day 2](day02-linux-networking.md), [Day 12](day12-security-networking.md) |
| Git, branching, AWS/Azure/GCP basics, IAM | [Day 3](day03-git-cloud.md) |
| Python, Bash, automation | [Day 4](day04-scripting.md) |
| Terraform, IaC, CloudFormation | [Day 5](day05-terraform-basics.md), [Day 6](day06-terraform-intermediate.md) |
| Ansible, Chef, Puppet | [Day 7](day07-ansible.md) |
| Docker, containers | [Day 8](day08-docker.md) |
| Kubernetes, EKS/AKS/GKE, Helm | [Day 9](day09-kubernetes.md) |
| CI/CD, Jenkins, GitHub Actions, GitLab, Argo CD | [Day 10](day10-cicd.md) |
| Prometheus, Grafana, ELK, Datadog, observability | [Day 11](day11-observability.md) |
| DevSecOps, Vault, scanning, RBAC | [Day 12](day12-security-networking.md) |
| SRE, incident management, system design | [Day 13](day13-design-troubleshooting.md) |

- [ ] Re-order your week: spend the most time where **JD importance is high and your confidence is low**.

## Exercise 3 · Infer their tech stack from public signals

Use your Day 2 skills on the company's **public** domain. Read only public DNS records and response headers. Don't scan, probe ports or log in.

```bash
D=example.com                      # ← the company's domain
dig +short $D A; dig +short www.$D CNAME
dig +short $D MX                   # google.com → Google Workspace, outlook.com → Microsoft 365
dig +short $D TXT | tr ' ' '\n' | grep -iE "verification|spf|include" | head -20   # SaaS they've verified (atlassian, docusign, ...)
dig +short $D NS                   # awsdns → Route 53, azure-dns, cloudflare, ns1...
curl -sI https://www.$D | grep -iE "^server|^via|^x-amz|^x-azure|^cf-|^x-cache|^x-served-by|^strict-transport"
```

| Signal | Likely means |
|---|---|
| `*.awsdns-*` NS, `x-amz-cf-id`, CNAME `*.cloudfront.net` | AWS (Route 53 / CloudFront) |
| `azure-dns`, `x-azure-ref`, `*.azurefd.net` | Azure (DNS / Front Door) |
| `server: cloudflare`, `cf-ray` | Cloudflare CDN/WAF in front |
| `x-served-by: cache-*` / `fastly` | Fastly CDN |
| `server: Google Frontend`, `via: 1.1 google` | GCP load balancer |

- [ ] Also check: their **engineering blog**, **GitHub org** (`curl -s https://api.github.com/orgs/<org>/repos?per_page=100 | jq -r '.[].language' | sort | uniq -c | sort -rn`), conference talks on YouTube, StackShare, and the tools named in *other* job posts from the same company.
- [ ] Record the evidence in section 3 of the worksheet.

## Exercise 4 · Learn the interview format

- [ ] Search Glassdoor, Blind, Reddit (r/devops, r/sre) and Levels.fyi for *"<company> DevOps interview"*.
- [ ] Note the rounds (recruiter screen → technical screen → live troubleshooting / coding → system design → behavioural / values), and any questions people reported.
- [ ] Ask the recruiter directly: *"What does the technical loop look like, and what should I prepare?"* Recruiters usually answer.

## Exercise 5 · Start your questions list

- [ ] Write at least 8 questions. Good questions are specific and show how you think. Examples:

??? example "Questions that impress"
    - What does a deploy look like today, from merge to production? How long does it take, and how often does it fail?
    - What's the split between platform work and interrupt/ops work? How is on-call structured and compensated?
    - What was your last major incident, and what changed afterwards?
    - How do teams provision infrastructure: self-service with paved roads, or tickets to the platform team?
    - Which metrics does the team own (DORA, SLOs, cloud cost)?
    - What's the biggest technical debt the team wants to pay down this year?
    - What would make someone in this role wildly successful after 6 months?
    - How are architecture decisions made and documented?

## Output checklist

- [ ] Worksheet filled in (sections 1–5, 7)
- [ ] JD keywords rated, mapped to labs, with the study order decided
- [ ] Interview format known
- [ ] 8+ questions for interviewers
