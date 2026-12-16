package com.sagi.widget;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.provider.Settings;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.graphics.Color;
import android.view.Gravity;
import android.view.ViewGroup;

public class MainActivity extends Activity {
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        if (getIntent().getBooleanExtra("open_weather", false)) {
            openWeather();
        }

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(48, 72, 48, 48);
        root.setBackgroundColor(Color.rgb(17, 18, 22));

        TextView title = new TextView(this);
        title.setText("SAGI · TODAY");
        title.setTextColor(Color.WHITE);
        title.setTextSize(28);
        title.setTypeface(null, 1);
        root.addView(title, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));

        TextView body = new TextView(this);
        body.setText("已安装标准 Android 小组件。\n\n打开 OPPO Widget Launcher → 找到 ‘SAGI · TODAY’ → 长按拖到桌面。\n\n组件功能：\n• 24 小时时钟 / 日期\n• 每日足球体能训练\n• 点击训练卡换下一练\n• 赛前：打开 SAGI PRE‑MATCH\n• 相机：打开系统相机\n• 天气：尝试打开系统天气");
        body.setTextColor(Color.rgb(210,210,215));
        body.setTextSize(17);
        body.setGravity(Gravity.START);
        LinearLayout.LayoutParams bodyParams = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        bodyParams.topMargin = 36;
        root.addView(body, bodyParams);

        setContentView(root);
    }

    private void openWeather() {
        String[] packages = new String[]{"com.coloros.weather2", "com.coloros.weather", "com.oplus.weather"};
        for (String pkg : packages) {
            Intent launch = getPackageManager().getLaunchIntentForPackage(pkg);
            if (launch != null) {
                startActivity(launch);
                finish();
                return;
            }
        }
        Intent settings = new Intent(Settings.ACTION_SETTINGS);
        startActivity(settings);
        finish();
    }
}
