#!/system/bin/sh
# Can we exempt the app from vivo's freezer?
echo "=== 1. baseline freeze ==="
P=$(pidof com.vpnTether)
echo "  pid=$P freeze=$(cat /sys/fs/cgroup/apps/uid_10397/pid_$P/cgroup.freeze 2>/dev/null)"
echo
echo "=== 2. try deviceidle whitelist ==="
cmd deviceidle whitelist +com.vpnTether 2>&1
dumpsys deviceidle whitelist 2>/dev/null | grep -i vpnTether || echo "  still not whitelisted"
echo
echo "=== 3. is there a vivo 'background run' allow list we can see? ==="
ls /data/system/users/0/ 2>/dev/null | grep -iE "vivo|power|freez|abe" | head
echo
echo "=== 4. what property gates the freezer? ==="
getprop 2>/dev/null | grep -iE "persist.vivo.*(freez|power|bg)" | head -10
echo
echo "=== 5. is freezer enabled at all ==="
getprop persist.vivo.freezer.enable 2>/dev/null
getprop ro.vivo.freezer 2>/dev/null
cat /proc/sys/vm/../ 2>/dev/null | head -0
echo DONE