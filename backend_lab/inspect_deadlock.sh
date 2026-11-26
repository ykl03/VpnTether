#!/system/bin/sh
set -u
echo "--- stock hotspot (wifi) ---"
dumpsys wifi | grep -m3 -E 'mSoftApState|SoftAp is|ApState' || echo "  (no ap state lines)"
echo "--- any ap-ish interface ---"
ip -o link show | awk -F': ' '{print $2}' | tr -d ' ' | grep -E '^(wlan[0-9]|ap_br|softap)' || echo "  none"
echo "--- tether section ---"
dumpsys tethering | sed -n '/^  Tether state:/,/^  Hardware offload:/p'
echo "--- tagged v4 by chain ---"
for ch in INPUT FORWARD OUTPUT VPT4_A4 VPT4_G4 VPT4_I4; do
  n=$(iptables -w 2 -S "$ch" 2>/dev/null | grep -c 'vpt4:')
  [ "$n" = 0 ] || echo "  $ch=$n"
done
echo "--- tagged v6 ---"
ip6tables -w 2 -S 2>/dev/null | grep 'vpt4:' | sed 's/^/  /'
echo "--- record ---"
[ -f /data/local/tmp/vpntether/session.env ] && sed 's/^/  /' /data/local/tmp/vpntether/session.env