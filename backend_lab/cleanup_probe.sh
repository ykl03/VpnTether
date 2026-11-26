#!/system/bin/sh
# Remove everything the probe installed. Exact tagged deletion only.
TAG="vpt4:probe0000000"
AP="wlan2"

echo "=== removing tagged rules ==="
ip6tables -w 2 -D OUTPUT -o "$AP" -m comment --comment "$TAG" -j DROP 2>/dev/null; echo "  out=$?"
ip6tables -w 2 -D INPUT -i "$AP" -m comment --comment "$TAG" -j DROP 2>/dev/null; echo "  in=$?"
ip6tables -w 2 -D FORWARD -i "$AP" -m comment --comment "$TAG" -j DROP 2>/dev/null; echo "  fwd1=$?"
ip6tables -w 2 -D FORWARD -o "$AP" -m comment --comment "$TAG" -j DROP 2>/dev/null; echo "  fwd2=$?"

SUBNET="10.38.4.0/24"
VPN="tun0"
iptables -w 2 -t nat -D POSTROUTING -s "$SUBNET" -o "$VPN" -m comment --comment "$TAG" -j MASQUERADE 2>/dev/null; echo "  masq=$?"
iptables -w 2 -D FORWARD -i "$AP" -o "$VPN" -m comment --comment "$TAG" -j ACCEPT 2>/dev/null; echo "  fwdA=$?"
iptables -w 2 -D FORWARD -i "$VPN" -o "$AP" -m state --state ESTABLISHED,RELATED -m comment --comment "$TAG" -j ACCEPT 2>/dev/null; echo "  fwdB=$?"

ip -4 rule del priority 17690 iif "$AP" lookup 18399 2>/dev/null; echo "  rule=$?"
ip -4 route del table 18399 default dev "$VPN" proto static scope link 2>/dev/null; echo "  route=$?"

echo "=== restore ipv6 flag ==="
echo 0 > /proc/sys/net/ipv6/conf/$AP/disable_ipv6 2>/dev/null
echo "  disable_ipv6=$(cat /proc/sys/net/ipv6/conf/$AP/disable_ipv6 2>/dev/null)"

echo "=== leftover check ==="
echo "  ip6 rules: $(ip6tables -w 2 -S 2>/dev/null | grep -c "$TAG")"
echo "  nat:       $(iptables -w 2 -t nat -S 2>/dev/null | grep -c "$TAG")"
echo "  fwd:       $(iptables -w 2 -S 2>/dev/null | grep -c "$TAG")"
echo "  iprule:    $(ip -4 rule show 2>/dev/null | grep -c 17690)"
echo "  table:     $(ip -4 route show table 18399 2>/dev/null | wc -l)"
echo CLEANED