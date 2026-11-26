#!/system/bin/sh
# Controlled recovery test on the LIVE split session: remove one tagged VPN-scope
# route and confirm the supervisor restores it without restarting the hotspot.
set -u
J=/data/local/tmp/vpntether/session.env
[ -f "$J" ] || { echo 'no session'; exit 1; }
tag=$(sed -n 's/^TAG=//p' "$J")
ap=$(sed -n 's/^AP=//p' "$J")
idx() { ip -o link show dev "$ap" 2>/dev/null | sed -n 's/^\([0-9]*\):.*/\1/p'; }
before=$(idx)
[ -n "$before" ] || { echo 'no downstream'; exit 1; }
grep -Fxq 'SPLIT=1' "$J" || { echo 'not a split session'; exit 1; }
[ "$(cat "/proc/sys/net/ipv6/conf/$ap/disable_ipv6")" = 1 ] || { echo 'ipv6 not disabled'; exit 1; }

n=$(ip -4 route show table 18399 | wc -l)
echo "  before rows=$n"
ip -4 route show table 18399 match 1.1.1.1 | sed 's/^/  hit: /'

# Remove exactly one route that belongs to us, by its own printed prefix.
victim=$(ip -4 route show table 18399 proto 99 | awk '$1 == "1.0.0.0/8" {print $1}' | head -1)
[ -n "$victim" ] || { echo 'victim route absent'; exit 1; }
restore() {
  ip -4 route show table 18399 proto 99 | grep -q "^$victim " || \
    ip -4 route add table 18399 "$victim" dev "$(sed -n 's/^VPN=//p' "$J")" proto 99 scope link 2>/dev/null
}
trap restore EXIT
ip -4 route del table 18399 "$victim" proto 99
echo "  removed $victim"
i=0
while [ $i -lt 40 ]; do
  if ip -4 route show table 18399 proto 99 | grep -q "^$victim "; then
    [ "$(idx)" = "$before" ] || { echo 'FAIL: hotspot ifindex changed'; exit 1; }
    [ "$(cat "/proc/sys/net/ipv6/conf/$ap/disable_ipv6")" = 1 ] || { echo 'FAIL: ipv6 re-enabled'; exit 1; }
    [ "$(ip -4 route show table 18399 | wc -l)" = "$n" ] || { echo 'FAIL: row count differs'; exit 1; }
    echo "RECOVERED same_hotspot=$before rows=$n ipv6_disabled=1"
    trap - EXIT
    exit 0
  fi
  i=$((i+1)); sleep 0.25
done
echo 'NOT_RECOVERED'
exit 1