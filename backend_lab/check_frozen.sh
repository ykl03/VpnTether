#!/system/bin/sh
PID=$(pidof com.vpnTether)
echo "app pid=$PID"
echo
echo "=== cgroup membership ==="
cat /proc/$PID/cgroup 2>/dev/null
echo
echo "=== freezer file for this pid ==="
for f in /sys/fs/cgroup/apps/uid_10397/pid_$PID/cgroup.freeze /sys/fs/cgroup/apps/uid_10397/cgroup.freeze /sys/fs/cgroup/uid_10397/cgroup.freeze; do
  if [ -f "$f" ]; then echo "  $f = $(cat $f 2>/dev/null)"; fi
done
echo
echo "=== all uid_10397 cgroup files ==="
find /sys/fs/cgroup -maxdepth 3 -name "*10397*" -o -path "*uid_10397*" -name "cgroup.freeze" 2>/dev/null | head -10
echo
echo "=== worker thread state ==="
for t in /proc/$PID/task/*; do
  n=$(cat $t/comm 2>/dev/null)
  case "$n" in *VpnTether*) echo "  $n state=$(awk '{print $3}' $t/stat 2>/dev/null) wchan=$(cat $t/wchan 2>/dev/null)";; esac
done
echo
echo "=== AMS procstate for our app ==="
dumpsys activity processes 2>/dev/null | grep -B2 -A8 "ProcessRecord.*com.vpnTether" | head -20
echo DONE