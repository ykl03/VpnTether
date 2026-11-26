#!/system/bin/sh
echo "=== VPN interfaces (any tun/ppp/utun, not a fixed name) ==="
ip -4 -o addr show 2>/dev/null | grep -vE "lo |rmnet|wlan"
echo
echo "=== all links up ==="
ip -o link show up 2>/dev/null | awk -F': ' '{print "  "$2}' | head -20
echo
echo "=== VpnNetworkProvider (generic VPN transports) ==="
dumpsys connectivity 2>/dev/null | grep -E "VpnNetworkProvider|VPN CONNECTED|TRANSPORT_VPN" | head -10
echo
echo "=== tether ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
echo
echo "=== installed version ==="
dumpsys package com.vpnTether | grep -E "versionName" | head -1
echo DONE