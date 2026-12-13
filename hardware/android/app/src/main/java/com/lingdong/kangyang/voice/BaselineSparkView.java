package com.lingdong.kangyang.voice;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.DashPathEffect;
import android.graphics.Paint;
import android.graphics.Path;
import android.util.AttributeSet;
import android.view.View;

/**
 * 首页「个人基线趋势」迷你折线（2026-12-11）。
 *
 * <p>三类要素：
 * <ul>
 *   <li>折线：近 N 天该指标的日均值；</li>
 *   <li>基线带：以个人基线的 ±6% 画一条浅色横带，表示"平时大概在这个区间"；</li>
 *   <li>预警线：虚线，超过它就该复核（血压 140 / 心率 110）。</li>
 * </ul>
 *
 * <p>只负责画图，不做任何医学判断；阈值与口径由调用方（{@link HomeFragment}）给出，
 * 页面底部另有「趋势参考，不替代临床测量」的说明。
 */
public class BaselineSparkView extends View {

    private final Paint linePaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint dotPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint bandPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint thresholdPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint labelPaint = new Paint(Paint.ANTI_ALIAS_FLAG);

    private float[] values = new float[0];
    private float baseline = Float.NaN;
    private float threshold = Float.NaN;
    private String thresholdLabel = "";
    /** 横轴日期标签（与 values 一一对应；2026-12-11 用户要求折线上面要有日期）。 */
    private String[] dates = new String[0];
    private final Paint datePaint = new Paint(Paint.ANTI_ALIAS_FLAG);

    /** 复用的路径对象：避免 onDraw 里分配（lint DrawAllocation）。 */
    private final Path linePath = new Path();

    public BaselineSparkView(Context context) {
        this(context, null);
    }

    public BaselineSparkView(Context context, AttributeSet attrs) {
        super(context, attrs);
        linePaint.setStyle(Paint.Style.STROKE);
        linePaint.setStrokeWidth(dp(2f));
        linePaint.setStrokeJoin(Paint.Join.ROUND);
        linePaint.setStrokeCap(Paint.Cap.ROUND);

        thresholdPaint.setStyle(Paint.Style.STROKE);
        thresholdPaint.setStrokeWidth(dp(1.2f));
        thresholdPaint.setPathEffect(new DashPathEffect(new float[]{dp(5f), dp(4f)}, 0f));

        bandPaint.setStyle(Paint.Style.FILL);
        dotPaint.setStyle(Paint.Style.FILL);

        labelPaint.setTextSize(dp(9f));
        labelPaint.setTextAlign(Paint.Align.RIGHT);

        datePaint.setTextSize(dp(9f));
        datePaint.setTextAlign(Paint.Align.LEFT);
        datePaint.setColor(0xFF8A8AA3);
    }

    /** 设置数据；values 为空或 baseline 非法时退化为只画折线。 */
    public void setData(float[] values, float baseline, float threshold) {
        setData(values, baseline, threshold, "");
    }

    /** @param thresholdLabel 阈值贴顶显示时画在右上角的小标注（如 "140"） */
    public void setData(float[] values, float baseline, float threshold, String thresholdLabel) {
        this.values = values == null ? new float[0] : values;
        this.baseline = baseline;
        this.threshold = threshold;
        this.thresholdLabel = thresholdLabel == null ? "" : thresholdLabel;
        invalidate();
    }

    /** 日期文字颜色（默认用中性灰，避免和预警线橙色混淆）。 */
    public void setDateColor(int color) {
        datePaint.setColor(color);
        invalidate();
    }

    /** 设置横轴日期（与 values 一一对应，可为 null）。 */
    public void setDates(String[] dates) {
        this.dates = dates == null ? new String[0] : dates;
        invalidate();
    }

    public void setColors(int lineColor, int bandColor, int thresholdColor, int dotColor) {
        linePaint.setColor(lineColor);
        bandPaint.setColor(bandColor);
        thresholdPaint.setColor(thresholdColor);
        dotPaint.setColor(dotColor);
        labelPaint.setColor(thresholdColor);
        invalidate();
    }

    private float dp(float value) {
        return value * getResources().getDisplayMetrics().density;
    }

