#!/system/bin/sh
echo "=== VPN interfaces ==="
ip -4 -o addr show 2>/dev/null | grep -E "tun[0-9]|rmnet|wlan"
echo
echo "=== VpnTether logs (all tags) ==="
logcat -d 2>/dev/null | grep -iE "VpnTether" | grep -viE "adbd|_V_Vivo|FWKNETX|AppsFilter|AppWidget|libprocessgroup|InputMethod|artd|am_uid|SurfaceFlinger|WindowManager|ActivityManager|CameraService|BtScan|IOUTILS" | tail -20
echo
echo "=== wake lock held by us? ==="
dumpsys power 2>/dev/null | grep -iE "VpnTether|Wake Locks" -A2 | head -12
echo
echo "=== service state ==="
dumpsys activity services com.vpnTether 2>/dev/null | grep -E "ServiceRecord|isForeground" | head -3
echo
echo "=== current row summary ==="
uiautomator dump /data/local/tmp/w.xml >/dev/null 2>&1
cat /data/local/tmp/w.xml 2>/dev/null | tr '>' '>\n' | grep -oE 'text="[^"]*"' | grep -viE 'text=""' | head -8
rm -f /data/local/tmp/w.xml
echo DONE