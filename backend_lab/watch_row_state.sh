#!/system/bin/sh
# Observe what the Settings row would show, over time, across an enable/disable cycle.
# The row's text comes from snapshot(busy,active,message); this prints those inputs plus
# the ground truth from the kernel so a stale UI is distinguishable from a stale session.

show() {
  echo "--- $1 ---"
  echo "  state file : $([ -f /data/local/tmp/vpntether/session.env ] && echo present || echo absent)"
  V4=$(iptables -w 2 -S 2>/dev/null | grep -c 'vpt4:')
  echo "  v4 rules   : $V4"
  echo "  rule17690  : $(ip -4 rule show 2>/dev/null | grep -c '^17690:')"
  P=$(pidof com.vpnTether)
  echo "  app pid    : ${P:-gone} freeze=$(cat /sys/fs/cgroup/apps/uid_10397/pid_$P/cgroup.freeze 2>/dev/null)"
  echo "  svc fg     : $(dumpsys activity services com.vpnTether 2>/dev/null | grep -c 'isForeground=true')"
  echo "  row text   :"
  uiautomator dump /data/local/tmp/row.xml >/dev/null 2>&1
  cat /data/local/tmp/row.xml 2>/dev/null | tr '>' '>\n' \
    | grep -oE 'text="[^"]*" resource-id="com.android.settings:id/summary"' | head -1 | sed 's/^/    /'
  rm -f /data/local/tmp/row.xml
}

show "initial"
echo
echo "=== tap switch ==="
am start -n com.android.settings/.Settings\$VivoTetherSettingsActivity >/dev/null 2>&1
sleep 5
show "after opening settings"
echo
input tap 1228 874
for i in 1 2 3 4 5 6; do
  sleep 10
  show "t+$((i*10))s after tap"
done
echo DONE