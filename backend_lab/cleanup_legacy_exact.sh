#!/system/bin/sh
# Single-purpose cleanup of the known old manual probe on the phone.
# Never run if the personal hotspot is active; never delete by priority alone.
set -eu
AP=ap_br_wlan2
TUN=tun0
SUB=10.154.55.0/24
GW=10.154.55.206
DNS=172.19.0.2
TBL=18390
dumpsys tethering | sed -n '/^  Tether state:/,/^  Hardware offload:/p' | grep -E ' - (LocalHotspotState|TetheredState) - lastError' && { echo 'Active tethering: abort cleanup'; exit 1; }
# Required exact selectors. [detached] is inserted by iproute2 on a removed iface.
RULES=$(ip -4 rule show)
printf '%s\n' "$RULES" | grep -Eq '^17700:[[:space:]]+from all iif ap_br_wlan2( \[detached\])? lookup 18390[[:space:]]*$' || { echo 'Unknown lookup policy: abort';exit 1; }
printf '%s\n' "$RULES" | grep -Eq '^17800:[[:space:]]+from all iif ap_br_wlan2( \[detached\])? unreachable[[:space:]]*$' || { echo 'Unknown terminal policy: abort';exit 1; }
ROUTES=$(ip -4 route show table $TBL)
[ "$(printf '%s' "$ROUTES" | sed 's/[[:space:]]*$//')" = 'default dev tun0 scope link' ] || { echo 'Private route changed: abort';exit 1; }
# Check all rules before removing any; don't touch other users' rules.
iptables -w 2 -C FORWARD -i "$AP" -o "$TUN" -s "$SUB" -j ACCEPT
iptables -w 2 -C FORWARD -i "$TUN" -o "$AP" -d "$SUB" -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
iptables -w 2 -t nat -C POSTROUTING -s "$SUB" -o "$TUN" -j MASQUERADE
for P in tcp udp; do
  iptables -w 2 -t nat -C PREROUTING -i "$AP" -s "$SUB" -d "$GW" -p "$P" --dport 53 -j DNAT --to-destination "$DNS"
done
ip6tables -w 2 -C FORWARD -i "$AP" -j DROP
ip6tables -w 2 -C FORWARD -o "$AP" -j DROP
ip6tables -w 2 -C INPUT -i "$AP" -j DROP
# First remove only the source route, preserving terminal until no forwarding path remains.
ip -4 rule del priority 17700 iif "$AP" lookup "$TBL"
iptables -w 2 -D FORWARD -i "$AP" -o "$TUN" -s "$SUB" -j ACCEPT
iptables -w 2 -D FORWARD -i "$TUN" -o "$AP" -d "$SUB" -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
for P in tcp udp; do
  iptables -w 2 -t nat -D PREROUTING -i "$AP" -s "$SUB" -d "$GW" -p "$P" --dport 53 -j DNAT --to-destination "$DNS"
done
iptables -w 2 -t nat -D POSTROUTING -s "$SUB" -o "$TUN" -j MASQUERADE
ip -4 route del table "$TBL" default dev "$TUN"
ip6tables -w 2 -D FORWARD -i "$AP" -j DROP
ip6tables -w 2 -D FORWARD -o "$AP" -j DROP
ip6tables -w 2 -D INPUT -i "$AP" -j DROP
ip -4 rule del priority 17800 iif "$AP" unreachable
# Absence is asserted, not assumed.
if ip -4 rule show | grep -Eq '^(17700|17800):'; then echo 'Residual manual policy';exit 1;fi
[ -z "$(ip -4 route show table "$TBL")" ] || { echo 'Residual private route';exit 1; }
ip6tables -w 2 -C INPUT -i "$AP" -j DROP 2>/dev/null && { echo 'Residual IPv6 input rule';exit 1; }
echo 'PASS: exact manual probe removed; Android rules untouched'
