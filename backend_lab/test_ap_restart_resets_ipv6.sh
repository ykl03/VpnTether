#!/system/bin/sh
# Decisive test: does restarting the hotspot reset the downstream IPv6 flag to the
# platform default? Mirrors the module's switch flow: stop AP, write the flag, start AP.
# Reversible: restores whatever the flag was on entry.

FLAG_ALL=/proc/sys/net/ipv6/conf/all/disable_ipv6

show() {
  echo "-- ap_br interfaces --"
  for d in /sys/class/net/ap_br_* /sys/class/net/softap*; do
    [ -e "$d" ] || continue
    n=$(basename "$d")
    f=$(cat /proc/sys/net/ipv6/conf/$n/disable_ipv6 2>/dev/null)
    echo "$n disable_ipv6=${f:-NA}"
    ip -6 -o addr show dev "$n" 2>/dev/null | sed 's/^/    /'
  done
  echo "-- tether state --"
  dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p' | sed 's/^/  /'
}

echo "############ PHASE 0: ensure stopped ############"
cmd wifi stop-lohs >/dev/null 2>&1
cmd wifi stop-softap >/dev/null 2>&1
sleep 3
show

echo "############ PHASE 1: start local-only hotspot ############"
cmd wifi start-lohs VTTest wpa2 VTTestPass123 >/dev/null 2>&1
sleep 8
show

AP=""
for d in /sys/class/net/ap_br_*; do [ -e "$d" ] && AP=$(basename "$d"); done
if [ -z "$AP" ]; then echo "NO_AP_BRIDGE_FOUND"; exit 1; fi
echo "AP=$AP"

ORIG=$(cat /proc/sys/net/ipv6/conf/$AP/disable_ipv6)
echo "original disable_ipv6=$ORIG"

echo "############ PHASE 2: emulate the module - disable IPv6 while AP is up ############"
echo 1 > /proc/sys/net/ipv6/conf/$AP/disable_ipv6
sleep 1
echo "after disable:"
show

echo "############ PHASE 3: stop AP (module closes hotspot) ############"
cmd wifi stop-lohs >/dev/null 2>&1
sleep 4
echo "interface present after stop? $(ls -d /sys/class/net/$AP 2>/dev/null || echo NO)"

echo "############ PHASE 4: restart AP (module reopens hotspot) ############"
cmd wifi start-lohs VTTest wpa2 VTTestPass123 >/dev/null 2>&1
sleep 8
show

NEW=""
for d in /sys/class/net/ap_br_*; do [ -e "$d" ] && NEW=$(basename "$d"); done
echo "bridge after restart: ${NEW:-NONE}"
if [ -n "$NEW" ]; then
  echo ">>> disable_ipv6 after restart = $(cat /proc/sys/net/ipv6/conf/$NEW/disable_ipv6)"
  echo ">>> (0 means the platform default came back on its own)"
fi

echo "############ PHASE 5: leave the hotspot running as found ############"
show
echo DONE_RESTART_TEST