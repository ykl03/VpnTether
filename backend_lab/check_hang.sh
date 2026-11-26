#!/system/bin/sh
echo "=== is a su child hanging under our service? ==="
ps -A -o PID,PPID,NAME,ARGS 2>/dev/null | grep -E "su |iptables|ip6tables|ip -4|sh -c" | head -20
echo
echo "=== our service thread state ==="
PID=$(pidof com.vpnTether)
echo "  app pid=$PID"
if [ -n "$PID" ]; then
  for t in /proc/$PID/task/*; do
    n=$(cat $t/comm 2>/dev/null)
    s=$(cat $t/stat 2>/dev/null | awk '{print $3}')
    case "$n" in *VpnTether*|*root*) echo "  $n state=$s";; esac
  done
fi
echo
echo "=== recent kernel denials ==="
dmesg 2>/dev/null | grep -iE "avc:.*denied" | tail -5
echo
echo "=== does writing the flag as root work right now? ==="
echo 1 > /proc/sys/net/ipv6/conf/ap_br_wlan2/disable_ipv6 && echo "  write OK -> $(cat /proc/sys/net/ipv6/conf/ap_br_wlan2/disable_ipv6)"
echo 0 > /proc/sys/net/ipv6/conf/ap_br_wlan2/disable_ipv6 && echo "  restored -> $(cat /proc/sys/net/ipv6/conf/ap_br_wlan2/disable_ipv6)"
echo DONE