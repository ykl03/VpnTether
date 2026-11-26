#!/system/bin/sh
# Bounded, header-only observation of the user-requested hotspot client test.
[ "$(id -u)" = 0 ] || exit 1
if ! ip neigh show dev wlan2 | grep -q '^10.166.14.190 '; then echo 'Client address changed; no capture'; exit 1; fi
echo 'CAPTURE_BEGIN headers only, max 15 seconds / 100 packets'
timeout 15 tcpdump -i wlan2 -nn -l -c 100 'host 10.166.14.190 and (port 53 or tcp port 80 or tcp port 443)' 2>&1
rc=$?
[ "$rc" = 124 ] && exit 0
exit "$rc"
