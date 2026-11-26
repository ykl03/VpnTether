#!/system/bin/sh
# Prove the full forwarding plan can be installed by a root script alone, with no app
# process involved. This is the architecture under test: if a root child can do the whole
# job, vivo freezing the app no longer matters.
set -e

AP=$(for d in /sys/class/net/ap_br_* /sys/class/net/wlan2; do [ -e "$d" ] && basename "$d" && break; done)
echo "AP=$AP"
[ -z "$AP" ] && { echo "NO_AP"; exit 1; }

APIP=$(ip -4 -o addr show dev "$AP" | awk '{print $4}' | cut -d/ -f1)
PREFIX=$(ip -4 -o addr show dev "$AP" | awk '{print $4}' | cut -d/ -f2)
echo "APIP=$APIP prefix=$PREFIX"
[ -z "$APIP" ] && { echo "NO_AP_IP"; exit 1; }

NET=$(echo "$APIP" | awk -F. '{print $1"."$2"."$3".0"}')
SUBNET="$NET/$PREFIX"
echo "SUBNET=$SUBNET"

VPN=$(ip -4 -o addr show 2>/dev/null | awk '$2 ~ /^(tun|ppp|utun)/ {print $2; exit}')
[ -z "$VPN" ] && VPN=$(ip -4 route show default 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="dev") print $(i+1)}' | head -1)
echo "VPN=$VPN"
[ -z "$VPN" ] && { echo "NO_VPN"; exit 1; }

TAG="vpt4:probe0000000"
echo "=== 1. IPv6 disable on downstream ==="
echo 1 > /proc/sys/net/ipv6/conf/$AP/disable_ipv6
echo "  disable_ipv6=$(cat /proc/sys/net/ipv6/conf/$AP/disable_ipv6)"

echo "=== 2. IPv6 DROP guards (4 directions) ==="
ip6tables -w 2 -I OUTPUT 1 -o "$AP" -m comment --comment "$TAG" -j DROP
ip6tables -w 2 -I INPUT 1 -i "$AP" -m comment --comment "$TAG" -j DROP
ip6tables -w 2 -I FORWARD 1 -i "$AP" -m comment --comment "$TAG" -j DROP
ip6tables -w 2 -I FORWARD 1 -o "$AP" -m comment --comment "$TAG" -j DROP
echo "  rules=$(ip6tables -w 2 -S | grep -c "$TAG")"

echo "=== 3. IPv4 policy + route ==="
ip -4 rule add priority 17690 iif "$AP" lookup 18399
ip -4 route add table 18399 default dev "$VPN" proto static scope link
echo "  rule=$(ip -4 rule show | grep -c 17690) route=$(ip -4 route show table 18399 | wc -l)"

echo "=== 4. masquerade + DNS redirect ==="
iptables -w 2 -t nat -A POSTROUTING -s "$SUBNET" -o "$VPN" -m comment --comment "$TAG" -j MASQUERADE
iptables -w 2 -A FORWARD -i "$AP" -o "$VPN" -m comment --comment "$TAG" -j ACCEPT
iptables -w 2 -A FORWARD -i "$VPN" -o "$AP" -m state --state ESTABLISHED,RELATED -m comment --comment "$TAG" -j ACCEPT
echo "  masq=$(iptables -w 2 -t nat -S | grep -c "$TAG") fwd=$(iptables -w 2 -S | grep -c "$TAG")"

echo "=== 5. verify from kernel ==="
echo "  -- ip6tables --"
ip6tables -w 2 -S | grep "$TAG"
echo "  -- ip rule --"
ip -4 rule show | grep 17690
echo "  -- table 18399 --"
ip -4 route show table 18399
echo "  -- nat --"
iptables -w 2 -t nat -S | grep "$TAG"
echo PROBE_INSTALLED