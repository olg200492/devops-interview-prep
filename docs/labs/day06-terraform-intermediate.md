# Day 6 · Infrastructure as Code: Intermediate Terraform

!!! abstract "Goal"
    Structure Terraform like a team does: reusable **modules**, **remote state** with **locking**, **workspaces** per environment, **secrets** from a vault, and **linting and policy scanning** before anything gets applied.

**Time:** 4 hours · **Where:** toolbox + mock S3 (state backend) + HashiCorp Vault · **Files:** [`labs/day06-terraform-intermediate/`](https://github.com/olg200492/devops-interview-prep/tree/main/labs/day06-terraform-intermediate)

```mermaid
flowchart LR
  subgraph you[toolbox]
    TF[terraform]
  end
  TF -- state + .tflock --> S3[(S3 backend<br/>moto)]
  TF -- read secret --> V[(Vault)]
  TF -- docker API --> D
  subgraph D["what gets built (per workspace)"]
    LB[nginx LB :8080] --> A0[app-0] & A1[app-1]
    A0 & A1 --> DB[(postgres)]
  end
```

## Setup

```bash
docker compose -f labs/day06-terraform-intermediate/compose.yaml up -d --build
docker compose -f labs/day06-terraform-intermediate/compose.yaml exec toolbox bash

export AWS_ENDPOINT_URL=http://s3:5000 AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test AWS_DEFAULT_REGION=us-east-1
export VAULT_ADDR=http://vault:8200 VAULT_TOKEN=root
cd /labs/day06-terraform-intermediate/stack
```

## Layout

```text
day06-terraform-intermediate/
├── modules/web_cluster/      # reusable module: LB → N apps → DB
│   ├── main.tf  variables.tf  outputs.tf  versions.tf
│   └── templates/lb.conf.tftpl
└── stack/                    # root module ("live" config) that USES the module
    ├── versions.tf           # backend "s3" + provider pins
    ├── main.tf               # vault data source + module call
    ├── envs/dev.tfvars  envs/prod.tfvars
    └── .tflint.hcl
```

=== "stack/main.tf"
    ```hcl
    --8<-- "labs/day06-terraform-intermediate/stack/main.tf"
    ```
=== "stack/versions.tf (backend)"
    ```hcl
    --8<-- "labs/day06-terraform-intermediate/stack/versions.tf"
    ```
=== "modules/web_cluster/main.tf"
    ```hcl
    --8<-- "labs/day06-terraform-intermediate/modules/web_cluster/main.tf"
    ```
=== "modules/web_cluster/variables.tf"
    ```hcl
    --8<-- "labs/day06-terraform-intermediate/modules/web_cluster/variables.tf"
    ```
=== "lb.conf.tftpl"
    ```nginx
    --8<-- "labs/day06-terraform-intermediate/modules/web_cluster/templates/lb.conf.tftpl"
    ```

---

## Exercise 1 · Bootstrap the remote state backend

The backend bucket has to exist **before** `terraform init`. That's the classic chicken-and-egg problem. Teams create it once with a tiny bootstrap config or the CLI, with versioning on so you can roll back a corrupted state.

- [ ] Create the bucket and enable versioning.
- [ ] `terraform init` and read how it configures the S3 backend.

```bash
aws s3 mb s3://tfstate
aws s3api put-bucket-versioning --bucket tfstate --versioning-configuration Status=Enabled
terraform init
```

## Exercise 2 · Modules

- [ ] Read `modules/web_cluster/variables.tf` and `outputs.tf`. Those are the module's **interface**, and `main.tf` is the implementation.
- [ ] Create the `dev` workspace and apply. Then hit the load balancer several times and watch the round robin.
- [ ] Remove `zone app 64k;` from the template, re-apply and curl again. Why does it stop alternating? (Hint: nginx has one worker per CPU, and each one counts on its own.)
- [ ] **Remote module:** push this repo to GitHub, tag it `v1.0.0`, switch `source` to the `git::...?ref=v1.0.0` line, and re-run `terraform init`. Explain why you pin modules to a tag.

```bash
terraform workspace new dev
terraform apply -var-file=envs/dev.tfvars
for i in $(seq 6); do curl -s host.docker.internal:8080 | grep -o 'shop-dev-app-[0-9]'; done
curl -sI host.docker.internal:8080 | grep X-Upstream
```

??? question "Interview: what makes a good module?"
    It's small and focused, with a clear interface: typed and validated inputs, documented outputs, sensible defaults. It has no hardcoded providers or credentials, it's **versioned** (git tags / registry semver), and it's pinned by consumers. Avoid the "god module" that wraps your whole platform, and avoid wrapping a single resource for no gain. Public examples: `terraform-aws-modules/vpc/aws`.

## Exercise 3 · Remote state & locking

- [ ] Find your state in the bucket. Note the `env:/dev/` prefix that the workspace added.
- [ ] **See a lock in action:** in shell 1 run `terraform apply -var-file=envs/dev.tfvars -var replicas=3` and **leave it at the "Enter a value" prompt**. In shell 2 (`docker compose ... exec toolbox bash`, same exports) run `terraform plan -var-file=envs/dev.tfvars`.
- [ ] Look at the lock object while it's held, then answer `no` in shell 1.
- [ ] Look at the state versions the bucket keeps.

```bash
aws s3 ls s3://tfstate --recursive
aws s3 ls s3://tfstate --recursive | grep tflock               # while shell 1 waits
aws s3api list-object-versions --bucket tfstate --query 'Versions[].[Key,VersionId,LastModified]' --output table
terraform state pull | jq '.serial, .lineage'                  # serial increments on every write
```

??? question "Interview: what happens if two engineers apply at once without locking?"
    Both read state serial N and both write N+1, and the last writer wins. The other person's resources are now **orphaned**: they exist in the cloud, but no state tracks them. With locking, the second run fails with *Error acquiring the state lock*. If a crashed run leaves a stale lock, `terraform force-unlock <ID>` removes it, but only after confirming nobody is running. On AWS: S3 + `use_lockfile = true` (Terraform ≥ 1.10). Older setups use a DynamoDB table.

## Exercise 4 · Workspaces vs directories per environment

- [ ] Create `prod` with 3 replicas on port 8090. Both environments now run side by side.
- [ ] Switch between them and compare `terraform output`.

```bash
terraform workspace new prod
terraform apply -var-file=envs/prod.tfvars
terraform workspace list
terraform workspace select dev && terraform output
```

??? question "Interview: workspaces or separate directories for dev/prod?"
    **Workspaces** reuse the same code and backend with separate state. They're good for identical, short-lived copies (feature environments). Risks: it's easy to apply to the wrong one, and every environment shares the same backend credentials. **Directory per environment** (`live/dev`, `live/prod`, each calling versioned modules, often with Terragrunt) gives separate backends and permissions, and lets prod pin an older module version. Most teams use directories for long-lived environments.

## Exercise 5 · Secrets

- [ ] Look at the secret in Vault (UI: <http://localhost:8200>, token `root`).
- [ ] Find where `db_password` is marked `sensitive` and see it show as `(sensitive value)` in the plan.
- [ ] Now find it **in plain text in the state**. This is the most important lesson of the exercise.
- [ ] Rotate the secret in Vault and re-plan. Which resource changes?

```bash
docker compose -f labs/day06-terraform-intermediate/compose.yaml exec vault vault kv get secret/lab/db   # (host shell)
terraform plan -var-file=envs/dev.tfvars | grep -i sensitive
terraform state pull | grep -o '"POSTGRES_PASSWORD=[^"]*"'
```

!!! warning "You'll see a deprecation warning on `data.vault_kv_secret_v2`. That's on purpose."
    Since Terraform 1.10, **ephemeral resources** (`ephemeral "vault_kv_secret_v2"`) fetch secrets without writing them to state, and 1.11 added **write-only arguments** to pass them in (e.g. `password_wo` on `aws_db_instance`). The Docker provider's `env` isn't write-only, so this lab uses the classic data source. In an interview, say: *secrets come from a secrets manager, are marked sensitive, are kept out of state where the provider supports ephemeral/write-only arguments, and the state backend is encrypted and access-controlled.*

## Exercise 6 · Lint, scan, and guardrails

- [ ] Run the formatter, the validator, tflint and checkov.
- [ ] Break something on purpose: declare an unused variable and see `tflint` flag it.
- [ ] Explain `~> 3.0` vs `>= 3.0` vs `= 3.0.2` and why the lock file exists.

```bash
terraform fmt -check -recursive ..
terraform validate
tflint --init && tflint --recursive --chdir ..
checkov -d .. --compact            # policy-as-code scanning (also: trivy config, tfsec)
```

??? question "Interview: what would a Terraform PR pipeline do?"
    `fmt -check` → `validate` → `tflint` → `checkov`/`trivy config` → `plan` (posted as a PR comment, saved as an artifact) → human review → on merge, `apply` **that saved plan** with a lock, from CI using short-lived OIDC credentials. Add drift detection: a scheduled `plan -detailed-exitcode` that alerts on exit code 2.

## Exercise 7 · Clean up

```bash
terraform workspace select prod && terraform destroy -var-file=envs/prod.tfvars
terraform workspace select dev  && terraform destroy -var-file=envs/dev.tfvars
exit
docker compose -f labs/day06-terraform-intermediate/compose.yaml down    # moto is in-memory: the state is gone too
```

## Check yourself

- [ ] I can explain remote state, locking, `force-unlock`, and why state is sensitive.
- [ ] I can design a module interface and explain version pinning for modules and providers.
- [ ] I can compare workspaces and directory-per-environment, and describe a Terraform CI/CD pipeline.
