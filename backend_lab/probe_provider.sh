#!/system/bin/sh
# What does the provider actually return right now? Call it as Settings' uid would.
# content command runs as shell; Settings' uid is different, so this can only prove denial works.
# Instead, read what the app itself last published, via logs and the state file.
echo "=== state file (ground truth for armed) ==="
cat /data/local/tmp/vpntether/session.env 2>/dev/null || echo "  absent"

echo
echo "=== is the app process alive / frozen? ==="
P=$(pidof com.vpnTether)
echo "  pid=${P:-gone} freeze=$(cat /sys/fs/cgroup/apps/uid_10397/pid_$P/cgroup.freeze 2>/dev/null)"

echo
echo "=== service running? ==="
dumpsys activity services com.vpnTether 2>/dev/null | grep -E "ServiceRecord|isForeground" | head -3

echo
echo "=== recent publish activity in log ==="
logcat -d 2>/dev/null | grep -iE "VpnTetherSession|VpnTetherBridge" | tail -8

echo
echo "=== content observer registrations held by settings ==="
dumpsys content 2>/dev/null | grep -i -A2 "com.vpnTether.session" | head -12

echo
echo "=== row text now ==="
uiautomator dump /data/local/tmp/r.xml >/dev/null 2>&1
cat /data/local/tmp/r.xml 2>/dev/null | tr '>' '>\n' | grep -oE 'text="[^"]*" resource-id="com.android.settings:id/summary"' | head -2
rm -f /data/local/tmp/r.xml
echo DONE