package com.sagi.widget;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.app.WallpaperManager;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.net.Uri;

import java.io.InputStream;
import java.util.Calendar;

public final class WallpaperScheduler {
    private static final String PREFS = "sagi_wallpaper_prefs";
    private static final int[] DEFAULT_H = {6, 10, 18, 22};
    private static final int[] DEFAULT_M = {30, 0, 30, 30};

    private WallpaperScheduler() {}

    public static void scheduleAll(Context context) {
        for (int i = 0; i < 4; i++) scheduleSlot(context, i);
    }

    public static void scheduleSlot(Context context, int slot) {
        SharedPreferences prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        if (!prefs.getBoolean("enabled", false)) return;

        int h = prefs.getInt("hour_" + slot, DEFAULT_H[slot]);
        int m = prefs.getInt("min_" + slot, DEFAULT_M[slot]);

        Calendar next = Calendar.getInstance();
        next.set(Calendar.HOUR_OF_DAY, h);
        next.set(Calendar.MINUTE, m);
        next.set(Calendar.SECOND, 0);
        next.set(Calendar.MILLISECOND, 0);
        if (next.getTimeInMillis() <= System.currentTimeMillis()) {
            next.add(Calendar.DAY_OF_YEAR, 1);
        }

        AlarmManager am = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
        if (am == null) return;

        Intent intent = new Intent(context, WallpaperAlarmReceiver.class);
        intent.setAction("com.sagi.wallpaper.APPLY_SLOT");
        intent.putExtra("slot", slot);

        PendingIntent pi = PendingIntent.getBroadcast(
                context,
                9000 + slot,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE
        );

        am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.getTimeInMillis(), pi);
    }

    public static void cancelAll(Context context) {
        AlarmManager am = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
        if (am == null) return;
        for (int slot = 0; slot < 4; slot++) {
            Intent intent = new Intent(context, WallpaperAlarmReceiver.class);
            intent.setAction("com.sagi.wallpaper.APPLY_SLOT");
            PendingIntent pi = PendingIntent.getBroadcast(
                    context,
                    9000 + slot,
                    intent,
                    PendingIntent.FLAG_NO_CREATE | PendingIntent.FLAG_IMMUTABLE
            );
            if (pi != null) am.cancel(pi);
        }
    }

    public static int currentSlot(Context context) {
        SharedPreferences prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        Calendar now = Calendar.getInstance();
        int nowMinutes = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE);

        int bestSlot = -1;
        int bestTime = -1;
        for (int i = 0; i < 4; i++) {
            int t = prefs.getInt("hour_" + i, DEFAULT_H[i]) * 60
                    + prefs.getInt("min_" + i, DEFAULT_M[i]);
            if (t <= nowMinutes && t > bestTime) {
                bestTime = t;
                bestSlot = i;
            }
        }

        if (bestSlot >= 0) return bestSlot;

        int latestSlot = 0;
        int latestTime = -1;
        for (int i = 0; i < 4; i++) {
            int t = prefs.getInt("hour_" + i, DEFAULT_H[i]) * 60
                    + prefs.getInt("min_" + i, DEFAULT_M[i]);
            if (t > latestTime) {
                latestTime = t;
                latestSlot = i;
            }
        }
        return latestSlot;
    }

    public static boolean applySlot(Context context, int slot) {
        SharedPreferences prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        String raw = prefs.getString("uri_" + slot, null);

        if (raw == null) {
            for (int delta = 1; delta < 4; delta++) {
                int fallback = (slot - delta + 4) % 4;
                raw = prefs.getString("uri_" + fallback, null);
                if (raw != null) {
                    slot = fallback;
                    break;
                }
            }
        }

        if (raw == null) return false;

        try (InputStream in = context.getContentResolver().openInputStream(Uri.parse(raw))) {
            if (in == null) return false;
            WallpaperManager wm = WallpaperManager.getInstance(context);
            int which = WallpaperManager.FLAG_SYSTEM;
            if (prefs.getBoolean("also_lock", false)) {
                which |= WallpaperManager.FLAG_LOCK;
            }
            wm.setStream(in, null, true, which);
            prefs.edit().putInt("last_applied_slot", slot).apply();
            return true;
        } catch (Exception e) {
            return false;
        }
    }
}
