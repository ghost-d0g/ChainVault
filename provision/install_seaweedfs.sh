#!/usr/bin/env bash

set -euo pipefail
apt-get install -y awscli
VERSION=4.33
TARBALL=linux_amd64_large_disk.tar.gz
URL="https://github.com/seaweedfs/seaweedfs/releases/download/${VERSION}/${TARBALL}"
SHA256=fcfbcb511a630937631b3a2717d4389a3f3b6d6c1082b63a4697f9646cfa61fb

cd /tmp
curl -sL -o "$TARBALL" "$URL"
echo "${SHA256} ${TARBALL}" | sha256sum -c -

tar xzf "$TARBALL" -C /usr/local/bin weed
chmod +x /usr/local/bin/weed
rm -f "$TARBALL"

/usr/local/bin/weed version