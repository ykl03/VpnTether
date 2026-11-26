#!/system/bin/sh
V4="iptables -w 2"
V6="ip6tables -w 2"
STATEFILE=/data/local/tmp/vpntether/session.env

echo "=== 1. state file present? ==="
[ -f "$STATEFILE" ] && echo "  YES" || echo "  NO"

echo "=== 2. probe: does v4 have the tag? ==="
$V4 -S 2>/dev/null | grep -q 'vpt4:' && echo "  v4 FOUND" || echo "  v4 not found"
echo "  raw check:"
$V4 -S 2>/dev/null | grep -c 'vpt4:' | sed 's/^/    count=/'

echo "=== 3. probe: does v6 have the tag? ==="
$V6 -S 2>/dev/null | grep -q 'vpt4:' && echo "  v6 FOUND" || echo "  v6 not found"

echo "=== 4. the exact compound condition from retire.sh ==="
if $V4 -S 2>/dev/null | grep -q 'vpt4:' || $V6 -S 2>/dev/null | grep -q 'vpt4:'; then
  echo "  CONDITION TRUE"
else
  echo "  CONDITION FALSE  <-- this is the bug"
fi

echo "=== 5. same but with explicit subshell isolation ==="
if [ -n "$($V4 -S 2>/dev/null | grep 'vpt4:' | head -1)" ]; then
  echo "  TRUE via test -n"
else
  echo "  FALSE via test -n"
fi

echo "=== 6. ip6tables exit code when table missing/denied ==="
$V6 -S >/dev/null 2>&1; echo "  ip6tables -S rc=$?"
echo DONE