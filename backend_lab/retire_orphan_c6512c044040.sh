#!/system/bin/sh
set -eu
J=/data/local/tmp/vpntether/session.env
TAG=vpt4:c6512c044040
AP=wlan2; VPN=tun0; SUB=192.168.147.0/24; GW=192.168.147.226/32; DNS=172.19.0.2
[ -f "$J" ] && [ ! -L "$J" ]
for kv in TAG=$TAG AP=$AP "SUBNET=$SUB" VPN=$VPN "DNS=$DNS" TBL=18399 PRIO=17690 TERM=17691; do grep -Fxq "$kv" "$J"; done
sec=$(dumpsys tethering | sed -n '/^  Tether state:/,/^  Hardware offload:/p')
printf '%s\n' "$sec" | grep -Fxq '  Hardware offload:'
if printf '%s\n' "$sec" | grep -Eq ' - (LocalHotspotState|TetheredState) - '; then echo 'hotspot active'; exit 1; fi
v4=$(iptables -w 2 -S); v6=$(ip6tables -w 2 -S); nt=$(iptables -w 2 -t nat -S)
[ "$(printf '%s\n' "$v4" | grep -Fc "$TAG")" = 9 ]
[ "$(printf '%s\n' "$v6" | grep -Fc "$TAG")" = 4 ]
[ "$(printf '%s\n' "$nt" | grep -Fc "$TAG")" = 3 ]
pol=$(ip -4 rule show | awk '{$1=$1; print}')
[ "$pol" = "17690: from all iif $AP [detached] lookup 18399
17691: from all iif $AP [detached] unreachable" ]
op() { tool=$1; shift; "$tool" -w 2 "$@"; }
nat() { iptables -w 2 -t nat "$@"; }
for o in -C -D; do
  op iptables $o INPUT -i "$AP" -m comment --comment "$TAG" -j VPT4_I4
  op iptables $o FORWARD -i "$AP" -m comment --comment "$TAG" -j VPT4_G4
  op iptables $o FORWARD -o "$AP" -m comment --comment "$TAG" -j VPT4_G4
  op iptables $o VPT4_G4 -m comment --comment "$TAG" -j VPT4_A4
  op iptables $o VPT4_A4 -s "$SUB" -i "$AP" -o "$VPN" -m comment --comment "$TAG" -j ACCEPT
  op iptables $o VPT4_A4 -d "$SUB" -i "$VPN" -o "$AP" -m conntrack --ctstate RELATED,ESTABLISHED -m comment --comment "$TAG" -j ACCEPT
  op iptables $o VPT4_A4 -m comment --comment "$TAG" -j DROP
  op iptables $o VPT4_I4 -p udp -m udp --sport 68 --dport 67 -m comment --comment "$TAG" -j ACCEPT
  op iptables $o VPT4_I4 -m comment --comment "$TAG" -j DROP
  op ip6tables $o OUTPUT -o "$AP" -m comment --comment "$TAG" -j DROP
  op ip6tables $o INPUT -i "$AP" -m comment --comment "$TAG" -j DROP
  op ip6tables $o FORWARD -i "$AP" -m comment --comment "$TAG" -j DROP
  op ip6tables $o FORWARD -o "$AP" -m comment --comment "$TAG" -j DROP
  for p in udp tcp; do nat $o PREROUTING -s "$SUB" -d "$GW" -i "$AP" -p "$p" -m "$p" --dport 53 -m comment --comment "$TAG" -j DNAT --to-destination "$DNS"; done
  nat $o POSTROUTING -s "$SUB" -o "$VPN" -m comment --comment "$TAG" -j MASQUERADE
done
op iptables -X VPT4_A4; op iptables -X VPT4_I4; op iptables -X VPT4_G4
ip -4 rule del priority 17690
ip -4 rule del priority 17691
ip -4 route del table 18399 default dev "$VPN" proto static scope link
v4=$(iptables -w 2 -S); v6=$(ip6tables -w 2 -S); nt=$(iptables -w 2 -t nat -S)
pol=$(ip -4 rule show); rt=$(ip -4 route show table all)
if printf '%s\n' "$v4" "$v6" "$nt" "$pol" "$rt" | grep -Eq 'vpt4:|VPT4_|^(17690|17691):| table 18399( |$)'; then echo 'residue remains'; exit 1; fi
grep -Fxq "TAG=$TAG" "$J"
mv "$J" "$J.retired-c6512c044040"
echo "ORPHAN_RETIRED ipv6_flag=$(cat /proc/sys/net/ipv6/conf/$AP/disable_ipv6 2>/dev/null || echo absent)"