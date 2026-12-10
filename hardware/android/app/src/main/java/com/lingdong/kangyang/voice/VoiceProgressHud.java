package com.lingdong.kangyang.voice;

import android.app.Activity;
import android.graphics.Color;
import android.graphics.drawable.GradientDrawable;
import android.os.Handler;
import android.os.Looper;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;

import java.lang.ref.WeakReference;
import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;
import java.util.Locale;

/**
 * 全局语音进度 HUD：
 * 1) 录音/识别/理解时显示“进度滚动条 + 当前阶段”；
 * 2) TTS 播放时显示“播放进度滚动条 + 已播/总时长”。
 * 任何页面（BaseActivity）自动挂载，用户不会再以为没执行。
 */
public final class VoiceProgressHud {
    private static final List<WeakReference<Activity>> ACTIVITIES = new ArrayList<>();
    private static final Handler MAIN = new Handler(Looper.getMainLooper());
    private static final int COLOR_BG = Color.parseColor("#E61F2937");
    private static final int COLOR_ACCENT = Color.parseColor("#FFB27A");
    private static final int COLOR_TEXT = Color.WHITE;
    private static final int COLOR_SUB = Color.parseColor("#D7DEE8");

    private static final class Hud {
        final FrameLayout root;
        final LinearLayout parsing;
        final TextView parsingText;
        final LinearLayout playback;
        final TextView playbackText;
        final ProgressBar playbackBar;

        Hud(FrameLayout root, LinearLayout parsing, TextView parsingText,
            LinearLayout playback, TextView playbackText, ProgressBar playbackBar) {
            this.root = root;
            this.parsing = parsing;
            this.parsingText = parsingText;
            this.playback = playback;
            this.playbackText = playbackText;
            this.playbackBar = playbackBar;
        }
    }

    private VoiceProgressHud() {
    }

    public static void attach(Activity activity) {
        if (activity == null || activity.isFinishing()) return;
        ViewGroup content = activity.findViewById(android.R.id.content);
        if (content == null || content.getChildCount() == 0) return;
        synchronized (ACTIVITIES) {
            for (WeakReference<Activity> ref : ACTIVITIES) {
                Activity item = ref.get();
                if (item == activity) return;
            }
        }
        FrameLayout root = new FrameLayout(activity);
        root.setElevation(30f);
        root.setClickable(false);
        int pad = dp(activity, 14);
        root.setPadding(pad, 0, pad, dp(activity, 92));

        LinearLayout column = new LinearLayout(activity);
        column.setOrientation(LinearLayout.VERTICAL);
        column.setClickable(false);

        LinearLayout parsing = panel(activity);
        TextView parsingLabel = new TextView(activity);
        parsingLabel.setTextColor(COLOR_TEXT);
        parsingLabel.setTextSize(13);
        parsingLabel.setPadding(dp(activity, 14), dp(activity, 10), dp(activity, 14), dp(activity, 3));
        parsing.addView(parsingLabel);
        ProgressBar parsingBar = new ProgressBar(activity, null, android.R.attr.progressBarStyleHorizontal);
        parsingBar.setIndeterminate(true);
        tint(parsingBar, COLOR_ACCENT);
        parsingBar.setPadding(dp(activity, 14), 0, dp(activity, 14), dp(activity, 8));
        parsing.addView(parsingBar, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(activity, 16)));
        parsing.setVisibility(View.GONE);

