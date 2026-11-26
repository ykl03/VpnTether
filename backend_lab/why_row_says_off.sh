#!/system/bin/sh
# Why does the row say OFF while the state file is present?
D=/data/local/tmp/vpntether/session.env
echo "state file exists: $([ -f "$D" ] && echo YES || echo NO)"
echo "readable by app uid:"
UID_APP=$(id -u com.vpnTether 2>/dev/null || echo 10397)
su "$UID_APP" -c "cat $D" 2>&1 | head -3
echo
echo "=== does it parse as TAG + AP? ==="
su "$UID_APP" -c "cat $D" 2>&1 | awk -F= '
  $1=="TAG" && $2 ~ /^vpt4:/ {tag=1}
  $1=="AP" && $2 != "" {ap=1}
  END { if (tag && ap) print "  PARSE OK"; else print "  PARSE FAILED tag=" tag " ap=" ap }'
echo
echo "=== directory chain permissions ==="
ls -ld /data/local/tmp /data/local/tmp/vpntether
ls -l "$D"
echo
echo "=== can the app uid traverse and stat it? ==="
su "$UID_APP" -c "test -r /data/local/tmp/vpntether/session.env && echo '  readable' || echo '  NOT readable'" 2>&1
su "$UID_APP" -c "ls /data/local/tmp/vpntether/ 2>&1 | head -3" 2>&1
echo DONE