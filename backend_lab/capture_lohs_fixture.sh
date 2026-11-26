#!/system/bin/sh
# Capture a complete, authentic LocalOnly fixture: hotspot up, downstream IPv6 disabled
# exactly as the module does it. Read-only apart from the flag (restored on exit).
cmd wifi stop-lohs >/dev/null 2>&1
cmd wifi stop-softap >/dev/null 2>&1
sleep 3
cmd wifi start-lohs VTFixture wpa2 VTFixturePass123 >/dev/null 2>&1
sleep 8

AP=""
for d in /sys/class/net/wlan*; do
  [ -e "$d" ] || continue
  n=$(basename "$d")
  if ip -4 -o addr show dev "$n" 2>/dev/null | grep -q inet; then AP=$n; fi
done
[ -z "$AP" ] && { echo "NO_AP"; exit 1; }
echo "AP=$AP" >&2

P=/proc/sys/net/ipv6/conf/$AP/disable_ipv6
ORIG=$(cat $P)
echo 1 > $P
sleep 1

echo "########## DUMPSYS_TETHERING ##########"
dumpsys tethering
echo "########## IP6_ADDR ##########"
ip -6 -o addr show
echo "########## IP4_ADDR ##########"
ip -4 -o addr show
echo "########## FLAG ##########"
cat $P
echo "########## END ##########"

echo "$ORIG" > $P
cmd wifi stop-lohs >/dev/null 2>&1
sleep 3
echo "restored, lohs stopped" >&2