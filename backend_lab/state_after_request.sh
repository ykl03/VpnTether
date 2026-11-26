#!/system/bin/sh
# Read-only helper: nothing here mutates. Used to dump the app's own view after a request.
set -u
echo "session.env: $([ -f /data/local/tmp/vpntether/session.env ] && echo PRESENT || echo ABSENT)"
echo "ordinary.env: $([ -f /data/local/tmp/vpntether/ordinary.env ] && echo PRESENT || echo ABSENT)"
echo "credentials: $([ -f /data/local/tmp/vpntether/credentials.b64 ] && echo PRESENT || echo ABSENT)"
dumpsys tethering | sed -n '/^  Tether state:/,/^  Hardware offload:/p'
iptables -w 2 -S 2>/dev/null | grep -c 'vpt4:'
ip -4 rule show 2>/dev/null | grep -cE '^(17690|17691):'