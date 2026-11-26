#!/system/bin/sh
set -u
V4="iptables -w 2"
V6="ip6tables -w 2"
STATEFILE=/data/local/tmp/vpntether/session.env

echo "=== reproducing retire.sh's branch with set -u ==="
if [ ! -f "$STATEFILE" ]; then
  echo "  no state file"
  if $V4 -S 2>/dev/null | grep -q 'vpt4:' || $V6 -S 2>/dev/null | grep -q 'vpt4:'; then
    echo "  ENTERED recovery branch"
  else
    echo "  went to else -> NOTHING_TO_DO"
  fi
else
  echo "  state file exists"
fi

echo
echo "=== now the same, but capture the pipeline exit status ==="
$V4 -S 2>/dev/null | grep -q 'vpt4:'
echo "  v4 grep -q rc=$?"
$V6 -S 2>/dev/null | grep -q 'vpt4:'
echo "  v6 grep -q rc=$?"

echo
echo "=== full compound with explicit status ==="
if $V4 -S 2>/dev/null | grep -q 'vpt4:'; then echo "  v4 true"; fi
if $V6 -S 2>/dev/null | grep -q 'vpt4:'; then echo "  v6 true"; fi
echo DONE