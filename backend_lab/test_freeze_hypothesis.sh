#!/system/bin/sh
# Test the hypothesis: vivo counts only a VISIBLE foreground Activity as "alive".
# If true, freezing correlates with Activity visibility, not with foreground-service state.

show() {
  P=$(pidof com.vpnTether)
  if [ -z "$P" ]; then echo "  pid=none"; return; fi
  FZ=$(cat /sys/fs/cgroup/apps/uid_10397/pid_$P/cgroup.freeze 2>/dev/null)
  TOP=$(dumpsys activity activities 2>/dev/null | grep -m1 topResumedActivity | sed 's/.*topResumedActivity=ActivityRecord{[^ ]* [^ ]* \([^ ]*\).*/\1/')
  SVC=$(dumpsys activity services com.vpnTether 2>/dev/null | grep -c "isForeground=true")
  echo "  pid=$P freeze=${FZ:-?} fgService=$SVC top=$TOP"
}

echo "=== A. ShareActivity VISIBLE (app in foreground) ==="
am start -n com.vpnTether/.session.ShareActivity >/dev/null 2>&1
sleep 6
show
echo "  ... wait 20s more while visible"
sleep 20
show

echo
echo "=== B. Send to background, screen still ON ==="
input keyevent KEYCODE_HOME >/dev/null 2>&1
sleep 6
show
echo "  ... wait 20s more"
sleep 20
show

echo
echo "=== C. Start the service explicitly while in background (no visible Activity) ==="
am startservice -n com.vpnTether/.session.SharingService >/dev/null 2>&1
sleep 6
show
echo "  ... wait 20s more"
sleep 20
show

echo
echo "=== D. vivo freezer policy surface ==="
su -c "getprop | grep -i freeze" 2>/dev/null
echo "  --- any vivo freezer config files ---"
su -c "find /data/system /data/vivo -maxdepth 3 -iname '*freez*' 2>/dev/null | head -5"
echo DONE