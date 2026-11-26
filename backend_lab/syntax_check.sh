#!/system/bin/sh
echo "=== sh -n arm.sh ==="
sh -n /data/local/tmp/t_arm.sh
echo "  rc=$?"
echo "=== sh -n retire.sh ==="
sh -n /data/local/tmp/t_retire.sh
echo "  rc=$?"
echo "=== also check with bash-style parsing where available ==="
command -v busybox >/dev/null 2>&1 && busybox sh -n /data/local/tmp/t_arm.sh; echo "  busybox rc=$?"
echo DONE