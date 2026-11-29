#!/usr/bin/env bash
set -euo pipefail
. /tmp/provision/lab.env

redis-cli SET flag:db "$FLAG_DB"
redis-cli SAVE

sudo -u postgres psql -v ON_ERROR_STOP=1 \
 -c "CREATE TABLE flags (name text, value text);" \
 -c "INSERT INTO flags VALUES ('db', '$FLAG_DB');"
 
