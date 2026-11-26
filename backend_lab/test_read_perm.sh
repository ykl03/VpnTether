#!/system/bin/sh
# Can the app's own uid read the state file? That decides whether the UI can trust it.
mkdir -p /data/local/tmp/vpntether
cat > /data/local/tmp/vpntether/session.env <<'EOF'
TAG=vpt4:aaaabbbbcccc
AP=wlan2
SUBNET=10.0.0.0/24
EOF
chmod 644 /data/local/tmp/vpntether/session.env
chmod 755 /data/local/tmp/vpntether

UID=$(id -u com.vpnTether 2>/dev/null || echo 10397)
echo "app uid=$UID"

echo "=== as shell (untrusted_app-ish) ==="
su 2000 -c "cat /data/local/tmp/vpntether/session.env" 2>&1 | head -3

echo "=== as the app uid ==="
su "$UID" -c "cat /data/local/tmp/vpntether/session.env" 2>&1 | head -3

echo "=== does the app uid see the directory at all ==="
su "$UID" -c "ls -l /data/local/tmp/vpntether/" 2>&1 | head -3

rm -f /data/local/tmp/vpntether/session.env
echo DONE