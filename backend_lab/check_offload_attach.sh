#!/system/bin/sh
# Read-only: while the app-owned local-only hotspot is up, check whether the
# accelerated path is actually attached to the AP (independent of config flags).
AP=""
for d in /sys/class/net/*; do
  n=$(basename "$d")
  case "$n" in ap_br_*|softap*|wlan2) [ -e "$d" ] && AP="$n" ;; esac
done
[ -z "$AP" ] && { echo "NO_AP_INTERFACE"; exit 0; }
echo "AP=$AP"
echo "=== tc filter ingress ==="
tc filter show dev "$AP" ingress 2>&1
echo "rc=$?"
echo "=== tc qdisc ==="
tc qdisc show dev "$AP" 2>&1 | head -5
echo "=== attached BPF via ip link ==="
ip -details link show dev "$AP" 2>/dev/null | grep -iE 'bpf|clsact' | head -5
echo "DONE"
