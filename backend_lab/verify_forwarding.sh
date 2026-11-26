#!/system/bin/sh
AP=wlan2
echo "=== route lookup as a downstream client would see it ==="
# iif on the bridge selects the AP policy; simulate a client packet arriving there.
ip -4 route get 1.1.1.1 from 10.38.4.100 iif "$AP" 2>&1 | sed 's/^/  main: /'
echo
echo "=== the private table the policy points at ==="
ip -4 rule show | grep -E '^17690|^17691' | sed 's/^/  /'
ip -4 route show table 18399 | sed 's/^/  tbl : /'
echo
echo "=== does the tunnel actually carry traffic? (local ping through it) ==="
timeout 3 ping -c 1 -W 2 -I "$AP" 10.38.4.223 >/dev/null 2>&1 && echo "  AP gateway reachable" || echo "  AP gateway unreachable (expected without client)"
echo
echo "=== VPN uplink sanity ==="
ip -4 -o addr show dev tun0 2>/dev/null | sed 's/^/  /'
echo
echo "=== is forwarding enabled where it must be ==="
for i in all "$AP" tun0; do
  v=$(cat /proc/sys/net/ipv4/conf/$i/forwarding 2>/dev/null)
  echo "  $i forwarding=${v:-NA}"
done
echo DONE