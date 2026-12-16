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
        title.setText("SAGI · TODAY V0.2");
        title.setTextColor(Color.WHITE);
        title.setTextSize(28);
        title.setTypeface(null, 1);
        root.addView(title, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));

        TextView body = new TextView(this);
        body.setText("Find X6 整页桌面版已安装。\n\n打开 OPPO Widget Launcher → 找到 ‘SAGI · TODAY’ → 拖到一个空白桌面页。\n\nV0.2：\n• 5×6 整页目标尺寸\n• 原始 A·DOT Logo\n• 24 小时时钟 / 日期\n• 每日足球体能训练\n• 赛前 / 相机 / 换一练");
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
