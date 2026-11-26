#!/system/bin/sh
# Targeted, reversible experiment: disable IPv6 ONLY on the downstream AP bridge.
# Per-interface sysctl, not a global forwarding change. Restores on exit and on
# SIGINT/SIGTERM. Never touches rmnet/tun/wlan2/wlan3 uplink configuration.
AP=ap_br_wlan2
BASE=/proc/sys/net/ipv6/conf/$AP
ORIG_DISABLE=$(cat $BASE/disable_ipv6)
echo "ORIGINAL disable_ipv6=$ORIG_DISABLE"

restore() {
  echo "$ORIG_DISABLE" > $BASE/disable_ipv6 2>/dev/null
  echo "RESTORED disable_ipv6=$(cat $BASE/disable_ipv6)"
}
trap 'restore; exit 0' INT TERM EXIT

echo "=== setting disable_ipv6=1 on $AP ==="
echo 1 > $BASE/disable_ipv6 || { echo "WRITE FAILED"; exit 1; }
sleep 1
echo "now disable_ipv6=$(cat $BASE/disable_ipv6)"

echo "=== ipv6 addresses on $AP after disabling ==="
ip -6 -o addr show dev $AP 2>&1
echo "(empty above means the global /64 prefix is gone)"

echo "=== BPF IPv6 upstream rules after disabling ==="
dumpsys tethering | sed -n '/IPv6 Upstream:/,/IPv4 Upstream:/p'

echo "=== BPF IPv4 rules after disabling ==="
dumpsys tethering | sed -n '/IPv4 Upstream:/,/Device map:/p'

echo "=== tether live state after disabling ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'

echo "=== tc ingress filters still attached? ==="
tc filter show dev $AP ingress 2>&1 | head -6

echo "=== other interfaces unaffected? ==="
for i in rmnet_data4 tun0 wlan2 wlan3; do
  echo "$i disable_ipv6=$(cat /proc/sys/net/ipv6/conf/$i/disable_ipv6)"
done

echo DONE_EXPERIMENT