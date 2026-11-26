#!/system/bin/sh
# Synthetic proof of split semantics. Uses a spare FIB table (18400), spare
# priorities (17680/17681) and a spare chain (VPT4_T), so it cannot collide with a
# real VpnTether session. No hotspot, VPN process or real uplink is modified.
set -eu
TBL=18400; PRIO=17680; TERM=17681; TAG=vpt4:bbbbbbbbbbbb
IF=dummy0; SUB=192.0.2.0/24

cleanup() {
  set +e
  ip -4 rule del priority $PRIO 2>/dev/null
  ip -4 rule del priority $TERM 2>/dev/null
  while ip -4 route show table $TBL proto 99 2>/dev/null | grep -q .; do
    p=$(ip -4 route show table $TBL proto 99 | head -1 | awk '{print $1}')
    [ -n "$p" ] || break
    ip -4 route del table $TBL "$p" proto 99 2>/dev/null || break
  done
  if iptables -w 2 -S VPT4_T 2>/dev/null | grep -q '^-N VPT4_T'; then
    iptables -w 2 -F VPT4_T 2>/dev/null
    iptables -w 2 -X VPT4_T 2>/dev/null
  fi
}
trap cleanup EXIT

# Preconditions: nothing of ours may already exist.
[ -z "$(ip -4 rule show | grep -E "^($PRIO|$TERM):" || true)" ]
[ -z "$(ip -4 route show table $TBL 2>/dev/null || true)" ]
[ -z "$(iptables -w 2 -S | grep -F -- "$TAG" || true)" ]

ip -4 route add table $TBL 203.0.113.0/24 dev $IF proto 99 scope link
ip -4 route add table $TBL 198.51.100.0/24 dev $IF proto 99 scope link
ip -4 rule add priority $PRIO iif $IF lookup $TBL
ip -4 rule add priority $TERM iif $IF unreachable

iptables -w 2 -N VPT4_T
iptables -w 2 -A VPT4_T -s $SUB -i $IF -d 203.0.113.0/24 -o $IF -m comment --comment "$TAG" -j ACCEPT
iptables -w 2 -A VPT4_T -s $SUB -i $IF -d 198.51.100.0/24 -o $IF -m comment --comment "$TAG" -j ACCEPT
iptables -w 2 -A VPT4_T -m comment --comment "$TAG" -j DROP

echo "--- 1. the private table answers only our declared prefixes ---"
ip -4 route show table $TBL | sed 's/^/    /'
cnt=$(ip -4 route show table $TBL | wc -l)
[ "$cnt" = 2 ] || { echo "FAIL: expected 2 routes, got $cnt"; exit 1; }

echo "--- 2. policy selects the private table for the downstream interface ---"
ip -4 rule show | awk -v p="$PRIO:" '$1 == p' | sed 's/^/    /'
ip -4 rule show | awk -v p="$PRIO:" '$1 == p' | grep -q "lookup $TBL" || { echo 'FAIL: policy missing'; exit 1; }

echo "--- 3. declared prefix is accepted through the declaration interface ---"
iptables -w 2 -C VPT4_T -s $SUB -i $IF -d 203.0.113.0/24 -o $IF -m comment --comment "$TAG" -j ACCEPT

echo "--- 4. an undeclared destination has no ACCEPT of any kind ---"
if iptables -w 2 -C VPT4_T -s $SUB -i $IF -d 203.0.114.0/24 -o $IF -m comment --comment "$TAG" -j ACCEPT 2>/dev/null; then
  echo 'FAIL: undeclared destination accepted'; exit 1
fi

echo "--- 5. a declared prefix leaving through the WRONG interface is not accepted ---"
if iptables -w 2 -C VPT4_T -s $SUB -i $IF -d 203.0.113.0/24 -o lo -m comment --comment "$TAG" -j ACCEPT 2>/dev/null; then
  echo 'FAIL: wrong interface accepted'; exit 1
fi
iptables -w 2 -C VPT4_T -m comment --comment "$TAG" -j DROP

echo "--- 6. exact protocol-tagged removal leaves no residue ---"
while ip -4 route show table $TBL proto 99 2>/dev/null | grep -q .; do
  p=$(ip -4 route show table $TBL proto 99 | head -1 | awk '{print $1}')
  ip -4 route del table $TBL "$p" proto 99
done
[ -z "$(ip -4 route show table $TBL 2>/dev/null || true)" ] || { echo 'FAIL: table not empty'; exit 1; }

cleanup
trap - EXIT
[ -z "$(iptables -w 2 -S | grep -F -- "$TAG" || true)" ] || { echo 'FAIL: chain residue'; exit 1; }
[ -z "$(ip -4 rule show | grep -E "^($PRIO|$TERM):" || true)" ] || { echo 'FAIL: policy residue'; exit 1; }
echo SPLIT_SEMANTICS_OK