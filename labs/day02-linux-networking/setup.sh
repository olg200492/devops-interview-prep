#!/usr/bin/env bash
# Builds a practice sandbox in ~/lab02: a fake app tree, logs, users and big files.
# Run inside the toolbox:  bash /labs/day02-linux-networking/setup.sh
set -euo pipefail
LAB=~/lab02
rm -rf "$LAB" && mkdir -p "$LAB"/{app/{bin,conf,logs},data,backup}
cd "$LAB"

# --- config files with a secret buried in one of them
for env in dev staging prod; do
  cat > "app/conf/$env.conf" <<CONF
env=$env
db_host=db.$env.internal
db_port=5432
log_level=$( [ "$env" = prod ] && echo warn || echo debug )
CONF
done
echo "api_key=sk_live_DO_NOT_COMMIT" >> app/conf/prod.conf

# --- a web access log (5,000 lines) for grep/sed/awk practice
ips=(10.0.0.5 10.0.0.7 192.168.1.20 172.16.4.2 203.0.113.9 198.51.100.23)
paths=(/ /login /api/orders /api/users /health /static/app.js /admin)
codes=(200 200 200 200 201 301 304 400 401 403 404 500 502 503)
methods=(GET GET GET POST PUT DELETE)
for i in $(seq 1 5000); do
  printf '%s - - [07/Dec/2026:%02d:%02d:%02d +0000] "%s %s HTTP/1.1" %s %d %d\n' \
    "${ips[RANDOM % ${#ips[@]}]}" $((RANDOM % 24)) $((RANDOM % 60)) $((RANDOM % 60)) \
    "${methods[RANDOM % ${#methods[@]}]}" "${paths[RANDOM % ${#paths[@]}]}" \
    "${codes[RANDOM % ${#codes[@]}]}" $((RANDOM % 5000 + 100)) $((RANDOM % 900 + 5))
done > app/logs/access.log

# --- an application log with stack traces
for i in $(seq 1 300); do
  lvl=$(shuf -n1 -e INFO INFO INFO WARN ERROR)
  echo "2026-12-07T10:$(printf %02d $((i % 60))):00Z $lvl [order-svc] request_id=$RANDOM msg=\"processed order\""
  [ "$lvl" = ERROR ] && echo -e "Traceback (most recent call last):\n  File \"app.py\", line 42, in handle\nConnectionError: db.prod.internal:5432 refused"
done > app/logs/app.log

# --- big files for df/du/find practice
dd if=/dev/zero of=data/huge.bin bs=1M count=120 status=none
dd if=/dev/urandom of=data/medium.bin bs=1M count=15 status=none
touch -d '40 days ago' backup/old-backup-1.tar.gz backup/old-backup-2.tar.gz
touch backup/new-backup.tar.gz

# --- a script with wrong permissions
printf '#!/usr/bin/env bash\necho "deploying $(hostname) at $(date)"\n' > app/bin/deploy.sh
chmod 600 app/bin/deploy.sh

echo "Sandbox ready in $LAB"
tree -h "$LAB" 2>/dev/null || find "$LAB"
