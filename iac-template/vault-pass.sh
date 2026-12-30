#!/usr/bin/env bash
# Ansible runs this to get the vault password (see ansible.cfg).
exec "$(dirname "$0")/secrets.sh" get ANSIBLE_VAULT_PASSWORD
