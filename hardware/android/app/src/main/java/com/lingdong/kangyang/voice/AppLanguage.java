package com.lingdong.kangyang.voice;

import android.content.Context;
import android.os.Build;
import android.os.LocaleList;

import androidx.appcompat.app.AppCompatDelegate;
import androidx.core.os.LocaleListCompat;

/**
 * 账号语言统一入口。
 *
 * 背景：本项目语言偏好存在 SessionStore（语音/账号偏好，10 语言），
 * UI 静态文案走 Android 资源（values / values-en / …），运行时文案走 UiTranslator。
 * 三者必须同一语言，否则同一屏会中英混排。
 *
 * 坑（2026-11-30 实测 Android 14/API34）：`AppCompatDelegate.setApplicationLocales`
 * 在 API33+ 只是转发给框架 LocaleManager；在 Application.onCreate 里调用时拿不到
 * AppCompat 的应用上下文，转发会静默失败，导致框架 per-app locale 停留在旧值
 * （如系统 en），而 SessionStore 已是 zh-CN → 资源英文 + 动态文案中文混排。
 *
 * 这里在 API33+ 直接用框架 LocaleManager，保证冷启动就与账号语言一致；
 * 低版本继续走 AppCompat。
 */
public final class AppLanguage {
    private AppLanguage() {
    }

    /** 当前 App 生效语言（BCP-47，可能为空表示跟随系统）。 */
    public static String current(Context context) {
        if (context == null) return "";
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                android.app.LocaleManager manager = (android.app.LocaleManager)
                        context.getSystemService(Context.LOCALE_SERVICE);
                if (manager != null) {
                    return normalize(manager.getApplicationLocales().toLanguageTags());
                }
            }
            return normalize(AppCompatDelegate.getApplicationLocales().toLanguageTags());
        } catch (Throwable ignored) {
            return "";
        }
    }

    /** 把账号语言应用到 App 资源（API33+ 同时同步系统 per-app locale）。 */
    public static void apply(Context context, String code) {
        if (context == null || code == null) return;
        String target = normalize(code);
        if (target.isEmpty()) return;
        if (target.equalsIgnoreCase(current(context))) return;
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                android.app.LocaleManager manager = (android.app.LocaleManager)
                        context.getSystemService(Context.LOCALE_SERVICE);
                if (manager != null) {
                    manager.setApplicationLocales(LocaleList.forLanguageTags(target));
                    return;
                }
            }
            AppCompatDelegate.setApplicationLocales(LocaleListCompat.forLanguageTags(target));
        } catch (Throwable ignored) {
            // 语言应用失败不能阻塞启动；下次进入页面/切换语言时会再尝试。
        }
    }

    private static String normalize(String tags) {
        if (tags == null) return "";
        String value = tags.trim().replace('_', '-');
        int comma = value.indexOf(',');
        if (comma >= 0) value = value.substring(0, comma).trim();
        if (value.isEmpty() || "und".equalsIgnoreCase(value)) return "";
        return value;
    }
}
