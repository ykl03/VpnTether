#!/system/bin/sh
# One-off removal of the observed orphan, without touching hotspot settings.
set -eu
state=/data/local/tmp/vpntether/session.env
tag=vpt4:200edf285ef5
[ -f "$state" ] && grep -Fxq "TAG=$tag" "$state" || exit 1
tether=$(dumpsys tethering)
live=$(printf '%s\n' "$tether" | sed -n '/^  Tether state:/,/^  Hardware offload:/p')
[ -n "$live" ] || exit 1
rows=$(printf '%s\n' "$live" | grep -E ' - (TetheredState|LocalHotspotState) - ' || true)
if [ -n "$rows" ]; then
  [ "$(printf '%s\n' "$rows" | sed 's/^ *//')" = 'ap_br_wlan2 - TetheredState - lastError = 0' ] || exit 1
else
  printf '%s\n' "$live" | grep -Fq 'Current upstream interface(s): null' || exit 1
fi
v4() { iptables -w 2 "$@"; }
v6() { ip6tables -w 2 "$@"; }
filter=$(v4 -S); filter6=$(v6 -S); nat=$(v4 -t nat -S)
policy=$(ip -4 rule show); routes=$(ip -4 route show table all)
[ "$(printf '%s\n' "$filter" | grep -Fc "$tag")" = 6 ] || exit 1
[ "$(printf '%s\n' "$filter6" | grep -Fc "$tag")" = 1 ] || exit 1
if printf '%s\n' "$nat" | grep -Fq "$tag" || printf '%s\n' "$policy" | grep -Eq '^(17690|17691):' || printf '%s\n' "$routes" | grep -Eq ' table 18399( |$)'; then exit 1; fi
[ "$(printf '%s\n' "$filter" | grep -Fc VPT4_)" = 9 ] || exit 1
# Preflight each exact rule before any mutation, then delete the same arguments.
operate() { tool=$1; chain=$2; shift 2; "$tool" "$op" "$chain" "$@"; }
for op in -C -D; do
operate v4 VPT4_G4 -m comment --comment "$tag" -j VPT4_A4
operate v4 VPT4_A4 -s 10.38.4.0/24 -i wlan2 -o tun0 -m comment --comment "$tag" -j ACCEPT
operate v4 VPT4_A4 -d 10.38.4.0/24 -i tun0 -o wlan2 -m conntrack --ctstate RELATED,ESTABLISHED -m comment --comment "$tag" -j ACCEPT
operate v4 VPT4_A4 -m comment --comment "$tag" -j DROP
operate v4 VPT4_I4 -p udp -m udp --sport 68 --dport 67 -m comment --comment "$tag" -j ACCEPT
operate v4 VPT4_I4 -m comment --comment "$tag" -j DROP
operate v6 OUTPUT -o wlan2 -m comment --comment "$tag" -j DROP
done
v4 -X VPT4_G4; v4 -X VPT4_A4; v4 -X VPT4_I4
filter=$(v4 -S); filter6=$(v6 -S); nat=$(v4 -t nat -S)
if printf '%s\n' "$filter" "$filter6" "$nat" | grep -Eq 'VPT4_|vpt4:'; then exit 1; fi
grep -Fxq "TAG=$tag" "$state"
mv "$state" "$state.retired-200edf285ef5"
echo 'Verified orphan removed; ordinary hotspot was not switched.'
