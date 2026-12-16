package com.sagi.widget;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.provider.MediaStore;
import android.provider.Settings;
import android.view.View;
import android.view.Window;
import android.view.WindowInsets;
import android.view.WindowInsetsController;
import android.widget.TextView;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

public class MainActivity extends Activity {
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

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        enterImmersive();
        setContentView(R.layout.activity_main);

        trainingTitle = findViewById(R.id.trainingTitle);
        trainingDetail = findViewById(R.id.trainingDetail);

        long day = System.currentTimeMillis() / 86400000L;
        trainingIndex = (int) (day % TRAININGS.length);
        renderTraining();

        TextView date = findViewById(R.id.dateText);
        date.setText(new SimpleDateFormat("M月d日 · E", Locale.CHINA).format(new Date()));

        findViewById(R.id.nextTraining).setOnClickListener(v -> {
            trainingIndex = (trainingIndex + 1) % TRAININGS.length;
            renderTraining();
        });

        findViewById(R.id.trainingCard).setOnClickListener(v -> {
            trainingIndex = (trainingIndex + 1) % TRAININGS.length;
            renderTraining();
        });

        findViewById(R.id.preMatchButton).setOnClickListener(v ->
                startActivity(new Intent(Intent.ACTION_VIEW,
                        Uri.parse("https://sagi-pre-match-p4-r3-test.onrender.com/"))));

        findViewById(R.id.cameraButton).setOnClickListener(v -> openCamera());
        findViewById(R.id.filesButton).setOnClickListener(v -> openFiles());
        findViewById(R.id.weatherButton).setOnClickListener(v -> openWeather());
    }

    @Override
    protected void onResume() {
        super.onResume();
        enterImmersive();
    }

    @Override
    public void onWindowFocusChanged(boolean hasFocus) {
        super.onWindowFocusChanged(hasFocus);
        if (hasFocus) enterImmersive();
    }

    private void renderTraining() {
        trainingTitle.setText(TRAININGS[trainingIndex][0]);
        trainingDetail.setText(TRAININGS[trainingIndex][1]);
    }

    private void enterImmersive() {
        Window window = getWindow();
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setDecorFitsSystemWindows(false);
            WindowInsetsController controller = window.getInsetsController();
            if (controller != null) {
                controller.hide(WindowInsets.Type.statusBars() | WindowInsets.Type.navigationBars());
                controller.setSystemBarsBehavior(
                        WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
            }
        } else {
            window.getDecorView().setSystemUiVisibility(
                    View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY |
                    View.SYSTEM_UI_FLAG_FULLSCREEN |
                    View.SYSTEM_UI_FLAG_HIDE_NAVIGATION |
                    View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN |
                    View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION |
                    View.SYSTEM_UI_FLAG_LAYOUT_STABLE
            );
        }
    }

    private void openCamera() {
        Intent intent = new Intent(MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA);
        try {
            startActivity(intent);
        } catch (Exception e) {
            startActivity(new Intent(MediaStore.ACTION_IMAGE_CAPTURE));
        }
    }

    private void openFiles() {
        Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        intent.setType("*/*");
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        try {
            startActivity(intent);
        } catch (Exception e) {
            startActivity(new Intent(Settings.ACTION_INTERNAL_STORAGE_SETTINGS));
        }
    }

    private void openWeather() {
        String[] packages = new String[]{"com.coloros.weather2", "com.coloros.weather", "com.oplus.weather"};
        for (String pkg : packages) {
            Intent launch = getPackageManager().getLaunchIntentForPackage(pkg);
            if (launch != null) {
                startActivity(launch);
                return;
            }
        }
        startActivity(new Intent(Settings.ACTION_SETTINGS));
    }
}
