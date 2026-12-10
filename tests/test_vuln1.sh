#!/usr/bin/env bash
set -uo pipefail

IMG=${1:-packer/db/output-db/debian13-db.qcow2}
RPORT=16379
PPORT=15432
MPORT=27018
ACCEL=${ACCEL:-kvm}
export PGCONNECT_TIMEOUT=3
. provision/lab.env
[ -f "$IMG" ] || { echo "image not found: $IMG"; exit 2; }
command -v psql >/dev/null || { echo "install psql first: sudo apt install -y postgresql-client"; exit 2;}

PIDFILE=$(mktemp)
trap 'kill "$(cat "$PIDFILE")" 2>/dev/null; rm -f "$PIDFILE"' EXIT

qemu-system-x86_64 -accel "$ACCEL" -cpu host -m 1024 -smp 2 -display none \
    -drive "file=$IMG,if=virtio,format=qcow2" -snapshot \
    -netdev "user,id=n0,restrict=on,hostfwd=tcp:127.0.0.1:$RPORT-:6379,hostfwd=tcp:127.0.0.1:$PPORT-:5432,hostfwd=tcp:127.0.0.1:$MPORT-:27017" \
    -device virtio-net-pci,netdev=n0 \
    -daemonize -pidfile "$PIDFILE" || { echo "qemu failed to start"; exit 2; }
    redis() {
        exec 3<>"/dev/tcp/127.0.0.1/$RPORT" || return 1
        printf '%s\r\n' "$1" >&3
        timeout 1 cat <&3
        exec 3>&-
    }
psql_db() { psql -h 127.0.0.1 -p "$PPORT" -U postgres -w -tAc "$1";}

redis_ping() { redis PING | grep -q PONG; }
redis_flag() { redis "GET flag:db" | grep -qF "$FLAG_DB"; }
pg_flag() { psql_db "select value from flags where name='db'"| grep -qF "$FLAG_DB"; }
pg_super() { [ "$(psql_db 'select rolsuper from pg_roles where rolname=current_user')" = t ]; }
mongo_open() { timeout 3 bash -c "exec 3<>/dev/tcp/127.0.0.1/$MPORT";}
fails=0
check() {
    local desc=$1; shift
    if "$@" >/dev/null 2>&1; then echo "ok    $desc"; else echo "FAIL $desc"; fails=$((fails + 1)); fi
}

for _ in $(seq 60); do redis_ping 2>/dev/null && pg_super 2>/dev/null && mongo_open 2>/dev/null && break; sleep 3; done

check "redis answers without a password"  redis_ping
check "redis flag readable without a password" redis_flag
check "postgres login without a password" pg_super
check "postgres flag readable as superuser" pg_flag
check "mongodb reachable from the network" mongo_open

echo "$fails check(s) failed"
exit $((fails > 0))