#!/system/bin/sh
# One-shot status for a live share attempt.
echo "=== screen ==="
dumpsys power 2>/dev/null | grep -m1 "mWakefulness="
echo "=== freeze ==="
P=$(pidof com.vpnTether)
echo "  pid=$P freeze=$(cat /sys/fs/cgroup/apps/uid_10397/pid_$P/cgroup.freeze 2>/dev/null)"
echo "=== tether ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
echo "=== iptables ==="
iptables -w 2 -S 2>/dev/null | grep -E "VPT4|vpt4" | sed 's/^/  /'
echo "  count=$(iptables -w 2 -S 2>/dev/null | grep -cE 'VPT4|vpt4')"
echo "=== ip6tables ==="
echo "  count=$(ip6tables -w 2 -S 2>/dev/null | grep -c 'vpt4')"
ip6tables -w 2 -S 2>/dev/null | grep 'vpt4' | sed 's/^/  /'
echo "=== ip rules ==="
ip -4 rule show 2>/dev/null | grep -E "17690|17691" | sed 's/^/  /'
echo "=== table 18399 ==="
ip -4 route show table 18399 2>/dev/null | sed 's/^/  /'
echo "=== downstream v6 ==="
for d in /sys/class/net/ap_br_*; do
  [ -e "$d" ] || continue
  n=$(basename "$d")
  echo "  $n disable_ipv6=$(cat /proc/sys/net/ipv6/conf/$n/disable_ipv6 2>/dev/null)"
  ip -6 -o addr show dev "$n" 2>/dev/null | sed 's/^/    /'
done
echo "=== log tail ==="
logcat -d 2>/dev/null | grep -iE "VpnTetherSession|VpnTetherBridge" | tail -6
echo DONE