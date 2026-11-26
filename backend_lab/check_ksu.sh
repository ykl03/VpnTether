#!/system/bin/sh
# Read-only diagnostic: is KernelSU able to authorize the VpnTether app uid at all?
echo "=== app uid ==="
dumpsys package com.vpnTether | grep -E "appId=" | head -1
echo
echo "=== KernelSU version ==="
su -c "cat /data/adb/ksu/version 2>/dev/null || echo unknown"
echo
echo "=== KernelSU config ==="
su -c "ls /data/adb/ksu/ 2>/dev/null"
su -c "cat /data/adb/ksu/module_configs 2>/dev/null | head -5"
echo
echo "=== any allowlist / package config ==="
su -c "find /data/adb -maxdepth 2 -iname '*allow*' -o -maxdepth 2 -iname '*policy*' 2>/dev/null | head"
echo
echo "=== does su work from a non-shell uid at all? try nobody ==="
echo "  (this only proves the binary runs, not that a prompt is reachable)"
echo
echo "=== SELinux mode ==="
getenforce
echo DONE