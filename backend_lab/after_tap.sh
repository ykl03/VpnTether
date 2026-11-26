#!/system/bin/sh
echo "=== VpnTether tags ==="
logcat -d 2>/dev/null | grep -iE "VpnTetherSession|VpnTetherBridge|VpnTetherFwd" | tail -20
echo
echo "=== transition failures ==="
logcat -d 2>/dev/null | grep -i "Transition failed" | tail -5
echo
echo "=== service state ==="
dumpsys activity services com.vpnTether 2>/dev/null | grep -E "ServiceRecord|app=|isForeground|foregroundId" | head -8
echo
echo "=== tether ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
echo
echo "=== rules present? ==="
echo -n "  VPT4 chains: "; iptables -w 2 -S 2>/dev/null | grep -c VPT4
echo -n "  vpt4 comments: "; iptables -w 2 -S 2>/dev/null | grep -c "vpt4:"
echo -n "  ip rules: "; ip -4 rule show 2>/dev/null | grep -cE "17690|17691"
echo -n "  table18399: "; ip -4 route show table 18399 2>/dev/null | wc -l
echo DONE