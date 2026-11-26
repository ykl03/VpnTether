#!/system/bin/sh
# Read-only: inspect LSPosed module/scope state for com.vpnTether.
DB=/data/adb/lspd/config/modules_config.db
echo "=== modules ==="
sqlite3 "$DB" "select * from modules;" 2>&1
echo
echo "=== modules_state ==="
sqlite3 "$DB" "select * from modules_state;" 2>&1
echo
echo "=== scope (all) ==="
sqlite3 "$DB" "select * from scope;" 2>&1
echo
echo "=== schema: scope ==="
sqlite3 "$DB" ".schema scope" 2>&1
echo
echo "=== schema: modules ==="
sqlite3 "$DB" ".schema modules" 2>&1
echo
echo "=== schema: modules_state ==="
sqlite3 "$DB" ".schema modules_state" 2>&1
echo
echo "=== schemas for remaining tables ==="
sqlite3 "$DB" ".schema lspd_configs" 2>&1
sqlite3 "$DB" ".schema module_configs" 2>&1
sqlite3 "$DB" ".schema app_configs" 2>&1
echo DONE