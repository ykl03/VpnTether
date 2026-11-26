#!/system/bin/sh
# Read-only: is our tile instantiated inside the live SystemUI process?
set -u
echo '--- SystemUI pid ---'
pidof com.android.systemui
echo '--- our tile spec in the live dump ---'
dumpsys activity service com.android.systemui/.SystemUIService 2>/dev/null | grep -c 'vpnTether' || true
echo '--- tile views currently built ---'
dumpsys activity service com.android.systemui/.SystemUIService 2>/dev/null | grep -o 'spec=custom([^)]*)' | sort -u | head -10
echo '--- does SystemUI hold a bound TileService for us ---'
dumpsys activity services com.android.systemui 2>/dev/null | grep -c 'ShareTileService' || true