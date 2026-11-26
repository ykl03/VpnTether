#!/system/bin/sh
# Read-only. Under local-only hotspot: what does the AP actually hand to a client?
echo "=== tether state (which interface is downstream) ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
echo "=== downstream ipv6 addresses, all scopes ==="
for d in /sys/class/net/*; do
  n=$(basename "$d")
  case "$n" in
    wlan2|wlan3|wlan0|wlan1|ap_br_*) ;;
    *) continue ;;
  esac
  out=$(ip -6 -o addr show dev "$n" 2>/dev/null)
  [ -z "$out" ] && continue
  echo "-- $n (disable_ipv6=$(cat /proc/sys/net/ipv6/conf/$n/disable_ipv6 2>/dev/null)) --"
  echo "$out" | sed 's/^/    /'
done
echo "=== ipv6 forwarding + RA behaviour on the AP iface ==="
for n in wlan2 wlan3; do
  echo "$n: forwarding=$(cat /proc/sys/net/ipv6/conf/$n/forwarding 2>/dev/null) accept_ra=$(cat /proc/sys/net/ipv6/conf/$n/accept_ra 2>/dev/null) disable_ipv6=$(cat /proc/sys/net/ipv6/conf/$n/disable_ipv6 2>/dev/null)"
done
echo "=== is a v6 default route present on the AP? ==="
ip -6 route show table all 2>/dev/null | grep -E 'default|wlan2' | head -10
echo "=== dhcp server config for the AP (if any) ==="
dumpsys tethering | grep -i -E 'dhcp|prefix|ra ' | head -15
echo DONE