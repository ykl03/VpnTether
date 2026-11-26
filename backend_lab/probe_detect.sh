#!/system/bin/sh
set -u
V4="iptables -w 2"
STATEFILE=/data/local/tmp/vpntether/session.env

echo "state file: $([ -f "$STATEFILE" ] && echo EXISTS || echo ABSENT)"
echo
echo "=== A: literal grep from the script ==="
if $V4 -S 2>/dev/null | grep -q 'vpt4:'; then echo "  TRUE"; else echo "  FALSE"; fi

echo "=== B: with the pipeline split ==="
OUT=$($V4 -S 2>/dev/null)
echo "  output length: ${#OUT}"
echo "  grep via here-string:"
printf '%s' "$OUT" | grep -q 'vpt4:' && echo "    TRUE" || echo "    FALSE"
echo "  grep via echo:"
echo "$OUT" | grep -q 'vpt4:' && echo "    TRUE" || echo "    FALSE"

echo "=== C: count in the captured output ==="
echo "$OUT" | grep -c 'vpt4:'

echo "=== D: does -S truncate the comment? ==="
echo "$OUT" | grep 'VPT4_A4' | head -2 | sed 's/^/  /'

echo "=== E: exit status of the pipeline ==="
$V4 -S 2>/dev/null | grep -q 'vpt4:'
echo "  rc=$?"

echo "=== F: without 2>/dev/null ==="
$V4 -S | grep -q 'vpt4:'
echo "  rc=$?"
echo DONE