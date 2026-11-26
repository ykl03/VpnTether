#!/system/bin/sh
echo "=== setsid available? ==="
command -v setsid && echo "  yes" || echo "  NO setsid"
ls -l /system/bin/setsid 2>/dev/null

echo
echo "=== test: detached script survives its parent being killed ==="
cat > /data/local/tmp/det.sh <<'EOF'
#!/system/bin/sh
sleep 8
echo "SURVIVED $(date)" > /data/local/tmp/det.out
EOF
chmod 700 /data/local/tmp/det.sh
rm -f /data/local/tmp/det.out

# launch detached, then kill the launching shell's child chain
setsid sh /data/local/tmp/det.sh >/dev/null 2>&1 < /dev/null &
echo "  launched"
sleep 1

# prove it is in its own session
ps -A -o PID,PPID,SID,NAME,ARGS 2>/dev/null | grep -E "det\.sh" | grep -v grep

echo "  waiting 10s..."
sleep 10
if [ -f /data/local/tmp/det.out ]; then
  echo "  RESULT: $(cat /data/local/tmp/det.out)"
else
  echo "  NOTHING WRITTEN - detached run did not survive"
fi
rm -f /data/local/tmp/det.sh /data/local/tmp/det.out
echo DONE