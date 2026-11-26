#!/system/bin/sh
# Reliable session state check: one command at a time, no concurrent pipelines.
echo "=== tag ==="
cat /data/local/tmp/vpntether/session.env 2>/dev/null | sed -n 's/^TAG=//p'

echo "=== counts ==="
V4=$(iptables -w 2 -S 2>/dev/null | grep -c 'vpt4:')
echo "  v4=$V4"
V6=$(ip6tables -w 2 -S 2>/dev/null | grep -c 'vpt4:')
echo "  v6=$V6"
NAT=$(iptables -w 2 -t nat -S 2>/dev/null | grep -c 'vpt4:')
echo "  nat=$NAT"
CH=$(iptables -w 2 -S 2>/dev/null | grep -c '^-N VPT4')
echo "  chains=$CH"
PR=$(ip -4 rule show 2>/dev/null | grep -c '^17690:')
echo "  rule17690=$PR"
TR=$(ip -4 rule show 2>/dev/null | grep -c '^17691:')
echo "  rule17691=$TR"
TB=$(ip -4 route show table 18399 2>/dev/null | wc -l)
echo "  table=$TB"

echo "=== gate verdict ==="
iptables -w 2 -S VPT4_G4 2>/dev/null | grep -oE '\-j VPT4_A4|DROP'

echo "=== hooks present ==="
iptables -w 2 -S FORWARD 2>/dev/null | grep -c 'VPT4_G4'
iptables -w 2 -S INPUT 2>/dev/null | grep -c 'VPT4_I4'

echo "=== hotspot ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'

echo "=== downstream ipv6 ==="
echo "  disable_ipv6=$(cat /proc/sys/net/ipv6/conf/wlan2/disable_ipv6 2>/dev/null)"
ip -6 -o addr show dev wlan2 2>/dev/null | grep -c 'scope global'

echo "=== frozen? ==="
P=$(pidof com.vpnTether)
echo "  pid=${P:-gone} freeze=$(cat /sys/fs/cgroup/apps/uid_10397/pid_$P/cgroup.freeze 2>/dev/null)"

echo "=== route as a client sees it ==="
ip -4 route get 1.1.1.1 from 10.38.4.100 iif wlan2 2>&1
echo DONE