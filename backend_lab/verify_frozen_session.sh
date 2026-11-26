#!/system/bin/sh
# Does the session keep working while the app is frozen? Rules and the hotspot live outside
# the app process, so freezing (or even killing) it must not disturb them.
P=$(pidof com.vpnTether)
echo "app pid=${P:-gone} freeze=$(cat /sys/fs/cgroup/apps/uid_10397/pid_$P/cgroup.freeze 2>/dev/null)"

echo "=== forwarding path still intact? ==="
echo "  v4 tagged:  $(iptables -w 2 -S 2>/dev/null | grep -c 'vpt4:')"
echo "  v6 tagged:  $(ip6tables -w 2 -S 2>/dev/null | grep -c 'vpt4:')"
echo "  ip rule:    $(ip -4 rule show 2>/dev/null | grep -c '^17690:')"
echo "  term rule:  $(ip -4 rule show 2>/dev/null | grep -c '^17691:')"
echo "  table rows: $(ip -4 route show table 18399 2>/dev/null | wc -l)"
echo "  gate state: $(iptables -w 2 -S VPT4_G4 2>/dev/null | grep -oE 'VPT4_A4|DROP' | head -1)"

echo "=== hotspot still up? ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'

echo "=== downstream ipv6 still blocked? ==="
AP=$(iptables -w 2 -S VPT4_G4 2>/dev/null | head -0; dumpsys tethering 2>/dev/null | sed -n '/Tether state:/,/Hardware offload:/p' | awk '$2=="-" && $7=="0" {print $1}')
echo "  AP=${AP:-none}"
[ -n "$AP" ] && echo "  disable_ipv6=$(cat /proc/sys/net/ipv6/conf/$AP/disable_ipv6 2>/dev/null)"
[ -n "$AP" ] && ip -6 -o addr show dev "$AP" 2>/dev/null | sed 's/^/    /'

echo "=== can a client actually reach the tunnel? (route lookup from downstream) ==="
[ -n "$AP" ] && ip -4 route get 1.1.1.1 iif "$AP" 2>&1 | sed 's/^/  /'
echo DONE