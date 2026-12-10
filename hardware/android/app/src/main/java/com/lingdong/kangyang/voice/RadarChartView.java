package com.lingdong.kangyang.voice;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.Typeface;
import android.util.AttributeSet;
import android.view.View;

/**
 * 轻量雷达图：用于「健康分析」的六维健康与五脏六腑。
 *
 * <p>纯 Canvas 绘制，不引第三方图表库；values 为 0–100，负数表示该轴无数据（画 0 并标注“待补”），
 * 避免把“没测到”伪装成“0 分”。</p>
 */
public class RadarChartView extends View {
    private String[] labels = new String[0];
    private float[] values = new float[0];

    private final Paint gridPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint axisPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint fillPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint linePaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint labelPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint valuePaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private int accent = 0xFF6C4CF1;

    public RadarChartView(Context context) {
        this(context, null);
    }

    public RadarChartView(Context context, AttributeSet attrs) {
        super(context, attrs);
        gridPaint.setStyle(Paint.Style.STROKE);
        gridPaint.setStrokeWidth(dp(1));
        gridPaint.setColor(0x1F000000);
        axisPaint.setStyle(Paint.Style.STROKE);
        axisPaint.setStrokeWidth(dp(1));
        axisPaint.setColor(0x22000000);
        fillPaint.setStyle(Paint.Style.FILL);
        fillPaint.setColor(withAlpha(accent, 0x38));
        linePaint.setStyle(Paint.Style.STROKE);
        linePaint.setStrokeWidth(dp(2));
        linePaint.setColor(accent);
        labelPaint.setColor(0xFF5F5B6B);
        labelPaint.setTextSize(sp(10));
        labelPaint.setTypeface(Typeface.create("sans-serif-medium", Typeface.NORMAL));
        valuePaint.setColor(0xFF2E2A3A);
        valuePaint.setTextSize(sp(10));
        valuePaint.setTypeface(Typeface.create("sans-serif", Typeface.BOLD));
    }

    public void setAccent(int color) {
        accent = color;
        fillPaint.setColor(withAlpha(accent, 0x38));
        linePaint.setColor(accent);
        invalidate();
    }

    /** labels 与 values 长度一致；values 取值 0–100，负数=无数据。 */
    public void setData(String[] labels, float[] values) {
        this.labels = labels == null ? new String[0] : labels;
        this.values = values == null ? new float[0] : values;
        invalidate();
    }

    private static int withAlpha(int color, int alpha) {
        return (color & 0x00FFFFFF) | (alpha << 24);
    }

    private float dp(float value) {
        return value * getResources().getDisplayMetrics().density;
    }

    private float sp(float value) {
        return value * getResources().getDisplayMetrics().scaledDensity;
    }

    @Override
    protected void onMeasure(int widthMeasureSpec, int heightMeasureSpec) {
        int width = MeasureSpec.getSize(widthMeasureSpec);
        int height = (int) Math.max(dp(230), Math.min(dp(320), width * 0.92f));
        setMeasuredDimension(width, height);
    }

    @Override
    protected void onDraw(Canvas canvas) {
        super.onDraw(canvas);
        int n = Math.min(labels.length, values.length);
        if (n < 3) return;
        float cx = getWidth() / 2f;
        float cy = getHeight() / 2f;
        float radius = Math.min(getWidth(), getHeight()) / 2f - dp(44);
        if (radius <= 0) return;

        for (int level = 1; level <= 4; level++) {
            canvas.drawPath(polygon(cx, cy, radius * level / 4f, n), gridPaint);
        }
        for (int i = 0; i < n; i++) {
            double angle = angle(i, n);
            canvas.drawLine(cx, cy,
                    cx + (float) Math.cos(angle) * radius,
                    cy + (float) Math.sin(angle) * radius, axisPaint);
        }

        Path valuePath = new Path();
        boolean started = false;
        for (int i = 0; i < n; i++) {
            double angle = angle(i, n);
            float value = values[i] < 0 ? 0 : Math.min(100, values[i]);
            float x = cx + (float) Math.cos(angle) * radius * value / 100f;
            float y = cy + (float) Math.sin(angle) * radius * value / 100f;
            if (!started) {
                valuePath.moveTo(x, y);
                started = true;
            } else {
                valuePath.lineTo(x, y);
            }
        }
        if (started) {
            valuePath.close();
            canvas.drawPath(valuePath, fillPaint);
            canvas.drawPath(valuePath, linePaint);
        }

        for (int i = 0; i < n; i++) {
            double angle = angle(i, n);
            float value = values[i] < 0 ? 0 : Math.min(100, values[i]);
            float x = cx + (float) Math.cos(angle) * radius * value / 100f;
            float y = cy + (float) Math.sin(angle) * radius * value / 100f;
            canvas.drawCircle(x, y, dp(2.6f), linePaint);

            float labelX = cx + (float) Math.cos(angle) * (radius + dp(20));
            float labelY = cy + (float) Math.sin(angle) * (radius + dp(17));
            float cos = (float) Math.cos(angle);
            Paint.Align align = cos > 0.25f ? Paint.Align.LEFT
                    : (cos < -0.25f ? Paint.Align.RIGHT : Paint.Align.CENTER);
            labelPaint.setTextAlign(align);
            valuePaint.setTextAlign(align);
            canvas.drawText(labels[i], labelX, labelY, labelPaint);
            String valueText = values[i] < 0 ? "待补" : String.valueOf(Math.round(values[i]));
            canvas.drawText(valueText, labelX, labelY + sp(12), valuePaint);
        }
    }

    private Path polygon(float cx, float cy, float radius, int n) {
        Path path = new Path();
        for (int i = 0; i < n; i++) {
            double angle = angle(i, n);
            float x = cx + (float) Math.cos(angle) * radius;
            float y = cy + (float) Math.sin(angle) * radius;
            if (i == 0) path.moveTo(x, y);
            else path.lineTo(x, y);
        }
        path.close();
        return path;
    }

    private double angle(int index, int count) {
        return -Math.PI / 2 + index * 2 * Math.PI / count;
    }
}
