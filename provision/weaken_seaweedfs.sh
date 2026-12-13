#!/usr/bin/env bash

set -euo pipefail
. "$(dirname "$0")/lab.env"

ADMIN_KEY=$(openssl rand -hex 16)
BACKUP_KEY=$(openssl rand -hex 16)

mkdir -p /var/lib/seaweedfs
cat > /etc/seaweedfs-s3.json <<EOF
{
  "identities": [
    {
        "name": "setup-admin",
        "credentials": [{"accessKey": "setup-admin", "secretKey": "${ADMIN_KEY}"}],
        "actions": ["Admin"]
    },
    {
        "name": "ops",
        "credentials": [{"accessKey": "ops-key", "secretKey": "ops12345"}],
        "actions": ["Read:scratch", "Write:scratch", "List:scratch"]
    },
    {
        "name": "backup-svc",
        "credentials": [{"accessKey": "backupsvc", "secretKey": "${BACKUP_KEY}"}],
        "actions":["Read:backup-vault", "Write:backup-vault", "List:backup-vault"]
    }
    ]  
}
EOF

cat > /etc/systemd/system/seaweedfs.service <<'EOF'
[Unit]
Description=SeaweedFS (vulnerable, pinned)
After=network.target

[Service]
ExecStart=/usr/local/bin/weed server -dir=/var/lib/seaweedfs -master.port=9333 \
    -volume.port=8080 -filer.port=8888 -s3 -s3.port=8333 -s3.config=/etc/seaweedfs-s3.json \
    -ip=127.0.0.1
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable seaweedfs
systemctl restart seaweedfs
for i in $(seq 30); do (exec 3<>/dev/tcp/127.0.0.1/8333) 2>/dev/null && exec 3>&- && break; sleep 1; done

export AWS_ACCESS_KEY_ID=setup-admin AWS_SECRET_ACCESS_KEY="$ADMIN_KEY"
aws --endpoint-url http://127.0.0.1:8333 s3 mb s3://scratch
aws --endpoint-url http://127.0.0.1:8333 s3 mb s3://backup-vault
export AWS_ACCESS_KEY_ID=backupsvc AWS_SECRET_ACCESS_KEY="$BACKUP_KEY"
echo "$FLAG_SEAWEED" > /tmp/backup-flag.txt
aws --endpoint-url http://127.0.0.1:8333 s3 cp /tmp/backup-flag.txt s3://backup-vault/backup-flag.txt
rm -f /tmp/backup-flag.txt