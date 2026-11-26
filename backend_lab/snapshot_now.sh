#!/system/bin/sh
# Read-only: what does the provider snapshot say right now (no request is made)?
set -u
authority=com.vpnTether.session
echo "--- provider snapshot via app_process is unavailable; use dumpsys-free checks ---"
echo "session marker: $([ -f /data/local/tmp/vpntether/session.env ] && echo PRESENT || echo ABSENT)"
echo "ordinary marker: $([ -f /data/local/tmp/vpntether/ordinary.env ] && echo PRESENT || echo ABSENT)"
echo "credentials: $([ -f /data/local/tmp/vpntether/credentials.b64 ] && echo PRESENT || echo ABSENT)"
echo "--- last arm result ---"
[ -f /data/local/tmp/vpntether/arm.out ] && tail -2 /data/local/tmp/vpntether/arm.out || echo '  none'
echo "--- live ---"
dumpsys tethering | sed -n '/^  Tether state:/,/^  Hardware offload:/p'