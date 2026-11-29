#!/usr/bin/env bash

set -uo pipefail
PATH=$PATH:/usr/sbin:/sbin

COPY=${1:?usage: $0 COPY KEYFILE}
KEY=${2:?usage: $0 COPY KEYFILE}
MARKER=${MARKER:-CHAINVAULT-DISK-MARKER-7f3a9c}

[ -f "$COPY" ] || { echo "copy not found: $COPY"; exit 2; }
[ -f "$KEY" ] || { echo "key file not found: $KEY"; exit 2; }
command -v cryptsetup >/dev/null || { echo "install cryptsetup first"; exit 2; }

fails=0
check() {
    local desc=$1; shift
    if "$@" >/dev/null 2>&1; then echo "ok $desc"; else echo "FAIL $desc"; fails=$((fails + 1)); fi
}

is_luks()       { cryptsetup isLuks "$COPY"; }
marker_gone()   { ! grep -aqF -- "$MARKER" "$COPY"; }
key_unlocks()   { cryptsetup open --test-passphrase --key-file "$KEY" "$COPY"; }
key_elsewhere() { [ "$(dirname "$(realpath "$KEY")")" != "$(dirname "$(realpath "$COPY")")" ]; }
key_not_in_script() { [ -z "${BACKUP_SCRIPT:-}" ] || [ ! -f "$BACKUP_SCRIPT" ] || ! grep -aqF -f "$KEY" "$BACKUP_SCRIPT"; }

check "copy is a LUKS volume"                   is_luks
check "marker text not found in the raw copy"   marker_gone
check "key file unlocks the copy"               key_unlocks
check "key is not stored next to the image"     key_elsewhere
check "key is not written in the backup script" key_not_in_script

echo "$fails check(s) failed"
exit $((fails > 0))