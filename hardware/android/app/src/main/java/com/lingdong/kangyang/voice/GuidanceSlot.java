package com.lingdong.kangyang.voice;

import android.content.Context;

import java.util.Calendar;

/**
 * 首页康养准则 12 个 2 小时时段：00–02 … 22–24。
 *
 * <p>00–06 仅做健康守护/预警，不安排活动；06–24 每 2 小时轮换一条个性化准则。
 * 缓存按 slot+日期，跨过 2 小时边界即失效，不再固定 07/12/16/20 四段。</p>
 */
public final class GuidanceSlot {
    private static final int[] LABELS = {
            R.string.gd_slot_0, R.string.gd_slot_1, R.string.gd_slot_2, R.string.gd_slot_3,
            R.string.gd_slot_4, R.string.gd_slot_5, R.string.gd_slot_6, R.string.gd_slot_7,
            R.string.gd_slot_8, R.string.gd_slot_9, R.string.gd_slot_10, R.string.gd_slot_11,
    };

    private GuidanceSlot() {
    }

    /** 当前 2 小时时段下标 0–11。 */
    public static int indexNow() {
        return index(System.currentTimeMillis());
    }

    public static int index(long millis) {
        Calendar calendar = Calendar.getInstance();
        calendar.setTimeInMillis(millis);
        return Math.max(0, Math.min(11, calendar.get(Calendar.HOUR_OF_DAY) / 2));
    }

    public static int clamp(int index) {
        return Math.max(0, Math.min(11, index));
    }

    public static String start(int index) {
        int hour = clamp(index) * 2;
        return String.format(java.util.Locale.US, "%02d:00", hour);
    }

    public static String end(int index) {
        int hour = clamp(index) * 2 + 2;
        if (hour >= 24) return "24:00";
        return String.format(java.util.Locale.US, "%02d:00", hour);
    }

    public static String label(Context context, int index) {
        if (context == null) return "";
        return context.getString(LABELS[clamp(index)]);
    }

    /** 当前 2 小时时段结束的本地毫秒时间戳。 */
    public static long validUntil(int index, long now) {
        Calendar calendar = Calendar.getInstance();
        calendar.setTimeInMillis(now);
        int safe = clamp(index);
        calendar.set(Calendar.MINUTE, 0);
        calendar.set(Calendar.SECOND, 0);
        calendar.set(Calendar.MILLISECOND, 0);
        calendar.set(Calendar.HOUR_OF_DAY, safe * 2);
        calendar.add(Calendar.HOUR_OF_DAY, 2);
        return calendar.getTimeInMillis();
    }

    /** 「晨间养护 06:00–08:00」；来自后端 slot 或本地计算。 */
    public static String rangeLabel(Context context, org.json.JSONObject slot) {
        int index = indexNow();
        String label = label(context, index);
        String start = start(index);
        String end = end(index);
        if (slot != null) {
            String backendLabel = slot.optString("label", "").trim();
            String backendStart = slot.optString("start", "").trim();
            String backendEnd = slot.optString("end", "").trim();
            if (!backendLabel.isEmpty()) label = backendLabel;
            if (!backendStart.isEmpty()) start = backendStart;
            if (!backendEnd.isEmpty()) end = backendEnd;
        }
        return context.getString(R.string.gd_slot_range, label, start, end);
    }
}
