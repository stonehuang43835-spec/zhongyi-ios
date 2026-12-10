package com.lingdong.kangyang.voice;

import android.app.Activity;
import android.content.Context;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import androidx.core.widget.NestedScrollView;

import com.google.android.material.bottomsheet.BottomSheetBehavior;
import com.google.android.material.bottomsheet.BottomSheetDialog;
import com.google.android.material.button.MaterialButton;

import org.json.JSONArray;
import org.json.JSONObject;

/** 独立「精简读要」底部 Sheet：直接从 API 取 overview + AI，不依赖健康状态页。 */
public final class HealthBriefSheet {
    private HealthBriefSheet() {
    }

    public static void show(Activity activity) {
        if (activity == null || activity.isFinishing()) return;
        String memberId = new SessionStore(activity).memberId();
        if (memberId == null || memberId.isEmpty()) {
            Toast.makeText(activity, "未选择成员，无法生成读要", Toast.LENGTH_SHORT).show();
            return;
        }
        BottomSheetDialog dialog = new BottomSheetDialog(activity);
        LinearLayout content = NativeUi.column(activity);
        content.setPadding(dp(activity, 22), dp(activity, 20), dp(activity, 22), dp(activity, 56));
        content.setBackgroundColor(NativeUi.color(activity, R.color.care_surface));
        content.addView(NativeUi.eyebrow(activity, "BRIEF"));
        LinearLayout titleRow = NativeUi.row(activity);
        titleRow.addView(NativeUi.title(activity, "精简读要"),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        SessionStore briefStore = new SessionStore(activity);
        final ServerTts tts = new ServerTts(activity, briefStore.server(), briefStore.token(), new LocalTts());
        dialog.setOnDismissListener(d -> { tts.stop(); tts.shutdown(); });
        final boolean[] speaking = {false};
        final StringBuilder speech = new StringBuilder();
        final MaterialButton voiceButton = NativeUi.ghostButton(activity, "🔊 朗读");
        voiceButton.setTextSize(11);
        voiceButton.setOnClickListener(v -> {
            if (speaking[0]) {
                tts.stop();
                speaking[0] = false;
                voiceButton.setText("🔊 朗读");
            } else {
                String text = speech.toString().trim();
                if (text.isEmpty()) {
                    Toast.makeText(activity, "读要还在生成，请稍候…", Toast.LENGTH_SHORT).show();
                    return;
                }
                tts.stop();
                tts.speak(text);
                speaking[0] = true;
                voiceButton.setText("■ 停止");
            }
        });
        titleRow.addView(voiceButton);
        VoicePlaybackToggle.attach(titleRow, activity, () -> {
            tts.stop();
            speaking[0] = false;
            voiceButton.setText("🔊 朗读");
        });
        content.addView(titleRow);
        content.addView(NativeUi.body(activity, "三句话看完：结论、依据、下一步行动，可点「朗读」听语音。"));
        TextView status = NativeUi.body(activity, activity.getString(R.string.analysis_health_brief, 5));
        LinearLayout.LayoutParams statusLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        statusLp.topMargin = dp(activity, 10);
        content.addView(status, statusLp);
        final AnalysisProgress briefProgress = AnalysisProgress.create();
        briefProgress.bind(status, activity.getString(R.string.analysis_health_brief));
        briefProgress.start();
        LinearLayout sections = NativeUi.column(activity);
        content.addView(sections);

        TextView note = NativeUi.text(activity,
                "本读要由 AI 基于已记录档案与指标生成，仅作康养参考，不构成医疗诊断。", 9, NativeUi.color(activity, R.color.care_muted), false);
        LinearLayout.LayoutParams noteLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        noteLp.topMargin = dp(activity, 10);
        content.addView(note, noteLp);
        MaterialButton close = NativeUi.primaryButton(activity, "知道了");
        close.setOnClickListener(v -> dialog.dismiss());
        LinearLayout.LayoutParams closeLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        closeLp.topMargin = dp(activity, 12);
        content.addView(close, closeLp);

        NestedScrollView scroll = new NestedScrollView(activity);
        scroll.setFillViewport(true);
        scroll.addView(content, new ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        dialog.setContentView(scroll);
        dialog.show();
        try {
            BottomSheetBehavior<android.widget.FrameLayout> behavior = dialog.getBehavior();
            behavior.setSkipCollapsed(true);
            behavior.setState(BottomSheetBehavior.STATE_EXPANDED);
        } catch (Throwable ignored) {
        }

        dialog.setOnDismissListener(d -> {
            briefProgress.cancel();
            tts.stop();
            tts.shutdown();
        });
        final int[] pending = {2};
        final JSONObject[] overview = {null};
        final JSONObject[] ai = {null};
        final boolean[] rendered = {false};
        final Runnable render = () -> {
            pending[0]--;
            if (pending[0] > 0 || rendered[0] || activity.isFinishing()) return;
            rendered[0] = true;
            briefProgress.succeed();
            status.setVisibility(android.view.View.GONE);
            renderSections(activity, sections, overview[0], ai[0], speech);
        };
        String lang = new SessionStore(activity).language();
        new ApiClient(activity).get("/api/v1/records/members/" + memberId + "/health-overview",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        overview[0] = data;
                        render.run();
                    }

                    @Override public void onError(String message) {
                        render.run();
                    }
                });
        new ApiClient(activity).get("/api/v1/records/members/" + memberId
                        + "/health-overview/ai?lang=" + (lang == null || lang.isEmpty() ? "zh-CN" : lang),
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        ai[0] = data;
                        render.run();
                    }

                    @Override public void onError(String message) {
                        render.run();
                    }
                });
    }

    private static void renderSections(Activity activity, LinearLayout box, JSONObject overview, JSONObject ai, StringBuilder speech) {
        box.removeAllViews();
        if (ai != null && ai.optBoolean("available", false)) {
            String overall = ai.optString("overall", "");
            String situation = ai.optString("situation", "");
            StringBuilder conclusion = new StringBuilder();
            if (overview != null) {
                int score = overview.optInt("score", 0);
                String label = ScoreLabels.label(activity,
                        overview.optString("score_label", overview.optString("label", "")));
                if (score > 0) conclusion.append("综合健康分 ").append(score)
                        .append(label.isEmpty() ? "" : "（" + label + "）").append("。");
            }
            if (!overall.isEmpty()) conclusion.append(overall);
            else if (!situation.isEmpty()) conclusion.append(situation);
            addSection(activity, box, "结论", conclusion.toString().trim(), false, speech);

            StringBuilder basis = new StringBuilder();
            JSONArray findings = ai.optJSONArray("key_findings");
            if (findings != null) {
                for (int i = 0; i < Math.min(4, findings.length()); i++) {
                    String item = findings.optString(i, "").trim();
                    if (!item.isEmpty()) basis.append("· ").append(item).append("\n");
                }
            }
            if (basis.length() == 0) {
                String bodyQuality = ai.optString("body_quality", "");
                basis.append(bodyQuality.isEmpty() ? "暂无明确依据，建议补充档案与体检记录。" : bodyQuality);
            }
            addSection(activity, box, "依据", basis.toString().trim(), false, speech);

            StringBuilder action = new StringBuilder();
            JSONArray suggestions = ai.optJSONArray("suggestions");
            if (suggestions != null) {
                for (int i = 0; i < Math.min(4, suggestions.length()); i++) {
                    String item = suggestions.optString(i, "").trim();
                    if (!item.isEmpty()) action.append(i + 1).append(". ").append(item).append("\n");
                }
            }
            JSONArray watch = ai.optJSONArray("watch_items");
            if (watch != null && watch.length() > 0) {
                action.append("重点盯：");
                for (int i = 0; i < Math.min(3, watch.length()); i++) {
                    String item = watch.optString(i, "").trim();
                    if (!item.isEmpty()) action.append(item).append(i == watch.length() - 1 ? "" : "；");
                }
            }
            if (action.length() == 0) action.append("保持当前记录频率，异常指标及时复查。");
            addSection(activity, box, "行动", action.toString().trim(), true, speech);
            return;
        }
        // AI 不可用时用规则概览兜底
        if (overview != null) {
            String summary = overview.optString("summary", "");
            addSection(activity, box, "结论", summary.isEmpty() ? "当前记录不足，先看指标与档案短板。" : summary, false, speech);
            JSONArray weaknesses = overview.optJSONArray("weaknesses");
            StringBuilder basis = new StringBuilder();
            if (weaknesses != null) {
                for (int i = 0; i < Math.min(4, weaknesses.length()); i++) {
                    String item = weaknesses.optString(i, "").trim();
                    if (!item.isEmpty()) basis.append("· ").append(item).append("\n");
                }
            }
            addSection(activity, box, "依据", basis.length() == 0 ? "暂无明显短板。" : basis.toString().trim(), false, speech);
            JSONArray recs = overview.optJSONArray("recommendations");
            StringBuilder action = new StringBuilder();
            if (recs != null) {
                for (int i = 0; i < Math.min(4, recs.length()); i++) {
                    String item = recs.optString(i, "").trim();
                    if (!item.isEmpty()) action.append(i + 1).append(". ").append(item).append("\n");
                }
            }
            addSection(activity, box, "行动", action.length() == 0 ? "保持记录频率，定期复查。" : action.toString().trim(), true, speech);
        } else {
            addSection(activity, box, "结论", "暂时无法获取健康概览，请稍后重试。", false, speech);
        }
    }

    private static void addSection(Activity activity, LinearLayout parent, String title, String text, boolean orange, StringBuilder speech) {
        TextView heading = NativeUi.text(activity, title, 13,
                NativeUi.color(activity, orange ? R.color.care_hermes_orange : R.color.care_purple_deep), true);
        LinearLayout.LayoutParams headingLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        headingLp.topMargin = dp(activity, 12);
        parent.addView(heading, headingLp);
        String shown = text == null || text.isEmpty() ? "—" : text;
        TextView body = NativeUi.body(activity, shown);
        parent.addView(body);
        if (speech != null) {
            speech.append(title).append("：").append(shown).append("。");
        }
    }

    private static int dp(Context context, int value) {
        return Math.round(value * context.getResources().getDisplayMetrics().density);
    }
}
