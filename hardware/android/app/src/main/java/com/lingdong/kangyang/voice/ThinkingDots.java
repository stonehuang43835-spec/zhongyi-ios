package com.lingdong.kangyang.voice;

import android.animation.ValueAnimator;
import android.view.animation.LinearInterpolator;
import android.widget.TextView;

import androidx.core.content.ContextCompat;

/**
 * 聊天「正在思考」+ 3 个点跳动动画（task-25）。
 *
 * <p>ValueAnimator 0..3 循环，按帧把文案改成「正在思考」「正在思考.」「正在思考..」「正在思考...」，
 * 颜色用爱马仕橙；stop() 时取消动画并恢复原色。只绑定一个 TextView，避免 RecyclerView 回收泄漏。</p>
 */
public final class ThinkingDots {
    private static final long FRAME_MS = 420L;

    private final TextView view;
    private final String baseText;
    private final int originalColor;
    private ValueAnimator animator;
    private boolean stopped;

    private ThinkingDots(TextView view, String baseText) {
        this.view = view;
        this.baseText = baseText == null ? "" : baseText;
        this.originalColor = view.getCurrentTextColor();
    }

    public static ThinkingDots start(TextView view, String baseText) {
        if (view == null) return null;
        ThinkingDots dots = new ThinkingDots(view, baseText);
        dots.begin();
        return dots;
    }

    private void begin() {
        stopped = false;
        view.setTextColor(ContextCompat.getColor(view.getContext(), R.color.care_hermes_orange));
        render(0);
        animator = ValueAnimator.ofFloat(0f, 3f);
        animator.setDuration(FRAME_MS * 4);
        animator.setRepeatCount(ValueAnimator.INFINITE);
        animator.setRepeatMode(ValueAnimator.RESTART);
        animator.setInterpolator(new LinearInterpolator());
        animator.addUpdateListener(animation -> {
            if (stopped) return;
            float value = (float) animation.getAnimatedValue();
            int dots = Math.min(3, (int) Math.floor(value + 0.0001f));
            render(dots);
        });
        animator.start();
    }

    /** 只刷新可见文案；不动其它状态。 */
    public void setBaseText(String text) {
        if (stopped || view == null) return;
        if (text != null && !text.trim().isEmpty() && !text.equals(baseText)) {
            // base 是 final，此处通过重新渲染保证外部传入的静态文案仍以原文案显示。
            renderDots(0, text);
        }
    }

    private void render(int dots) {
        renderDots(dots, baseText);
    }

    private void renderDots(int dots, String base) {
        StringBuilder builder = new StringBuilder(base);
        for (int i = 0; i < dots; i++) builder.append('.');
        view.setText(builder.toString());
    }

    /** 发送/停止/复用 View 时调用：取消动画、恢复原色。 */
    public void stop() {
        if (stopped) return;
        stopped = true;
        if (animator != null) {
            animator.cancel();
            animator = null;
        }
        if (view != null) {
            view.setTextColor(originalColor);
        }
    }

    public boolean isRunning() {
        return !stopped;
    }
}
