#!/system/bin/sh
# Read-only: report both markers and what the live kernel says, so tile state can be compared.
set -u
D=/data/local/tmp/vpntether
echo "session.env: $([ -f "$D/session.env" ] && echo PRESENT || echo ABSENT)"
echo "ordinary.env: $([ -f "$D/ordinary.env" ] && echo PRESENT || echo ABSENT)"
echo "--- live tether ---"
dumpsys tethering | sed -n '/^  Tether state:/,/^  Hardware offload:/p'
echo "--- vpn ---"
dumpsys connectivity | sed -n 's/.*ni{\(VPN CONNECTED[^}]*\)}.*/\1/p' | head -1
echo "--- tagged rules ---"
iptables -w 2 -S 2>/dev/null | grep -c 'vpt4:'