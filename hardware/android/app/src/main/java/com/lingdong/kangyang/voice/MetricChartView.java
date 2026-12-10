package com.lingdong.kangyang.voice;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Path;
import android.util.AttributeSet;
import android.view.View;

import java.util.Locale;

/**
 * 极简趋势图：支持单序列柱状（步数/热量等累计值）或双序列折线（血压收缩/舒张）。
 * 无第三方依赖，纯 Canvas 绘制，用于各指标详情页。
 */
public class MetricChartView extends View {
    private float[] primary = new float[0];
    private float[] secondary = new float[0];
    private String[] xLabels = new String[0];
    private boolean barMode = true;
    private String legendPrimary = "";
    private String legendSecondary = "";
    private float minY = 0f;
    private float maxY = 100f;
    private int primaryColor = Color.parseColor("#6C4CF1");
    private int secondaryColor = Color.parseColor("#F0883E");

    private final Paint gridPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint axisPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint textPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint primaryPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint secondaryPaint = new Paint(Paint.ANTI_ALIAS_FLAG);

    public MetricChartView(Context context) {
        this(context, null);
    }

    public MetricChartView(Context context, AttributeSet attrs) {
        super(context, attrs);
        gridPaint.setColor(Color.parseColor("#E8E3F5"));
        gridPaint.setStrokeWidth(dp(1f));
        axisPaint.setColor(Color.parseColor("#C9C2DE"));
        axisPaint.setStrokeWidth(dp(1f));
        textPaint.setColor(Color.parseColor("#8C86A0"));
        textPaint.setTextSize(dp(9f));
        primaryPaint.setColor(primaryColor);
        primaryPaint.setStyle(Paint.Style.FILL);
        secondaryPaint.setColor(secondaryColor);
        secondaryPaint.setStyle(Paint.Style.STROKE);
        secondaryPaint.setStrokeWidth(dp(2f));
        setMinimumHeight((int) dp(170f));
    }

    public void setData(float[] primaryValues, float[] secondaryValues, String[] labels,
                        boolean bars, String legend1, String legend2, float min, float max) {
        this.primary = primaryValues == null ? new float[0] : primaryValues;
        this.secondary = secondaryValues == null ? new float[0] : secondaryValues;
        this.xLabels = labels == null ? new String[0] : labels;
        this.barMode = bars || secondary.length == 0;
        this.legendPrimary = legend1 == null ? "" : legend1;
        this.legendSecondary = legend2 == null ? "" : legend2;
        this.minY = min;
        this.maxY = max <= min ? min + 1f : max;
        invalidate();
    }

    /** 单条折线（问询页心率趋势卡）：没有 secondary 时也强制画折线，而不是柱状图。 */
    public void setLineData(float[] values, String[] labels, String legend, float min, float max) {
        this.primary = values == null ? new float[0] : values;
        this.secondary = new float[0];
        this.xLabels = labels == null ? new String[0] : labels;
        this.barMode = false;
        this.legendPrimary = legend == null ? "" : legend;
        this.legendSecondary = "";
        this.minY = min;
        this.maxY = max <= min ? min + 1f : max;
        invalidate();
    }

    @Override
    protected void onDraw(Canvas canvas) {
        super.onDraw(canvas);
        int w = getWidth();
        int h = getHeight();
        float left = dp(34f);
        float right = w - dp(8f);
        float top = dp(12f);
        float bottom = h - dp(22f);
        if (right <= left || bottom <= top) return;

        // 网格 + Y 轴刻度
        int gridLines = 4;
        for (int i = 0; i <= gridLines; i++) {
            float y = top + (bottom - top) * i / gridLines;
            canvas.drawLine(left, y, right, y, gridPaint);
            float value = maxY - (maxY - minY) * i / gridLines;
            textPaint.setTextAlign(Paint.Align.RIGHT);
            canvas.drawText(String.format(Locale.CHINA, "%.0f", value), left - dp(4f), y + dp(3f), textPaint);
        }

        if (primary.length == 0 && secondary.length == 0) {
            textPaint.setTextAlign(Paint.Align.CENTER);
            canvas.drawText("暂无趋势数据", (left + right) / 2f, (top + bottom) / 2f, textPaint);
            return;
        }

        if (barMode) {
            int n = primary.length;
            float slot = (right - left) / Math.max(1, n);
            float barWidth = Math.max(dp(3f), slot * 0.55f);
            for (int i = 0; i < n; i++) {
                float ratio = (primary[i] - minY) / (maxY - minY);
                ratio = Math.max(0f, Math.min(1f, ratio));
                float barHeight = (bottom - top) * ratio;
                float cx = left + slot * i + slot / 2f;
                canvas.drawRect(cx - barWidth / 2f, bottom - barHeight, cx + barWidth / 2f, bottom, primaryPaint);
            }
        } else {
            drawLine(canvas, primary, left, right, top, bottom, primaryPaint);
            if (secondary.length > 0) drawLine(canvas, secondary, left, right, top, bottom, secondaryPaint);
        }

        // X 轴标签（最多 5 个）
        if (xLabels.length > 0) {
            textPaint.setTextAlign(Paint.Align.CENTER);
            int step = Math.max(1, xLabels.length / 5);
            for (int i = 0; i < xLabels.length; i += step) {
                float x = xLabels.length == 1 ? (left + right) / 2f
                        : left + (right - left) * i / (xLabels.length - 1f);
                canvas.drawText(xLabels[i], x, h - dp(6f), textPaint);
            }
        }

        // 图例
        textPaint.setTextAlign(Paint.Align.LEFT);
        float legendY = top + dp(10f);
        if (!legendPrimary.isEmpty()) {
            primaryPaint.setStyle(barMode ? Paint.Style.FILL : Paint.Style.STROKE);
            float x = left + dp(2f);
            canvas.drawCircle(x, legendY - dp(3f), dp(3f), primaryPaint);
            canvas.drawText(legendPrimary, x + dp(8f), legendY, textPaint);
        }
        if (!legendSecondary.isEmpty() && secondary.length > 0) {
            float x = left + dp(80f);
            canvas.drawCircle(x, legendY - dp(3f), dp(3f), secondaryPaint);
            canvas.drawText(legendSecondary, x + dp(8f), legendY, textPaint);
        }
        primaryPaint.setStyle(Paint.Style.FILL);
    }

    private void drawLine(Canvas canvas, float[] values, float left, float right, float top, float bottom, Paint paint) {
        if (values.length == 0) return;
        Path path = new Path();
        float n = Math.max(1, values.length - 1);
        for (int i = 0; i < values.length; i++) {
            float ratio = (values[i] - minY) / (maxY - minY);
            ratio = Math.max(0f, Math.min(1f, ratio));
            float x = values.length == 1 ? (left + right) / 2f : left + (right - left) * i / n;
            float y = bottom - (bottom - top) * ratio;
            if (i == 0) path.moveTo(x, y);
            else path.lineTo(x, y);
        }
        paint.setStyle(Paint.Style.STROKE);
        canvas.drawPath(path, paint);
        paint.setStyle(Paint.Style.FILL);
    }

    private float dp(float value) {
        return value * getResources().getDisplayMetrics().density;
    }
}
