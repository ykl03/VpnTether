#!/system/bin/sh
echo "=== VPT4_A4 remaining rules ==="
iptables -w 2 -S VPT4_A4 2>/dev/null | sed 's/^/  /'

echo "=== VPT4_I4 ==="
iptables -w 2 -S VPT4_I4 2>/dev/null | sed 's/^/  /'

echo "=== VPT4_G4 ==="
iptables -w 2 -S VPT4_G4 2>/dev/null | sed 's/^/  /'

echo "=== hooks ==="
iptables -w 2 -S FORWARD 2>/dev/null | grep -i vpt4 | sed 's/^/  /'
iptables -w 2 -S INPUT 2>/dev/null | grep -i vpt4 | sed 's/^/  /'

echo "=== nat ==="
iptables -w 2 -t nat -S 2>/dev/null | grep -i vpt4 | sed 's/^/  /'

echo "=== v6 ==="
ip6tables -w 2 -S 2>/dev/null | grep -i vpt4 | sed 's/^/  /'
echo DONE