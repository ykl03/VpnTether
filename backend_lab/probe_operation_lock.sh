#!/system/bin/sh
p=/data/local/tmp/vpntether/.oplock
stat -c '%u:%a' "$p" || exit 1
exec 9>>"$p"
ls -l /proc/$$/fd/9
flock -xn 0 <&9
rc=$?
echo "flock_rc=$rc"
if [ "$rc" = 0 ]; then flock -u 0 <&9; fi
exit "$rc"
