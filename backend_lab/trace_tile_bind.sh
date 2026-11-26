#!/system/bin/sh
# Read-only: is SystemUI asking the framework to bind our TileService at all?
set -u
echo '--- app process ---'
pidof com.vpnTether || echo '  (not running)'
echo '--- bind attempts recorded by ActivityManager ---'
dumpsys activity services 2>/dev/null | grep -n 'ShareTileService' | head -6
echo '--- our service records (any state) ---'
dumpsys activity service com.vpnTether/.session.ShareTileService 2>/dev/null | head -25
echo '--- TileServices package allow state ---'
dumpsys statusbar 2>/dev/null | sed -n '/TileServices/,/^$/p' | head -15