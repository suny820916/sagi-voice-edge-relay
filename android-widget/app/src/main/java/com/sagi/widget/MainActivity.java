package com.sagi.widget;

import android.app.Activity;
import android.app.role.RoleManager;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.provider.MediaStore;
import android.provider.Settings;
import android.view.MotionEvent;
import android.view.View;
import android.view.WindowManager;
import android.widget.TextView;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

public class MainActivity extends Activity {
    private static final int REQUEST_HOME_ROLE = 701;

    private static final String[][] TRAININGS = new String[][]{
            {"6 × 20 秒快速碎步", "20秒快 + 20秒走 · 6组 · 无器械"},
            {"5 × 30 秒侧向移动", "低重心横移 · 30秒做 + 30秒休 · 5组"},
            {"4 × 8 次单腿提膝", "左右各8次 · 控制落地 · 4组"},
            {"6 × 10 秒启动冲刺", "原地启动 · 10秒快 + 40秒恢复 · 6组"},
            {"3 × 45 秒核心稳定", "平板支撑或死虫 · 45秒做 + 30秒休"},
            {"4 × 12 次弹力带侧步", "小型弹力带可选 · 左右各12步 · 4组"},
            {"5 × 20 秒高频提膝", "前脚掌轻触地 · 20秒做 + 20秒休 · 5组"},
            {"4 × 30 秒影子防守", "后退 + 侧移 + 前压 · 30秒做 + 30秒休"}
    };

    private final Handler clockHandler = new Handler(Looper.getMainLooper());

    private int trainingIndex;
    private TextView trainingTitle;
    private TextView trainingDetail;
    private TextView dateText;
    private TextView clockD1;
    private TextView clockD2;
    private TextView clockD3;
    private TextView clockD4;

    private float swipeDownX;
    private float swipeDownY;
    private boolean swipeConsumed = false;

    private final Runnable clockTick = new Runnable() {
        @Override
        public void run() {
            updateClockAndDate();
            long now = System.currentTimeMillis();
            long delay = 60000L - (now % 60000L) + 60L;
            clockHandler.postDelayed(this, delay);
        }
    };

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        getWindow().addFlags(WindowManager.LayoutParams.FLAG_SHOW_WALLPAPER);
        setContentView(R.layout.activity_main);
        enterImmersive();

        trainingTitle = findViewById(R.id.trainingTitle);
        trainingDetail = findViewById(R.id.trainingDetail);
        dateText = findViewById(R.id.dateText);
        clockD1 = findViewById(R.id.clockD1);
        clockD2 = findViewById(R.id.clockD2);
        clockD3 = findViewById(R.id.clockD3);
        clockD4 = findViewById(R.id.clockD4);

        long day = System.currentTimeMillis() / 86400000L;
        trainingIndex = (int) (day % TRAININGS.length);
        renderTraining();
        updateClockAndDate();

        findViewById(R.id.nextTraining).setOnClickListener(v -> nextTraining());
        findViewById(R.id.trainingCard).setOnClickListener(v -> nextTraining());

        findViewById(R.id.preMatchButton).setOnClickListener(v ->
                openUrl("https://sagi-pre-match-p4-r3-test.onrender.com/"));
        findViewById(R.id.cameraButton).setOnClickListener(v -> openCamera());
        findViewById(R.id.appsButton).setOnClickListener(v -> openAppDrawer());
        findViewById(R.id.settingsButton).setOnClickListener(v ->
                startActivity(new Intent(Settings.ACTION_SETTINGS)));
        findViewById(R.id.weatherButton).setOnClickListener(v -> openWeather());

