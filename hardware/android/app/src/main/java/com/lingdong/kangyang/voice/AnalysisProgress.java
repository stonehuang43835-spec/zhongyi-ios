package com.lingdong.kangyang.voice;

import android.content.res.ColorStateList;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.util.Log;
import android.view.View;
import android.widget.ProgressBar;
import android.widget.TextView;

import androidx.core.content.ContextCompat;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * 「正在分析」类提示统一组件：爱马仕橙 + 动态百分比。
 *
 * <p>用法：</p>
 * <pre>
 * AnalysisProgress progress = AnalysisProgress.create();
 * progress.bind(statusView, getString(R.string.analysis_tongue_title));
 * progress.bind(resultView, getString(R.string.analysis_tongue_body));
 * progress.start();
 * // 完成：progress.succeed();  失败：progress.fail(getString(R.string.analysis_failed));
 * // 页面销毁/弹窗关闭：progress.cancel();
 * </pre>
 *
 * <p>约定：</p>
 * <ul>
 *   <li>百分比从 5% 缓动递增（约 25s 到 92%），完成时置 100%；</li>
 *   <li>分析期间文本颜色为 {@code R.color.care_hermes_orange}，完成/失败后恢复原色；</li>
 *   <li>绑定的 View detach（Activity/Fragment 销毁、Dialog 关闭、RecyclerView 回收）时
 *       自动 cancel 并移除 attach 监听，保证 Handler 回调与 View 引用不会泄漏；</li>
 *   <li>文案由调用方用资源 + {@code %1$d%%} 格式化传入，禁止在 Java 里拼接中文。</li>
 * </ul>
 */
public final class AnalysisProgress {
    private static final String TAG = "AnalysisProgress";
    private static final int START_PERCENT = 5;
    private static final int CAP_PERCENT = 92;
    private static final int DONE_PERCENT = 100;
    private static final long TICK_MS = 300L;
    private static final long RAMP_MS = 25000L;
    private static final long SUCCESS_TEXT_DELAY_MS = 350L;

    private final Handler handler = new Handler(Looper.getMainLooper());
    private final List<Binding> bindings = new ArrayList<>();
    private int percent = START_PERCENT;
    private long startedAt;
    private boolean running;
    private boolean finished;
    private boolean listenersReleased;

    private final Runnable ticker = new Runnable() {
        @Override public void run() {
            if (!running) return;
            int next = easedPercent(SystemClock.uptimeMillis() - startedAt);
            if (next > percent) {
                percent = next;
                render();
            }
            handler.postDelayed(this, TICK_MS);
        }
    };

    private AnalysisProgress() { }

    public static AnalysisProgress create() {
        return new AnalysisProgress();
    }

    /** 便捷入口：单个 TextView 直接开始动态百分比。 */
    public static AnalysisProgress start(TextView view, String template) {
        AnalysisProgress progress = new AnalysisProgress();
        progress.bind(view, template);
        return progress.start();
    }

    public AnalysisProgress bind(TextView view, String template) {
        return bind(view, template, null);
    }

    /**
     * @param template    含 {@code %1$d} 的格式化文案（从资源 getString 原样传入）
     * @param successText 成功文案，可空；非空时在 100% 短暂停留后替换
     */
    public AnalysisProgress bind(TextView view, String template, String successText) {
        if (view == null || template == null) return this;
        Binding binding = new Binding(view, template, successText);
        view.addOnAttachStateChangeListener(binding);
        bindings.add(binding);
        return this;
    }

    public AnalysisProgress start() {
        if (running || finished) return this;
        percent = START_PERCENT;
        startedAt = SystemClock.uptimeMillis();
        running = true;
        handler.removeCallbacks(ticker);
        for (Binding binding : bindings) {
            binding.begin();
        }
        render();
        handler.postDelayed(ticker, TICK_MS);
        Log.i(TAG, "start boundViews=" + bindings.size());
        return this;
    }

    public boolean isRunning() {
        return running;
    }

