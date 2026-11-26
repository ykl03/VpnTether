#!/system/bin/sh
# Bounded experiment: does starting a SoftAP by command also bring up tethering
# (DHCP + forwarding + upstream)? Always stops the AP it started.
set -u
[ "$(id -u)" = 0 ] || { echo NOT_ROOT; exit 1; }
before=$(dumpsys tethering | sed -n '/^  Tether state:/,/^  Hardware offload:/p' | grep -cE ' - (LocalHotspotState|TetheredState) - ')
[ "$before" = 0 ] || { echo 'hotspot already active; abort'; exit 1; }

cleanup() {
  cmd wifi stop-softap >/dev/null 2>&1
  cmd wifi stop-lohs >/dev/null 2>&1
  sleep 2
  echo "--- after cleanup ---"
  dumpsys tethering | sed -n '/^  Tether state:/,/^  Hardware offload:/p'
}
trap cleanup EXIT

echo '--- start-softap ---'
cmd wifi start-softap VptProbe wpa2 vptprobe123 2>&1
echo "start_rc=$?"
for i in 1 2 3 4 5 6 7 8; do
  sleep 1
  section=$(dumpsys tethering | sed -n '/^  Tether state:/,/^  Hardware offload:/p')
  rows=$(printf '%s\n' "$section" | grep -E ' - (LocalHotspotState|TetheredState) - ' || true)
  if [ -n "$rows" ]; then
    echo "state_after_${i}s:"
    printf '%s\n' "$section"
    echo "--- links ---"
    ip -o link show | awk -F': ' '{print $2}' | tr -d ' ' | grep -E '^(ap_|wlan|softap)' | sed 's/^/  /'
    echo "--- addresses ---"
    ip -4 -o addr show | grep -E 'inet .*(ap_|wlan2)' | sed 's/^/  /'
    exit 0
  fi
done
echo 'NO_STATE_AFTER_8S'