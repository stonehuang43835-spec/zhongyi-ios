package com.lingdong.kangyang.voice;

import android.content.Context;

import java.util.Locale;

/**
 * 评分新口径展示辅助（task-17）。
 *
 * <p>后端 health-overview / archive 返回的 ``score_label`` 是中文标签（高风险优先处理 /
 * 数据不足，待完善 / 今日数据未完整 / 需关注 / 优秀 / 良好 / 风险较高），这里按当前 App 语言
 * 映射到 score_strings.xml，并用 ``tone``（danger/warn/muted/good）决定颜色。
 * 前端不再自行判断"优秀/状态良好"，一律使用后端 label + tone。</p>
 */
public final class ScoreLabels {
    private ScoreLabels() {
    }

    /** tone → 文字颜色：danger 红 / warn 橙 / muted 灰 / good 绿。 */
    public static int toneColor(Context context, String tone) {
        if (context == null) return 0;
        String value = tone == null ? "" : tone.trim().toLowerCase(Locale.ROOT);
        switch (value) {
            case "danger": return NativeUi.color(context, R.color.care_risk_high);
            case "warn": return NativeUi.color(context, R.color.care_risk_medium);
            case "muted": return NativeUi.color(context, R.color.care_muted);
            case "good": return NativeUi.color(context, R.color.care_green);
            default: return NativeUi.color(context, R.color.care_ink);
        }
    }

    /** tone → 浅色背景（徽标/提示行）。 */
    public static int toneBackground(Context context, String tone) {
        if (context == null) return 0;
        String value = tone == null ? "" : tone.trim().toLowerCase(Locale.ROOT);
        switch (value) {
            case "danger": return NativeUi.color(context, R.color.care_peach);
            case "warn": return NativeUi.color(context, R.color.care_peach);
            case "muted": return NativeUi.color(context, R.color.care_soft);
            case "good": return NativeUi.color(context, R.color.care_mint);
            default: return NativeUi.color(context, R.color.care_soft);
        }
    }

    /** 后端中文 score_label → 当前语言资源；未知标签原样返回（不臆造等级）。 */
    public static String label(Context context, String rawLabel) {
        if (context == null || rawLabel == null) return "";
        String text = rawLabel.trim();
        if (text.isEmpty()) return "";
        switch (text) {
            case "高风险优先处理": return context.getString(R.string.fb_score_high_risk);
            case "数据不足，待完善": return context.getString(R.string.fb_score_insufficient);
            case "今日数据未完整": return context.getString(R.string.fb_score_partial_day);
            case "需关注": return context.getString(R.string.fb_score_attention);
            case "优秀": return context.getString(R.string.fb_score_excellent);
            case "良好": return context.getString(R.string.fb_score_good);
            case "风险较高": return context.getString(R.string.fb_score_risk_high);
            default: return text;
        }
    }
}
