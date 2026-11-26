#!/system/bin/sh
# Read-only: does the BPF IPv6 upstream rule survive on a LOCAL-ONLY hotspot,
# where no global upstream is assigned? This is the decisive check for whether
# the accelerated path can form a usable upstream in local-only mode.
echo "=== live tether state ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
echo "=== full BPF forwarding rules ==="
dumpsys tethering | sed -n '/Forwarding rules:/,/Device map:/p'
echo "=== upstream interface(s) actually assigned ==="
dumpsys tethering | grep -E 'Current upstream interface\(s\)|Upstream wanted'
echo "=== IPv6 addrs on every ap_br interface ==="
for d in /sys/class/net/ap_br_*; do
  n=$(basename "$d")
  echo "-- $n --"
  ip -6 -o addr show dev "$n" 2>&1
done
echo DONE