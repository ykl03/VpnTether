#!/system/bin/sh
# Which netfilter tables actually exist on this kernel? requireFresh() iterates them, so a
# missing table makes every arm AND every retirement fail before any rule is touched.
echo "=== iptables (v4) tables ==="
for t in filter nat mangle raw; do
  iptables -w 2 -t $t -S >/dev/null 2>&1 && echo "  v4/$t: OK" || echo "  v4/$t: MISSING"
done
echo
echo "=== ip6tables (v6) tables ==="
for t in filter nat mangle raw; do
  ip6tables -w 2 -t $t -S >/dev/null 2>&1 && echo "  v6/$t: OK" || echo "  v6/$t: MISSING"
done
echo
echo "=== ip6tables -t nat exact error ==="
ip6tables -w 2 -t nat -S 2>&1 | head -3
echo "  rc=$?"
echo
echo "=== ip6_nat module? ==="
ls /sys/module 2>/dev/null | grep -i -E "ip6.*nat|nat.*ip6|nf_nat" | sed 's/^/  /'
echo
echo "=== does the app's guard need v6 nat? (it only uses DROP in filter) ==="
echo "  Ipv4OnlyGuard writes: ip6tables -I OUTPUT/INPUT/FORWARD ... -j DROP  (filter only)"
echo DONE