#!/usr/bin/env bash
# Demonstrates stateless vs stateful packet filtering with iptables, inside the toolbox's own
# network namespace (it needs NET_ADMIN, which the toolbox has). Nothing on your host changes.
#   sudo bash /labs/day12-security-networking/firewall/stateful-vs-stateless.sh
set -uo pipefail
test_out() { curl -s -o /dev/null -m 3 -w "%{http_code}" http://web1/ && echo "  ✓ outbound HTTP works" || echo "  ✗ outbound HTTP blocked"; }
reset() { iptables -P INPUT ACCEPT; iptables -P OUTPUT ACCEPT; iptables -F INPUT; iptables -F OUTPUT; }
trap reset EXIT

echo "== 0. No rules"
reset; test_out

echo "== 1. STATELESS: default-deny INBOUND, allow OUTBOUND (like a NACL that forgot ephemeral ports)"
iptables -P INPUT DROP
iptables -A INPUT -i lo -j ACCEPT
iptables -A INPUT -p udp --sport 53 -j ACCEPT            # let DNS answers in so we can resolve web1
test_out
echo "   → the reply packets (web1:80 → our random high port) are dropped: each packet is judged alone."

echo "== 2. STATELESS fix: also allow inbound from source port 80 (or ephemeral ports 1024-65535 for NACLs)"
iptables -A INPUT -p tcp --sport 80 -j ACCEPT
test_out
echo "   → works, but now ANY packet with source port 80 gets in, which is broad."
iptables -D INPUT -p tcp --sport 80 -j ACCEPT

echo "== 3. STATEFUL: allow replies to connections WE started (conntrack), like a Security Group"
iptables -A INPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
test_out
echo "   → replies are recognised as part of an established flow. New inbound connections are still dropped."

echo "== Rules in effect:"
iptables -L INPUT -n -v --line-numbers
