#!/usr/bin/env bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends curl gnupg2 gpgv ca-certificates lsb-release
cd /tmp
curl -fsSLO https://repo.percona.com/apt/percona-release_latest.generic_all.deb
dpkg -i percona-release_latest.generic_all.deb
percona-release enable psmdb-80 release
apt-get update
apt-get -o Acquire::Retries=5 install -y percona-server-mongodb
systemctl enable --now mongod