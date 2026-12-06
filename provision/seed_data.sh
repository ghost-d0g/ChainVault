#!/usr/bin/env bash
set -euo pipefail
. /tmp/provision/lab.env

redis-cli SET flag:db "$FLAG_DB"
redis-cli SAVE

sudo -u postgres psql -v ON_ERROR_STOP=1 \
 -c "CREATE TABLE flags (name text, value text);" \
 -c "INSERT INTO flags VALUES ('db', '$FLAG_DB');"
 
for _ in $(seq 15); do mongosh --quiet --eval 'db.runCommand({ping:1})' >/dev/null 2>&1 && break; sleep 2; done
mongosh --quiet --eval "db.getSiblingDB('lab').flags.insertOne({name:'db', value:'$FLAG_DB'})"