    @Override
    protected void onDraw(Canvas canvas) {
        super.onDraw(canvas);
        int n = values.length;
        if (n < 2) return;

        // 先只看数据本身的范围
        float dataMin = Float.MAX_VALUE;
        float dataMax = -Float.MAX_VALUE;
        for (float v : values) {
            dataMin = Math.min(dataMin, v);
            dataMax = Math.max(dataMax, v);
        }
        if (dataMax - dataMin < 0.001f) dataMax = dataMin + 1f;

        boolean hasThreshold = !Float.isNaN(threshold) && threshold > 0f;
        // 阈值离数据太远时**贴顶显示**，纵向范围只按数据算，
        // 否则折线会被阈值撑到一条压扁的直线（实测血压 110–120 配 140 阈值时占掉 40% 高度）。
        boolean clampThreshold = false;
        if (hasThreshold) {
            float limit = dataMax + Math.max((dataMax - dataMin) * 0.35f, Math.abs(dataMax) * 0.15f);
            clampThreshold = threshold > limit;
        }

        float padLeft = dp(2f);
        float padRight = dp(10f);   // 末尾圆点需要留空间
        // 贴顶时给右上角的小标注预留一行，避免压住折线
        // 日期画在折线图上方一行：必须预留顶部空间，否则会被折线/阈值标注压住。
        float padTop = dp(8f);
        if (dates.length >= 2) padTop += dp(14f);
        if (clampThreshold) padTop += dp(8f);
        float padBottom = dp(8f);
        float width = getWidth() - padLeft - padRight;
        float height = getHeight() - padTop - padBottom;
        if (width <= 0 || height <= 0) return;

        float min = dataMin;
        float max = clampThreshold ? dataMax : (hasThreshold ? Math.max(dataMax, threshold) : dataMax);
        float span = max - min;
        min -= span * 0.08f;
        max += span * 0.08f;
        span = max - min;

        float stepX = n > 1 ? width / (n - 1) : width;

        // 折线上方的日期行（2026-12-11 用户要求：折线上面要有日期）
        drawDatesTop(canvas, n, padLeft, stepX);

        // 基线带（个人平时区间）
        if (!Float.isNaN(baseline) && baseline > 0f) {
            float lowY = yOf(baseline * 0.94f, min, span, padTop, height);
            float highY = yOf(baseline * 1.06f, min, span, padTop, height);
            canvas.drawRect(padLeft, Math.min(lowY, highY), padLeft + width,
                    Math.max(lowY, highY), bandPaint);
        }

        // 预警线（贴顶时画在顶部预留区，并在右上角标注数值）
        if (hasThreshold) {
            float ty = clampThreshold ? padTop : yOf(threshold, min, span, padTop, height);
            canvas.drawLine(padLeft, ty, padLeft + width, ty, thresholdPaint);
            if (clampThreshold && !thresholdLabel.isEmpty()) {
                canvas.drawText(thresholdLabel, padLeft + width, ty - dp(3f), labelPaint);
            }
        }

        // 折线
        linePath.reset();
        for (int i = 0; i < n; i++) {
            float x = padLeft + stepX * i;
            float y = yOf(values[i], min, span, padTop, height);
            if (i == 0) linePath.moveTo(x, y);
            else linePath.lineTo(x, y);
        }
        canvas.drawPath(linePath, linePaint);

        // 最新点
        float lastX = padLeft + stepX * (n - 1);
        float lastY = yOf(values[n - 1], min, span, padTop, height);
        canvas.drawCircle(lastX, lastY, dp(3.2f), dotPaint);
    }

    /** 折线上方的日期：首、中、尾三个点，太窄只画首尾，避免糊成一片。 */
    private void drawDatesTop(Canvas canvas, int n, float padLeft, float stepX) {
        if (dates.length < 2) return;
        float labelY = dp(11f);
        int[] indexes = n >= 7 ? new int[]{0, n / 2, n - 1} : new int[]{0, n - 1};
        for (int idx : indexes) {
            if (idx < 0 || idx >= dates.length) continue;
            String label = shortDate(dates[idx]);
            if (label.isEmpty()) continue;
            Paint.Align align = idx == 0 ? Paint.Align.LEFT
                    : (idx == n - 1 ? Paint.Align.RIGHT : Paint.Align.CENTER);
            datePaint.setTextAlign(align);
            float x = padLeft + stepX * idx;
            if (align == Paint.Align.CENTER) x = Math.max(x, padLeft + dp(18f));
            canvas.drawText(label, x, labelY, datePaint);
        }
    }

    /** "2026-11-27" → "11/27"；其它格式原样截断。 */
    private static String shortDate(String raw) {
        if (raw == null) return "";
        String value = raw.trim();
        if (value.length() >= 10 && value.charAt(4) == '-') {
            return value.substring(5, 7) + "/" + value.substring(8, 10);
        }
        return value.length() > 6 ? value.substring(value.length() - 5) : value;
    }

    private float yOf(float value, float min, float span, float padTop, float height) {
        float ratio = (value - min) / span;
        ratio = Math.max(0f, Math.min(1f, ratio));
        return padTop + height - ratio * height;
    }
}
