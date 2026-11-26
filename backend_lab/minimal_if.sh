#!/system/bin/sh
set -u
V4="iptables -w 2"
V6="ip6tables -w 2"
STATEFILE=/data/local/tmp/vpntether/session.env

echo "--- minimal repro of the exact construct ---"
if [ ! -f "$STATEFILE" ]; then
  if $V4 -S 2>/dev/null | grep -q 'vpt4:' || $V6 -S 2>/dev/null | grep -q 'vpt4:'; then
    echo "ENTERED"
  else
    echo "ELSE-BRANCH"
  fi
fi

echo "--- now with the || split onto the same line but testing v4 only ---"
if [ ! -f "$STATEFILE" ]; then
  if $V4 -S 2>/dev/null | grep -q 'vpt4:'; then
    echo "V4-ONLY ENTERED"
  else
    echo "V4-ONLY ELSE"
  fi
fi

echo "--- and v6 only ---"
if [ ! -f "$STATEFILE" ]; then
  if $V6 -S 2>/dev/null | grep -q 'vpt4:'; then
    echo "V6-ONLY ENTERED"
  else
    echo "V6-ONLY ELSE"
  fi
fi

echo "--- combined via explicit variable ---"
if [ ! -f "$STATEFILE" ]; then
  HASV4=$($V4 -S 2>/dev/null | grep -c 'vpt4:')
  HASV6=$($V6 -S 2>/dev/null | grep -c 'vpt4:')
  echo "  HASV4=$HASV4 HASV6=$HASV6"
  if [ "$HASV4" != 0 ] || [ "$HASV6" != 0 ]; then
    echo "  VAR FORM: ENTERED"
  else
    echo "  VAR FORM: ELSE"
  fi
fi
echo DONE