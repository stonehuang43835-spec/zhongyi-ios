package com.lingdong.kangyang.voice;

import android.content.Context;
import android.os.Handler;
import android.os.Looper;

import org.json.JSONObject;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZonedDateTime;

/**
 * 睡眠记录语义修正：
 *
 * <p>后端 wearables 的 `sleep.latest_at` 是**醒来时间（UTC 裸时间）**。同一字段可能是
 * 昨夜整夜睡眠，也可能是今天中午/下午的午睡。不能一律写成“昨夜睡眠”。</p>
 *
 * <p>规则：换算到本地时区后，11:00–17:59 醒来 → 今日/昨日午睡；18:00–23:59 → 今日小睡；
 * 05:00–10:59 → 昨夜/昨日夜间睡眠；其余 → 最近睡眠。</p>
 */
public final class SleepInsight {
    private static final Handler MAIN = new Handler(Looper.getMainLooper());

    public interface Callback {
        void onResult(Result result);
    }

    public static final class Result {
        public final String label;
        public final double hours;
        public final String atIso;
        public final boolean nap;

        Result(String label, double hours, String atIso, boolean nap) {
            this.label = label == null ? "最近睡眠" : label;
            this.hours = hours;
            this.atIso = atIso == null ? "" : atIso;
            this.nap = nap;
        }
    }

    private SleepInsight() {
    }

    public static String labelFromAt(String serverUtcIso) {
        long ms = WearableFreshness.toMillis(serverUtcIso);
        return ms <= 0 ? "最近睡眠" : labelFromMillis(ms);
    }

    public static String labelFromMillis(long epochMs) {
        if (epochMs <= 0) return "最近睡眠";
        try {
            ZonedDateTime local = Instant.ofEpochMilli(epochMs)
                    .atZone(ZoneId.systemDefault());
            LocalDate today = LocalDate.now();
            LocalDate day = local.toLocalDate();
            int hour = local.getHour();
            if (day.equals(today)) {
                if (hour >= 11 && hour < 18) return "今日午睡";
                if (hour >= 18) return "今日小睡";
                return "昨夜睡眠";
            }
            if (day.equals(today.minusDays(1))) {
                if (hour >= 11 && hour < 18) return "昨日午睡";
                if (hour >= 5 && hour < 11) return "昨日夜间睡眠";
                return "最近睡眠";
            }
            return "最近睡眠";
        } catch (Throwable ignored) {
            return "最近睡眠";
        }
    }

    public static boolean isNap(String label) {
        return label != null && (label.contains("午睡") || label.contains("小睡"));
    }

    /** 从当前成员最近 2 天 wearables summary 解析睡眠语义；无记录时回调 null。 */
    public static void resolve(Context context, final Callback callback) {
        if (callback == null) return;
        if (context == null) {
            callback.onResult(null);
            return;
        }
        final Context app = context.getApplicationContext();
        String memberId = new SessionStore(app).memberId();
        if (memberId == null || memberId.isEmpty()) {
            MAIN.post(() -> callback.onResult(null));
            return;
        }
        new ApiClient(app).get("/api/v1/members/" + memberId + "/wearables/summary?days=2",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        Result result = parse(data == null ? null : data.optJSONObject("types"));
                        MAIN.post(() -> callback.onResult(result));
                    }

                    @Override public void onError(String message) {
                        MAIN.post(() -> callback.onResult(null));
                    }
                });
    }

    private static Result parse(JSONObject types) {
        if (types == null) return null;
        JSONObject sleep = types.optJSONObject("sleep");
        if (sleep == null) return null;
        double hours = sleep.optDouble("latest", Double.NaN);
        if (Double.isNaN(hours) || hours <= 0) return null;
        String at = sleep.optString("latest_at", "");
        String label = labelFromAt(at);
        // 0.4h 等极短片段只有在被误标成“昨夜/昨日夜间”时才降级为短暂睡眠；
        // 中午/下午的时间槽仍保留“今日午睡/小睡”，不把午睡说成昨夜。
        if (hours < 3 && (label.contains("昨夜") || label.contains("昨日夜间"))) {
            return new Result("短暂睡眠", hours, at, true);
        }
        return new Result(label, hours, at, isNap(label));
    }

    /**
     * 用真实睡眠语义纠正“昨夜睡眠”状态句；午睡不能被描述成“昨夜偏少/补恢复”。
     */
    public static String correctStatus(String original, Result result) {
        String text = DisplayText.clean(original);
        if (result == null) {
            return sanitize(text)
                    .replace("，偏少，今天优先补恢复", "")
                    .replace("，偏多，起床后先活动唤醒", "")
                    .replace("，时长基本正常", "");
        }
        if (!result.nap) {
            return text.replace("昨夜睡眠约 ", result.label + "约 ")
                    .replace("昨夜睡眠", result.label);
        }
        String hours = formatHours(result.hours);
        return result.label + " " + hours + " 小时，短暂休息即可；夜间睡眠今晚按平时时间补足。";
    }

    /** 对话/问候里没有精确记录时的安全表述：不把任何最近一次睡眠都说成昨夜。 */
    public static String sanitize(String text) {
        if (text == null || text.isEmpty()) return text;
        return text.replace("昨夜睡眠约 ", "最近睡眠约 ")
                .replace("昨夜睡眠", "最近睡眠")
                .replace("昨夜数据", "最近睡眠数据");
    }

    public static String formatHours(double hours) {
        if (Double.isNaN(hours)) return "--";
        if (Math.abs(hours - Math.rint(hours)) < 0.05) return String.valueOf((int) Math.rint(hours));
        return String.format(java.util.Locale.CHINA, "%.1f", hours);
    }
}
