#!/system/bin/sh
# Read-only: what does vivo's SystemUI require before binding a third-party tile?
set -u
echo '--- tile service state for a KNOWN-WORKING tile (NekoBox) ---'
dumpsys activity services moe.nb4a 2>/dev/null | grep -E 'TileService|ConnectionRecord' | head -4
echo '--- our tile service state ---'
dumpsys activity services com.vpnTether 2>/dev/null | grep -E 'TileService|ConnectionRecord' | head -4
echo '--- SystemUI TileServices tracker entries ---'
dumpsys activity service com.android.systemui/.SystemUIService 2>/dev/null | grep -oE 'custom\([^)]*\)' | sort -u
echo '--- is our app restricted from background start ---'
cmd appops get com.vpnTether START_FOREGROUND_SERVICE 2>/dev/null
cmd appops get com.vpnTether START_FOREGROUND_SERVICE_SERVICE_MANAGEMENT 2>/dev/null
echo '--- vivo power/background policy for our package ---'
dumpsys deviceidle whitelist 2>/dev/null | grep -c vpnTether