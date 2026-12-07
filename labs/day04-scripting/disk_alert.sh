#!/usr/bin/env bash
# Cron-style check: warn about filesystems above a threshold and list the biggest dirs.
# Usage: ./disk_alert.sh [threshold_percent=80]
set -euo pipefail
THRESHOLD=${1:-80}
status=0
while read -r fs pct mount; do
  used=${pct%\%}
  if (( used >= THRESHOLD )); then
    echo "ALERT $mount ($fs) at ${used}% (threshold ${THRESHOLD}%)"
    sudo du -xh --max-depth=1 "$mount" 2>/dev/null | sort -rh | head -5 | sed 's/^/    /'
    status=1
  fi
done < <(df -P -x tmpfs -x devtmpfs | awk 'NR>1 {print $1, $5, $6}')
(( status == 0 )) && echo "OK: all filesystems below ${THRESHOLD}%"
exit $status