        // Keep HOME role behavior, but do not show any test/status copy on the home screen.
        if (!isHomeRoleHeld()) {
            findViewById(R.id.root).postDelayed(this::requestHomeRole, 700);
        }
    }

    @Override
    protected void onStart() {
        super.onStart();
        clockHandler.removeCallbacks(clockTick);
        clockHandler.post(clockTick);
    }

    @Override
    protected void onStop() {
        super.onStop();
        clockHandler.removeCallbacks(clockTick);
    }

    @Override
    protected void onResume() {
        super.onResume();
        enterImmersive();
        updateClockAndDate();
    }

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        enterImmersive();
        updateClockAndDate();
    }

    @Override
    public void onBackPressed() {
        // A launcher home screen should not close itself.
        // Back / edge-back on the HOME page simply stays on SAGI.
    }

    @Override
    public boolean dispatchTouchEvent(MotionEvent event) {
        final float density = getResources().getDisplayMetrics().density;
        final float minSwipe = 96f * density;
        final float maxHorizontal = 150f * density;
        final float systemGestureGuard = 92f * density;
        final float screenHeight = getResources().getDisplayMetrics().heightPixels;

        switch (event.getActionMasked()) {
            case MotionEvent.ACTION_DOWN:
                swipeDownX = event.getX();
                swipeDownY = event.getY();
                swipeConsumed = false;
                break;

            case MotionEvent.ACTION_MOVE:
                if (!swipeConsumed) {
                    float dx = event.getX() - swipeDownX;
                    float dy = event.getY() - swipeDownY;

                    // Swipe up from the usable home area opens SAGI Apps.
                    // The bottom ColorOS gesture strip is deliberately excluded.
                    if (swipeDownY < screenHeight - systemGestureGuard
                            && dy < -minSwipe
                            && Math.abs(dx) < maxHorizontal) {
                        swipeConsumed = true;
                        openAppDrawer();
                        return true;
                    }
                }
                break;

            case MotionEvent.ACTION_UP:
            case MotionEvent.ACTION_CANCEL:
                if (swipeConsumed) return true;
                break;
        }

        return super.dispatchTouchEvent(event);
    }

    @Override
    public void onWindowFocusChanged(boolean hasFocus) {
        super.onWindowFocusChanged(hasFocus);
        if (hasFocus) enterImmersive();
    }

    private void updateClockAndDate() {
        String hm = new SimpleDateFormat("HHmm", Locale.CHINA).format(new Date());
        if (hm.length() == 4) {
            clockD1.setText(String.valueOf(hm.charAt(0)));
            clockD2.setText(String.valueOf(hm.charAt(1)));
            clockD3.setText(String.valueOf(hm.charAt(2)));
            clockD4.setText(String.valueOf(hm.charAt(3)));
        }
        dateText.setText(new SimpleDateFormat("M月d日 · E", Locale.CHINA).format(new Date()));
    }

    private void nextTraining() {
        trainingIndex = (trainingIndex + 1) % TRAININGS.length;
        renderTraining();
    }

    private void renderTraining() {
        trainingTitle.setText(TRAININGS[trainingIndex][0]);
        trainingDetail.setText(TRAININGS[trainingIndex][1]);
    }

    private boolean isHomeRoleHeld() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            RoleManager rm = (RoleManager) getSystemService(ROLE_SERVICE);
            return rm != null
                    && rm.isRoleAvailable(RoleManager.ROLE_HOME)
                    && rm.isRoleHeld(RoleManager.ROLE_HOME);
        }

        Intent homeIntent = new Intent(Intent.ACTION_MAIN);
        homeIntent.addCategory(Intent.CATEGORY_HOME);
        if (getPackageManager().resolveActivity(homeIntent, 0) == null) return false;
        String pkg = getPackageManager().resolveActivity(homeIntent, 0).activityInfo.packageName;
        return getPackageName().equals(pkg);
    }

    private void requestHomeRole() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                RoleManager rm = (RoleManager) getSystemService(ROLE_SERVICE);
                if (rm != null && rm.isRoleAvailable(RoleManager.ROLE_HOME) && !rm.isRoleHeld(RoleManager.ROLE_HOME)) {
                    startActivityForResult(
                            rm.createRequestRoleIntent(RoleManager.ROLE_HOME),
                            REQUEST_HOME_ROLE
                    );
                    return;
                }
            }
            startActivity(new Intent(Settings.ACTION_HOME_SETTINGS));
        } catch (Exception ignored) { }
    }

    @SuppressWarnings("deprecation")
    private void enterImmersive() {
        // Keep the clean full-screen look, but do not force-hide the navigation
        // gesture area. ColorOS owns that strip and hiding it causes swipe conflicts.
        getWindow().getDecorView().setSystemUiVisibility(
                View.SYSTEM_UI_FLAG_FULLSCREEN |
                View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN |
                View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION |
                View.SYSTEM_UI_FLAG_LAYOUT_STABLE
        );
    }

    private void openAppDrawer() {
        try {
            startActivity(new Intent(this, AppDrawerActivity.class));
        } catch (Exception ignored) { }
    }

    private void openUrl(String url) {
        try {
            startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(url)));
        } catch (Exception ignored) { }
    }

    private void openCamera() {
        try {
            startActivity(new Intent(MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA));
        } catch (Exception e) {
            try {
                startActivity(new Intent(MediaStore.ACTION_IMAGE_CAPTURE));
            } catch (Exception ignored) { }
        }
    }

    private void openWeather() {
        String[] packages = new String[]{
                "com.coloros.weather2",
                "com.coloros.weather",
                "com.oplus.weather"
        };
        for (String pkg : packages) {
            try {
                Intent launch = getPackageManager().getLaunchIntentForPackage(pkg);
                if (launch != null) {
                    startActivity(launch);
                    return;
                }
            } catch (Exception ignored) { }
        }
        try {
            startActivity(new Intent(Settings.ACTION_SETTINGS));
        } catch (Exception ignored) { }
    }
}
