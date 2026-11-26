#!/system/bin/sh
echo "=== arm.sh still running? ==="
ps -A -o PID,PPID,SID,ETIME,NAME,ARGS 2>/dev/null | grep -E "arm\.sh|sleep" | grep -v grep

echo
echo "=== current tether ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'

echo
echo "=== hosts_up would return: ==="
dumpsys tethering 2>/dev/null | sed -n '/Tether state:/,/Hardware offload:/p' | sed -n 's/^ *\([A-Za-z0-9_.-][A-Za-z0-9_.-]*\) - \(TetheredState\|LocalHotspotState\) - lastError = 0.*/\1/p'

echo
echo "=== wlan2 link state ==="
ip -o link show dev wlan2 2>&1
ip -4 -o addr show dev wlan2 2>&1

echo
echo "=== does the wait loop condition hold? ==="
echo "  hosts_up non-empty? -> if yes the loop should have returned"

echo
echo "=== arm.out full ==="
cat /data/local/tmp/vpntether/arm.out 2>/dev/null

echo
echo "=== recent wifi/softap log ==="
logcat -d 2>/dev/null | grep -iE "startLohs|start-lohs|SoftApState|Lohs" | tail -10
echo DONE