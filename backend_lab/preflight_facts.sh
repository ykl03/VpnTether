#!/system/bin/sh
# Read-only: pre-flight facts for RuntimeForwarding.capture() on this device.
echo "=== VPN network via connectivity (dumpsys connectivity, VPN lines) ==="
dumpsys connectivity 2>/dev/null | grep -iE "VPN|tun0" | head -20
echo
echo "=== tun0 addresses and routes ==="
ip -4 -o addr show dev tun0 2>&1
echo "-- table tun0 --"
ip -4 route show table tun0 2>&1 | head -10
echo "-- main table default --"
ip -4 route show default 2>&1
echo
echo "=== current tether state ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
echo
echo "=== setup wizard / sysctl forwarding ==="
for i in rmnet_data4 tun0; do
  echo "$i forwarding=$(cat /proc/sys/net/ipv4/conf/$i/forwarding 2>/dev/null)"
done
echo "all.forwarding=$(cat /proc/sys/net/ipv4/conf/all/forwarding 2>/dev/null)"
echo
echo "=== ip rule count for table 18399 / priority 17690,17691 ==="
ip -4 rule show 2>/dev/null | grep -cE "18399|17690|17691"
echo DONE