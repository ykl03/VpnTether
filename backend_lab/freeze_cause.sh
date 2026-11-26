#!/system/bin/sh
echo "=== VpsnhFreezeController: what does it do to us? ==="
logcat -d 2>/dev/null | grep -iE "VpsnhFreezeController" | grep -iE "10397" | tail -10
echo
echo "=== FreezeResourceManager decisions for our uid ==="
logcat -d 2>/dev/null | grep -iE "freez" | grep -iE "10397|vpnTether" | tail -10
echo
echo "=== is there a vivo 'unfreeze' whitelist we can add to? ==="
ls -l /data/system/*.xml 2>/dev/null | grep -iE "freez|power|abe" | head
find /data/system /data/vendor -maxdepth 2 -iname "*freez*" 2>/dev/null | head
echo
echo "=== vivo powerkeeper / devicepower config db? ==="
find /data -maxdepth 4 -iname "*powerkeeper*" -o -maxdepth 4 -iname "*devicepower*" 2>/dev/null | head -5
echo
echo "=== does setting our procstate to a service-visible state help? check current ==="
dumpsys activity processes 2>/dev/null | grep -A2 "UID u0a397" | head -4
echo DONE