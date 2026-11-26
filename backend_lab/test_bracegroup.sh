#!/system/bin/sh
set -u
V4="iptables -w 2"
V6="ip6tables -w 2"

echo "A: start"
TAG=$($V6 -S 2>/dev/null | grep -oE 'vpt4:[a-f0-9]{12}' | head -1)
echo "B: TAG=[$TAG]"
[ -n "$TAG" ] || TAG=$($V4 -S 2>/dev/null | grep -oE 'vpt4:[a-f0-9]{12}' | head -1)
echo "C: TAG=[$TAG]"
echo "D: now the brace-group form"
AP=$({ $V4 -S 2>/dev/null; $V6 -S 2>/dev/null; } | grep -F -- "$TAG" | grep -oE '(^| )-[io] [A-Za-z0-9_][A-Za-z0-9_.-]*' | head -1 | awk '{print $2}')
echo "E: AP=[$AP]"
echo DONE