    /** 完成：置 100%、恢复原色；successText 非空则短暂停留 100% 后替换。 */
    public void succeed(String successText) {
        if (finished) return;
        finished = true;
        running = false;
        handler.removeCallbacks(ticker);
        percent = DONE_PERCENT;
        for (Binding binding : bindings) binding.view.setText(format(binding.template, DONE_PERCENT));
        restoreColors();
        releaseListeners();
        final List<Binding> snapshot = new ArrayList<>(bindings);
        final String shared = successText;
        boolean delayedText = !isEmpty(shared);
        if (!delayedText) {
            for (Binding binding : snapshot) {
                if (!isEmpty(binding.successText)) {
                    delayedText = true;
                    break;
                }
            }
        }
        if (delayedText) {
            handler.postDelayed(new Runnable() {
                @Override public void run() {
                    for (Binding binding : snapshot) {
                        if (!binding.view.isAttachedToWindow()) continue;
                        String text = !isEmpty(shared) ? shared : binding.successText;
                        if (!isEmpty(text)) binding.view.setText(text);
                    }
                }
            }, SUCCESS_TEXT_DELAY_MS);
        }
        Log.i(TAG, "succeed");
    }

    public void succeed() {
        succeed(null);
    }

    /** 失败：停止动画、恢复原色；failureText 非空时写入明确失败文案。 */
    public void fail(String failureText) {
        if (finished) {
            if (!isEmpty(failureText)) setTexts(failureText);
            return;
        }
        finished = true;
        running = false;
        handler.removeCallbacks(ticker);
        restoreColors();
        releaseListeners();
        if (!isEmpty(failureText)) setTexts(failureText);
        Log.i(TAG, "fail");
    }

    public void fail() {
        fail(null);
    }

    /** 取消（页面销毁/弹窗关闭/ View 移除）：停止动画、恢复原色、不改文案。 */
    public void cancel() {
        if (finished) return;
        finished = true;
        running = false;
        handler.removeCallbacks(ticker);
        restoreColors();
        releaseListeners();
        Log.i(TAG, "cancel");
    }

    /** 把进度条统一为爱马仕橙。 */
    public static void tint(ProgressBar bar) {
        if (bar == null) return;
        ColorStateList color = ColorStateList.valueOf(
                ContextCompat.getColor(bar.getContext(), R.color.care_hermes_orange));
        bar.setIndeterminateTintList(color);
        bar.setProgressTintList(color);
    }

    private void render() {
        for (Binding binding : bindings) {
            binding.view.setText(format(binding.template, percent));
        }
    }

    private void setTexts(String text) {
        for (Binding binding : bindings) binding.view.setText(text);
    }

    private void restoreColors() {
        for (Binding binding : bindings) binding.restore();
    }

    private void releaseListeners() {
        if (listenersReleased) return;
        listenersReleased = true;
        for (Binding binding : bindings) {
            binding.view.removeOnAttachStateChangeListener(binding);
        }
    }

    private static int easedPercent(long elapsedMs) {
        double t = Math.min(1.0, elapsedMs / (double) RAMP_MS);
        double eased = 1.0 - Math.pow(1.0 - t, 2.0); // ease-out：先快后慢
        int target = START_PERCENT + (int) Math.round((CAP_PERCENT - START_PERCENT) * eased);
        return Math.min(CAP_PERCENT, target);
    }

    private static String format(String template, int value) {
        try {
            return String.format(Locale.getDefault(), template, value);
        } catch (RuntimeException ignored) {
            return template;
        }
    }

    private static boolean isEmpty(String text) {
        return text == null || text.trim().isEmpty();
    }

    /** 单个文本绑定：记录原色，分析期间改爱马仕橙。 */
    private final class Binding implements View.OnAttachStateChangeListener {
        final TextView view;
        final String template;
        final String successText;
        Integer originalColor;

        Binding(TextView view, String template, String successText) {
            this.view = view;
            this.template = template;
            this.successText = successText;
        }

        void begin() {
            if (originalColor == null) originalColor = view.getCurrentTextColor();
            view.setTextColor(ContextCompat.getColor(view.getContext(), R.color.care_hermes_orange));
        }

        void restore() {
            if (originalColor != null) view.setTextColor(originalColor);
        }

        @Override public void onViewAttachedToWindow(View v) { }

        @Override public void onViewDetachedFromWindow(View v) {
            // 页面销毁 / 弹窗关闭 / 列表回收：立刻停掉动画，避免 Handler 与 View 泄漏。
            Log.i(TAG, "detached -> cancel");
            cancel();
        }
    }
}
