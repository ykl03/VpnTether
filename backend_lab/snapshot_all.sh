#!/system/bin/sh
# Snapshot of every observable side effect of arming the session.
echo "=== tether ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
echo "=== BPF forwarding maps ==="
dumpsys tethering | sed -n '/IPv6 Upstream:/,/Device map:/p'
echo "=== iptables owned rules ==="
iptables -w 2 -S 2>/dev/null | grep -E "VPT4|vpt4" | sed 's/^/  /'
echo "  count=$(iptables -w 2 -S 2>/dev/null | grep -cE 'VPT4|vpt4')"
echo "=== ip6tables owned rules ==="
ip6tables -w 2 -S 2>/dev/null | grep -E "vpt4" | sed 's/^/  /'
echo "  count=$(ip6tables -w 2 -S 2>/dev/null | grep -c 'vpt4')"
echo "=== ip rules 17690/17691 ==="
ip -4 rule show 2>/dev/null | grep -E "17690|17691" | sed 's/^/  /'
echo "=== private table 18399 ==="
ip -4 route show table 18399 2>/dev/null | sed 's/^/  /'
echo "=== downstream ipv6 flag ==="
for d in /sys/class/net/ap_br_* /sys/class/net/wlan2; do
  [ -e "$d" ] || continue
  n=$(basename "$d")
  echo "  $n disable_ipv6=$(cat /proc/sys/net/ipv6/conf/$n/disable_ipv6 2>/dev/null)"
  ip -6 -o addr show dev "$n" 2>/dev/null | sed 's/^/    /'
done
echo "=== wake locks ==="
dumpsys power 2>/dev/null | grep -i vpnTether | head -4
echo DONE