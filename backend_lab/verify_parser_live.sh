#!/system/bin/sh
echo "=== start a hotspot to test the parser positively ==="
cmd wifi stop-lohs >/dev/null 2>&1
sleep 2
cmd wifi start-lohs ParserTest wpa2 vptest20261124 >/dev/null 2>&1
sleep 8

echo "=== live tether ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'

echo
echo "=== awk parser (should print iface) ==="
AP=$(dumpsys tethering 2>/dev/null | sed -n '/Tether state:/,/Hardware offload:/p' \
  | awk '$2 == "-" && ($3 == "TetheredState" || $3 == "LocalHotspotState") && $4 == "-" && $5 == "lastError" && $7 == "0" { print $1 }')
echo "  AP=[$AP]"

echo
echo "=== ifindex ==="
[ -n "$AP" ] && echo "  idx=$(ip -o link show dev "$AP" 2>/dev/null | sed -n 's/^\([0-9][0-9]*\): .*/\1/p' | head -1)"

echo
echo "=== mask ==="
ADDR=$(ip -4 -o addr show dev "$AP" 2>/dev/null | awk '{print $4}' | head -1)
echo "  addr=[$ADDR]"
[ -n "$ADDR" ] && echo "  subnet=$(echo "${ADDR%/*}" | awk -F. -v p="${ADDR#*/}" '{ printf "%s.%s.%s.0/%s", $1, $2, $3, p }')"

echo
echo "=== link UP check ==="
[ -n "$AP" ] && ip -o link show dev "$AP" 2>/dev/null | grep -q '<[^>]*UP' && echo "  UP yes" || echo "  UP no"
echo DONE