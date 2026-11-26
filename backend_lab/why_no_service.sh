#!/system/bin/sh
# Why did tapping the row not start SharingService?
echo "=== 1. any VpnTether log lines at all ==="
logcat -d 2>/dev/null | grep -i vpntether | grep -viE "adbd|SurfaceFlinger|WindowManager|ActivityManager|CameraService|BtScan|IOUTILS|artd|AppsFilter|AppWidget|InputMethod|libprocessgroup|_V_Vivo|FWKNETX|am_uid" | tail -25
echo
echo "=== 2. is the provider answering snapshot? (as root, expect SecurityException) ==="
echo "   (provider only trusts Settings uid / own uid; adb cannot call it by design)"
echo
echo "=== 3. services of our package ==="
dumpsys activity services com.vpnTether 2>/dev/null | head -15
echo
echo "=== 4. settings process alive and which pid ==="
pidof com.android.settings
echo
echo "=== 5. did the fragment attach? look for our bridge tag ==="
logcat -d -s VpnTether:V VpnTetherBridge:V VpnTetherSession:V 2>/dev/null | tail -20
echo
echo "=== 6. exception traces mentioning vpnTether modules ==="
logcat -d 2>/dev/null | grep -A5 -iE "com.vpnTether.hook|NativeSettingsBridge|SessionControlProvider" | tail -30
echo DONE