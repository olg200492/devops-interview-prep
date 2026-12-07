#!/usr/bin/env python3
"""DYNAMIC inventory: build the host list from running containers instead of a static file.

Real-world equivalents query a cloud API (amazon.aws.aws_ec2 plugin, azure_rm, gcp_compute)
and group hosts by tags. Here we group containers by their `ansible-lab` label.

  ansible-inventory -i inventory/docker_inventory.py --graph
  ansible -i inventory/docker_inventory.py web -m ping
"""
import json
import subprocess
import sys


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "--host":
        print(json.dumps({}))          # all hostvars are returned in _meta below
        return
    out = subprocess.run(
        ["docker", "ps", "--filter", "label=ansible-lab", "--format", "{{json .}}"],
        capture_output=True, text=True, check=True,
    ).stdout
    inventory = {"_meta": {"hostvars": {}}}
    for line in out.splitlines():
        c = json.loads(line)
        labels = dict(kv.split("=", 1) for kv in c["Labels"].split(",") if "=" in kv)
        group = labels["ansible-lab"]
        host = labels.get("com.docker.compose.service", c["Names"])   # DNS name on the lab network
        inventory.setdefault(group, {"hosts": []})["hosts"].append(host)
        inventory["_meta"]["hostvars"][host] = {"container_id": c["ID"], "image": c["Image"]}
    print(json.dumps(inventory, indent=2))


if __name__ == "__main__":
    main()
