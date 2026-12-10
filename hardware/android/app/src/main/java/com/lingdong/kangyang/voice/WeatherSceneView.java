package com.lingdong.kangyang.voice;

import android.animation.ValueAnimator;
import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.RadialGradient;
import android.graphics.Shader;
import android.util.AttributeSet;
import android.view.View;
import android.view.animation.LinearInterpolator;

/**
 * 首页天气卡的动态天气插画：按时段画太阳/月亮/星星，按天气画云/雨/雪/雾。
 * 纯 Canvas 绘制，不依赖图片或 Lottie，随卡片一起明暗换色。
 */
public class WeatherSceneView extends View {
    public static final int PERIOD_DAWN = 0;
    public static final int PERIOD_MORNING = 1;
    public static final int PERIOD_NOON = 2;
    public static final int PERIOD_AFTERNOON = 3;
    public static final int PERIOD_DUSK = 4;
    public static final int PERIOD_NIGHT = 5;

    private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint glowPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Path path = new Path();
    private final float[] seeds = new float[28];

    private int period = PERIOD_MORNING;
    private int weatherCode = 0;
    private int accent = 0xFFF2B544;
    private int background = 0xFFEAF6FF;
    private float phase = 0f;
    private ValueAnimator animator;

    public WeatherSceneView(Context context) {
        super(context);
        init();
    }

    public WeatherSceneView(Context context, AttributeSet attrs) {
        super(context, attrs);
        init();
    }

    private void init() {
        for (int i = 0; i < seeds.length; i++) {
            seeds[i] = ((i * 37) % 100) / 100f;
        }
        setLayerType(LAYER_TYPE_SOFTWARE, null);
    }

    public void setWeather(int code, int period, int accentColor, int backgroundColor) {
        this.weatherCode = code;
        this.period = period;
        this.accent = accentColor;
        this.background = backgroundColor;
        invalidate();
    }

    @Override
    protected void onAttachedToWindow() {
        super.onAttachedToWindow();
        if (animator != null && animator.isRunning()) return;
        animator = ValueAnimator.ofFloat(0f, 1f);
        animator.setDuration(7200L);
        animator.setRepeatCount(ValueAnimator.INFINITE);
        animator.setInterpolator(new LinearInterpolator());
        animator.addUpdateListener(valueAnimator -> {
            phase = (float) valueAnimator.getAnimatedValue();
            invalidate();
        });
        animator.start();
    }

    @Override
    protected void onDetachedFromWindow() {
        if (animator != null) {
            animator.cancel();
            animator = null;
        }
        super.onDetachedFromWindow();
    }

    @Override
    protected void onDraw(Canvas canvas) {
        super.onDraw(canvas);
        float w = getWidth();
        float h = getHeight();
        if (w <= 0 || h <= 0) return;

        boolean night = period == PERIOD_NIGHT;
        boolean rain = isRain(weatherCode);
        boolean snow = isSnow(weatherCode);
        boolean cloudy = isCloudy(weatherCode) || rain || snow;
        boolean clear = !cloudy;

        if (clear) {
            if (night) drawMoon(canvas, w, h);
            else drawSun(canvas, w, h);
        } else if (!night) {
            drawSoftGlow(canvas, w * 0.72f, h * 0.30f, Math.min(w, h) * 0.28f);
        }
        if (night) drawStars(canvas, w, h);

        if (cloudy) drawClouds(canvas, w, h);
        if (rain) drawRain(canvas, w, h);
        if (snow) drawSnow(canvas, w, h);
        if (isFog(weatherCode)) drawFog(canvas, w, h);
    }

    private void drawSun(Canvas canvas, float w, float h) {
        float cx = w * 0.66f;
        float cy = h * 0.34f;
        float radius = Math.min(w, h) * 0.115f;
        float pulse = 0.5f + 0.5f * (float) Math.sin(phase * Math.PI * 2);
        float glowRadius = radius * (2.2f + 0.2f * pulse);
        glowPaint.setShader(new RadialGradient(cx, cy, glowRadius,
                new int[]{withAlpha(accent, 110), withAlpha(accent, 0)},
                new float[]{0f, 1f}, Shader.TileMode.CLAMP));
        canvas.drawCircle(cx, cy, glowRadius, glowPaint);
        glowPaint.setShader(null);

        paint.setStyle(Paint.Style.STROKE);
        paint.setStrokeWidth(dp(1.6f));
        paint.setColor(withAlpha(accent, 160));
        float rayInner = radius * 1.45f;
        float rayOuter = radius * (1.8f + 0.12f * pulse);
        for (int i = 0; i < 12; i++) {
            double angle = Math.PI * 2 * i / 12 + phase * Math.PI * 2;
            canvas.drawLine(cx + (float) Math.cos(angle) * rayInner,
                    cy + (float) Math.sin(angle) * rayInner,
                    cx + (float) Math.cos(angle) * rayOuter,
                    cy + (float) Math.sin(angle) * rayOuter, paint);
        }
        paint.setStyle(Paint.Style.FILL);
        paint.setColor(accent);
        canvas.drawCircle(cx, cy, radius, paint);
        paint.setColor(withAlpha(Color.WHITE, 70));
        canvas.drawCircle(cx - radius * 0.25f, cy - radius * 0.3f, radius * 0.55f, paint);
    }

