#!/system/bin/sh
echo "=== tagged rules left behind ==="
echo "--- iptables ---"
iptables -w 2 -S 2>/dev/null | grep 'vpt4:' | sed 's/^/  /'
echo "--- ip6tables ---"
ip6tables -w 2 -S 2>/dev/null | grep 'vpt4:' | sed 's/^/  /'
echo "--- nat ---"
iptables -w 2 -t nat -S 2>/dev/null | grep 'vpt4:' | sed 's/^/  /'
echo "--- custom chains ---"
iptables -w 2 -S 2>/dev/null | grep -E '^-N VPT4' | sed 's/^/  /'
echo "--- ip rules ---"
ip -4 rule show 2>/dev/null | grep -E '17690|17691' | sed 's/^/  /'
echo "--- table 18399 ---"
ip -4 route show table 18399 2>/dev/null | sed 's/^/  /'

echo
echo "=== distinct tags present ==="
{ iptables -w 2 -S 2>/dev/null; ip6tables -w 2 -S 2>/dev/null; iptables -w 2 -t nat -S 2>/dev/null; } \
  | grep -oE 'vpt4:[a-f0-9]+' | sort -u

echo
echo "=== state dir ==="
ls -la /data/local/tmp/vpntether/ 2>/dev/null

echo
echo "=== tether ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
echo DONE