        LinearLayout playback = panel(activity);
        TextView playbackLabel = new TextView(activity);
        playbackLabel.setTextColor(COLOR_TEXT);
        playbackLabel.setTextSize(13);
        playbackLabel.setPadding(dp(activity, 14), dp(activity, 10), dp(activity, 14), dp(activity, 2));
        playback.addView(playbackLabel);
        ProgressBar playbackBar = new ProgressBar(activity, null, android.R.attr.progressBarStyleHorizontal);
        playbackBar.setMax(1000);
        playbackBar.setProgress(0);
        tint(playbackBar, COLOR_ACCENT);
        playbackBar.setPadding(dp(activity, 14), 0, dp(activity, 14), dp(activity, 8));
        playback.addView(playbackBar, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(activity, 16)));
        playback.setVisibility(View.GONE);

        column.addView(parsing, matchWrap(activity));
        column.addView(playback, matchWrap(activity));
        root.addView(column, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT,
                Gravity.BOTTOM));

        FrameLayout.LayoutParams lp = new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT,
                Gravity.BOTTOM);
        content.addView(root, lp);
        Hud hud = new Hud(root, parsing, parsingLabel, playback, playbackLabel, playbackBar);
        root.setTag(hud);
        synchronized (ACTIVITIES) {
            ACTIVITIES.add(new WeakReference<>(activity));
        }
    }

    private static LinearLayout panel(Activity activity) {
        LinearLayout box = new LinearLayout(activity);
        box.setOrientation(LinearLayout.VERTICAL);
        GradientDrawable bg = new GradientDrawable();
        bg.setColor(COLOR_BG);
        bg.setCornerRadius(dp(activity, 16));
        box.setBackground(bg);
        box.setClickable(false);
        return box;
    }

    private static LinearLayout.LayoutParams matchWrap(Activity activity) {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = dp(activity, 8);
        return lp;
    }

    private static int dp(Activity activity, int value) {
        return Math.round(value * activity.getResources().getDisplayMetrics().density);
    }

    private static void tint(ProgressBar bar, int color) {
        try {
            bar.getIndeterminateDrawable().setTint(color);
            bar.getProgressDrawable().setTint(color);
        } catch (Throwable ignored) {
        }
    }

    private static Hud hud(Activity activity) {
        if (activity == null) return null;
        ViewGroup content = activity.findViewById(android.R.id.content);
        if (content == null) return null;
        for (int i = 0; i < content.getChildCount(); i++) {
            View child = content.getChildAt(i);
            Object tag = child.getTag();
            if (tag instanceof Hud) return (Hud) tag;
        }
        return null;
    }

    public static void showParsing(Activity activity, String text) {
        MAIN.post(() -> {
            attach(activity);
            Hud hud = hud(activity);
            if (hud == null) return;
            hud.parsingText.setText(text == null ? "正在处理语音…" : text);
            hud.parsing.setVisibility(View.VISIBLE);
        });
    }

    public static void updateParsing(Activity activity, String text) {
        MAIN.post(() -> {
            Hud hud = hud(activity);
            if (hud == null) return;
            if (text != null) hud.parsingText.setText(text);
            hud.parsing.setVisibility(View.VISIBLE);
        });
    }

    public static void hideParsing(Activity activity) {
        MAIN.post(() -> {
            Hud hud = hud(activity);
            if (hud != null) hud.parsing.setVisibility(View.GONE);
        });
    }

    /** ServerTts 播放时回调；position/duration 单位毫秒。 */
    public static void notifyPlayback(int position, int duration, boolean playing) {
        MAIN.post(() -> {
            synchronized (ACTIVITIES) {
                Iterator<WeakReference<Activity>> iterator = ACTIVITIES.iterator();
                while (iterator.hasNext()) {
                    Activity activity = iterator.next().get();
                    if (activity == null || activity.isFinishing() || activity.isDestroyed()) {
                        iterator.remove();
                        continue;
                    }
                    Hud hud = hud(activity);
                    if (hud == null) continue;
                    if (!playing || duration <= 0) {
                        hud.playback.setVisibility(View.GONE);
                        continue;
                    }
                    int value = (int) Math.max(0, Math.min(1000, position * 1000L / duration));
                    hud.playbackBar.setProgress(value);
                    int totalSeconds = Math.max(1, duration / 1000);
                    int currentSeconds = Math.max(0, Math.min(totalSeconds, position / 1000));
                    hud.playbackText.setText(String.format(Locale.CHINA,
                            "正在播放语音 %d:%02d / %d:%02d",
                            currentSeconds / 60, currentSeconds % 60,
                            totalSeconds / 60, totalSeconds % 60));
                    hud.playback.setVisibility(View.VISIBLE);
                }
            }
        });
    }

    public static void clearPlayback() {
        notifyPlayback(0, 0, false);
    }

    public static void detach(Activity activity) {
        synchronized (ACTIVITIES) {
            ACTIVITIES.removeIf(ref -> ref.get() == null || ref.get() == activity);
        }
    }
}
