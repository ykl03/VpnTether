#!/system/bin/sh
# Install gate for 23.0: refuse if any sharing session or hotspot is active.
set -eu
if [ -e /data/local/tmp/vpntether/session.env ] || [ -L /data/local/tmp/vpntether/session.env ]; then
  echo 'REFUSE: session record present'; exit 1
fi
n=$(iptables -w 2 -S | grep -c 'vpt4:' || true)
[ "$n" = 0 ] || { echo "REFUSE: $n tagged v4 rules"; exit 1; }
n=$(ip6tables -w 2 -S | grep -c 'vpt4:' || true)
[ "$n" = 0 ] || { echo "REFUSE: $n tagged v6 rules"; exit 1; }
n=$(iptables -w 2 -t nat -S | grep -c 'vpt4:' || true)
[ "$n" = 0 ] || { echo "REFUSE: $n tagged nat rules"; exit 1; }
n=$(ip -4 rule show | grep -cE '^(17690|17691):' || true)
[ "$n" = 0 ] || { echo "REFUSE: $n reserved policies"; exit 1; }
n=$(ip -4 route show table 18399 | wc -l)
[ "$n" = 0 ] || { echo "REFUSE: table 18399 not empty"; exit 1; }
sec=$(dumpsys tethering | sed -n '/^  Tether state:/,/^  Hardware offload:/p')
printf '%s\n' "$sec" | grep -Fxq '  Hardware offload:' || { echo 'REFUSE: unreadable tether state'; exit 1; }
if printf '%s\n' "$sec" | grep -Eq ' - (LocalHotspotState|TetheredState) - '; then
  echo 'REFUSE: a hotspot is running'; exit 1
fi
echo GATE_OK