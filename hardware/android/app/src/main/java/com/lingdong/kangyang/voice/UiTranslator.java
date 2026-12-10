package com.lingdong.kangyang.voice;

import android.content.Context;

import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;

/** 运行时补充翻译：用于 NativeUi 动态创建、无法走布局资源的文案。 */
public final class UiTranslator {
    private static final Map<String, JSONObject> CACHE = new HashMap<>();
    private static final Map<String, Map<String, String>> MAPS = new HashMap<>();
    private static final java.util.Set<String> MISSING = new java.util.HashSet<>();

    private UiTranslator() { }

    public static String tr(Context context, String text) {
        if (context == null || text == null || text.trim().isEmpty()) return text;
        String code = new SessionStore(context).language();
        if ("zh-CN".equals(code)) return text;
        Map<String, String> map = load(context, code);
        String translated = map.get(text);
        if (translated == null || translated.isEmpty()) {
            reportMissing(context, code, text);
            return text;
        }
        return translated;
    }

    /** Debug 包把缺失词条打到 logcat（tag=I18nMissing），便于逐页扫词条缺口。 */
    private static void reportMissing(Context context, String code, String text) {
        // 只记录中文文案：英文/数字/单位等无需翻译，记录会淹没真正缺口。
        boolean hasCjk = false;
        for (int i = 0; i < text.length(); i++) {
            char c = text.charAt(i);
            if (c >= '\u4e00' && c <= '\u9fff') {
                hasCjk = true;
                break;
            }
        }
        if (!hasCjk) return;
        boolean debuggable = false;
        try {
            debuggable = (context.getApplicationInfo().flags
                    & android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) != 0;
        } catch (Throwable ignored) {
            // 取不到包信息时不打日志，避免线上刷屏
        }
        if (!debuggable) return;
        synchronized (MISSING) {
            if (!MISSING.add(code + "\u0000" + text)) return;
            if (MISSING.size() > 2000) MISSING.clear();
        }
        android.util.Log.w("I18nMissing", "[" + code + "] " + text);
    }

    /** 供自动化脚本读取本进程已报告的缺失词条数。 */
    public static int missingCount() {
        synchronized (MISSING) {
            return MISSING.size();
        }
    }

    private static synchronized Map<String, String> load(Context context, String code) {
        Map<String, String> cached = MAPS.get(code);
        if (cached != null) return cached;
        Map<String, String> map = new HashMap<>();
        try {
            InputStream in = context.getAssets().open("ui_consent_i18n.json");
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buffer = new byte[4096];
            int read;
            while ((read = in.read(buffer)) != -1) out.write(buffer, 0, read);
            in.close();
            JSONObject root = new JSONObject(new String(out.toByteArray(), StandardCharsets.UTF_8));
            JSONObject lang = root.optJSONObject(code);
            if (lang == null) lang = root.optJSONObject(code.split("-")[0]);
            if (lang != null) {
                java.util.Iterator<String> keys = lang.keys();
                while (keys.hasNext()) {
                    String key = keys.next();
                    map.put(key, lang.optString(key, key));
                }
            }
        } catch (Exception ignored) { }
        MAPS.put(code, map);
        return map;
    }
}
