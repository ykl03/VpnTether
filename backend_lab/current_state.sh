#!/system/bin/sh
echo "=== current UI text ==="
uiautomator dump /data/local/tmp/cur.xml >/dev/null 2>&1
cat /data/local/tmp/cur.xml 2>/dev/null | tr '>' '>\n' | grep -oE 'text="[^"]*"' | grep -v 'text=""' | head -20
rm -f /data/local/tmp/cur.xml
echo
echo "=== full transition log ==="
logcat -d 2>/dev/null | grep -iE "VpnTetherSession|VpnTetherBridge" | tail -30
echo
echo "=== hotspot just now ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
echo
echo "=== ipv6 flag on ap bridge ==="
cat /proc/sys/net/ipv6/conf/ap_br_wlan2/disable_ipv6 2>/dev/null || echo "iface gone"
echo
echo "=== ipv6 addrs on ap bridge ==="
ip -6 -o addr show dev ap_br_wlan2 2>/dev/null || echo "none"
echo DONE