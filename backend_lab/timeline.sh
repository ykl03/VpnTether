#!/system/bin/sh
echo "=== state file mtime ==="
ls -l --time-style=full-iso /data/local/tmp/vpntether/session.env 2>/dev/null
stat -c '%y' /data/local/tmp/vpntether/session.env 2>/dev/null

echo
echo "=== tag inside the file ==="
sed -n 's/^TAG=//p' /data/local/tmp/vpntether/session.env

echo
echo "=== tag on the live rules ==="
iptables -w 2 -S 2>/dev/null | grep -oE 'vpt4:[a-f0-9]+' | sort -u

echo
echo "=== do they match? ==="
F=$(sed -n 's/^TAG=//p' /data/local/tmp/vpntether/session.env)
R=$(iptables -w 2 -S 2>/dev/null | grep -oE 'vpt4:[a-f0-9]+' | head -1)
echo "  file=$F rule=$R same=$([ "$F" = "$R" ] && echo YES || echo NO)"

echo
echo "=== arm.out / retire.out timestamps ==="
ls -l --time-style=full-iso /data/local/tmp/vpntether/*.out 2>/dev/null

echo
echo "=== arm.out tail ==="
tail -3 /data/local/tmp/vpntether/arm.out 2>/dev/null
echo "=== retire.out tail ==="
tail -3 /data/local/tmp/vpntether/retire.out 2>/dev/null

echo
echo "=== all VpnTether session logs with pids ==="
logcat -d 2>/dev/null | grep -E "VpnTetherSession" | tail -12
echo DONE