#!/bin/bash
set -euo pipefail
BK=/srv/backups
. "$(dirname "$0")/lab.env"

PASS=${SHARED_PASSWORD:?add SHARED_PASSWORD to provision/lab.env}

apt-get install -y nfs-kernel-server rsync cron openssh-server

mkdir -p $BK/retired && chmod 777 $BK $BK/retired

  id backupsvc >/dev/null 2>&1 || useradd -m -s /bin/bash backupsvc
  echo "backupsvc:$PASS"| chpasswd

cat > /usr/local/bin/backup.sh <<EOF
#!/bin/bash
export PGPASSWORD='$PASS'
f=$BK/db_\$(date +%F).sql
pg_dumpall -h 127.0.0.1 -U postgres > \$f
chmod 644 \$f
EOF

chmod 755 /usr/local/bin/backup.sh
cp /usr/local/bin/backup.sh $BK/backup.sh
echo '*/5 * * * * root /usr/local/bin/backup.sh' > /etc/cron.d/backup

echo "$BK *(rw,sync,no_subtree_check,no_root_squash)" > /etc/exports
systemctl enable --now nfs-server
exportfs -ra

cat > /etc/rsyncd.conf <<EOF
[backup]
path = $BK
read only = no
EOF
systemctl enable rsync
/usr/local/bin/backup.sh || echo "warn: pg_dumpall failed,is PostgreSQL installed?"



