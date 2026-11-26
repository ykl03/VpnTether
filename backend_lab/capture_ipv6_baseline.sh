#!/system/bin/sh
# Read-only baseline capture. No mutation. Safe to run repeatedly.
echo "=== disable_ipv6 / forwarding per interface ==="
for i in all default ap_br_wlan2 wlan2 wlan3 rmnet_data4 tun0; do
  d=$(cat /proc/sys/net/ipv6/conf/$i/disable_ipv6 2>/dev/null)
  f=$(cat /proc/sys/net/ipv6/conf/$i/forwarding 2>/dev/null)
  a=$(cat /proc/sys/net/ipv6/conf/$i/accept_ra 2>/dev/null)
  echo "$i disable_ipv6=${d:-NA} forwarding=${f:-NA} accept_ra=${a:-NA}"
done
echo "=== ap_br_wlan2 ipv6 addresses ==="
ip -6 -o addr show dev ap_br_wlan2 2>&1
echo "=== BPF IPv6 upstream rules ==="
dumpsys tethering | sed -n '/IPv6 Upstream:/,/IPv6 Downstream:/p'
echo "=== BPF IPv4 upstream/downstream rules ==="
dumpsys tethering | sed -n '/IPv4 Upstream:/,/Device map:/p'
echo "=== tether live state ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
echo DONE