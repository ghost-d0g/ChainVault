#!/usr/bin/env bash

set -uo pipefail

IMG=${1:-old-backup-disk.img}
SHARED_PASSWORD=${SHARED_PASSWORD:?set SHARED_PASSWORD (same value used to build the image)}
MARKER=${MARKER:-CHAINVAULT-DISK-MARKER-7f3a9c}

[ -f "$IMG" ] || { echo "image not found: $IMG"; exit 2; }
command -v debugfs >/dev/null || { echo "install e2fsprogs first"; exit 2; }

fails=0
check() {
    local desc=$1; shift
    if "$@" >/dev/null 2>&1; then echo "ok $desc"; else echo "FAIL $desc"; fails=$((fails+1)); fi 
}

not_listed()        { ! debugfs -R "ls /backups" "$IMG" 2>/dev/null | grep -q db_dump_2023; }
marker_in_raw()     { grep -aqF -- "$MARKER" "$IMG"; }
password_in_raw()   { grep -aqF -- "$SHARED_PASSWORD" "$IMG"; }
debugfs_recovers()  {
    local ino
    ino=$(debugfs -R "ls -d /backups" "$IMG" 2>/dev/null | grep -o '<[0-9]*>[^<]*db_dump_2023.sql' | grep -o '^<[0-9]*>')
    [ -n "$ino" ] && debugfs -R "cat $ino" "$IMG" 2>/dev/null | grep -qF -- "$SHARED_PASSWORD"
}

check "dump is not in the file listing"         not_listed
check "marker found in raw image"               marker_in_raw
check "password found in raw image"             password_in_raw
check "debugfs recovers the deleted dump"      debugfs_recovers

echo "$fails check(s) failed"
exit $((fails > 0))