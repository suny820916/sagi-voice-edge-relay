package com.sagi.widget;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Path;
import android.util.AttributeSet;
import android.view.View;

public class RoundClockView extends View {
    private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Path path = new Path();
    private String time = "0941";

    private final int[] colors = new int[]{
            Color.rgb(169, 141, 255),
            Color.rgb(230, 94, 184),
            Color.rgb(112, 70, 240),
            Color.rgb(174, 47, 184)
    };

    public RoundClockView(Context context) {
        super(context);
        init();
    }

    public RoundClockView(Context context, AttributeSet attrs) {
        super(context, attrs);
        init();
    }

    public RoundClockView(Context context, AttributeSet attrs, int defStyleAttr) {
        super(context, attrs, defStyleAttr);
        init();
    }

    private void init() {
        paint.setStyle(Paint.Style.STROKE);
        paint.setStrokeCap(Paint.Cap.ROUND);
        paint.setStrokeJoin(Paint.Join.ROUND);
    }

    public void setTime(String hhmm) {
        if (hhmm != null && hhmm.length() == 4) {
            time = hhmm;
            invalidate();
        }
    }

    @Override
    protected void onDraw(Canvas canvas) {
        super.onDraw(canvas);

        float w = getWidth();
        float h = getHeight();
        if (w <= 0 || h <= 0) return;

        float sidePad = w * 0.015f;
        float colonW = w * 0.10f;
        float digitW = (w - sidePad * 2f - colonW) / 4f;
        float digitH = h * 0.88f;
        float top = (h - digitH) / 2f;

        float x = sidePad;
        drawDigit(canvas, time.charAt(0), x, top, digitW, digitH, colors[0]); x += digitW;
        drawDigit(canvas, time.charAt(1), x, top, digitW, digitH, colors[1]); x += digitW;

        paint.setStyle(Paint.Style.FILL);
        paint.setColor(Color.argb(225, 240, 240, 240));
        float cx = x + colonW / 2f;
        float r = Math.max(7f, Math.min(colonW * 0.24f, digitH * 0.075f));
        canvas.drawCircle(cx, top + digitH * 0.36f, r, paint);
        paint.setColor(Color.argb(195, 240, 240, 240));
        canvas.drawCircle(cx, top + digitH * 0.66f, r, paint);
        paint.setStyle(Paint.Style.STROKE);
        x += colonW;

        drawDigit(canvas, time.charAt(2), x, top, digitW, digitH, colors[2]); x += digitW;
        drawDigit(canvas, time.charAt(3), x, top, digitW, digitH, colors[3]);
    }

    private void setup(float digitW, float digitH, int color) {
        paint.setStyle(Paint.Style.STROKE);
        paint.setStrokeCap(Paint.Cap.ROUND);
        paint.setStrokeJoin(Paint.Join.ROUND);
        paint.setColor(color);
        paint.setStrokeWidth(Math.max(18f, Math.min(digitW, digitH) * 0.24f));
    }

    private void drawDigit(Canvas c, char d, float x, float y, float w, float h, int color) {
        setup(w, h, color);

        float l = x + w * 0.24f;
        float r = x + w * 0.76f;
        float t = y + h * 0.12f;
        float b = y + h * 0.88f;
        float m = y + h * 0.50f;
        float cx = x + w * 0.50f;

        path.reset();

        switch (d) {
            case '0':
                path.moveTo(cx, t);
                path.cubicTo(r, t, r, t + h * 0.18f, r, m);
                path.cubicTo(r, b - h * 0.18f, r, b, cx, b);
                path.cubicTo(l, b, l, b - h * 0.18f, l, m);
                path.cubicTo(l, t + h * 0.18f, l, t, cx, t);
                c.drawPath(path, paint);
                break;

            case '1':
                c.drawLine(cx - w * 0.10f, t + h * 0.10f, cx + w * 0.07f, t, paint);
                c.drawLine(cx + w * 0.07f, t, cx + w * 0.07f, b, paint);
                break;

            case '2':
                path.moveTo(l, t + h * 0.08f);
                path.cubicTo(cx, t - h * 0.02f, r, t + h * 0.02f, r, t + h * 0.22f);
                path.cubicTo(r, t + h * 0.34f, cx + w * 0.10f, m - h * 0.04f, l, b);
                path.lineTo(r, b);
                c.drawPath(path, paint);
                break;

            case '3':
                path.moveTo(l + w * 0.06f, t + h * 0.02f);
                path.cubicTo(r, t, r, t + h * 0.22f, cx + w * 0.05f, m);
                path.cubicTo(r, m, r, b, l + w * 0.06f, b);
                c.drawPath(path, paint);
                break;

            case '4':
                c.drawLine(r - w * 0.04f, t, r - w * 0.04f, b, paint);
                c.drawLine(l, m + h * 0.06f, r, m + h * 0.06f, paint);
                c.drawLine(l, m + h * 0.06f, r - w * 0.05f, t, paint);
                break;

            case '5':
                path.moveTo(r, t);
                path.lineTo(l, t);
                path.lineTo(l, m - h * 0.02f);
                path.cubicTo(l + w * 0.12f, m - h * 0.08f, r, m - h * 0.05f, r, m + h * 0.16f);
                path.cubicTo(r, b, cx, b, l, b - h * 0.02f);
                c.drawPath(path, paint);
                break;

            case '6':
                path.moveTo(r - w * 0.02f, t + h * 0.02f);
                path.cubicTo(l, t + h * 0.16f, l, m, l, m + h * 0.14f);
                path.cubicTo(l, b, r, b, r, m + h * 0.16f);
                path.cubicTo(r, m - h * 0.02f, l + w * 0.04f, m - h * 0.02f, l, m + h * 0.10f);
                c.drawPath(path, paint);
                break;

            case '7':
                c.drawLine(l, t, r, t, paint);
                c.drawLine(r, t, l + w * 0.15f, b, paint);
                break;

            case '8':
                path.moveTo(cx, t);
                path.cubicTo(r, t, r, m - h * 0.04f, cx, m - h * 0.02f);
                path.cubicTo(l, m - h * 0.04f, l, t, cx, t);
                c.drawPath(path, paint);
                path.reset();
                path.moveTo(cx, m + h * 0.02f);
                path.cubicTo(r, m + h * 0.02f, r, b, cx, b);
                path.cubicTo(l, b, l, m + h * 0.02f, cx, m + h * 0.02f);
                c.drawPath(path, paint);
                break;

            case '9':
                path.moveTo(l + w * 0.02f, b - h * 0.02f);
                path.cubicTo(r, b - h * 0.18f, r, m, r, m - h * 0.14f);
                path.cubicTo(r, t, l, t, l, m - h * 0.14f);
                path.cubicTo(l, m + h * 0.04f, r - w * 0.04f, m + h * 0.04f, r, m - h * 0.10f);
                c.drawPath(path, paint);
                break;

            default:
                c.drawCircle(cx, m, Math.min(w, h) * 0.18f, paint);
        }
    }
}
