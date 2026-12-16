package com.sagi.widget;

import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.provider.MediaStore;
import android.widget.RemoteViews;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

public class SagiWidgetProvider extends AppWidgetProvider {
    private static final String ACTION_NEXT = "com.sagi.widget.NEXT_TRAINING";
    private static final String PREFS = "sagi_widget";
    private static final String KEY_INDEX = "training_index";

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

    @Override
    public void onUpdate(Context context, AppWidgetManager manager, int[] appWidgetIds) {
        for (int id : appWidgetIds) {
            updateWidget(context, manager, id);
        }
    }

    @Override
    public void onReceive(Context context, Intent intent) {
        super.onReceive(context, intent);
        if (ACTION_NEXT.equals(intent.getAction())) {
            int current = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getInt(KEY_INDEX, dailyIndex());
            int next = (current + 1) % TRAININGS.length;
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putInt(KEY_INDEX, next).apply();

            AppWidgetManager manager = AppWidgetManager.getInstance(context);
            int[] ids = manager.getAppWidgetIds(new ComponentName(context, SagiWidgetProvider.class));
            for (int id : ids) updateWidget(context, manager, id);
        }
    }

    private static void updateWidget(Context context, AppWidgetManager manager, int appWidgetId) {
        RemoteViews views = new RemoteViews(context.getPackageName(), R.layout.widget_sagi);

        String date = new SimpleDateFormat("M月d日 · E", Locale.CHINA).format(new Date());
        views.setTextViewText(R.id.date_text, date);

        int stored = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getInt(KEY_INDEX, -1);
        int index = stored >= 0 ? stored : dailyIndex();
        views.setTextViewText(R.id.training_title, TRAININGS[index][0]);
        views.setTextViewText(R.id.training_detail, TRAININGS[index][1]);

        Intent preMatch = new Intent(Intent.ACTION_VIEW, Uri.parse("https://sagi-pre-match-p4-r3-test.onrender.com/"));
        PendingIntent prePi = PendingIntent.getActivity(context, 10, preMatch,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        views.setOnClickPendingIntent(R.id.btn_prematch, prePi);

        Intent camera = new Intent(MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA);
        PendingIntent camPi = PendingIntent.getActivity(context, 11, camera,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        views.setOnClickPendingIntent(R.id.btn_camera, camPi);

        Intent next = new Intent(context, SagiWidgetProvider.class).setAction(ACTION_NEXT);
        PendingIntent nextPi = PendingIntent.getBroadcast(context, 12, next,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        views.setOnClickPendingIntent(R.id.btn_next, nextPi);
        views.setOnClickPendingIntent(R.id.training_card, nextPi);

        Intent weather = new Intent(context, MainActivity.class).putExtra("open_weather", true);
        PendingIntent weatherPi = PendingIntent.getActivity(context, 13, weather,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        views.setOnClickPendingIntent(R.id.weather_text, weatherPi);

        manager.updateAppWidget(appWidgetId, views);
    }

    private static int dailyIndex() {
        long day = System.currentTimeMillis() / 86400000L;
        return (int) (day % TRAININGS.length);
    }
}
