#!/system/bin/sh
# Exercise the recovery path without touching the user's VPN process or uplink.
set -eu
state=/data/local/tmp/vpntether/session.env
journal=$(cat "$state")
field() { printf '%s\n' "$journal" | sed -n "s/^$1=//p"; }
tag=$(field TAG); ap=$(field AP); vpn=$(field VPN)
printf '%s\n' "$tag" | grep -Eq '^vpt4:[a-f0-9]{12}$'
for i in "$ap" "$vpn"; do printf '%s\n' "$i" | grep -Eq '^[A-Za-z0-9_][A-Za-z0-9_.-]{0,14}$'; done
[ "$(field TBL)" = 18399 ] && [ "$(field PRIO)" = 17690 ] && [ "$(field TERM)" = 17691 ]
idx() { link=$(ip -o link show dev "$ap"); printf '%s\n' "${link%%:*}"; }
before=$(idx)
[ "$(cat "/proc/sys/net/ipv6/conf/$ap/disable_ipv6")" = 1 ]
[ -z "$(ip neigh show dev "$ap")" ] || { echo 'Downstream has peers; skipping disturbance'; exit 1; }
active=$(dumpsys tethering | sed -n '/^  Tether state:/,/^  Hardware offload:/p' | grep -E ' - (LocalHotspotState|TetheredState) - ')
[ "$active" = "    $ap - LocalHotspotState - lastError = 0" ]
[ "$(ip -4 route show table 18399 | awk '{$1=$1; print}')" = "default dev $vpn proto static scope link" ]
ip -4 rule show | awk '{$1=$1; print}' | grep -Fxq "17691: from all iif $ap unreachable"
iptables -w 1 -C VPT4_G4 -m comment --comment "$tag" -j VPT4_A4
restore_test_route() {
  # Restore only the route this probe removed, and only if the same session is still open.
  grep -Fxq "TAG=$tag" "$state" 2>/dev/null && [ "$(idx 2>/dev/null)" = "$before" ] || return 0
  iptables -w 1 -C VPT4_G4 -m comment --comment "$tag" -j VPT4_A4 2>/dev/null || return 0
  [ -z "$(ip -4 route show table all | grep -E ' table 18399( |$)')" ] || return 0
  ip -4 route add table 18399 default dev "$vpn" proto static scope link
}
trap restore_test_route EXIT
ip -4 route del table 18399 default dev "$vpn" proto static scope link
n=0
while [ "$n" -lt 40 ]; do
  if ip -4 route show table 18399 2>/dev/null | grep -Fq "default dev $vpn proto static scope link" && iptables -w 1 -C VPT4_G4 -m comment --comment "$tag" -j VPT4_A4 2>/dev/null; then
    [ "$before" = "$(idx)" ]
    [ "$(cat "/proc/sys/net/ipv6/conf/$ap/disable_ipv6")" = 1 ]
    grep -Fxq "TAG=$tag" "$state"
    echo "ROUTE_RESTORED same_hotspot_ifindex=$before ipv6_disabled=1"
    exit
  fi
  sleep 0.2
  n=$((n+1))
done
echo "ROUTE_NOT_RESTORED"
exit 1
