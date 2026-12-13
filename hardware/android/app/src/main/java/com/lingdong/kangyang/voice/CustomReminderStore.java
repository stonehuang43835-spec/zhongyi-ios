package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONArray;
import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;
import java.util.Locale;

/**
 * 用户自定义提醒（2026-12-11）：「我的康养 / 今日」页可手工或语音添加。
 *
 * <p>每条记录字段：</p>
 * <ul>
 *   <li>{@code id}：稳定标识，用于 AlarmManager requestCode；</li>
 *   <li>{@code title}：提醒内容（如「吃降压药」）；</li>
 *   <li>{@code time}：HH:mm，24 小时制；</li>
 *   <li>{@code repeat}：once / daily / weekdays / weekend；</li>
 *   <li>{@code date}：repeat=once 时的 yyyy-MM-dd；</li>
 *   <li>{@code enabled}：是否启用；</li>
 *   <li>{@code voice}：是否语音播报（默认 true）。</li>
 * </ul>
 */
public final class CustomReminderStore {
    private static final String PREF = "custom_reminders";
    private static final String KEY = "items";

    private CustomReminderStore() {
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext()
                .getSharedPreferences(PREF, Context.MODE_PRIVATE);
    }

    public static synchronized JSONArray all(Context context) {
        if (context == null) return new JSONArray();
        try {
            String raw = prefs(context).getString(KEY, "[]");
            return new JSONArray(raw == null || raw.isEmpty() ? "[]" : raw);
        } catch (Exception e) {
            return new JSONArray();
        }
    }

    public static synchronized List<JSONObject> list(Context context) {
        List<JSONObject> out = new ArrayList<>();
        JSONArray items = all(context);
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item != null) out.add(item);
        }
        return out;
    }

    public static synchronized void save(Context context, JSONArray items) {
        if (context == null) return;
        prefs(context).edit().putString(KEY, items == null ? "[]" : items.toString()).apply();
    }

    public static synchronized JSONObject add(Context context, String title, String time,
                                              String repeat, String date, boolean voice) {
        JSONArray items = all(context);
        JSONObject item = new JSONObject();
        try {
            item.put("id", "cr_" + System.currentTimeMillis());
            item.put("title", title == null ? "康养提醒" : title.trim());
            item.put("time", normalizeTime(time));
            item.put("repeat", normalizeRepeat(repeat));
            item.put("date", date == null ? "" : date);
            item.put("enabled", true);
            item.put("voice", voice);
            item.put("created_at", System.currentTimeMillis());
            items.put(item);
            save(context, items);
        } catch (Exception ignored) {
        }
        return item;
    }

    public static synchronized void remove(Context context, String id) {
        if (id == null || id.isEmpty()) return;
        JSONArray items = all(context);
        JSONArray next = new JSONArray();
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            if (id.equals(item.optString("id", ""))) continue;
            next.put(item);
        }
        save(context, next);
    }

    public static synchronized void setEnabled(Context context, String id, boolean enabled) {
        if (id == null || id.isEmpty()) return;
        JSONArray items = all(context);
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            if (!id.equals(item.optString("id", ""))) continue;
            try {
                item.put("enabled", enabled);
            } catch (Exception ignored) {
            }
        }
        save(context, items);
    }

    /** "8:30" / "8点30" / "20:00" → "HH:mm"。解析失败返回 "08:00"。 */
    public static String normalizeTime(String raw) {
        String text = raw == null ? "" : raw.trim();
        if (text.isEmpty()) return "08:00";
        text = text.replace("：", ":").replace("点", ":").replace("分", "");
        try {
            if (text.contains(":")) {
                String[] parts = text.split(":");
                int hour = Integer.parseInt(parts[0].trim());
                int minute = parts.length > 1 && !parts[1].trim().isEmpty()
                        ? Integer.parseInt(parts[1].trim()) : 0;
                if (minute >= 60) {
                    hour += minute / 60;
                    minute = minute % 60;
                }
                hour = Math.max(0, Math.min(23, hour));
                return String.format(Locale.CHINA, "%02d:%02d", hour, minute);
            }
            int hour = Integer.parseInt(text);
            hour = Math.max(0, Math.min(23, hour));
            return String.format(Locale.CHINA, "%02d:00", hour);
        } catch (Exception e) {
            return "08:00";
        }
    }

    public static String normalizeRepeat(String raw) {
        String text = raw == null ? "" : raw.trim().toLowerCase(Locale.ROOT);
        if (text.contains("工作日") || text.contains("weekday")) return "weekdays";
        if (text.contains("周末") || text.contains("weekend")) return "weekend";
        if (text.contains("每天") || text.contains("daily") || text.contains("每日")) return "daily";
        if (text.contains("一次") || text.contains("once")) return "once";
        return "daily";
    }

    public static String repeatLabel(String repeat) {
        if (repeat == null) return "每天";
        switch (repeat) {
            case "once": return "仅一次";
            case "weekdays": return "工作日";
            case "weekend": return "周末";
            default: return "每天";
        }
    }

    public static String today() {
        return new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA).format(new Date());
    }
}
