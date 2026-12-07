#!/usr/bin/env bash
# Scores your fixes for the 8 broken workloads. Run from your host:
#   bash labs/day13-troubleshooting/k8s/check.sh
set -uo pipefail
NS=trouble
pass=0
ok()   { echo "  ✅ $1"; pass=$((pass + 1)); }
fail() { echo "  ❌ $1"; }

ready() {   # deployment fully available?
  local want have
  want=$(kubectl -n $NS get deploy "$1" -o jsonpath='{.spec.replicas}' 2>/dev/null)
  have=$(kubectl -n $NS get deploy "$1" -o jsonpath='{.status.availableReplicas}' 2>/dev/null)
  [[ -n $want && "$have" == "$want" ]]
}
svc_answers() {   # the Service actually returns HTTP 200 from inside the cluster?
  kubectl -n $NS run "chk-$1-$RANDOM" --rm -i --restart=Never --quiet --image=busybox:1.36 -- \
    wget -q -T 3 -O /dev/null "http://$1" >/dev/null 2>&1
}

echo "Checking namespace '$NS'..."
ready storefront && ok "1 storefront running"        || fail "1 storefront"
ready payments   && ok "2 payments running"          || fail "2 payments"
ready reports    && ok "3 reports running"           || fail "3 reports"
ready analytics  && ok "4 analytics scheduled"       || fail "4 analytics"
svc_answers catalog   && ok "5 catalog service answers"   || fail "5 catalog service"
svc_answers search    && ok "6 search service answers"    || fail "6 search service"
ready checkout   && ok "7 checkout running"          || fail "7 checkout"
svc_answers inventory && ok "8 inventory service answers" || fail "8 inventory service"
echo "Score: $pass/8"
