#!/system/bin/sh
# Read-only: report what the live split session actually installed.
set -u
J=/data/local/tmp/vpntether/session.env
[ -f "$J" ] || { echo 'no session'; exit 1; }
sed 's/^/  /' "$J"
echo "--- private table route count and sample ---"
n=$(ip -4 route show table 18399 | wc -l)
echo "  rows=$n"
ip -4 route show table 18399 | head -3 | sed 's/^/  /'
ip -4 route show table 18399 | tail -2 | sed 's/^/  /'
echo "--- devices used by those routes ---"
ip -4 route show table 18399 | awk '{for(i=1;i<=NF;i++) if($i=="dev") print $(i+1)}' | sort | uniq -c | sed 's/^/  /'
echo "--- ACL rules in the allow chain ---"
iptables -w 2 -S VPT4_A4 | sed 's/^/  /'
echo "--- nat rules ---"
iptables -w 2 -t nat -S | grep vpt4: | sed 's/^/  /'
echo "--- policy ---"
ip -4 rule show | grep -E '^(17690|17691):' | sed 's/^/  /'
echo "--- hotspot / ipv6 ---"
dumpsys tethering | sed -n '/^  Tether state:/,/^  Hardware offload:/p' | sed 's/^/  /'
echo "  disable_ipv6=$(cat /proc/sys/net/ipv6/conf/wlan2/disable_ipv6 2>/dev/null)"
echo "  global v6 addrs=$(ip -6 -o addr show dev wlan2 2>/dev/null | grep -c 'scope global')"
echo "--- routing decisions from the downstream ---"
for dst in 1.1.1.1 8.8.8.8 192.168.1.1 10.0.0.1; do
  printf '  %-14s ' "$dst"
  ip -4 route get "$dst" iif wlan2 2>&1 | head -1
done
echo DONE