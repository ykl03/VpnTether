#!/system/bin/sh
# Read-only: look for LSPosed injection evidence for the settings process.
echo "=== settings processes ==="
ps -A | grep -i "android.settings" | sed 's/^/  /'
echo
echo "=== logcat: VpnTether tags ==="
logcat -d -s VpnTether:V VpnTetherBridge:V VpnTetherSession:V 2>/dev/null | tail -30 | sed 's/^/  /'
echo
echo "=== logcat: LSPosed lines mentioning settings or vpn ==="
logcat -d 2>/dev/null | grep -iE "lsposed" | grep -iE "settings|vpn" | tail -20 | sed 's/^/  /'
echo
echo "=== logcat: any vpnTether line from settings uid ==="
logcat -d 2>/dev/null | grep -i "vpntether" | grep -viE "adbd|SurfaceFlinger|WindowManager|ActivityManager|CameraService|BtScan|IOUTILS|artd" | tail -20 | sed 's/^/  /'
echo
echo "=== does settings process have the module dex loaded? ==="
PID=$(pidof com.android.settings | awk '{print $1}')
echo "  settings pid=$PID"
if [ -n "$PID" ]; then
  su -c "cat /proc/$PID/maps 2>/dev/null" | grep -ic "vpnTether" | sed 's/^/  maps entries mentioning vpnTether: /'
  su -c "ls -l /proc/$PID/fd 2>/dev/null" | grep -ic "vpnTether" | sed 's/^/  fds mentioning vpnTether: /'
fi
echo DONE