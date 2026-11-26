#!/system/bin/sh
echo "=== state dir contents ==="
ls -la /data/local/tmp/vpntether/ 2>/dev/null || echo "  NO STATE DIR"

echo "=== session.env ==="
cat /data/local/tmp/vpntether/session.env 2>/dev/null || echo "  none"

echo "=== arm.sh head (was it staged?) ==="
head -5 /data/local/tmp/vpntether/arm.sh 2>/dev/null || echo "  no arm.sh"

echo "=== recent VpnTether logs ==="
logcat -d 2>/dev/null | grep -iE "VpnTether" | grep -viE "adbd|_V_Vivo|FWKNETX|AppsFilter|AppWidget|libprocessgroup|InputMethod|artd|am_uid|SurfaceFlinger|WindowManager|ActivityManager|CameraService|BtScan|IOUTILS|LSPosed" | tail -20

echo "=== any VPTFAIL in logs ==="
logcat -d 2>/dev/null | grep -i "VPTFAIL" | tail -5

echo "=== app state ==="
P=$(pidof com.vpnTether)
echo "  pid=$P freeze=$(cat /sys/fs/cgroup/apps/uid_10397/pid_$P/cgroup.freeze 2>/dev/null)"

echo "=== service ==="
dumpsys activity services com.vpnTether 2>/dev/null | grep -E "ServiceRecord|isForeground" | head -3

echo "=== current ui summary ==="
uiautomator dump /data/local/tmp/u.xml >/dev/null 2>&1
cat /data/local/tmp/u.xml 2>/dev/null | tr '>' '>\n' | grep -oE 'text="[^"]*"' | grep -v 'text=""' | head -10
rm -f /data/local/tmp/u.xml
echo DONE