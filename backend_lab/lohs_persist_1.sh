#!/system/bin/sh
# Does a root-invoked LocalOnly hotspot survive the invoking shell exiting?
# If it does, the whole session can live outside the app process, which vivo freezes.
echo "=== before ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'

echo "=== start lohs from root shell, then let this shell exit ==="
cmd wifi start-lohs VTOwned wpa2 VTOwnedPass123 2>&1 | head -3
sleep 8

echo "=== right after start ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
ip -4 -o addr show 2>/dev/null | grep -E "ap_br_|wlan2|wlan3"
echo DONE_PHASE1