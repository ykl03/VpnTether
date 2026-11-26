#!/system/bin/sh
set -eu
J=/data/local/tmp/vpntether/session.env
[ -f "$J" ]
ap=$(sed -n 's/^AP=//p' "$J")
vpn=$(sed -n 's/^VPN=//p' "$J")
tag=$(sed -n 's/^TAG=//p' "$J")
sub=$(sed -n 's/^SUBNET=//p' "$J")
up=$(sed -n 's/^UP_ID=//p' "$J")
for i in "$ap" "$vpn"; do printf '%s\n' "$i" | grep -Eq '^[A-Za-z0-9_][A-Za-z0-9_.-]{0,14}$'; done
printf '%s\n' "$tag" | grep -Eq '^vpt4:[a-f0-9]{12}$'
printf '%s\n' "$sub" | grep -Eq '^[0-9.]+/[0-9]+$'
# Derive a source within the currently addressed /24 for a pure route lookup (no packets sent).
source=${sub%0/*}100
[ "$(cat "/proc/sys/net/ipv6/conf/$ap/disable_ipv6")" = 1 ]
iptables -w 2 -C VPT4_G4 -m comment --comment "$tag" -j VPT4_A4
printf 'SESSION %s vpn=%s ap=%s up_id=%s\n' "$tag" "$vpn" "$ap" "$up"
ip -4 route get 1.1.1.1 from "$source" iif "$ap"
ip -4 route get 192.168.1.1 from "$source" iif "$ap"
printf 'FIB_ROWS='; ip -4 route show table 18399 | wc -l
printf 'ACL_ROWS='; iptables -w 2 -S VPT4_A4 | wc -l
printf 'IPV6_GLOBAL='; ip -6 -o addr show dev "$ap" | awk '/scope global/ {n++} END {print n+0}'
