#!/system/bin/sh
# Cleanup that preserves quoting: reuse the exact rule text minus the "-A <chain>" prefix,
# converting it to "-D", and let the shell re-tokenise it with proper quotes intact.

del_tagged() {
  tool=$1; tbl=$2; chain=$3; tag=$4
  prefix="-A $chain "
  guard=0
  while [ $guard -lt 20 ]; do
    guard=$((guard+1))
    line=$(if [ -n "$tbl" ]; then
             $tool -t "$tbl" -S "$chain" 2>/dev/null
           else
             $tool -S "$chain" 2>/dev/null
           fi | grep -F -- "$tag" | head -1)
    [ -n "$line" ] || return 0
    # strip "-A <chain> " and prepend "-D <chain> "
    rest=${line#"$prefix"}
    if [ -n "$tbl" ]; then
      eval "$tool -t $tbl -D $chain $rest" || return 1
    else
      eval "$tool -D $chain $rest" || return 1
    fi
  done
  return 1
}

TAG='vpt4:1cb7f01da32c'

echo "=== nat ==="
del_tagged "iptables -w 2" nat PREROUTING "$TAG" && echo "  PREROUTING clean"
del_tagged "iptables -w 2" nat POSTROUTING "$TAG" && echo "  POSTROUTING clean"

echo "=== filter chains ==="
del_tagged "iptables -w 2" "" VPT4_A4 "$TAG" && echo "  A4 clean"
del_tagged "iptables -w 2" "" VPT4_I4 "$TAG" && echo "  I4 clean"
del_tagged "iptables -w 2" "" VPT4_G4 "$TAG" && echo "  G4 clean"

echo "=== hooks ==="
for ch in FORWARD INPUT OUTPUT; do
  del_tagged "iptables -w 2" "" "$ch" "$TAG" && echo "  $ch clean"
done

echo "=== v6 ==="
for ch in OUTPUT INPUT FORWARD; do
  del_tagged "ip6tables -w 2" "" "$ch" "$TAG" && echo "  v6/$ch clean"
done

echo "=== drop empty chains ==="
for ch in VPT4_A4 VPT4_I4 VPT4_G4; do
  if iptables -w 2 -S "$ch" >/dev/null 2>&1; then
    n=$(iptables -w 2 -S "$ch" | grep -c '^-A ')
    [ "$n" = 0 ] && { iptables -w 2 -X "$ch" && echo "  dropped $ch"; } || echo "  $ch has $n left"
  fi
done

echo "=== final ==="
{ iptables -w 2 -S; ip6tables -w 2 -S; iptables -w 2 -t nat -S; } 2>/dev/null | grep -c 'vpt4:' | sed 's/^/  tagged=/'
iptables -w 2 -S 2>/dev/null | grep -c '^-N VPT4' | sed 's/^/  chains=/'
echo CLEANED