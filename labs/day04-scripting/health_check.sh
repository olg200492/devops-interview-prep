#!/usr/bin/env bash
# Bash version of health_check.py: reads endpoints.yaml with yq, checks each with curl.
# Usage: ./health_check.sh [endpoints.yaml]
set -euo pipefail                    # exit on error, on unset vars, and on failures inside pipes
trap 'echo "error on line $LINENO" >&2' ERR

CONFIG=${1:-endpoints.yaml}
command -v yq >/dev/null || { echo "yq is required" >&2; exit 2; }
[[ -f $CONFIG ]] || { echo "config $CONFIG not found" >&2; exit 2; }

TIMEOUT=$(yq '.timeout_seconds // 5' "$CONFIG")
RETRIES=$(yq '.retries // 1' "$CONFIG")
failed=0

log() { jq -cn --arg name "$1" --arg status "$2" --arg ms "$3" --argjson ok "$4" \
          '{name:$name, status:$status, ms:($ms|tonumber? // null), ok:$ok}'; }

check() {
  local name=$1 url=$2 expect=$3 out code ms
  # curl prints "000" on connection errors; --retry handles transient failures
  out=$(curl -s -o /dev/null -w '%{http_code} %{time_total}' --max-time "$TIMEOUT" \
        --retry "$RETRIES" --retry-all-errors "$url" || true)
  code=${out%% *}; ms=$(awk -v t="${out##* }" 'BEGIN{printf "%d", t*1000}')
  if [[ $code == "$expect" ]]; then log "$name" "$code" "$ms" true
  else log "$name" "$code" "$ms" false; failed=$((failed + 1)); fi
}

count=$(yq '.endpoints | length' "$CONFIG")
for i in $(seq 0 $((count - 1))); do
  check "$(yq ".endpoints[$i].name" "$CONFIG")" "$(yq ".endpoints[$i].url" "$CONFIG")" \
        "$(yq ".endpoints[$i].expect_status // 200" "$CONFIG")"
done

echo "$((count - failed))/$count healthy" >&2
exit $(( failed > 0 ))
