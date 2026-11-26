package com.vpnTether.diagnostic;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.pm.PackageManager;
import android.net.ConnectivityManager;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.net.wifi.SoftApConfiguration;
import android.net.wifi.WifiManager;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import android.view.WindowInsets;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;

/** Foreground-only OEM diagnostic; does not route traffic or accept commands via Intents. */
public final class LocalHotspotProbeActivity extends Activity {
    private static final String DEVICE_FINGERPRINT =
            "vivo/PD2520/PD2520:17/CP2A.260605.016_V000L1/261119020159:user/release-keys";
    private static final String TAG = "VpnTetherProbe";
    private static final int PERMISSION_REQUEST = 41;
    private static final Coordinator PROBE = new Coordinator();
    private LinearLayout page;
    private TextView status;
    private Button begin;
    private Button stop;

    @Override public void onCreate(Bundle saved) {
        super.onCreate(saved);
        page = new LinearLayout(this);
        page.setOrientation(LinearLayout.VERTICAL);
        int pad = Math.round(24 * getResources().getDisplayMetrics().density);
        page.setPadding(pad, pad, pad, pad);
        if (Build.VERSION.SDK_INT >= 30) {
            page.setOnApplyWindowInsetsListener((v, insets) -> {
                android.graphics.Insets system = insets.getInsets(WindowInsets.Type.systemBars());
                v.setPadding(pad + system.left, pad + system.top, pad + system.right, pad + system.bottom);
                return insets;
            });
        }
        TextView description = new TextView(this);
        description.setText("本地热点诊断\n不共享 VPN、不改路由。测试最多 35 秒，离开此页面即停止。");
        description.setTextSize(19);
        page.addView(description);
        status = new TextView(this);
        status.setPadding(0, pad, 0, pad);
        status.setId(android.R.id.message);
        page.addView(status);
        begin = new Button(this);
        begin.setId(android.R.id.button1);
        begin.setText("开始本地热点诊断");
        begin.setOnClickListener(v -> requestProbe());
        page.addView(begin);
        stop = new Button(this);
        stop.setId(android.R.id.button2);
        stop.setText("停止诊断");
        stop.setOnClickListener(v -> PROBE.cancel(this, "用户停止"));
        page.addView(stop);
        setContentView(page);
        render();
    }

    @Override protected void onStart() {
        super.onStart();
        PROBE.attach(this);
    }

    @Override protected void onStop() {
        PROBE.cancel(this, "测试页面离开前台");
        PROBE.detach(this);
        super.onStop();
    }

    private void requestProbe() {
        if (!DEVICE_FINGERPRINT.equals(Build.FINGERPRINT)) {
            PROBE.update("不支持此固件，未打开热点。");
            return;
        }
        String permission = Build.VERSION.SDK_INT >= 33 ? Manifest.permission.NEARBY_WIFI_DEVICES
                : Manifest.permission.ACCESS_FINE_LOCATION;
        if (checkSelfPermission(permission) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(new String[]{permission}, PERMISSION_REQUEST);
            return;
        }
        PROBE.start(this);
    }

    @Override public void onRequestPermissionsResult(int code, String[] permissions, int[] grants) {
        super.onRequestPermissionsResult(code, permissions, grants);
        if (code == PERMISSION_REQUEST) {
            boolean allowed = grants.length == 1 && grants[0] == PackageManager.PERMISSION_GRANTED;
            PROBE.update(allowed ? "权限已获得。再次点击开始，才会打开热点。" : "权限未授予，未打开热点。");
        }
    }

    void render() {
        status.setText(PROBE.message);
        begin.setEnabled(PROBE.phase == Phase.IDLE);
        stop.setEnabled(PROBE.phase == Phase.PENDING || PROBE.phase == Phase.OPEN);
    }

    private enum Phase { IDLE, PENDING, OPEN, DRAINING }

    /** One request at a time, even if an Activity is recreated. Main looper only. */
    private static final class Coordinator {
        private static final long LIMIT_MS = 35_000L;
        private final Handler handler = new Handler(Looper.getMainLooper());
        private LocalHotspotProbeActivity viewer;
        private LocalHotspotProbeActivity owner;
        private WifiManager.LocalOnlyHotspotReservation reservation;
        private WifiManager.LocalOnlyHotspotCallback callback;
        private final Runnable timeout = () -> cancel(owner, "达到诊断时限");
        private Phase phase = Phase.IDLE;
        private String message = "准备就绪。诊断期间，请勿开启系统的普通热点。";

