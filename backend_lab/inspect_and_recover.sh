#!/system/bin/sh
# Inspect the live session and optionally test route recovery.
set -u
J=/data/local/tmp/vpntether/session.env
say() { echo "$*"; }
if [ -f "$J" ]; then say "session.env: PRESENT"; else say "session.env: GONE"; fi
say "table rows: $(ip -4 route show table 18399 | wc -l)"
say "tagged v4 : $(iptables -w 2 -S | grep -c 'vpt4:')"
say "tagged v6 : $(ip6tables -w 2 -S | grep -c 'vpt4:')"
say "tagged nat: $(iptables -w 2 -t nat -S | grep -c 'vpt4:')"
say "policies  : $(ip -4 rule show | grep -cE '^(17690|17691):')"
app=$(pidof com.vpnTether)
say "app pid   : ${app:-gone}"
if [ -n "${app:-}" ] && [ -d "/sys/fs/cgroup/apps/uid_10397/pid_$app" ]; then
  say "freeze    : $(cat "/sys/fs/cgroup/apps/uid_10397/pid_$app/cgroup.freeze" 2>/dev/null)"
fi
say "hotspot   : $(dumpsys tethering | sed -n '/^  Tether state:/,/^  Hardware offload:/p' | grep -cE ' - (LocalHotspotState|TetheredState) - ') row(s)"
say "ipv6 off  : $(cat /proc/sys/net/ipv6/conf/wlan2/disable_ipv6 2>/dev/null)"
say "svc       : $(dumpsys activity services com.vpnTether | grep -c 'isForeground=true')"

if [ "${1:-}" = "recover" ]; then
  tag=$(sed -n 's/^TAG=//p' "$J")
  ap=$(sed -n 's/^AP=//p' "$J")
  vpn=$(sed -n 's/^VPN=//p' "$J")
  before=$(ip -o link show dev "$ap" | sed -n 's/^\([0-9]*\):.*/\1/p')
  say "recover: downstream ifindex=$before tag=$tag vpn=$vpn"
  victim=1.0.0.0/8
  ip -4 route show table 18399 match "$victim" | grep -q 'dev tun' || { say 'recover: victim already absent'; }
  ip -4 route del table 18399 "$victim" proto 99 2>/dev/null || true
  say "recover: removed $victim; waiting up to 12s"
  i=0
  while [ $i -lt 48 ]; do
    if ip -4 route show table 18399 proto 99 | grep -q "^$victim "; then
      now=$(ip -o link show dev "$ap" | sed -n 's/^\([0-9]*\):.*/\1/p')
      say "recover: RESTORED downstream=$now ipv6=$(cat /proc/sys/net/ipv6/conf/$ap/disable_ipv6)"
      [ "$now" = "$before" ] || { say 'recover: FAIL ifindex changed'; exit 1; }
      exit 0
    fi
    i=$((i+1)); sleep 0.25
  done
  say 'recover: NOT_RESTORED'
  # Put it back so the session stays consistent.
  ip -4 route show table 18399 proto 99 | grep -q "^$victim " || \
    ip -4 route add table 18399 "$victim" dev "$vpn" proto 99 scope link
  exit 1
fi