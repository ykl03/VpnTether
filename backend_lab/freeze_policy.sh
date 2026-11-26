#!/system/bin/sh
echo "=== is the service still foreground? ==="
dumpsys activity services com.vpnTether 2>/dev/null | grep -E "isForeground|foregroundId|ServiceRecord" | head -4
echo
echo "=== notification present? ==="
dumpsys notification 2>/dev/null | grep -A2 -i "vpn-sharing" | head -8
echo
echo "=== vivo freeze policy for our uid ==="
echo "  curProcState from AMS:"
dumpsys activity processes 2>/dev/null | grep -A4 "UID u0a397" | head -6
echo
echo "=== can we ask the platform to keep us unfrozen? battery optimization ==="
cmd deviceidle whitelist 2>/dev/null | grep -i vpnTether || echo "  not whitelisted"
dumpsys deviceidle whitelist 2>/dev/null | grep -i vpnTether || true
echo DONE