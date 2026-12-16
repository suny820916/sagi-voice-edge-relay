package com.sagi.widget;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;

public class BootReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        SharedPreferences prefs = context.getSharedPreferences("sagi_wallpaper_prefs", Context.MODE_PRIVATE);
        if (prefs.getBoolean("enabled", false)) {
            WallpaperScheduler.scheduleAll(context);
        }
    }
}
