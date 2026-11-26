#!/system/bin/sh
echo "=== live tether state ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'

echo "=== new awk parser result ==="
dumpsys tethering 2>/dev/null | sed -n '/Tether state:/,/Hardware offload:/p' \
  | awk '$2 == "-" && ($3 == "TetheredState" || $3 == "LocalHotspotState") && $4 == "-" && $5 == "lastError" && $7 == "0" { print $1 }'
echo "  (should print the iface name if a hotspot is live)"

echo "=== ifindex helper ==="
IP=$(dumpsys tethering 2>/dev/null | sed -n '/Tether state:/,/Hardware offload:/p' | awk '$2 == "-" && ($3 == "TetheredState" || $3 == "LocalHotspotState") && $7 == "0" { print $1 }')
echo "  iface=${IP:-none}"
[ -n "$IP" ] && ip -o link show dev "$IP" 2>/dev/null | sed -n 's/^\([0-9][0-9]*\): .*/\1/p' | head -1

echo "=== mask helper ==="
ADDR=$(ip -4 -o addr show dev wlan2 2>/dev/null | awk '{print $4}' | head -1)
echo "  addr=${ADDR:-none}"
[ -n "$ADDR" ] && echo "  mask=$(echo "${ADDR%/*}" | awk -F. -v p="${ADDR#*/}" '{ printf "%s.%s.%s.0/%s", $1, $2, $3, p }')"
echo DONE