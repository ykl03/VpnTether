#!/system/bin/sh
echo "=== screen state ==="
dumpsys power 2>/dev/null | grep -E "mWakefulness=|Display Power" | head -3
echo
echo "=== app freeze state ==="
P=$(pidof com.vpnTether)
echo "pid=$P"
[ -n "$P" ] && cat /sys/fs/cgroup/apps/uid_10397/pid_$P/cgroup.freeze 2>/dev/null
echo
echo "=== wake lock detail ==="
dumpsys power 2>/dev/null | grep -i "VpnTether:sharing" | head -3
echo
echo "=== transition logs ==="
logcat -d 2>/dev/null | grep -iE "VpnTetherSession|VpnTetherBridge" | tail -12
echo
echo "=== hotspot now ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
echo DONE