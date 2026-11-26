#!/system/bin/sh
# One-off retirement of the captured 22.2 baseline; never adopts another session.
set -eu
state=/data/local/tmp/vpntether/session.env
tag=vpt4:25c794b80e16
ap=wlan2; vpn=tun0; subnet=10.171.128.0/24; gw=10.171.128.35/32; dns=172.19.0.2
for item in TAG=$tag AP=$ap VPN=$vpn SUBNET=$subnet DNS=$dns TBL=18399 PRIO=17690 TERM=17691; do grep -Fxq "$item" "$state"; done
active() { dumpsys tethering | sed -n '/^  Tether state:/,/^  Hardware offload:/p'; }
live=$(active)
rows=$(printf '%s\n' "$live" | grep -E ' - (TetheredState|LocalHotspotState) - ' | sed 's/^ *//')
[ "$rows" = 'wlan2 - LocalHotspotState - lastError = 0' ]
v4() { iptables -w 2 "$@"; }; v6() { ip6tables -w 2 "$@"; }; nat() { v4 -t nat "$@"; }
v4out=$(v4 -S); v6out=$(v6 -S); natout=$(nat -S); policies=$(ip -4 rule show); routes=$(ip -4 route show table 18399)
[ "$(printf '%s\n' "$v4out" | grep -Fc "$tag")" = 9 ]
[ "$(printf '%s\n' "$v4out" | grep -Fc 'VPT4_')" = 12 ]
[ "$(printf '%s\n' "$v6out" | grep -Fc "$tag")" = 4 ]
[ "$(printf '%s\n' "$natout" | grep -Fc "$tag")" = 3 ]
[ "$(printf '%s\n' "$policies" | awk '/^(17690|17691):/ {$1=$1; print}')" = "17690: from all iif wlan2 lookup 18399
17691: from all iif wlan2 unreachable" ]
[ "$(printf '%s\n' "$routes" | awk '{$1=$1; print}')" = 'default dev tun0 proto static scope link' ]
apply() {
  v4 "$1" FORWARD -i "$ap" -m comment --comment "$tag" -j VPT4_G4
  v4 "$1" FORWARD -o "$ap" -m comment --comment "$tag" -j VPT4_G4
  v4 "$1" INPUT -i "$ap" -m comment --comment "$tag" -j VPT4_I4
  v4 "$1" VPT4_G4 -m comment --comment "$tag" -j VPT4_A4
  v4 "$1" VPT4_A4 -s "$subnet" -i "$ap" -o "$vpn" -m comment --comment "$tag" -j ACCEPT
  v4 "$1" VPT4_A4 -d "$subnet" -i "$vpn" -o "$ap" -m conntrack --ctstate RELATED,ESTABLISHED -m comment --comment "$tag" -j ACCEPT
  v4 "$1" VPT4_A4 -m comment --comment "$tag" -j DROP
  v4 "$1" VPT4_I4 -p udp -m udp --sport 68 --dport 67 -m comment --comment "$tag" -j ACCEPT
  v4 "$1" VPT4_I4 -m comment --comment "$tag" -j DROP
  v6 "$1" INPUT -i "$ap" -m comment --comment "$tag" -j DROP
  v6 "$1" OUTPUT -o "$ap" -m comment --comment "$tag" -j DROP
  v6 "$1" FORWARD -i "$ap" -m comment --comment "$tag" -j DROP
  v6 "$1" FORWARD -o "$ap" -m comment --comment "$tag" -j DROP
  for p in udp tcp; do nat "$1" PREROUTING -s "$subnet" -d "$gw" -i "$ap" -p "$p" -m "$p" --dport 53 -m comment --comment "$tag" -j DNAT --to-destination "$dns"; done
  nat "$1" POSTROUTING -s "$subnet" -o "$vpn" -m comment --comment "$tag" -j MASQUERADE
}
apply -C
# Confirm AP shutdown before removing its protections.
cmd wifi stop-lohs
for i in 1 2 3 4 5 6 7 8 9 10; do
  live=$(active)
  if [ -n "$live" ] && ! printf '%s\n' "$live" | grep -Eq ' - (TetheredState|LocalHotspotState) - '; then break; fi
  sleep 1
done
[ -n "$live" ]
if printf '%s\n' "$live" | grep -Eq ' - (TetheredState|LocalHotspotState) - '; then exit 1; fi
apply -D
v4 -X VPT4_G4; v4 -X VPT4_A4; v4 -X VPT4_I4
ip -4 rule del priority 17690 iif "$ap" lookup 18399
ip -4 route del table 18399 default dev "$vpn" proto static scope link
ip -4 rule del priority 17691 iif "$ap" unreachable
v4out=$(v4 -S); v6out=$(v6 -S); natout=$(nat -S); policies=$(ip -4 rule show); routes=$(ip -4 route show table all)
if printf '%s\n' "$v4out" "$v6out" "$natout" "$policies" "$routes" | grep -Eq 'vpt4:|VPT4_|^17690:|^17691:| table 18399( |$)'; then exit 1; fi
grep -Fxq "TAG=$tag" "$state"
mv "$state" "$state.before-ui-test"
echo 'Baseline LOHS retired; exact artifacts absent.'
