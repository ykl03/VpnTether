#!/system/bin/sh
# Read-only: show the persisted SoftAp (ordinary hotspot) configuration entry.
set -u
f=/data/misc/apexdata/com.android.wifi/WifiConfigStore.xml
[ -r "$f" ] || { echo 'config not readable'; exit 1; }
echo "--- SoftAp section ---"
sed -n '/<SoftAp>/,/<\/SoftAp>/p' "$f" | head -30
echo "--- any SSID lines mentioning VptProbe ---"
grep -c 'VptProbe' "$f" 2>/dev/null || echo 0