        void attach(LocalHotspotProbeActivity a) { viewer = a; a.render(); }

        void detach(LocalHotspotProbeActivity a) {
            if (viewer == a) viewer = null;
            if (owner == a && phase == Phase.DRAINING) owner = null;
        }

        void update(String text) {
            message = text;
            if (viewer != null) viewer.render();
        }

        void start(LocalHotspotProbeActivity a) {
            if (viewer != a || phase != Phase.IDLE) return;
            Context app = a.getApplicationContext();
            WifiManager wifi = app.getSystemService(WifiManager.class);
            if (wifi == null || Build.VERSION.SDK_INT < 31 || !wifi.isStaApConcurrencySupported()) {
                update("系统未报告可同时使用 Wi-Fi 和热点，未启动。 ");
                Log.w(TAG, "probe refused: STA+AP unavailable");
                return;
            }
            owner = a;
            phase = Phase.PENDING;
            update("正在请求本地热点，未启用转发。 ");
            Log.i(TAG, "probe requested; app sees VPN=" + seesVpn(app));
            callback = new WifiManager.LocalOnlyHotspotCallback() {
                @Override public void onStarted(WifiManager.LocalOnlyHotspotReservation r) {
                    if (callback != this) {
                        Log.w(TAG, "ignoring unexpected stale start callback");
                        return;
                    }
                    if (phase != Phase.PENDING || owner == null || viewer != owner) {
                        finishReservation(r, "诊断已取消；已释放迟到的热点申请。", "late reservation");
                        return;
                    }
                    SoftApConfiguration config = r.getSoftApConfiguration();
                    if (config == null || config.getSecurityType() == SoftApConfiguration.SECURITY_TYPE_OPEN) {
                        finishReservation(r, "热点安全配置不可用，已停止。", "unsecured reservation");
                        return;
                    }
                    reservation = r;
                    phase = Phase.OPEN;
                    update("本地热点已启动；不共享网络。诊断结束会自动关闭。");
                    Log.i(TAG, "local-only reservation open; secure=true; app sees VPN=" + seesVpn(app));
                }

                @Override public void onStopped() {
                    if (callback == this) reset("本地热点由系统停止。", "platform stopped");
                }

                @Override public void onFailed(int code) {
                    if (callback == this) reset("本地热点未启动或已中止（代码 " + code + "）。", "platform failure " + code);
                }
            };
            try {
                wifi.startLocalOnlyHotspot(callback, handler);
                handler.postDelayed(timeout, LIMIT_MS);
            } catch (RuntimeException ex) {
                reset("系统拒绝了本地热点请求，未启用转发。", "start exception " + ex.getClass().getSimpleName());
            }
        }

        void cancel(LocalHotspotProbeActivity a, String reason) {
            if (owner != a || phase == Phase.IDLE || phase == Phase.DRAINING) return;
            if (phase == Phase.PENDING) {
                phase = Phase.DRAINING;
                update(reason + "；等待系统完成申请后立即释放。");
                Log.i(TAG, "pending reservation cancellation");
            } else {
                finishReservation(reservation, reason + "；已释放本地热点。", "reservation stopped");
            }
        }

        private void finishReservation(WifiManager.LocalOnlyHotspotReservation r, String text, String event) {
            try {
                r.close();
                reset(text, event);
            } catch (RuntimeException error) {
                // Do not advertise success or allow a second session if close cannot be confirmed.
                phase = Phase.DRAINING;
                handler.removeCallbacks(timeout);
                update("暂不能确认热点已释放；请在系统热点界面检查。 ");
                Log.w(TAG, "reservation close not confirmed: " + error.getClass().getSimpleName());
            }
        }

        private void reset(String text, String event) {
            handler.removeCallbacks(timeout);
            owner = null;
            callback = null;
            reservation = null;
            phase = Phase.IDLE;
            update(text);
            Log.i(TAG, event);
        }

        private static boolean seesVpn(Context app) {
            ConnectivityManager cm = app.getSystemService(ConnectivityManager.class);
            if (cm == null) return false;
            Network current = cm.getActiveNetwork();
            NetworkCapabilities caps = current == null ? null : cm.getNetworkCapabilities(current);
            return caps != null && caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN);
        }
    }
}
