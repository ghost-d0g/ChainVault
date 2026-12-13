#!/usr/bin/env bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y --no-install-recommends redis-server postgresql python3
systemctl enable --now redis-server postgresql
