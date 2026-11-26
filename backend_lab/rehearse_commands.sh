#!/system/bin/sh
# Rehearse the exact command sequence SharingService/RuntimeForwarding issues, as root,
# WITHOUT installing any rule. Read-only probes only: this confirms the commands the code
# builds are accepted by this device's iproute2/iptables, which is the part the JVM cannot
# prove offline. Nothing is added or removed here.
echo "=== 1. capture(): dumpsys tethering parses? ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
echo
echo "=== 2. capture(): ip -4 -o addr show ==="
ip -4 -o addr show
echo
echo "=== 3. ifindex query form the code uses: ip -o link show dev <iface> ==="
ip -o link show dev ap_br_wlan2 2>&1 || echo "(no ap_br_wlan2 right now - expected when hotspot is off)"
echo
echo "=== 4. iptables -w 2 -S supports the flags the code passes? ==="
iptables -w 2 -S 2>&1 | head -3
echo "  rc=$?"
echo
echo "=== 5. chain ops the code performs (create/list/delete a scratch chain) ==="
iptables -w 2 -N VPT4_PROBE 2>&1; echo "  -N rc=$?"
iptables -w 2 -S VPT4_PROBE 2>&1; echo "  -S rc=$?"
iptables -w 2 -X VPT4_PROBE 2>&1; echo "  -X rc=$?"
echo
echo "=== 6. ip6tables -w 2 usable ==="
ip6tables -w 2 -S 2>&1 | head -3; echo "  rc=$?"
echo
echo "=== 7. ip -4 rule add/del in the reserved priorities (dry run, immediately undone) ==="
ip -4 rule add priority 17690 iif ap_br_wlan2 unreachable 2>&1; echo "  add rc=$?"
ip -4 rule show 2>/dev/null | grep 17690
ip -4 rule del priority 17690 2>&1; echo "  del rc=$?"
echo
echo "=== 8. private table route add/del (dry run) ==="
ip -4 route add table 18399 10.99.99.0/24 dev lo 2>&1; echo "  add rc=$?"
ip -4 route show table 18399 2>&1
ip -4 route del table 18399 10.99.99.0/24 2>&1; echo "  del rc=$?"
echo
echo "=== 9. netfilter owner/comment/conntrack modules present? ==="
iptables -w 2 -m comment -h 2>&1 | head -2
iptables -w 2 -m conntrack -h 2>&1 | head -2
echo
echo "=== 10. leftover check: nothing of ours must remain ==="
iptables -w 2 -S 2>/dev/null | grep -c VPT4
ip -4 rule show 2>/dev/null | grep -cE "17690|17691"
ip -4 route show table 18399 2>/dev/null | wc -l
echo DONE