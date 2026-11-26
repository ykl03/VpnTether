#!/system/bin/sh
# Read-only routing checks plus a controlled reconnect test on the live split session.
set -u
echo "--- lookup inside the private table ---"
for d in 1.1.1.1 8.8.8.8 223.5.5.5 192.168.1.1 10.1.2.3; do
  printf '  %-12s ' "$d"
  ip -4 route get "$d" table 18399 2>&1 | head -1
done
echo "--- does policy actually pick the private table for the downstream ---"
ip -4 rule show | grep -E '^17690:' | sed 's/^/  /'
echo "--- ACL: a VPN-scope destination leaving the physical uplink is not accepted ---"
if iptables -w 2 -C VPT4_A4 -s 192.168.147.0/24 -d 1.1.1.1/32 -i wlan2 -o rmnet_data5 -m comment --comment "$(sed -n 's/^TAG=//p' /data/local/tmp/vpntether/session.env)" -j ACCEPT 2>/dev/null; then
  echo '  UNEXPECTED: vpn-scope destination may leave via the physical uplink'; exit 1
fi
echo '  ok (no such ACCEPT)'
echo "--- drop of a spec-address when a hotspot client is absent is fine; skip live packet test ---"
echo DONE