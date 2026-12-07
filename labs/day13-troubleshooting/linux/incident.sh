#!/usr/bin/env bash
# Linux incident simulator. Run inside the toolbox.
#   bash /labs/day13-troubleshooting/linux/incident.sh list
#   bash /labs/day13-troubleshooting/linux/incident.sh start <n>     # break something
#   bash /labs/day13-troubleshooting/linux/incident.sh verify <n>    # did you fix it?
#   bash /labs/day13-troubleshooting/linux/incident.sh reset         # undo everything
set -uo pipefail
APPDIR=/tmp/incident
mkdir -p "$APPDIR"

declare -A TITLE=(
  [1]="The app won't start: 'Address already in use' on port 8080"
  [2]="curl https://example.com fails: DNS resolution times out"
  [3]="The app logs 'Too many open files' and stops accepting work"
  [4]="The box is slow. Load average is climbing"
  [5]="The app can't write its log file: 'Permission denied'"
  [6]="Disk usage keeps growing but 'du' can't find the space"
)

start_app() {   # a tiny "app" that tries to bind 8080 and write a log
  ( exec -a incident-app python3 - <<'PY' >"$APPDIR/app.out" 2>&1 &
import http.server, socketserver, sys
open("/tmp/incident/logs/app.log", "a").write("app started\n")
socketserver.TCPServer(("", 8080), http.server.SimpleHTTPRequestHandler).serve_forever()
PY
  )
  sleep 2
}

case "${1:-list}" in
  list)
    for n in 1 2 3 4 5 6; do echo "  $n) ${TITLE[$n]}"; done ;;

  start)
    n=${2:?which incident?}
    echo "🔥 Incident $n: ${TITLE[$n]}"
    case $n in
      1) ( exec -a legacy-agent python3 -m http.server 8080 >/dev/null 2>&1 & ); sleep 1
         mkdir -p "$APPDIR/logs"; start_app; cat "$APPDIR/app.out" | tail -1 ;;
      2) sudo cp /etc/resolv.conf "$APPDIR/resolv.conf.bak"
         echo "nameserver 192.0.2.53" | sudo tee /etc/resolv.conf >/dev/null
         curl -sS -m 5 https://example.com -o /dev/null ;;
      3) ( exec -a fd-leaker python3 -c '
import resource, time
resource.setrlimit(resource.RLIMIT_NOFILE, (64, 64))
held = []
try:
    while True: held.append(open("/etc/hostname"))
except OSError as e:
    print(f"ERROR worker: {e}", flush=True)
time.sleep(3600)' > "$APPDIR/leaker.log" 2>&1 & )
         sleep 1; cat "$APPDIR/leaker.log" ;;
      4) for i in 1 2 3 4; do ( exec -a "report-gen-$i" bash -c 'while :; do :; done' >/dev/null 2>&1 & ); done
         ( exec -a backup-job bash -c 'while :; do dd if=/dev/zero of=/tmp/incident/backup.img bs=1M count=300 oflag=direct status=none; done' >/dev/null 2>&1 & )
         echo "users report slowness..." ;;
      5) sudo mkdir -p "$APPDIR/logs" && sudo chown root:root "$APPDIR/logs" && sudo chmod 755 "$APPDIR/logs"
         start_app; grep -i error "$APPDIR/app.out" | tail -1 ;;
      6) ( exec -a log-writer python3 -c '
import os, time
f = open("/tmp/incident/huge.log", "wb")
os.remove("/tmp/incident/huge.log")      # someone "cleaned up" the log, but the writer still holds it open
for _ in range(300):                       # ~300 MB, then hold the file open
    f.write(os.urandom(1024 * 1024)); f.flush(); time.sleep(0.05)
time.sleep(3600)' >/dev/null 2>&1 & )
         sleep 2; df -h /tmp | tail -1; du -sh "$APPDIR" ;;
    esac ;;

  verify)
    n=${2:?which incident?}
    case $n in
      1) pgrep -f legacy-agent >/dev/null && echo "❌ something still squats on 8080" || { start_app; curl -s -o /dev/null localhost:8080 && echo "✅ app serves on 8080"; } ;;
      2) curl -s -m 5 -o /dev/null https://example.com && echo "✅ DNS works" || echo "❌ still failing" ;;
      3) pgrep -f fd-leaker >/dev/null && echo "❌ leaker still running" || echo "✅ fixed (and the fix is to raise the limit / close fds)" ;;
      4) pgrep -f 'report-gen|backup-job' >/dev/null && echo "❌ load generators still running" || echo "✅ load is gone" ;;
      5) [ -w "$APPDIR/logs" ] && echo "✅ app user can write logs" || echo "❌ still not writable by $(whoami)" ;;
      6) pgrep -f log-writer >/dev/null && echo "❌ the deleted file is still held open" || echo "✅ space released" ;;
    esac ;;

  reset)
    pkill -f 'legacy-agent|fd-leaker|report-gen|backup-job|log-writer|incident-app' 2>/dev/null
    [ -f "$APPDIR/resolv.conf.bak" ] && sudo cp "$APPDIR/resolv.conf.bak" /etc/resolv.conf
    sudo rm -rf "$APPDIR"; echo "reset done" ;;
esac
