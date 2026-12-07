# Day 5 · Infrastructure as Code: Terraform Fundamentals

!!! abstract "Goal"
    Understand declarative IaC, state and idempotency by running the full Terraform workflow against real infrastructure: Docker containers and networks on your machine. It's free, fast, and the workflow is identical to AWS, Azure or GCP.

**Time:** 3–4 hours · **Where:** toolbox (Terraform is preinstalled and talks to Docker via the mounted socket) · **Files:** [`labs/day05-terraform-basics/`](https://github.com/olg200492/devops-interview-prep/tree/main/labs/day05-terraform-basics)

```bash
docker compose -f labs/toolbox/compose.yaml run --rm toolbox
cd /labs/day05-terraform-basics
```

!!! note "Prefer Terraform on your host?"
    That works too. On Windows set `$env:DOCKER_HOST="npipe:////./pipe/docker_engine"` first. The labs assume the toolbox.

## The code

=== "main.tf"
    ```hcl
    --8<-- "labs/day05-terraform-basics/main.tf"
    ```
=== "variables.tf"
    ```hcl
    --8<-- "labs/day05-terraform-basics/variables.tf"
    ```
=== "outputs.tf"
    ```hcl
    --8<-- "labs/day05-terraform-basics/outputs.tf"
    ```
=== "versions.tf"
    ```hcl
    --8<-- "labs/day05-terraform-basics/versions.tf"
    ```

---

## Exercise 1 · The core workflow

- [ ] `terraform init`: downloads providers and creates `.terraform/` and `.terraform.lock.hcl`. Open the lock file: why commit it?
- [ ] `terraform fmt -check` and `terraform validate`.
- [ ] `terraform plan -var-file=dev.tfvars -out=dev.tfplan`. Read every line: `+` create, `~` update in place, `-/+` replace, `-` destroy.
- [ ] `terraform apply dev.tfplan`. Then open <http://localhost:8081> and <http://localhost:8082> on your host.
- [ ] `terraform output` and `terraform output -json urls | jq -r '.[]'`

```bash
terraform init
terraform fmt -check -recursive && terraform validate
terraform plan -var-file=dev.tfvars -out=dev.tfplan
terraform apply dev.tfplan
curl -s host.docker.internal:8081 | grep Replica
```

## Exercise 2 · State

- [ ] List and inspect what Terraform is tracking.
- [ ] Open `terraform.tfstate` and find the container IDs. Note it's plain JSON; anything sensitive is in there in clear text.

```bash
terraform state list
terraform state show 'docker_container.web[0]'
jq '.resources[] | {type, name, instances: (.instances | length)}' terraform.tfstate
```

??? question "Interview: what is Terraform state and why does it exist?"
    State maps the resources in your code to real-world IDs, caches attributes (so plans are fast), and records dependencies so destroys happen in the right order. Without it, Terraform couldn't know that `docker_container.web[0]` *is* container `a1b2…`. Consequences: state must be **shared** (a remote backend), **locked** (no concurrent applies) and **protected** (it holds secrets). That's Day 6.

## Exercise 3 · Idempotency and declarative changes

- [ ] Run `terraform plan -var-file=dev.tfvars` again. It should say *No changes*. Why?
- [ ] Scale out: apply with `-var replicas=3`. The plan should be **1 to add**, not "recreate everything".
- [ ] Change `nginx_tag` to `1.26-alpine`. Which resources are **replaced** (`-/+`) and which line says `# forces replacement`?
- [ ] Scale back to 2. Which container gets destroyed, and why that one?

```bash
terraform plan -var-file=dev.tfvars                         # No changes
terraform apply -var-file=dev.tfvars -var replicas=3
terraform plan  -var-file=dev.tfvars -var nginx_tag=1.26-alpine | grep -E "forces replacement|Plan:"
```

??? question "Interview: declarative vs imperative?"
    **Imperative** means you list the steps ("create 1 VM, then 1 more"), and running them twice gives 4 VMs. **Declarative** means you describe the end state ("there are 2 VMs") and the tool computes the difference. Running it twice changes nothing. Terraform, Kubernetes manifests and CloudFormation are declarative. A Bash script calling the AWS CLI is imperative.

## Exercise 4 · Drift

- [ ] On your **host** terminal, delete a container behind Terraform's back: `docker rm -f $(docker ps -qf name=web-1)`.
- [ ] `terraform plan` detects the drift and plans to recreate it. Apply it.
- [ ] Bonus: `terraform plan -refresh-only` shows drift without proposing changes to infrastructure.

## Exercise 5 · Dependencies

- [ ] Draw the dependency graph and explain why the network is created before the containers.

```bash
terraform graph | grep -- "->" | grep -v provider | sed 's/\[root\] //g'
```

Dependencies are **implicit** whenever one resource references another's attribute (`docker_network.app.id`). Use **explicit** `depends_on = [...]` only for hidden dependencies Terraform can't see, such as "the app needs the IAM policy attached before it starts".

## Exercise 6 · Variables, validation, outputs, data sources

- [ ] Trigger the validation rule: `terraform plan -var app_name=BAD_NAME`.
- [ ] Set a variable from the environment: `TF_VAR_replicas=1 terraform plan`.
- [ ] Use the console to evaluate expressions.
- [ ] Explain what `data.docker_registry_image.nginx` does differently from `resource "docker_image"`.

```bash
terraform console
> var.replicas
> local.name
> [for c in docker_container.web : c.name]
> upper(var.environment)
> cidrsubnets("10.0.0.0/16", 8, 8, 8)
```

!!! info "Variable precedence (lowest → highest)"
    default → `TF_VAR_*` env → `terraform.tfvars` → `*.auto.tfvars` → `-var-file` → `-var` on the CLI.

## Exercise 7 · Replace and destroy

- [ ] Force-recreate one container: `terraform apply -replace='docker_container.web[0]'`.
- [ ] Destroy everything: `terraform destroy -var-file=dev.tfvars`. Confirm with `docker ps` on the host.

---

## Map it to a real cloud

The same concepts in AWS. Read it, and be able to write something like it on a whiteboard:

```hcl
provider "aws" { region = "eu-west-1" }

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

resource "aws_security_group" "web" {
  name = "web"
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "web" {
  count                  = var.replicas
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = "t3.micro"
  vpc_security_group_ids = [aws_security_group.web.id]
  tags                   = { Name = "web-${count.index}" }
}

resource "aws_s3_bucket" "artifacts" { bucket = "my-unique-artifacts-bucket" }

output "public_ips" { value = aws_instance.web[*].public_ip }
```

## Check yourself

- [ ] I can explain `init / plan / apply / destroy / fmt / validate` and what files each creates or changes.
- [ ] I can explain state, drift, idempotency, and implicit vs explicit dependencies.
- [ ] I know `count` vs `for_each` (for_each keys are stable, so removing the middle item doesn't shift the others).
