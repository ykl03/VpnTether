#!/system/bin/sh
echo "=== full VpnTether session log ==="
logcat -d 2>/dev/null | grep -iE "VpnTetherSession|VpnTetherBridge" | tail -25
echo
echo "=== hotspot + wifi state ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
echo
echo "=== softap state ==="
cmd wifi status 2>/dev/null | grep -iE "softap|ap |hotspot" | head -5
echo
echo "=== is a local-only reservation held? ==="
dumpsys wifi 2>/dev/null | grep -iE "LocalOnlyHotspot|localOnly" | head -8
echo DONE