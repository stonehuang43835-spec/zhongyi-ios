package com.lingdong.kangyang.voice;

import android.content.Context;

import java.util.Locale;

/**
 * 风险等级分级配色（task-14）：高风险实心深红/白字、中风险橙/白字、低风险灰绿/白字。
 *
 * <p>统一用于检查报告列表/详情、档案与健康状态风险项、家庭预警强提醒页，避免"高风险也只有淡红底"。</p>
 */
public final class RiskStyle {
    public static final String HIGH = "high";
    public static final String MEDIUM = "medium";
    public static final String LOW = "low";
    public static final String UNKNOWN = "unknown";

    private RiskStyle() {
    }

    /** 后端 risk_level 归一化：high/medium/low，其余 unknown。 */
    public static String normalize(String level) {
        if (level == null) return UNKNOWN;
        String value = level.trim().toLowerCase(Locale.ROOT);
        if (value.isEmpty()) return UNKNOWN;
        if (value.contains("high") || value.contains("crisis") || value.contains("severe")
                || value.contains("danger")) return HIGH;
        if (value.contains("medium") || value.contains("moderate") || value.contains("warn")) return MEDIUM;
        if (value.contains("low") || value.contains("mild") || value.contains("normal")
                || value.contains("none")) return LOW;
        return UNKNOWN;
    }

    /** 描述型等级文案（如「明显偏高」「偏高」「发热」）→ 分级；用于穿戴异常等没有 risk_level 的场景。 */
    public static String fromLevelText(String text) {
        if (text == null) return UNKNOWN;
        String value = text.trim();
        if (value.isEmpty()) return UNKNOWN;
        String normalized = normalize(value);
        if (!UNKNOWN.equals(normalized)) return normalized;
        if (value.contains("偏高") || value.contains("偏低") || value.contains("低热")
                || value.contains("轻度")) return MEDIUM;
        if (value.contains("发热") || value.contains("明显") || value.contains("严重")
                || value.contains("异常") || value.contains("高")) return HIGH;
        return LOW;
    }

    /** 徽标/文字实心底色。 */
    public static int backgroundColor(Context context, String level) {
        switch (normalize(level)) {
            case HIGH: return NativeUi.color(context, R.color.care_risk_high);
            case MEDIUM: return NativeUi.color(context, R.color.care_risk_medium);
            case LOW: return NativeUi.color(context, R.color.care_risk_low);
            default: return NativeUi.color(context, R.color.care_risk_unknown);
        }
    }

    /** 实心徽标上的文字颜色（统一白色）。 */
    public static int foregroundColor(Context context, String level) {
        return NativeUi.color(context, R.color.care_white);
    }

    /** 白底页面上的等级文字颜色。 */
    public static int textColor(Context context, String level) {
        return backgroundColor(context, level);
    }

    /** 生成一个实心等级徽标 TextView（白字、圆角、深/浅分级底色）。 */
    public static android.widget.TextView badge(Context context, String label, String level) {
        android.widget.TextView view = NativeUi.text(context, label, 9,
                foregroundColor(context, level), true);
        view.setBackground(NativeUi.rounded(context, backgroundColor(context, level), 10));
        view.setPadding(NativeUi.dp(context, 8), NativeUi.dp(context, 3),
                NativeUi.dp(context, 8), NativeUi.dp(context, 3));
        return view;
    }
}
