# Day 3 · DevOps Concepts, Cloud Fundamentals & Git

!!! abstract "Goal"
    Explain the DevOps pillars with examples, build a cloud network from scratch (VPC → subnet → SG → instance) against a mock AWS, and handle any Git situation an interviewer gives you, including conflicts and "I broke main".

**Time:** 4 hours · **Where:** toolbox + mock AWS (moto) · **Files:** [`labs/day03-git-cloud/`](https://github.com/olg200492/devops-interview-prep/tree/main/labs/day03-git-cloud)

```bash
docker compose -f labs/day03-git-cloud/compose.yaml up -d --build
docker compose -f labs/day03-git-cloud/compose.yaml exec toolbox bash
```

---

## Part A · DevOps pillars: explain them with your own examples

- [ ] Write a 2–3 sentence answer for each, with a concrete example from your own experience (or from these labs).

??? question "CI/CD"
    **CI**: every merge to the main branch triggers an automated build plus tests, so integration problems surface within minutes. **Continuous Delivery**: every green build *can* go to production at the push of a button. **Continuous Deployment**: it *does* go automatically. You build this on Day 10.

??? question "Infrastructure as Code"
    Infrastructure is defined in versioned, reviewed files (Terraform, CloudFormation), not by clicking in a console. You get repeatability (identical dev, stage and prod), a history of changes, code review, and disaster recovery by re-applying. Days 5–6.

??? question "Monitoring vs Observability"
    **Monitoring** answers known questions: "Is CPU > 90%? Is the site up?" (dashboards, alerts). **Observability** lets you answer *unknown* questions from outside the system, like "why are only EU users on Android slow?", using rich metrics, logs and traces with high-cardinality context. Day 11.

??? question "Configuration Management"
    Keeps servers in a desired state (packages, files, services, users) idempotently, and detects or corrects drift. Ansible, Chef, Puppet. Day 7.

??? question "DevOps culture"
    Shared ownership ("you build it, you run it"), small batches, fast feedback loops, blameless postmortems, automating toil, and measuring with the **DORA metrics**: deployment frequency, lead time for changes, change failure rate, time to restore service.

---

## Part B · Cloud fundamentals with mock AWS

[Moto](https://github.com/getmoto/moto) emulates AWS APIs locally, so the real `aws` CLI commands work against it. The same commands work on a real account if you drop `AWS_ENDPOINT_URL`.

```bash
export AWS_ENDPOINT_URL=http://moto:5000 AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test AWS_DEFAULT_REGION=us-east-1
aws sts get-caller-identity
```

### B1. Networking: VPC, subnets, internet gateway, routes

- [ ] Build a VPC with one public and one private subnet across two AZs.

```bash
VPC=$(aws ec2 create-vpc --cidr-block 10.0.0.0/16 --query Vpc.VpcId --output text)
PUB=$(aws ec2 create-subnet --vpc-id $VPC --cidr-block 10.0.1.0/24 --availability-zone us-east-1a --query Subnet.SubnetId --output text)
PRIV=$(aws ec2 create-subnet --vpc-id $VPC --cidr-block 10.0.2.0/24 --availability-zone us-east-1b --query Subnet.SubnetId --output text)
IGW=$(aws ec2 create-internet-gateway --query InternetGateway.InternetGatewayId --output text)
aws ec2 attach-internet-gateway --vpc-id $VPC --internet-gateway-id $IGW
RT=$(aws ec2 create-route-table --vpc-id $VPC --query RouteTable.RouteTableId --output text)
aws ec2 create-route --route-table-id $RT --destination-cidr-block 0.0.0.0/0 --gateway-id $IGW
aws ec2 associate-route-table --route-table-id $RT --subnet-id $PUB
aws ec2 describe-subnets --filters Name=vpc-id,Values=$VPC --query 'Subnets[].[SubnetId,CidrBlock,AvailabilityZone]' --output table
```

??? question "Interview: what makes a subnet 'public'?"
    Its route table has a route `0.0.0.0/0 → Internet Gateway`, and instances have public IPs. Private subnets reach the internet outbound through a **NAT Gateway** that sits in a public subnet, and nothing can reach them inbound directly.

### B2. Security groups & compute

- [ ] Create a web SG (80/443 from anywhere, 22 only from your IP), and launch an instance in the public subnet.

```bash
SG=$(aws ec2 create-security-group --group-name web --description "web tier" --vpc-id $VPC --query GroupId --output text)
aws ec2 authorize-security-group-ingress --group-id $SG --protocol tcp --port 443 --cidr 0.0.0.0/0
aws ec2 authorize-security-group-ingress --group-id $SG --protocol tcp --port 80  --cidr 0.0.0.0/0
aws ec2 authorize-security-group-ingress --group-id $SG --protocol tcp --port 22  --cidr 203.0.113.10/32
AMI=$(aws ec2 describe-images --query 'Images[0].ImageId' --output text)
aws ec2 run-instances --image-id $AMI --instance-type t3.micro --subnet-id $PUB --security-group-ids $SG --count 2
aws ec2 describe-instances --query 'Reservations[].Instances[].[InstanceId,State.Name,PrivateIpAddress]' --output table
```

### B3. Storage: S3

```bash
aws s3 mb s3://my-lab-artifacts
echo "build 42" > artifact.txt && aws s3 cp artifact.txt s3://my-lab-artifacts/builds/42/
aws s3 ls s3://my-lab-artifacts --recursive
aws s3api put-bucket-versioning --bucket my-lab-artifacts --versioning-configuration Status=Enabled
aws s3api put-public-access-block --bucket my-lab-artifacts --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
```

### B4. IAM: least privilege

- [ ] Create a CI user that can **only** write to `builds/` in that bucket.

```bash
cat > ci-policy.json <<'JSON'
{ "Version": "2012-10-17",
  "Statement": [{ "Effect": "Allow", "Action": ["s3:PutObject","s3:GetObject"],
                  "Resource": "arn:aws:s3:::my-lab-artifacts/builds/*" }] }
JSON
aws iam create-user --user-name ci-bot
POL=$(aws iam create-policy --policy-name ci-artifacts-rw --policy-document file://ci-policy.json --query Policy.Arn --output text)
aws iam attach-user-policy --user-name ci-bot --policy-arn $POL
aws iam list-attached-user-policies --user-name ci-bot
```

??? question "Interview: user vs role? How should CI authenticate to AWS?"
    A **user** has long-lived credentials. A **role** is assumed and gives temporary credentials (STS). CI should use **OIDC federation** (e.g. GitHub Actions → `AssumeRoleWithWebIdentity`) so no static keys are stored anywhere. EC2 and Kubernetes pods use instance profiles and IRSA / Pod Identity for the same reason.

### Cheat sheet: the same building blocks in each cloud

| Concept | AWS | Azure | GCP |
|---|---|---|---|
| Network | VPC | VNet | VPC (global) |
| Firewall (instance) | Security Group | NSG | Firewall rules |
| VM | EC2 | Virtual Machines | Compute Engine |
| Object storage | S3 | Blob Storage | Cloud Storage |
| Managed DB | RDS / Aurora | Azure SQL / Database for PostgreSQL | Cloud SQL / Spanner |
| Load balancer | ALB (L7) / NLB (L4) | App Gateway / Load Balancer | HTTP(S) LB / Network LB |
| Identity | IAM users/roles/policies | Entra ID + RBAC | IAM + service accounts |
| Managed K8s | EKS | AKS | GKE |

---

## Part C · Git

```bash
bash /labs/day03-git-cloud/git-playground.sh    # ~/git-lab/{remote.git, alice, bob}
cd ~/git-lab/alice
```

### C1. The three areas: working directory → staging → commit

- [ ] Change a file, stage part of it, and watch `status` and the two kinds of `diff`.
- [ ] Look inside `.git` to see a commit is just an object pointing to a tree.

```bash
echo "# TODO: add logging" >> app.py && echo "Run: python app.py" >> README.md
git status -s                   # " M" = modified, not staged
git add README.md && git status -s   # "M " = staged
git diff                        # working dir vs staging
git diff --staged               # staging vs last commit
git commit -m "Docs: how to run"
git cat-file -p HEAD            # tree, parent, author, message
git cat-file -p HEAD^{tree}     # blobs = file contents
cat .git/HEAD; cat .git/refs/heads/main    # HEAD → branch → commit hash
git restore app.py              # discard the unstaged change
```

### C2. Branches: fast-forward vs merge commit vs rebase

- [ ] Make a fast-forward merge, then a true merge commit, then rebase a branch, and compare the graphs.

```bash
git switch -c feature/logging
sed -i 's/return f"Hello/import logging; logging.info("greet"); return f"Hello/' app.py   # (any change)
git commit -am "Add logging"
git switch main && git merge feature/logging          # "Fast-forward": main just moves
git log --oneline --graph

git switch -c feature/shout && echo 'def shout(n): return greet(n).upper()' >> app.py && git commit -am "Add shout"
git switch main && echo "MIT" > LICENSE && git add LICENSE && git commit -m "Add license"
git merge --no-edit feature/shout                     # diverged → merge commit ("ort" strategy)
git log --oneline --graph --all

git switch -c feature/tests main~1 && echo "def test(): assert True" > test_app.py && git add . && git commit -m "Add tests"
git rebase main                                       # replays your commits on top of main: linear history
git log --oneline --graph --all
```

??? question "Interview: merge vs rebase? When is rebase dangerous?"
    **Merge** keeps the true history and adds a merge commit. It never rewrites anything. **Rebase** rewrites your commits onto a new base: linear history, but new hashes. **Never rebase commits that others have already pulled** (shared branches). The golden rule: rebase your local work, merge shared work. **Squash merge** collapses a PR into one commit on main.

### C3. Remotes & collaboration: rejected push, `pull --rebase`

- [ ] Push from alice, then make bob's push get rejected, and fix it.

```bash
cd ~/git-lab/alice && git push origin main feature/tests
cd ~/git-lab/bob && echo "bob was here" >> README.md && git commit -am "Bob: readme"
git push                         # ✗ rejected (non-fast-forward): remote has commits bob doesn't
git fetch && git log --oneline main..origin/main    # what's new upstream
git pull --rebase                # put bob's commit on top of alice's
git push && git log --oneline --graph -5
git remote -v; git branch -a
```

??? question "Interview: `git fetch` vs `git pull`?"
    `fetch` downloads remote commits into `origin/*` refs and touches nothing else. It's safe. `pull` = `fetch` + `merge` (or + `rebase` with `--rebase` / `pull.rebase=true`).

### C4. Merge conflicts

- [ ] Create a conflict between alice and bob on the same line and resolve it.

```bash
cd ~/git-lab/alice && git pull -q && sed -i 's/Hello/Hi/' app.py && git commit -qam "Alice: Hi" && git push -q
cd ~/git-lab/bob   && sed -i 's/Hello/Howdy/' app.py && git commit -qam "Bob: Howdy"
git pull --no-rebase             # CONFLICT (content): Merge conflict in app.py
git status; cat app.py           # <<<<<<< HEAD ... ======= ... >>>>>>> 
# edit app.py: keep one version, delete the markers. Then:
git add app.py && git commit --no-edit && git push
git log --oneline --graph -6
```

!!! tip "Conflict toolkit"
    `git merge --abort` gets you out. `git checkout --ours/--theirs file` takes one side. `git mergetool` opens a 3-way UI. Prevent conflicts with small, short-lived branches and frequent pulls.

### C5. `.gitignore`

```bash
cd ~/git-lab/alice
mkdir -p .venv __pycache__ && touch .env debug.log __pycache__/x.pyc
git status -s                                 # all untracked
printf '.env\n*.log\n__pycache__/\n.venv/\n' > .gitignore
git status -s                                 # only .gitignore shows
git check-ignore -v debug.log                 # which rule matched
echo "SECRET=1" > .env; git add -f .env; git rm --cached .env   # already-tracked files need rm --cached
```

### C6. Tags, HEAD, undo and recovery

- [ ] Tag a release, check it out (detached HEAD), revert a bad commit, then "lose" a commit and recover it with `reflog`.

```bash
git tag -a v1.0.0 -m "First release" && git push origin v1.0.0
git checkout v1.0.0 && git status            # "HEAD detached at v1.0.0"
git switch main
echo "bug" >> app.py && git commit -qam "Bad commit"
git revert --no-edit HEAD                     # safe undo on shared branches: a new commit
git reset --hard HEAD~2                       # local only: rewrites history
git reflog | head -5                          # every place HEAD has been
git reset --hard HEAD@{2}                     # recovered!
echo "wip" >> README.md && git stash && git stash list && git stash pop   # park unfinished work
git switch -c hotfix && echo "fix" > FIX && git add FIX && git commit -qm "Hotfix" && git switch main
git cherry-pick hotfix                        # copy one commit onto main
```

??? question "Interview: `reset --soft` vs `--mixed` vs `--hard` vs `revert`?"
    All `reset` modes move the branch pointer. **--soft** keeps changes staged. **--mixed** (the default) keeps changes in the working directory. **--hard** throws them away. **revert** creates a *new* commit that undoes an old one. Use it on shared branches.

??? example "Bonus: find the commit that broke things with `git bisect`"
    ```bash
    cd /tmp && rm -rf bisect && git init -q bisect && cd bisect
    for i in $(seq 1 20); do echo $i > n.txt; [ $i -ge 13 ] && echo broken >> n.txt; git add . && git commit -qm "c$i"; done
    git bisect start HEAD HEAD~19
    git bisect run sh -c '! grep -q broken n.txt'   # finds c13 in ~5 steps
    git bisect reset
    ```

### C7. Branching strategies

```mermaid
gitGraph
  commit id: "init"
  branch feature/login
  commit id: "login UI"
  commit id: "login API"
  checkout main
  commit id: "hotfix"
  merge feature/login
  commit id: "release v1.1" tag: "v1.1"
```

| Strategy | How it works | Good for |
|---|---|---|
| **Feature branching** | Branch per feature → PR → merge to main | Most teams; code review gate |
| **Gitflow** | `main` + `develop` + `feature/*`, `release/*`, `hotfix/*` | Versioned/packaged releases, slow cadence |
| **Trunk-based** | Tiny, short-lived branches (< 1 day) or direct commits to main, behind feature flags | High-velocity CI/CD; what DORA "elite" teams do |

- [ ] Explain why trunk-based development pairs with feature flags and strong CI.

---

**Cleanup:** `docker compose -f labs/day03-git-cloud/compose.yaml down`
