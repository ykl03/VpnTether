#!/system/bin/sh
echo "=== current tether ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'

echo "=== stop test hotspot ==="
cmd wifi stop-lohs >/dev/null 2>&1
cmd wifi stop-softap >/dev/null 2>&1
sleep 4
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'

echo "=== can start-lohs work WITHOUT explicit params (use saved config)? ==="
cmd wifi start-lohs 2>&1 | head -4
sleep 6
echo "  tether after bare start:"
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
echo "  iface addr:"
ip -4 -o addr show 2>/dev/null | grep -E "ap_br_|wlan2"

echo "=== stop again ==="
cmd wifi stop-lohs >/dev/null 2>&1
sleep 3
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
echo DONE