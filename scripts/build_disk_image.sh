#!/usr/bin/env bash

set -euo pipefail

OUT=${1:-old-backup-disk.img}
SHARED_PASSWORD=${SHARED_PASSWORD:?set SHARED_PASSWORD (value from the common config)}
MARKER=${MARKER:-CHAINVAULT-DISK-MARKER-7f3a9c}
DELETED=backups/db_dump_2023.sql

command -v mke2fs >/dev/null && command -v debugfs >/dev/null || { echo "install e2fsprogs"; exit 2; }

stage=$(mktemp -d)
trap 'rm -r -- "$stage"' EXIT
mkdir -p "$stage/backups" "$stage/logs"

# fake backup files
for i in $(seq 1 40); do 
printf 'id,name,email\n%s,user%s,user%s@example.test\n' "$i" "$i" "$i" > "$stage/backups/customers_$i.csv"
done
printf 'nightly backup log\nstatus: ok\n' > "$stage/logs/backup.log"
printf 'Retired disk, contents archived elsewhere.\n' > "$stage/README.txt"

#data dumps to be deleted -> it holds the marker and shared password
cat > "$stage/$DELETED" <<EOF
-- database dump 2023, ${MARKER}
CREATE TABLE service_accounts (name text, password text);
INSERT INTO service_accounts VALUES ('backup', '${SHARED_PASSWORD}');
EOF

#creating a 48MB filesystem inside the 64MB disk file -> 16 MB free space is for LUKS header
tmp=$OUT.tmp
: > "$tmp"
truncate -s 64M "$tmp"
mke2fs -q -t ext4 -d "$stage" -F "$tmp" 48M

#deleting data as last step before patching the vulnerability
debugfs -w -R "rm /$DELETED" "$tmp" 2>/dev/null

chmod 444 "$tmp"
mv -f "$tmp" "$OUT"
echo "built $OUT"