package com.lingdong.kangyang.voice;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.regex.Pattern;

/**
 * 通知文案清洗：任何通知都不能把后端 JSON / 原始字段串直接展示给用户。
 *
 * <p>历史问题：`/reminders/today` 的 tips 从字符串数组升级为对象数组后，
 * 客户端仍用 `JSONArray.optString(i)`，把整个对象 toString 放进了通知正文。
 * 这里统一处理：JSON 对象只取 title/message/text 等人类可读字段；解析失败时
 * 返回可读兜底，绝不回显 `{"id":...}`。</p>
 */
public final class NotificationText {
    private static final int MAX_CHARS = 240;
    private static final Pattern JSON_START = Pattern.compile("^[\\[{]");

    private NotificationText() {
    }

    public static String clean(String raw) {
        return clean(raw, "");
    }

    public static String clean(String raw, String fallback) {
        if (raw == null) return fallback == null ? "" : fallback;
        String value = raw.trim();
        if (value.isEmpty()) return fallback == null ? "" : fallback;
        if (JSON_START.matcher(value).find()) {
            try {
                if (value.startsWith("{")) {
                    String parsed = fromJson(new JSONObject(value));
                    if (!parsed.isEmpty()) return parsed;
                } else {
                    String parsed = fromJson(new JSONArray(value));
                    if (!parsed.isEmpty()) return parsed;
                }
            } catch (Exception ignored) {
                // 落到下面的“不展示原始 JSON”兜底
            }
            return fallback == null ? "" : fallback;
        }
        String normalized = normalize(value);
        return normalized.isEmpty() ? (fallback == null ? "" : fallback) : normalized;
    }

    /** 单条提醒/预警对象：优先 title + message/content/text/body。 */
    public static String fromJson(JSONObject object) {
        if (object == null) return "";
        String title = scalar(object.optString("title", ""));
        String message = scalar(firstNonEmpty(
                object.optString("message", ""),
                object.optString("content", ""),
                object.optString("text", ""),
                object.optString("body", ""),
                object.optString("summary", ""),
                object.optString("label", "")));
        if (title.isEmpty()) title = message;
        if (title.isEmpty()) return "";
        String time = scalar(object.optString("time", ""));
        String line = title;
        if (!message.isEmpty() && !message.equals(title)) line += "：" + message;
        if (!time.isEmpty()) line = time + " " + line;
        return normalize(line);
    }

    public static String fromJson(JSONArray array) {
        if (array == null) return "";
        StringBuilder builder = new StringBuilder();
        for (int i = 0; i < array.length(); i++) {
            Object item = array.opt(i);
            String line = "";
            if (item instanceof JSONObject) line = fromJson((JSONObject) item);
            else if (item != null) line = scalar(String.valueOf(item));
            if (line.isEmpty()) continue;
            if (builder.length() > 0) builder.append("；");
            builder.append(line);
        }
        return normalize(builder.toString());
    }

    private static String firstNonEmpty(String... values) {
        for (String value : values) {
            if (value != null && !value.trim().isEmpty()) return value;
        }
        return "";
    }

    private static String scalar(String raw) {
        if (raw == null) return "";
        String value = raw.trim();
        if (value.isEmpty() || JSON_START.matcher(value).find()) return "";
        return normalize(value);
    }

    private static String normalize(String raw) {
        String value = raw == null ? "" : raw.replace('\n', ' ').replace('\r', ' ').trim();
        // 防御非标准 JSON（例如 shell/Intent 传参被截成 id:morning_bp）：
        // 内部字段键值对不能出现在通知里；清洗后为空时由调用方使用兜底。
        value = value.replaceAll("(?i)\\b(id|time|kind|priority|source|type|checkin)\\s*[:=]\\s*[^,;\\s]+", " ");
        value = value.replaceAll("[,;{}]+", " ");
        value = value.replaceAll("\\s+", " ").trim();
        if (value.length() > MAX_CHARS) value = value.substring(0, MAX_CHARS) + "…";
        return value;
    }
}
