#!/system/bin/sh
echo "=== everything VpnTether logged recently (no tag filter) ==="
logcat -d 2>/dev/null | grep -i "vpntether" | grep -viE "adbd|_V_Vivo|FWKNETX|AppsFilter|AppWidget|libprocessgroup|InputMethod|artd|am_uid|SurfaceFlinger|WindowManager|ActivityManager|CameraService|BtScan|IOUTILS" | tail -40
echo
echo "=== process still there? ==="
ps -A -o PID,ETIME,NAME | grep -E "com.vpnTether|PID"
echo
echo "=== service record ==="
dumpsys activity services com.vpnTether 2>/dev/null | sed -n '1,25p'
echo
echo "=== anr dir newest ==="
ls -lt /data/anr/ 2>/dev/null | head -6
echo DONE