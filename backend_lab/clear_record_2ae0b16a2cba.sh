#!/system/bin/sh
set -eu
J=/data/local/tmp/vpntether/session.env
[ -f "$J" ] && [ ! -L "$J" ]
grep -Fxq 'TAG=vpt4:2ae0b16a2cba' "$J"
live=$(dumpsys tethering)
section=$(printf '%s\n' "$live" | sed -n '/^  Tether state:/,/^  Hardware offload:/p')
printf '%s\n' "$section" | grep -Fxq '    Upstream wanted: false'
if printf '%s\n' "$section" | grep -Eq ' - (LocalHotspotState|TetheredState) - '; then exit 1; fi
processes=$(ps -A -o ARGS)
if printf '%s\n' "$processes" | grep -Eq 'vpntether/(arm|retire)\.sh'; then exit 1; fi
v4=$(iptables -w 2 -S); v6=$(ip6tables -w 2 -S); nat=$(iptables -w 2 -t nat -S)
policy=$(ip -4 rule show); fib=$(ip -4 route show table all)
if printf '%s\n' "$v4" "$v6" "$nat" "$policy" "$fib" | grep -Eq 'vpt4:|VPT4_|^(17690|17691):| table 18399( |$)'; then exit 1; fi
grep -Fxq 'TAG=vpt4:2ae0b16a2cba' "$J"
[ ! -e "$J.retired-2ae0b16a2cba" ] && [ ! -L "$J.retired-2ae0b16a2cba" ]
mv "$J" "$J.retired-2ae0b16a2cba"
[ ! -e "$J" ]
echo STALE_RECORD_ARCHIVED
