#!/system/bin/sh
echo "=== the exact hosts_up sed used in arm.sh ==="
LINE='    wlan2 - LocalHotspotState - lastError = 0'

echo "--- with \\| (GNU extension, may not work in toybox) ---"
printf '%s\n' "$LINE" | sed -n 's/^ *\([A-Za-z0-9_.-][A-Za-z0-9_.-]*\) - \(TetheredState\|LocalHotspotState\) - lastError = 0.*/\1/p'
echo "  rc=$?"

echo "--- with -E and plain alternation ---"
printf '%s\n' "$LINE" | sed -nE 's/^ *([A-Za-z0-9_.-]+) - (TetheredState|LocalHotspotState) - lastError = 0.*/\1/p'
echo "  rc=$?"

echo "--- with two separate -e expressions ---"
printf '%s\n' "$LINE" | sed -n -e 's/^ *\([A-Za-z0-9_.-]*\) - TetheredState - lastError = 0.*/\1/p' -e 's/^ *\([A-Za-z0-9_.-]*\) - LocalHotspotState - lastError = 0.*/\1/p'
echo "  rc=$?"

echo "--- with awk ---"
printf '%s\n' "$LINE" | awk '/ - (TetheredState|LocalHotspotState) - lastError = 0/ {print $1}'
echo "  rc=$?"

echo
echo "=== whole-dump test against the real device output ==="
echo "--- current arm.sh style ---"
dumpsys tethering 2>/dev/null | sed -n '/Tether state:/,/Hardware offload:/p' | sed -n 's/^ *\([A-Za-z0-9_.-][A-Za-z0-9_.-]*\) - \(TetheredState\|LocalHotspotState\) - lastError = 0.*/\1/p'
echo "  (empty above = the arm.sh bug)"
echo "--- awk style ---"
dumpsys tethering 2>/dev/null | sed -n '/Tether state:/,/Hardware offload:/p' | awk '$2=="-" && $3=="LocalHotspotState" && $5=="0" {print $1}'
echo DONE