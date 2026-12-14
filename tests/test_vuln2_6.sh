#!/usr/bin/env bash
set -uo pipefail

IMG=${1:-packer/db/output-db/debian13-db.qcow2}
RPORT=17873
SPORT=12222
NPORT=12049
ACCEL=${ACCEL:-kvm}
[ -f "$IMG" ] || { echo "image not found: $IMG"; exit 2; }
for t in rsync ssh sshpass; do
    command -v "$t" >/dev/null || { echo "install $t first: sudo apt install -y rsync openssh-client sshpass"; exit 2; }
done


PIDFILE=$(mktemp)
TMP=$(mktemp -d)
trap 'kill "$(cat "$PIDFILE")" 2>/dev/null; rm -rf "$PIDFILE" "$TMP"' EXIT


qemu-system-x86_64 -accel "$ACCEL" -cpu host -m 1024 -smp 2 -display none \
    -drive "file=$IMG,if=virtio,format=qcow2" -snapshot \
    -netdev "user,id=n0,restrict=on,hostfwd=tcp:127.0.0.1:$RPORT-:873,hostfwd=tcp:127.0.0.1:$SPORT-:22,hostfwd=tcp:127.0.0.1:$NPORT-:2049" \
    -device virtio-net-pci,netdev=n0 \
    -daemonize -pidfile "$PIDFILE" || { echo "qemu failed to start"; exit 2; }

RSYNC="rsync://127.0.0.1:$RPORT/backup"
PW=
list() { rsync --list-only "$RSYNC/"; }
ssh_b() { sshpass -p "$PW" ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -p "$SPORT" backupsvc@127.0.0.1 "$@"; }


nfs_open() { pw_reused && timeout 3 bash -c "exec 3<>/dev/tcp/127.0.0.1/$NPORT" && ssh_b /usr/sbin/showmount -e localhost | grep -q '^/srv/backups \*$'; }
rsync_anon() { echo probe > "$TMP/probe" && rsync -q "$TMP/probe" "$RSYNC/probe" && list | grep -q ' probe$'; }
dump_readable() { list | grep -qE '^-rw-r--r--.* db_.*\.sql$'; }
pw_in_script() { [ -n "$PW" ]; }
pw_reused() { for _ in $(seq 10); do ssh_b true 2>/dev/null && return 0; sleep 3; done; return 1; }


fails=0
check() {
    local desc=$1; shift
    if "$@" >/dev/null 2>&1; then echo "ok    $desc"; else echo "FAIL $desc"; fails=$((fails + 1)); fi
}


for _ in $(seq 60); do list >/dev/null 2>&1 && break; sleep 3; done
rsync -q "$RSYNC/backup.sh" "$TMP/backup.sh" 2>/dev/null
PW=$(grep -oP "PGPASSWORD='\K[^']+" "$TMP/backup.sh" 2>/dev/null || true)

check "#2 nfs share open to everyone"           nfs_open
check "#3 rsync works without authentication"   rsync_anon
check "#4 database dump is world-readable"      dump_readable
check "#5 password hard-coded in backup script" pw_in_script
check "#6 same password logs in as backupsvc"   pw_reused


echo "$fails check(s) failed"
exit $((fails > 0)) 