#!/system/bin/sh
echo "=== who is 19251 ==="
cat /proc/19251/cmdline 2>/dev/null | tr '\0' ' '; echo
echo
echo "=== the stuck restores: how long have they run? ==="
ps -A -o PID,PPID,ETIME,NAME,ARGS 2>/dev/null | grep -E "iptables-restore|ip6tables-restore"
echo
echo "=== their wchan / stack ==="
for p in 28774 28805; do
  echo "-- $p --"
  cat /proc/$p/wchan 2>/dev/null; echo
  cat /proc/$p/status 2>/dev/null | grep -E "^State|^Name"
done
echo
echo "=== is the xtables lock held? ==="
ls -l /run/xtables.lock /data/misc/net/xtables.lock 2>/dev/null
for f in /run/xtables.lock /data/misc/net/xtables.lock; do
  [ -e "$f" ] || continue
  echo "  $f:"
  for pid in /proc/[0-9]*; do
    p=${pid#/proc/}
    ls -l $pid/fd 2>/dev/null | grep -q "$f" && echo "    held by pid $p ($(cat $pid/comm 2>/dev/null))"
  done
done
echo
echo "=== can we run a plain iptables -S right now (would block on the lock)? ==="
timeout 5 iptables -w 2 -S >/dev/null 2>&1 && echo "  iptables -S OK" || echo "  iptables -S BLOCKED/TIMEOUT"
timeout 5 ip6tables -w 2 -S >/dev/null 2>&1 && echo "  ip6tables -S OK" || echo "  ip6tables -S BLOCKED/TIMEOUT"
echo DONE