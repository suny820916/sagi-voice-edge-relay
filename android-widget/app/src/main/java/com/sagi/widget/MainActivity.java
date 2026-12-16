package com.sagi.widget;

import android.app.Activity;
import android.app.TimePickerDialog;
import android.app.WallpaperManager;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.drawable.Drawable;
import android.net.Uri;
import android.os.Bundle;
import android.provider.Settings;
import android.view.View;
import android.widget.CheckBox;
import android.widget.ImageView;
import android.widget.TextView;
import android.widget.Toast;

import java.io.InputStream;
import java.util.Calendar;
import java.util.Locale;

public class MainActivity extends Activity {
    private static final int PICK_BASE = 500;
    private static final String PREFS = "sagi_wallpaper_prefs";
    private static final int[] DEFAULT_H = {6, 10, 18, 22};
    private static final int[] DEFAULT_M = {30, 0, 30, 30};

    private final TextView[] timeViews = new TextView[4];
    private final TextView[] pickViews = new TextView[4];
    private final ImageView[] thumbs = new ImageView[4];
    private TextView statusText;
    private TextView enableButton;
    private CheckBox lockCheck;
    private SharedPreferences prefs;
    private int pendingSlot = -1;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_main);

        prefs = getSharedPreferences(PREFS, MODE_PRIVATE);
        statusText = findViewById(R.id.statusText);
        enableButton = findViewById(R.id.enableButton);
        lockCheck = findViewById(R.id.lockCheck);

        timeViews[0] = findViewById(R.id.time0);
        timeViews[1] = findViewById(R.id.time1);
        timeViews[2] = findViewById(R.id.time2);
        timeViews[3] = findViewById(R.id.time3);

        pickViews[0] = findViewById(R.id.pick0);
        pickViews[1] = findViewById(R.id.pick1);
        pickViews[2] = findViewById(R.id.pick2);
        pickViews[3] = findViewById(R.id.pick3);

        thumbs[0] = findViewById(R.id.thumb0);
        thumbs[1] = findViewById(R.id.thumb1);
        thumbs[2] = findViewById(R.id.thumb2);
        thumbs[3] = findViewById(R.id.thumb3);

        lockCheck.setChecked(prefs.getBoolean("also_lock", false));
        lockCheck.setOnCheckedChangeListener((buttonView, isChecked) ->
                prefs.edit().putBoolean("also_lock", isChecked).apply());

        for (int i = 0; i < 4; i++) {
            final int slot = i;
            timeViews[i].setOnClickListener(v -> chooseTime(slot));
            pickViews[i].setOnClickListener(v -> chooseImage(slot));
        }

        enableButton.setOnClickListener(v -> toggleEnabled());
        findViewById(R.id.applyNowButton).setOnClickListener(v -> applyCurrentSlot(true));
        findViewById(R.id.settingsButton).setOnClickListener(v -> openAppSettings());

        refreshUi();
    }

    @Override
    protected void onResume() {
        super.onResume();
        refreshUi();
    }

    private void refreshUi() {
        for (int i = 0; i < 4; i++) {
            int h = prefs.getInt("hour_" + i, DEFAULT_H[i]);
            int m = prefs.getInt("min_" + i, DEFAULT_M[i]);
            timeViews[i].setText(String.format(Locale.CHINA, "%02d:%02d", h, m));

            String raw = prefs.getString("uri_" + i, null);
            if (raw != null) {
                pickViews[i].setText("已选择 · 更换");
                try {
                    thumbs[i].setImageURI(Uri.parse(raw));
                } catch (Exception e) {
                    thumbs[i].setImageResource(R.drawable.ic_sagi);
                }
            } else {
                pickViews[i].setText("选择壁纸");
                thumbs[i].setImageResource(R.drawable.ic_sagi);
            }
        }

        boolean enabled = prefs.getBoolean("enabled", false);
        enableButton.setText(enabled ? "关闭自动轮换" : "开启自动轮换");

        int selected = countSelected();
        if (enabled) {
            statusText.setText("运行中 · 已选择 " + selected + "/4 张 · 下一次会按设定时段自动切换");
        } else {
            statusText.setText("未启用 · 已选择 " + selected + "/4 张");
        }
    }

    private int countSelected() {
        int count = 0;
        for (int i = 0; i < 4; i++) {
            if (prefs.getString("uri_" + i, null) != null) count++;
        }
        return count;
    }

    private void chooseTime(int slot) {
        int h = prefs.getInt("hour_" + slot, DEFAULT_H[slot]);
        int m = prefs.getInt("min_" + slot, DEFAULT_M[slot]);
        new TimePickerDialog(this, (view, hourOfDay, minute) -> {
            prefs.edit()
                    .putInt("hour_" + slot, hourOfDay)
                    .putInt("min_" + slot, minute)
                    .apply();
            if (prefs.getBoolean("enabled", false)) {
                WallpaperScheduler.scheduleSlot(this, slot);
            }
            refreshUi();
        }, h, m, true).show();
    }

    private void chooseImage(int slot) {
        pendingSlot = slot;
        Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        intent.setType("image/*");
        intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION);
        startActivityForResult(intent, PICK_BASE + slot);
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (resultCode != RESULT_OK || data == null || data.getData() == null) return;

        int slot = requestCode - PICK_BASE;
        if (slot < 0 || slot > 3) slot = pendingSlot;
        if (slot < 0 || slot > 3) return;

        Uri uri = data.getData();
        try {
            getContentResolver().takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION);
        } catch (Exception ignored) { }

        prefs.edit().putString("uri_" + slot, uri.toString()).apply();
        refreshUi();
    }

    private void toggleEnabled() {
        boolean now = !prefs.getBoolean("enabled", false);
        if (now && countSelected() == 0) {
            Toast.makeText(this, "先至少选择一张壁纸", Toast.LENGTH_SHORT).show();
            return;
        }

        prefs.edit().putBoolean("enabled", now).apply();
        if (now) {
            WallpaperScheduler.scheduleAll(this);
            applyCurrentSlot(false);
            Toast.makeText(this, "SAGI 自动壁纸已开启", Toast.LENGTH_SHORT).show();
        } else {
            WallpaperScheduler.cancelAll(this);
            Toast.makeText(this, "已关闭自动轮换", Toast.LENGTH_SHORT).show();
        }
        refreshUi();
    }

    private void applyCurrentSlot(boolean toast) {
        int slot = WallpaperScheduler.currentSlot(this);
        if (WallpaperScheduler.applySlot(this, slot)) {
            if (toast) Toast.makeText(this, "已应用当前时段壁纸", Toast.LENGTH_SHORT).show();
        } else if (toast) {
            Toast.makeText(this, "当前时段还没有选择壁纸", Toast.LENGTH_SHORT).show();
        }
    }

    private void openAppSettings() {
        try {
            Intent intent = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS);
            intent.setData(Uri.parse("package:" + getPackageName()));
            startActivity(intent);
        } catch (Exception ignored) { }
    }
}
