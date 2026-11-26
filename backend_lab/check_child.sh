#!/system/bin/sh
echo "=== is arm.sh still running? ==="
ps -A -o PID,PPID,ETIME,NAME,ARGS 2>/dev/null | grep -E "arm\.sh|retire\.sh" | grep -v grep

echo
echo "=== any su children under our app? ==="
APP=$(pidof com.vpnTether)
echo "  app pid=$APP"
for p in /proc/[0-9]*; do
  pid=${p#/proc/}
  ppid=$(awk '{print $4}' $p/stat 2>/dev/null)
  if [ "$ppid" = "$APP" ]; then
    echo "  child $pid: $(cat $p/comm 2>/dev/null) args=$(tr '\0' ' ' < $p/cmdline 2>/dev/null)"
  fi
done

echo
echo "=== recent su / ksud activity ==="
logcat -d 2>/dev/null | grep -iE "ksud|su: |superuser|grant" | tail -10

echo
echo "=== did hotspap.b64 get consumed (deleted by script on success)? ==="
ls -la /data/local/tmp/vpntether/ 2>/dev/null

echo
echo "=== what does the hotspot look like now ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'

echo
echo "=== the staged arm.sh: show STEP echoes it would have printed ==="
grep -n "echo STEP" /data/local/tmp/vpntether/arm.sh 2>/dev/null
echo DONE