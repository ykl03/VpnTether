#!/system/bin/sh
# Reversible: does disable_ipv6=1 on the local-only downstream actually remove the
# global ULA prefix, and does the hotspot survive? Restores the flag on exit.
FLAG=0
done_restore=0

find_ap() {
  for d in /sys/class/net/wlan2 /sys/class/net/wlan3; do
    [ -e "$d" ] || continue
    n=$(basename "$d")
    case "$n" in wlan*) echo "$n"; return;; esac
  done
}

AP=$(find_ap)
[ -z "$AP" ] && { echo "NO_AP"; exit 1; }
P=/proc/sys/net/ipv6/conf/$AP/disable_ipv6
ORIG=$(cat $P)
echo "AP=$AP ORIGINAL disable_ipv6=$ORIG"

restore() {
  [ "$done_restore" = "1" ] && return
  done_restore=1
  echo "$ORIG" > $P 2>/dev/null
  echo "RESTORED $AP disable_ipv6=$(cat $P 2>/dev/null)"
}
trap 'restore; exit 0' INT TERM EXIT

echo "=== BEFORE: ipv6 addresses, all scopes ==="
ip -6 -o addr show dev $AP 2>&1

echo "=== setting disable_ipv6=1 ==="
echo 1 > $P
sleep 1
echo "now disable_ipv6=$(cat $P)"

echo "=== AFTER: ipv6 addresses, all scopes ==="
ip -6 -o addr show dev $AP 2>&1
echo "(only fe80:: should remain, if anything)"

echo "=== v6 routes still referencing the AP ==="
ip -6 route show table all 2>/dev/null | grep "$AP" | head -6

echo "=== hotspot still alive? ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'

echo "=== ipv4 on the AP unaffected? ==="
ip -4 -o addr show dev $AP 2>&1

echo "=== uplinks unaffected? ==="
for i in rmnet_data4 tun0; do
  echo "$i disable_ipv6=$(cat /proc/sys/net/ipv6/conf/$i/disable_ipv6 2>/dev/null)"
done
echo DONE_LOHS_IPV6_TEST