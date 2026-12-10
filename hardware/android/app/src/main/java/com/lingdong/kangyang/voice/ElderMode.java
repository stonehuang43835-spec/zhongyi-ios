package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;
import android.content.res.Configuration;

/** 长辈模式（task-81 基础版）：全局字号放大 + 首页精简入口，可随时切回。 */
public final class ElderMode {
    private static final String PREF = "elder_mode";
    private static final String KEY_ENABLED = "enabled";
    private static final String KEY_RECOMMEND_DISMISSED = "recommend_dismissed";
    /** 长辈模式字号放大倍数（全局生效，≥18sp 文案由放大后达到）。 */
    public static final float FONT_SCALE = 1.2f;

    private ElderMode() {
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext().getSharedPreferences(PREF, Context.MODE_PRIVATE);
    }

    public static boolean isEnabled(Context context) {
        return context != null && prefs(context).getBoolean(KEY_ENABLED, false);
    }

    public static void setEnabled(Context context, boolean enabled) {
        if (context == null) return;
        prefs(context).edit().putBoolean(KEY_ENABLED, enabled).apply();
    }

    /** 50 岁及以上、尚未开启、且用户没有选过“暂不”时，首页推荐一次长辈模式。 */
    public static boolean shouldRecommend(Context context, int age) {
        if (context == null || age < 50 || isEnabled(context)) return false;
        return !prefs(context).getBoolean(KEY_RECOMMEND_DISMISSED, false);
    }

    public static void dismissRecommendation(Context context) {
        if (context == null) return;
        prefs(context).edit().putBoolean(KEY_RECOMMEND_DISMISSED, true).apply();
    }

    /** 全页面适配：放大文字/提高可点区域（在 Activity 内容加载后调用）。 */
    public static void tune(android.app.Activity activity) {
        if (activity == null || !isEnabled(activity)) return;
        android.view.View root = activity.findViewById(android.R.id.content);
        if (root == null) return;
        float density = activity.getResources().getDisplayMetrics().density;
        walk(root, density, 0);
    }

    private static void walk(android.view.View view, float density, int depth) {
        if (view == null || depth > 40) return;
        // 底部导航高度固定，不能跟着长辈字号放大，否则标签会被裁切。
        if (insideBottomNavigation(view)) return;
        if (view instanceof android.widget.TextView) {
            android.widget.TextView text = (android.widget.TextView) view;
            float size = text.getTextSize() / density;
            if (size < 18f && text.getText() != null && text.getText().length() > 0) {
                text.setTextSize(Math.min(22f, 18f));
            }
            if (view.isClickable()) {
                int minHeight = Math.round(56 * density);
                if (view.getMinimumHeight() < minHeight) view.setMinimumHeight(minHeight);
            }
        }
        if (view instanceof android.view.ViewGroup) {
            android.view.ViewGroup group = (android.view.ViewGroup) view;
            for (int i = 0; i < group.getChildCount(); i++) {
                walk(group.getChildAt(i), density, depth + 1);
            }
        }
    }

    private static boolean insideBottomNavigation(android.view.View view) {
        android.view.ViewParent parent = view == null ? null : view.getParent();
        while (parent instanceof android.view.View) {
            String name = parent.getClass().getName();
            if (name.contains("BottomNavigation") || name.contains("NavigationBarView")) return true;
            parent = ((android.view.View) parent).getParent();
        }
        return false;
    }

    /** 应用全局字号缩放（需要重进页面或重启 Activity 生效）。 */
    public static Context apply(Context base) {
        if (base == null || !isEnabled(base)) return base;
        Configuration configuration = new Configuration(base.getResources().getConfiguration());
        configuration.fontScale = Math.max(configuration.fontScale, FONT_SCALE);
        return base.createConfigurationContext(configuration);
    }
}
