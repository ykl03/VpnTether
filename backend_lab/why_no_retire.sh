#!/system/bin/sh
echo "=== state dir ==="
ls -la /data/local/tmp/vpntether/ 2>/dev/null || echo "  MISSING"

echo
echo "=== session.env content ==="
cat /data/local/tmp/vpntether/session.env 2>/dev/null || echo "  none"

echo
echo "=== app logs ==="
logcat -d 2>/dev/null | grep -iE "VpnTetherSession" | tail -12

echo
echo "=== service state ==="
dumpsys activity services com.vpnTether 2>/dev/null | grep -E "ServiceRecord|isForeground" | head -3

echo
echo "=== current ui ==="
uiautomator dump /data/local/tmp/u.xml >/dev/null 2>&1
cat /data/local/tmp/u.xml 2>/dev/null | tr '>' '>\n' | grep -oE 'text="[^"]*"' | grep -v 'text=""' | head -8
rm -f /data/local/tmp/u.xml

echo
echo "=== rules still installed? ==="
iptables -w 2 -S 2>/dev/null | grep -c 'vpt4:'
ip6tables -w 2 -S 2>/dev/null | grep -c 'vpt4:'
ip -4 rule show 2>/dev/null | grep -cE '17690|17691'

echo
echo "=== tether ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
echo DONE