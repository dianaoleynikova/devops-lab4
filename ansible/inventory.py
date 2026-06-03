#!/usr/bin/env python3
"""
Dynamic Ansible inventory — reads Terraform outputs to build inventory.
Run from project root: ansible-playbook -i ansible/inventory.py ansible/site.yml
"""

import json
import subprocess
import sys

def get_terraform_outputs():
    result = subprocess.run(
        ["terraform", "output", "-json"],
        cwd="terraform",
        capture_output=True,
        text=True,
        check=True
    )
    return json.loads(result.stdout)

def main():
    try:
        outputs = get_terraform_outputs()
        worker_ip = outputs["worker_ip"]["value"]
        db_ip = outputs["db_ip"]["value"]
    except (subprocess.CalledProcessError, KeyError) as e:
        print(f"Error reading Terraform outputs: {e}", file=sys.stderr)
        sys.exit(1)

    inventory = {
        "workers": {
            "hosts": ["worker"],
        },
        "db": {
            "hosts": ["db"],
        },
        "_meta": {
            "hostvars": {
                "worker": {
                    "ansible_host": worker_ip,
                    "ansible_user": "ansible",
                    "ansible_ssh_private_key_file": "~/.ssh/ansible_key",
                    "db_host": db_ip,
                },
                "db": {
                    "ansible_host": db_ip,
                    "ansible_user": "ansible",
                    "ansible_ssh_private_key_file": "~/.ssh/ansible_key",
                    "worker_ip": worker_ip,
                },
            }
        }
    }

    print(json.dumps(inventory, indent=2))

if __name__ == "__main__":
    main()
