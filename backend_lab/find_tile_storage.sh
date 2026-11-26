#!/system/bin/sh
# Read-only: where does this device keep the quick-settings tile list, and is our tile tracked?
set -u
echo '--- secure keys mentioning tile/qs ---'
settings list secure | grep -iE 'tile|qs' || echo '  (none)'
echo '--- system keys mentioning tile/qs ---'
settings list system | grep -iE 'tile|qs' || echo '  (none)'
echo '--- tile request tracker ---'
dumpsys statusbar | sed -n '/mCurrentRequestAddTilePackages/,/^$/p' | head -10
echo '--- our component mentioned anywhere in statusbar dump ---'
dumpsys statusbar | grep -c 'vpnTether' || true
echo '--- panel tile list candidates ---'
dumpsys statusbar | grep -iE 'mTiles|tileList|qs_tiles' | head -5