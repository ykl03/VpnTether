#!/system/bin/sh
# Read-only: identify the system hotspot Quick Settings tile implementation.
set -u
p=$(pm path com.android.systemui 2>/dev/null | head -1)
p=${p#package:}
echo "systemui=$p"
[ -n "$p" ] || exit 1
echo "--- classes mentioning hotspot ---"
for d in $(unzip -Z1 "$p" 2>/dev/null | grep -E '^classes[0-9]*\.dex$'); do
  unzip -p "$p" "$d" 2>/dev/null | strings | grep -oE 'Lcom/android/systemui/qs/tiles/[A-Za-z]*[Hh]otspot[A-Za-z]*;' || true
done | sort -u | head -10
echo "--- tether entry points referenced ---"
for d in $(unzip -Z1 "$p" 2>/dev/null | grep -E '^classes[0-9]*\.dex$'); do
  unzip -p "$p" "$d" 2>/dev/null | strings | grep -oE 'startTethering|stopTethering|TETHERING_WIFI' || true
done | sort -u | head -10
echo "--- vivo qs packages ---"
pm list packages 2>/dev/null | grep -iE 'tile|qs\.' | head -10