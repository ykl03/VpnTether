#!/system/bin/sh
set -u
cmd wifi help 2>&1 | sed -n '/start-softap/,/^$/p' | head -20
echo '--- start-lohs usage ---'
cmd wifi help 2>&1 | sed -n '/start-lohs/,/^$/p' | head -10