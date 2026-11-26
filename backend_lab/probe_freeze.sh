#!/system/bin/sh
# When does vivo freeze the app, and does a walk stay unfrozen?
P=$(pidof com.vpnTether)
if [ -z "$P" ]; then echo "NOT_RUNNING"; exit 0; fi
F=/sys/fs/cgroup/apps/uid_10397/pid_$P/cgroup.freeze
echo "pid=$P freeze=$(cat $F 2>/dev/null)"
TOP=$(dumpsys activity activities 2>/dev/null | grep -m1 topResumedActivity)
echo "top=$TOP"
echo DONE