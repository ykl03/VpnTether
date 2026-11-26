#!/system/bin/sh
# Read-only: trace where the tethering BPF acceleration comes from.
echo "=== tethering mainline module version ==="
dumpsys package com.android.tethering 2>/dev/null | grep -E 'versionName|versionCode|codePath' | head -6
echo
echo "=== apex contents (bpf programs live in the module) ==="
ls /apex/com.android.tethering/ 2>/dev/null
echo
echo "=== module's bpf_progs ==="
ls -l /apex/com.android.tethering/etc/bpf/ 2>/dev/null | head -20
find /apex/com.android.tethering -name '*.o' -o -name 'bpf*' 2>/dev/null | head -20
echo
echo "=== pinned bpf objects (maps/progs the module created) ==="
ls /sys/fs/bpf/ 2>/dev/null
echo "-- netd_shared --"
ls /sys/fs/bpf/netd_shared/ 2>/dev/null | head -20
echo
echo "=== any tethering bpf pins ==="
find /sys/fs/bpf -iname '*tether*' 2>/dev/null
echo
echo "=== is bpftool available? ==="
which bpftool 2>/dev/null || echo "no bpftool"
echo
echo "=== IPA (Qualcomm Internet Packet Accelerator) present? ==="
ls -d /sys/class/net/rmnet_ipa* 2>/dev/null
ls /sys/module/ 2>/dev/null | grep -i -E 'ipa|rmnet' | head
echo
echo "=== netd / tethering processes ==="
ps -A 2>/dev/null | grep -E 'netd|tethering' | head
echo DONE