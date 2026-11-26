#!/system/bin/sh
echo "=== cgroup.freeze files and permissions ==="
ls -l /sys/fs/cgroup/apps/uid_10397/cgroup.freeze 2>/dev/null
P=$(pidof com.vpnTether)
[ -n "$P" ] && ls -l /sys/fs/cgroup/apps/uid_10397/pid_$P/cgroup.freeze 2>/dev/null
echo "  uid-level value  = $(cat /sys/fs/cgroup/apps/uid_10397/cgroup.freeze 2>/dev/null)"
[ -n "$P" ] && echo "  pid-level value  = $(cat /sys/fs/cgroup/apps/uid_10397/pid_$P/cgroup.freeze 2>/dev/null)"
echo
echo "=== who decides the freeze: logcat lines mentioning freeze ==="
logcat -d 2>/dev/null | grep -iE "freez" | grep -viE "VpnTetherSession" | tail -15
echo
echo "=== deviceidle whitelist contains ours? ==="
dumpsys deviceidle whitelist 2>/dev/null | grep -i vpnTether || echo "  NOT whitelisted"
echo
echo "=== vivo packages that manage background/freeze ==="
pm list packages 2>/dev/null | grep -iE "vivo.*(power|battery|bg|abnormal|clean)|com.vivo.abe|com.bbk" | head -10
echo
echo "=== try writing uid-level freeze as root ==="
echo 0 > /sys/fs/cgroup/apps/uid_10397/cgroup.freeze 2>&1 && echo "  wrote 0 OK" || echo "  write DENIED"
echo "  now = $(cat /sys/fs/cgroup/apps/uid_10397/cgroup.freeze 2>/dev/null)"
echo DONE