package com.lingdong.kangyang.voice;

import android.content.Context;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import org.json.JSONArray;
import org.json.JSONObject;

/**
 * 评分新口径的解释区渲染（task-17）：score_delta_note / risk_cap(reason+evidence) /
 * data_adequacy.partial_reason，供 HealthStatusActivity 与 HealthArchiveActivity 复用。
 *
 * <p>所有文案标签走 score_strings.xml；后端返回的中文 reason/evidence 原样展示（属于数据内容）。</p>
 */
public final class ScoreExplanation {
    /** 证据最多展示条数。 */
    private static final int MAX_EVIDENCE = 3;

    private ScoreExplanation() {
    }

    /** 把评分解释追加到 box（会先清空 box）。 */
    public static void append(Context context, LinearLayout box, JSONObject data) {
        if (context == null || box == null) return;
        box.removeAllViews();
        if (data == null) return;

        // 2026-11-30：不再展示「扣 X 分」这类评分机制，直接给风险原因和复查依据，
        // 避免用户把康养评分误解成医学结论。
        JSONObject riskCap = data.optJSONObject("risk_cap");
        if (riskCap != null) {
            addRiskCap(context, box, riskCap);
        } else {
            JSONArray riskEvidence = data.optJSONArray("risk_evidence");
            if (riskEvidence != null && riskEvidence.length() > 0) {
                addEvidence(context, box, riskEvidence);
            }
        }

        JSONObject adequacy = data.optJSONObject("data_adequacy");
        if (adequacy != null) {
            String partialReason = adequacy.optString("partial_reason", "").trim();
            if (!partialReason.isEmpty()) {
                addHint(context, box, partialReason);
            } else if (!adequacy.optBoolean("sufficient", true)) {
                JSONArray reasons = adequacy.optJSONArray("reasons");
                String reason = "";
                if (reasons != null && reasons.length() > 0) reason = reasons.optString(0, "");
                addHint(context, box,
                        reason.isEmpty() ? context.getString(R.string.fb_score_insufficient) : reason);
            }
        }
    }

    private static void addRiskCap(Context context, LinearLayout box, JSONObject riskCap) {
        String level = riskCap.optString("level", "medium");
        String capLabel = riskCap.optString("label", "");
        String localized = ScoreLabels.label(context, capLabel);
        if (localized.isEmpty()) localized = context.getString(R.string.fb_score_attention);
        LinearLayout head = NativeUi.row(context);
        head.setGravity(android.view.Gravity.CENTER_VERTICAL);
        LinearLayout.LayoutParams headLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        headLp.topMargin = NativeUi.dp(context, 6);
        head.addView(NativeUi.text(context, context.getString(R.string.fb_score_risk_cap), 10,
                        NativeUi.color(context, R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        head.addView(RiskStyle.badge(context, localized, level));
        box.addView(head, headLp);

        String reason = riskCap.optString("reason", "").trim();
        if (!reason.isEmpty()) {
            TextView reasonView = NativeUi.text(context, reason, 10,
                    NativeUi.color(context, R.color.care_ink), false);
            reasonView.setTextIsSelectable(true);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = NativeUi.dp(context, 3);
            box.addView(reasonView, lp);
        }
        JSONArray evidence = riskCap.optJSONArray("evidence");
        if (evidence != null && evidence.length() > 0) {
            addEvidence(context, box, evidence);
        }
    }

    private static void addEvidence(Context context, LinearLayout box, JSONArray evidence) {
        TextView head = NativeUi.text(context, context.getString(R.string.fb_score_basis), 9,
                NativeUi.color(context, R.color.care_purple_deep), true);
        LinearLayout.LayoutParams headLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        headLp.topMargin = NativeUi.dp(context, 5);
        box.addView(head, headLp);
        int shown = 0;
        for (int i = 0; i < evidence.length() && shown < MAX_EVIDENCE; i++) {
            JSONObject item = evidence.optJSONObject(i);
            if (item == null) continue;
            String title = item.optString("title", "").trim();
            String date = item.optString("date", "").trim();
            if (title.isEmpty() && date.isEmpty()) continue;
            StringBuilder line = new StringBuilder("· ");
            if (!title.isEmpty()) line.append(title);
            if (!date.isEmpty()) {
                if (!title.isEmpty()) line.append(" · ");
                line.append(date);
            }
            TextView view = NativeUi.text(context, line.toString(), 9,
                    NativeUi.color(context, R.color.care_sub), false);
            view.setPadding(0, NativeUi.dp(context, 2), 0, 0);
            box.addView(view);
            shown++;
        }
    }

    private static void addHint(Context context, LinearLayout box, String text) {
        if (text == null || text.trim().isEmpty()) return;
        LinearLayout row = NativeUi.row(context);
        row.setGravity(android.view.Gravity.CENTER_VERTICAL);
        LinearLayout.LayoutParams rowLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        rowLp.topMargin = NativeUi.dp(context, 6);
        row.addView(NativeUi.text(context, context.getString(R.string.fb_hint) + "：" + text.trim(),
                9, NativeUi.color(context, R.color.care_hermes_orange), false));
        box.addView(row, rowLp);
    }

    private static void addLabeled(Context context, LinearLayout box, String label, String value,
                                   int colorRes, int sizeSp, int topMarginDp) {
        TextView view = NativeUi.text(context, label + "：" + value, sizeSp,
                NativeUi.color(context, colorRes), false);
        view.setTextIsSelectable(true);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(context, topMarginDp);
        box.addView(view, lp);
    }
}
