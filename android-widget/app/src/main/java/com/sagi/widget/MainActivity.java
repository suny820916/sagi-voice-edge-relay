package com.sagi.widget;

import android.app.Activity;
import android.app.role.RoleManager;
import android.content.Intent;
import android.content.SharedPreferences;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.provider.MediaStore;
import android.provider.Settings;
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

    private int trainingIndex;
    private TextView trainingTitle;
    private TextView trainingDetail;
    private TextView launcherStatus;
    private SharedPreferences prefs;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        getWindow().addFlags(WindowManager.LayoutParams.FLAG_SHOW_WALLPAPER);
        setContentView(R.layout.activity_main);
        enterImmersive();

        prefs = getSharedPreferences("sagi_launcher", MODE_PRIVATE);
        trainingTitle = findViewById(R.id.trainingTitle);
        trainingDetail = findViewById(R.id.trainingDetail);
        launcherStatus = findViewById(R.id.launcherStatus);

        long day = System.currentTimeMillis() / 86400000L;
        trainingIndex = (int) (day % TRAININGS.length);
        renderTraining();

        TextView date = findViewById(R.id.dateText);
        date.setText(new SimpleDateFormat("M月d日 · E", Locale.CHINA).format(new Date()));

        findViewById(R.id.nextTraining).setOnClickListener(v -> nextTraining());
        findViewById(R.id.trainingCard).setOnClickListener(v -> nextTraining());

        findViewById(R.id.preMatchButton).setOnClickListener(v ->
                openUrl("https://sagi-pre-match-p4-r3-test.onrender.com/"));
        findViewById(R.id.cameraButton).setOnClickListener(v -> openCamera());
        findViewById(R.id.appsButton).setOnClickListener(v ->
                startActivity(new Intent(this, AppDrawerActivity.class)));
        findViewById(R.id.settingsButton).setOnClickListener(v ->
                startActivity(new Intent(Settings.ACTION_SETTINGS)));
        findViewById(R.id.weatherButton).setOnClickListener(v -> openWeather());

        launcherStatus.setOnClickListener(v -> requestHomeRole());

        updateHomeStatus();

        if (!isHomeRoleHeld() && !prefs.getBoolean("role_prompted_once", false)) {
            prefs.edit().putBoolean("role_prompted_once", true).apply();
            launcherStatus.postDelayed(this::requestHomeRole, 650);
        }
    }

    @Override
    protected void onResume() {
        super.onResume();
        enterImmersive();
        updateHomeStatus();
    }

    @Override
    public void onWindowFocusChanged(boolean hasFocus) {
        super.onWindowFocusChanged(hasFocus);
        if (hasFocus) enterImmersive();
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode == REQUEST_HOME_ROLE) {
            updateHomeStatus();
        }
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

    private void updateHomeStatus() {
        if (launcherStatus == null) return;
        if (isHomeRoleHeld()) {
            launcherStatus.setText("● SAGI 已是默认桌面 · 解锁 / Home 都会回到这里");
        } else {
            launcherStatus.setText("○ 还不是默认桌面 · 点这里设为 SAGI");
        }
    }

    private void requestHomeRole() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                RoleManager rm = (RoleManager) getSystemService(ROLE_SERVICE);
                if (rm != null && rm.isRoleAvailable(RoleManager.ROLE_HOME)) {
                    if (!rm.isRoleHeld(RoleManager.ROLE_HOME)) {
                        startActivityForResult(
                                rm.createRequestRoleIntent(RoleManager.ROLE_HOME),
                                REQUEST_HOME_ROLE
                        );
                        return;
                    }
                    updateHomeStatus();
                    return;
                }
            }

            startActivity(new Intent(Settings.ACTION_HOME_SETTINGS));
        } catch (Exception e) {
            try {
                Intent intent = new Intent(Settings.ACTION_HOME_SETTINGS);
                startActivity(intent);
            } catch (Exception ignored) {
                try {
                    startActivity(new Intent(Settings.ACTION_SETTINGS));
                } catch (Exception ignoredAgain) { }
            }
        }
    }

    @SuppressWarnings("deprecation")
    private void enterImmersive() {
        getWindow().getDecorView().setSystemUiVisibility(
                View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY |
                View.SYSTEM_UI_FLAG_FULLSCREEN |
                View.SYSTEM_UI_FLAG_HIDE_NAVIGATION |
                View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN |
                View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION |
                View.SYSTEM_UI_FLAG_LAYOUT_STABLE
        );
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
