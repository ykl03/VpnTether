#!/system/bin/sh
set -u
echo "time=$(date +%H:%M:%S)"
echo "ap_link=$(ip -o link show dev wlan2 2>/dev/null | wc -l)"
echo "ap_flag=$(cat /proc/sys/net/ipv6/conf/wlan2/disable_ipv6 2>/dev/null)"
echo "table_rows=$(ip -4 route show table 18399 2>/dev/null | wc -l)"
echo "tagged_v4=$(iptables -w 2 -S 2>/dev/null | grep -c 'vpt4:')"
echo "tagged_v6=$(ip6tables -w 2 -S 2>/dev/null | grep -c 'vpt4:')"
echo "tagged_nat=$(iptables -w 2 -t nat -S 2>/dev/null | grep -c 'vpt4:')"
echo "policies=$(ip -4 rule show 2>/dev/null | grep -cE '^(17690|17691):')"
if [ -f /data/local/tmp/vpntether/session.env ]; then echo "record=PRESENT"; else echo "record=GONE"; fi
echo "vpn_link=$(ip -o link show dev tun0 2>/dev/null | wc -l)"
echo "hotspot_rows=$(dumpsys tethering | sed -n '/^  Tether state:/,/^  Hardware offload:/p' | grep -cE ' - (LocalHotspotState|TetheredState) - ')"
echo "--- tether ---"
dumpsys tethering | sed -n '/^  Tether state:/,/^  Hardware offload:/p'
echo "--- route sample ---"
ip -4 route show table 18399 2>/dev/null | head -2
echo "--- client-path check ---"
ip -4 route get 1.1.1.1 from 192.168.147.100 iif wlan2 2>&1 | head -2
ip -4 route get 192.168.1.1 from 192.168.147.100 iif wlan2 2>&1 | head -2