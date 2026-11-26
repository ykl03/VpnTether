#!/system/bin/sh
# Restore device to the state the user had: no test hotspot left running.
echo "=== state before cleanup ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
cmd wifi stop-lohs >/dev/null 2>&1
cmd wifi stop-softap >/dev/null 2>&1
sleep 4
echo "=== state after cleanup ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
echo "=== wlan2 ipv6 flag (must be 0 = platform default) ==="
cat /proc/sys/net/ipv6/conf/wlan2/disable_ipv6 2>/dev/null || echo "iface gone"
echo "=== remove temp scripts ==="
rm -f /data/local/tmp/vt_*.sh
ls /data/local/tmp/ 2>/dev/null | grep -c vt_ || true
echo CLEANED