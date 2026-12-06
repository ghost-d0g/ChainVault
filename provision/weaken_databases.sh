#!/usr/bin/env bash
set -euo pipefail
#redis-protected mode off,no password,listening to every interface
sed -i -E 's/^bind .*/bind 0.0.0.0/; s/^protected-mode.*/protected-mode no/' /etc/redis/redis.conf
#pgsql:trust all client,listening to every interface
for d in /etc/postgresql/*/main; do
    echo "listen_addresses = '*'" > "$d/conf.d/90-lab.conf"
    sed -i '1i host all all 0.0.0.0/0 trust' "$d/pg_hba.conf"
done 

sed -i -E 's/^( *bindIp:).*/\1 0.0.0.0/'  /etc/mongod.conf
systemctl restart redis-server postgresql mongod

sleep 3 
redis-cli -h 127.0.0.1 PING | grep -q PONG
psql -h 127.0.0.1 -U postgres -w -tAc 'select 1' | grep -q 1