    private void drawMoon(Canvas canvas, float w, float h) {
        float cx = w * 0.66f;
        float cy = h * 0.32f;
        float radius = Math.min(w, h) * 0.11f;
        drawSoftGlow(canvas, cx, cy, radius * 2.8f);
        paint.setStyle(Paint.Style.FILL);
        paint.setColor(0xFFF5E8C8);
        canvas.drawCircle(cx, cy, radius, paint);
        paint.setColor(background);
        canvas.drawCircle(cx + radius * 0.55f, cy - radius * 0.15f, radius * 0.92f, paint);
        paint.setColor(withAlpha(Color.WHITE, 140));
        canvas.drawCircle(cx - radius * 0.35f, cy + radius * 0.3f, radius * 0.10f, paint);
        canvas.drawCircle(cx - radius * 0.05f, cy + radius * 0.55f, radius * 0.06f, paint);
    }

    private void drawSoftGlow(Canvas canvas, float cx, float cy, float radius) {
        glowPaint.setShader(new RadialGradient(cx, cy, radius,
                new int[]{withAlpha(accent, 90), withAlpha(accent, 0)},
                new float[]{0f, 1f}, Shader.TileMode.CLAMP));
        canvas.drawCircle(cx, cy, radius, glowPaint);
        glowPaint.setShader(null);
    }

    private void drawStars(Canvas canvas, float w, float h) {
        paint.setColor(withAlpha(Color.WHITE, 190));
        for (int i = 0; i < 7; i++) {
            float x = w * (0.12f + 0.13f * i) + (float) Math.sin(phase * 6.28f + i) * 2f;
            float y = h * (0.14f + 0.06f * (i % 3)) + (float) Math.cos(phase * 5f + i) * 1.5f;
            float r = dp(i % 2 == 0 ? 1.5f : 1.0f);
            paint.setAlpha(150 + (int) (80 * (0.5f + 0.5f * Math.sin(phase * 6.28f + i))));
            canvas.drawCircle(x, y, r, paint);
        }
        paint.setAlpha(255);
    }

    private void drawClouds(Canvas canvas, float w, float h) {
        paint.setColor(withAlpha(Color.WHITE, 210));
        float drift = (float) Math.sin(phase * Math.PI * 2) * w * 0.035f;
        drawCloud(canvas, w * 0.48f + drift, h * 0.42f, Math.min(w, h) * 0.22f);
        paint.setColor(withAlpha(Color.WHITE, 140));
        drawCloud(canvas, w * 0.25f - drift * 0.6f, h * 0.62f, Math.min(w, h) * 0.16f);
        paint.setColor(withAlpha(Color.WHITE, 255));
    }

    private void drawCloud(Canvas canvas, float cx, float cy, float scale) {
        canvas.drawCircle(cx - scale * 0.55f, cy + scale * 0.12f, scale * 0.42f, paint);
        canvas.drawCircle(cx, cy - scale * 0.18f, scale * 0.55f, paint);
        canvas.drawCircle(cx + scale * 0.55f, cy + scale * 0.08f, scale * 0.38f, paint);
        canvas.drawRoundRect(cx - scale * 0.88f, cy + scale * 0.05f,
                cx + scale * 0.88f, cy + scale * 0.55f, scale * 0.3f, scale * 0.3f, paint);
    }

    private void drawRain(Canvas canvas, float w, float h) {
        paint.setStyle(Paint.Style.STROKE);
        paint.setStrokeWidth(dp(1.5f));
        paint.setColor(withAlpha(Color.WHITE, 200));
        for (int i = 0; i < 16; i++) {
            float x = w * (0.15f + 0.7f * seeds[i]);
            float y = (seeds[i + 8] + phase * 1.35f + i * 0.07f) % 1f;
            float length = h * (0.10f + 0.05f * seeds[(i + 16) % seeds.length]);
            canvas.drawLine(x, h * 0.36f + y * h * 0.58f,
                    x - dp(2.5f), h * 0.36f + y * h * 0.58f + length, paint);
        }
        paint.setStyle(Paint.Style.FILL);
    }

    private void drawSnow(Canvas canvas, float w, float h) {
        paint.setColor(withAlpha(Color.WHITE, 220));
        for (int i = 0; i < 13; i++) {
            float x = w * (0.12f + 0.74f * seeds[i]);
            float y = (seeds[i + 12] + phase * 0.55f + i * 0.06f) % 1f;
            float r = dp(1.4f + 1.2f * seeds[i + 4]);
            canvas.drawCircle(x + (float) Math.sin(phase * 6.28f + i) * dp(3f),
                    h * 0.38f + y * h * 0.56f, r, paint);
        }
    }

    private void drawFog(Canvas canvas, float w, float h) {
        paint.setColor(withAlpha(Color.WHITE, 80));
        for (int i = 0; i < 3; i++) {
            float y = h * (0.44f + i * 0.14f);
            float offset = (float) Math.sin(phase * 6.28f + i) * w * 0.08f;
            canvas.drawRoundRect(w * 0.10f + offset, y, w * 0.82f + offset, y + dp(5f),
                    dp(3f), dp(3f), paint);
        }
    }

    private boolean isRain(int code) {
        return (code >= 51 && code <= 67) || (code >= 80 && code <= 82) || code >= 95;
    }

    private boolean isSnow(int code) {
        return (code >= 71 && code <= 77) || (code >= 85 && code <= 86);
    }

    private boolean isCloudy(int code) {
        return code == 2 || code == 3 || (code >= 45 && code <= 48);
    }

    private boolean isFog(int code) {
        return code == 45 || code == 48;
    }

    private static int withAlpha(int color, int alpha) {
        return Color.argb(alpha, Color.red(color), Color.green(color), Color.blue(color));
    }

    private float dp(float value) {
        return value * getResources().getDisplayMetrics().density;
    }
}
