package com.lingdong.kangyang.voice;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Path;
import android.view.View;

/**
 * 心电图波形（纸格式网格 + 实时曲线）。仅用于展示设备上报的 ADC 采样，不作诊断。
 */
public class EcgWaveformView extends View {

    private static final int CAPACITY = 2400;
    private final float[] samples = new float[CAPACITY];
    private int count;
    private int writeIndex;

    private final Paint gridPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint axisPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint wavePaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Path path = new Path();
    private boolean flat;
    private int invalidCount;
    private static final int SENTINEL = 1000000;


    public EcgWaveformView(Context context) {
        super(context);
        gridPaint.setColor(Color.parseColor("#EFEAFB"));
        gridPaint.setStrokeWidth(1f);
        axisPaint.setColor(Color.parseColor("#E2DAF7"));
        axisPaint.setStrokeWidth(1.4f);
        wavePaint.setColor(Color.parseColor("#5140C8"));
        wavePaint.setStrokeWidth(2.2f);
        wavePaint.setStyle(Paint.Style.STROKE);
        setMinimumHeight((int) (getResources().getDisplayMetrics().density * 190));
        setBackgroundColor(Color.WHITE);
    }

    public void clear() {
        count = 0;
        writeIndex = 0;
        invalidCount = 0;
        invalidate();
    }

    public int validCount() { return count; }

    public int invalidCount() { return invalidCount; }

    /** 有效采样幅度（按 2%–98% 分位，过滤孤立尖峰）。 */
    public float amplitude() {
        if (count < 4) return 0f;
        float[] copy = new float[count];
        int start = count == CAPACITY ? writeIndex : 0;
        for (int i = 0; i < count; i++) copy[i] = samples[(start + i) % CAPACITY];
        java.util.Arrays.sort(copy);
        int lo = count * 2 / 100;
        int hi = Math.max(lo + 1, count * 98 / 100 - 1);
        return copy[hi] - copy[lo];
    }

    public void append(int[] adc) {
        if (adc == null || adc.length == 0) return;
        for (int value : adc) {
            if (value >= SENTINEL || value <= -SENTINEL) {
                invalidCount++;
                continue;
            }
            samples[writeIndex] = value;
            writeIndex = (writeIndex + 1) % CAPACITY;
            if (count < CAPACITY) count++;
        }
        invalidate();
    }

    public float[] snapshot() {
        float[] out = new float[count];
        int start = count == CAPACITY ? writeIndex : 0;
        for (int i = 0; i < count; i++) {
            out[i] = samples[(start + i) % CAPACITY];
        }
        return out;
    }

    @Override
    protected void onDraw(Canvas canvas) {
        super.onDraw(canvas);
        int w = getWidth();
        int h = getHeight();
        if (w <= 0 || h <= 0) return;

        // 心电图纸网格：5 小格 = 1 大格
        int small = Math.max(8, w / 40);
        for (int x = 0; x <= w; x += small) {
            canvas.drawLine(x, 0, x, h, (x / small) % 5 == 0 ? axisPaint : gridPaint);
        }
        for (int y = 0; y <= h; y += small) {
            canvas.drawLine(0, y, w, y, (y / small) % 5 == 0 ? axisPaint : gridPaint);
        }

        if (count < 2) return;
        float min = Float.MAX_VALUE;
        float max = -Float.MAX_VALUE;
        for (int i = 0; i < count; i++) {
            float v = samples[i];
            if (v < min) min = v;
            if (v > max) max = v;
        }
        flat = max - min < 0.5f;
        if (flat) {
            wavePaint.setColor(Color.parseColor("#B9B2D6"));
            canvas.drawLine(0, h / 2f, w, h / 2f, wavePaint);
            wavePaint.setColor(Color.parseColor("#5140C8"));
            return;
        }
        if (count >= 20) {
            float[] sorted = new float[count];
            int start = count == CAPACITY ? writeIndex : 0;
            for (int i = 0; i < count; i++) sorted[i] = samples[(start + i) % CAPACITY];
            java.util.Arrays.sort(sorted);
            min = sorted[count * 2 / 100];
            max = sorted[Math.max(count * 2 / 100 + 1, count * 98 / 100 - 1)];
            flat = max - min < 0.5f;
            if (flat) {
                wavePaint.setColor(Color.parseColor("#B9B2D6"));
                canvas.drawLine(0, h / 2f, w, h / 2f, wavePaint);
                wavePaint.setColor(Color.parseColor("#5140C8"));
                return;
            }
        }
        float range = Math.max(1f, max - min);
        float mid = (max + min) / 2f;
        float limitTop = 2f;
        float limitBottom = h - 2f;
        // 超出分位范围的极端值裁剪到画布内，避免出现矩形尖峰
        float minAllowed = mid - range * 3f;
        float maxAllowed = mid + range * 3f;
        path.reset();
        for (int i = 0; i < count; i++) {
            int idx = (writeIndex - count + i + CAPACITY) % CAPACITY;
            float x = w * i / (float) (count - 1);
            float value = Math.max(minAllowed, Math.min(maxAllowed, samples[idx]));
            float y = h / 2f - (value - mid) / range * (h * 0.82f);
            if (y < limitTop) y = limitTop;
            if (y > limitBottom) y = limitBottom;
            if (i == 0) path.moveTo(x, y);
            else path.lineTo(x, y);
        }
        canvas.drawPath(path, wavePaint);
    }
}
