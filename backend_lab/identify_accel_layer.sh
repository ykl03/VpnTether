#!/system/bin/sh
# Read-only: identify which acceleration layer is actually in play, and whether it
# can bypass the VPN tunnel.
echo "=== 1. BPF acceleration (Android mainline 'offload.o') ==="
echo "progs pinned by the tethering module:"
ls /sys/fs/bpf/tethering/ | grep '^prog_' | sed 's/^/  /'
echo
echo "are they attached to any interface right now?"
for d in /sys/class/net/*; do
  n=$(basename "$d")
  out=$(tc filter show dev "$n" ingress 2>/dev/null | grep -c bpf)
  [ "$out" != "0" ] && echo "  $n: $out bpf filter(s)"
done
echo
echo "=== 2. Qualcomm IPA hardware offload modules ==="
for m in rmnet_offload rmnet_perf_tether ipanetm; do
  if [ -d /sys/module/$m ]; then
    echo "  $m: PRESENT"
    ls /sys/module/$m/parameters/ 2>/dev/null | sed 's/^/      param: /'
  else
    echo "  $m: absent"
  fi
done
echo
echo "=== 3. which layer does the dump report? ==="
dumpsys tethering | sed -n '/Hardware offload:/,/BPF offload:/p' | sed 's/^/  /'
echo
echo "=== 4. current downstream iface and whether BPF is attached there ==="
AP=$(dumpsys tethering | sed -n '/Tether state:/,/Hardware offload:/p' | grep -oE '^\s+(wlan[0-9]+|ap_br_[a-z0-9]+|softap[0-9]+)' | head -1 | tr -d ' ')
echo "  downstream: ${AP:-none}"
[ -n "$AP" ] && tc filter show dev "$AP" ingress 2>/dev/null | sed 's/^/    /'
[ -n "$AP" ] && tc qdisc show dev "$AP" 2>/dev/null | sed 's/^/    /'
echo
echo "=== 5. VPN tunnel interface (does BPF forward tether->tun?) ==="
ip -4 -o addr show dev tun0 2>/dev/null | sed 's/^/  /'
ip -4 -o addr show | sed 's/^/  /'
echo DONE