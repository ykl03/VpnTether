#!/system/bin/sh
# Does start-lohs accept an arbitrary SSID/passphrase without disturbing the saved
# user configuration? Check the result before/after.
echo "=== saved user config (authoritative) ==="
su -c "cat /data/misc/apexdata/com.android.wifi/VivoSoftApConfigCache.xml" 2>/dev/null | grep -E "WifiSsid|Passphrase"

echo
echo "=== start lohs with a neutral credential pair ==="
cmd wifi stop-lohs >/dev/null 2>&1
cmd wifi stop-softap >/dev/null 2>&1
sleep 3
cmd wifi start-lohs VpnTetherShare wpa2 vpshare20261124 2>&1 | head -3
sleep 8

echo
echo "=== resulting tether state ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
echo "=== downstream addr ==="
ip -4 -o addr show 2>/dev/null | grep -E "ap_br_|wlan2|wlan3"

echo
echo "=== did the saved user config change? ==="
su -c "cat /data/misc/apexdata/com.android.wifi/VivoSoftApConfigCache.xml" 2>/dev/null | grep -E "WifiSsid|Passphrase"
echo DONE