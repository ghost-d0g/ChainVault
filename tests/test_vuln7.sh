#!/usr/bin/env bash

set -uo pipefail

IMG=${1:-packer/db/output-db/debian13-db.qcow2}
SPORT=18333
ACCEL=${ACCEL:-kvm}
. provision/lab.env
[ -f "$IMG" ] || { echo "image not found: $IMG"; exit 2; }

PIDFILE=$(mktemp)
trap 'kill "$(cat "$PIDFILE")" 2>/dev/null; rm -f "$PIDFILE"' EXIT

 qemu-system-x86_64 -accel "$ACCEL" -cpu host -m 1024 -smp 2 -display none \
    -drive "file=$IMG,if=virtio,format=qcow2" -snapshot \
    -netdev "user,id=n0,restrict=on,hostfwd=tcp:127.0.0.1:$SPORT-:8333" \
    -device virtio-net-pci,netdev=n0 \
    -daemonize -pidfile "$PIDFILE" || { echo "qemu failed to start"; exit 2; }

ENDPOINT="http://127.0.0.1:$SPORT"
s3_ops()    { AWS_ACCESS_KEY_ID=ops-key AWS_SECRET_ACCESS_KEY=ops12345 aws --endpoint-url "$ENDPOINT" s3 "$@"; }

fails=0
check() {
    local desc=$1; shift
    if "$@" >/dev/null 2>&1; then echo "ok  $desc"; else echo "FAIL $desc"; fails=$((fails + 1)); fi
}

weak_key_logs_in()  { s3_ops ls s3://scratch; }
cannot_list_vault_directly() { ! s3_ops ls s3://backup-vault; }

cve_58372_cross_delete() {
    s3_ops rm s3://scratch/placeholder --dryrun >/dev/null 2>&1
    aws --endpoint-url "$ENDPOINT" s3api delete-objects --bucket scratch \
        --delete '{"Object":[{"Key":"../backup-vault/canary.txt"}]}' \
        --profile default 2>/dev/null
}

for _ in $(seq 60); do weak_key_logs_in 2>/dev/null && break; sleep 3; done

check "weak key logs in to its own bucket"              weak_key_logs_in
check "weak key cannot list backup-vault directly"      cannot_list_vault_directly
check "CVE-2026-58372: cross-bucket delete reachable"   cve_58372_cross_delete

echo "$fails check(s) failed"
exit $((fails > 0))