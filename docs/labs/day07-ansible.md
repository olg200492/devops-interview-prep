# Day 7 · Configuration Management with Ansible

!!! abstract "Goal"
    Configure a small fleet over SSH with Ansible: inventory (static and dynamic), idempotent playbooks, roles, templates, handlers, variables and encrypted secrets. Be able to explain *IaC vs config management*, *push vs pull* and *agent vs agentless*.

**Time:** 3–4 hours · **Where:** toolbox (control node) + 3 Ubuntu "servers" (`node1`, `node2`, `db1`) · **Files:** [`labs/day07-ansible/`](https://github.com/olg200492/devops-interview-prep/tree/main/labs/day07-ansible)

## Setup

```bash
docker compose -f labs/day07-ansible/compose.yaml up -d --build
docker compose -f labs/day07-ansible/compose.yaml exec toolbox bash
cd /labs/day07-ansible
export ANSIBLE_CONFIG=$PWD/ansible.cfg   # (1)!
```

1. On Windows/macOS bind mounts, the folder looks world-writable, so Ansible ignores a local `ansible.cfg` for security reasons. Pointing `ANSIBLE_CONFIG` at it explicitly is the supported workaround.

## Concepts first

| | Provisioning (IaC) | Configuration management |
|---|---|---|
| Question it answers | *Does the server/network/DB exist?* | *What's installed and configured on it?* |
| Tools | Terraform, CloudFormation, Pulumi | Ansible, Chef, Puppet, Salt |
| Typical flow | Terraform creates the VMs → outputs IPs → | Ansible configures them |
| Modern twist | Immutable images (Packer + IaC) reduce CM to bootstrapping | Still huge for VMs, network gear, on-prem |

| | Ansible | Puppet / Chef |
|---|---|---|
| Model | **Push**: the control node connects out | **Pull**: agents poll a server every ~30 min |
| Agent | **Agentless**: SSH + Python | Agent on every node |
| Language | YAML playbooks | Puppet DSL / Ruby |
| Drift correction | When you run it (or on a schedule / AWX) | Continuous, automatic |

---

## Exercise 1 · SSH access + ad-hoc commands

Ansible only needs SSH and Python on the targets.

- [ ] Generate a key and push it to all nodes (password `ansible`).
- [ ] Ping everything, then run ad-hoc commands with modules.

```bash
ssh-keygen -t ed25519 -N "" -f ~/.ssh/id_ed25519
for h in node1 node2 db1; do sshpass -p ansible ssh-copy-id -o StrictHostKeyChecking=no ansible@$h; done

ansible all -m ping
ansible web -m command -a "uptime"
ansible all -m setup -a "filter=ansible_distribution*"     # facts
ansible db  -b -m apt -a "name=tree state=present"          # -b = become (sudo)
ansible all -m shell -a "free -m | head -2" -o
```

## Exercise 2 · Inventory: static and dynamic

=== "inventory/hosts.ini"
    ```ini
    --8<-- "labs/day07-ansible/inventory/hosts.ini"
    ```
=== "group_vars/all.yml"
    ```yaml
    --8<-- "labs/day07-ansible/inventory/group_vars/all.yml"
    ```
=== "group_vars/web.yml"
    ```yaml
    --8<-- "labs/day07-ansible/inventory/group_vars/web.yml"
    ```
=== "host_vars/node1.yml"
    ```yaml
    --8<-- "labs/day07-ansible/inventory/host_vars/node1.yml"
    ```

- [ ] Show the inventory graph, and the variables `node1` ends up with. Why does node1 get a different `site_title`?
- [ ] Use the **dynamic** inventory, which discovers hosts from running containers by label, just like the `aws_ec2` plugin does with tags.

```bash
ansible-inventory --graph
ansible-inventory --host node1
ansible-inventory -i inventory/docker_inventory.py --graph
ansible -i inventory/docker_inventory.py web -m ping
```

??? success "`inventory/docker_inventory.py`"
    ```python
    --8<-- "labs/day07-ansible/inventory/docker_inventory.py"
    ```

## Exercise 3 · Playbooks, roles, templates, handlers

=== "site.yml"
    ```yaml
    --8<-- "labs/day07-ansible/site.yml"
    ```
=== "roles/common/tasks"
    ```yaml
    --8<-- "labs/day07-ansible/roles/common/tasks/main.yml"
    ```
=== "roles/webserver/tasks"
    ```yaml
    --8<-- "labs/day07-ansible/roles/webserver/tasks/main.yml"
    ```
=== "handlers"
    ```yaml
    --8<-- "labs/day07-ansible/roles/webserver/handlers/main.yml"
    ```
=== "site.conf.j2"
    ```nginx
    --8<-- "labs/day07-ansible/roles/webserver/templates/site.conf.j2"
    ```

- [ ] Run the playbook and read the recap.
- [ ] Open <http://localhost:8181> and <http://localhost:8182> on your host.

```bash
ansible-playbook site.yml
curl -s node1 | grep h1; curl -s node2 | grep h1; curl -s node1/health
```

## Exercise 4 · Idempotency

- [ ] Run `ansible-playbook site.yml` **again**. Every task should be `ok`, with `changed=0` and no handler run.
- [ ] Explain why the `apt` task uses `cache_valid_time`.
- [ ] Explain why `ansible.builtin.command: apt-get install nginx` would break idempotency, and how `creates:` / `changed_when:` fix commands.

??? question "Interview: what is idempotency in Ansible?"
    Each module checks the current state and acts only if it differs from the desired state. It reports `ok` when nothing changed and `changed` when it acted. So a playbook can run 100 times safely. `command`/`shell` aren't idempotent by default, so prefer purpose-built modules, or add `creates:`, `removes:` or `changed_when:`.

## Exercise 5 · Drift detection with `--check --diff`

- [ ] Tamper with the config behind Ansible's back, then let Ansible show you, and fix, the drift.

```bash
ansible web -b -m shell -a "echo 'tampered' > /etc/nginx/sites-available/default"
ansible-playbook site.yml --check --diff      # dry run: shows what WOULD change
ansible-playbook site.yml                     # fixes it; the handler reloads nginx
```

## Exercise 6 · Variables & precedence

- [ ] Override `site_title` from the command line and see it win over host_vars.
- [ ] Limit a run to one host, list the tasks, and start part-way through.

```bash
ansible-playbook site.yml -e site_title="From the CLI" --limit node2
curl -s node2 | grep h1
ansible-playbook site.yml --list-tasks
ansible-playbook site.yml --start-at-task "Deploy nginx site config"
```

!!! info "Precedence, simplified (low → high)"
    role `defaults/` → inventory `group_vars/all` → `group_vars/<group>` → `host_vars/<host>` → play `vars` → role `vars/` → `set_fact` → **`-e` extra vars (always win)**.

## Exercise 7 · Secrets with `ansible-vault`

- [ ] Create an encrypted vars file, look at it on disk, and use it in a playbook.
- [ ] Check that the secret is written with mode `0600` and never shows in output (`no_log`).

```bash
ansible-vault create secrets.yml          # add:  db_password: "s3cr3t!"
cat secrets.yml                           # $ANSIBLE_VAULT;1.1;AES256 ...
ansible-vault view secrets.yml
ansible-playbook secrets-demo.yml --ask-vault-pass
ansible node1 -b -m stat -a "path=/etc/app.env" | grep -E '"mode"|"pw_name"'
ansible-vault rekey secrets.yml           # rotate the vault password
```

??? success "`secrets-demo.yml`"
    ```yaml
    --8<-- "labs/day07-ansible/secrets-demo.yml"
    ```

## Exercise 8 · Write your own role

- [ ] `ansible-galaxy init roles/hardening`, then write tasks that: disable SSH password auth and root login (`lineinfile` + a handler to reload ssh), install `unattended-upgrades`, and set `fs.file-max` with `ansible.posix.sysctl` (or `lineinfile` on `/etc/sysctl.conf`). Apply it to `all`.
- [ ] Run it twice to prove idempotency.
- [ ] Then try `sshpass -p ansible ssh ansible@node1`. Password login should now be refused.

## Cleanup

```bash
exit
docker compose -f labs/day07-ansible/compose.yaml down
```

## Check yourself

- [ ] I can explain inventory, playbook, play, task, module, role, handler, facts and templates.
- [ ] I can explain idempotency, push vs pull, agent vs agentless, and when to use Terraform vs Ansible.
- [ ] I know how to protect secrets (vault, `no_log`, file modes) and catch drift (`--check --diff`).
