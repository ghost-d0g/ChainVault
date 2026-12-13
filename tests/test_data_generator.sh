#!/usr/bin/env bash 

#checking data genarator without VM

set -euo pipefail
A=$(mktemp -d); B=$(mktemp -d)
trap 'rm -rf "$A" "$B" ' EXIT

python3 provision/gen_data.py "$A" >/dev/null
python3 provision/gen_data.py "$B" >/dev/null

diff -r "$A" "$B">/dev/null && echo "ok same seed gives identical data" || { echo "FAIL output differs between runs";exit 1; }
[ "$(grep -c '^SET session:' "$A/redis.txt")" -eq 60 ] && echo "ok 60 staff sessions in redis" || { echo "FAIL redis sessions";exit 1; }
[ "$(grep -c '^RPUSH waiting:' "$A/redis.txt")" -eq 12 ] && echo "ok 12 waiting rooms in redis" || { echo "FAIL redis waiting rooms";exit 1; }
grep -q 'd.notes.insertMany' "$A/mongo.js" && grep -q 'd.prescriptions.insertMany' "$A/mongo.js" && echo "ok mongo script has notes and prescriptions" || { echo "FAIL mongo script";exit 1; }
grep -q 'FLAG{' "$A"/* && { echo "FAIL generator must not contain flags"; exit 1; }|| echo "ok no flags in generated data"