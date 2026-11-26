#!/system/bin/sh
echo "=== freeze state ==="
cat /sys/fs/cgroup/apps/uid_10397/pid_4852/cgroup.freeze 2>/dev/null || echo "gone"
echo
echo "=== worker thread ==="
for t in /proc/4852/task/*; do
  n=$(cat $t/comm 2>/dev/null)
  case "$n" in *VpnTether*) echo "  $n wchan=$(cat $t/wchan 2>/dev/null)";; esac
done
echo
echo "=== transition logs ==="
logcat -d 2>/dev/null | grep -iE "VpnTetherSession|VpnTetherBridge|VpnTetherFwd" | tail -15
echo
echo "=== UI summary text ==="
uiautomator dump /data/local/tmp/s2.xml >/dev/null 2>&1
cat /data/local/tmp/s2.xml 2>/dev/null | tr '>' '>\n' | grep -oE 'text="[^"]*"' | grep -v 'text=""' | head -12
rm -f /data/local/tmp/s2.xml
echo
echo "=== rules ==="
echo -n "  VPT4 chains: "; iptables -w 2 -S 2>/dev/null | grep -c VPT4
echo -n "  vpt4 rules:  "; iptables -w 2 -S 2>/dev/null | grep -c "vpt4:"
echo -n "  ip6tables:   "; ip6tables -w 2 -S 2>/dev/null | grep -c "vpt4:"
echo -n "  ip rules:    "; ip -4 rule show 2>/dev/null | grep -cE "17690|17691"
echo -n "  table18399:  "; ip -4 route show table 18399 2>/dev/null | wc -l
echo
echo "=== tether ==="
dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p'
echo DONE