#!/bin/bash
set -euo pipefail

# Unattended: never prompt. A changed config file keeps the local version and
# the packaged one is left next to it as *.dpkg-dist.
export DEBIAN_FRONTEND=noninteractive
DPKG_OPTS=(-o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold)

echo "=== $(date) : apt update/upgrade ==="
dpkg --force-confdef --force-confold --configure -a
apt-get update
apt-get "${DPKG_OPTS[@]}" upgrade -y
apt-get "${DPKG_OPTS[@]}" autoremove -y

echo "=== $(date) : snap refresh ==="
snap refresh
