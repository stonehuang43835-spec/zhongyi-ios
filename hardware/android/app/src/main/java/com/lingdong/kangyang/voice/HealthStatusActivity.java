package com.lingdong.kangyang.voice;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.res.ColorStateList;
import android.os.Bundle;
import android.util.Log;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;

import androidx.core.content.ContextCompat;
import androidx.core.widget.NestedScrollView;

import com.google.android.material.bottomsheet.BottomSheetBehavior;
import com.google.android.material.bottomsheet.BottomSheetDialog;
import com.google.android.material.button.MaterialButton;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/** 健康状态页：综合分、风险、维度、AI 深度解析、指标速览、档案短板。 */
public class HealthStatusActivity extends BaseActivity {
    public static final String EXTRA_OPEN_BRIEF = "open_brief";
    private String memberId = "";

    private TextView scoreValue;
    private TextView scoreLabel;
    private TextView scoreSummary;
    /** 评分新口径解释区（score_delta_note / risk_cap / data_adequacy，task-17）。 */
    private LinearLayout scoreExplainBox;
    /** 历史优先提示：显示最近记录时间 / 刷新中 / 刷新失败（task-25）。 */
    private TextView staleHint;
    /** task-30：设备数据同步完成后立即刷新评分与指标速览。 */
    private BroadcastReceiver ringSyncReceiver;
    /** 统一刷新总线接收器（2026-12-12，与首页同一机制）。 */
    private BroadcastReceiver refreshBusReceiver;
    private long lastBusRefreshAt;
    private TextView generatedAt;
    private LinearLayout riskBox;
    private LinearLayout dimensionBox;
    private LinearLayout aiBox;
    private LinearLayout careModeBox;
    private JSONObject careModeState;
    private LinearLayout metricsBox;
    private LinearLayout weaknessBox;
    private TextView freshness;

    private final List<AnomalyNotifier.Anomaly> wearableAnomalies = new ArrayList<>();
    private JSONArray overviewAbnormal;
    private JSONObject lastAi;
    private boolean pendingOpenBrief;
    /** 「正在分析」类提示统一组件（爱马仕橙 + 动态百分比）。 */
    private AnalysisProgress overviewProgress;
    private AnalysisProgress aiProgress;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setPadding(dp(20), dp(12), dp(20), dp(28));
        root.setBackgroundColor(getColor(R.color.care_bg));

        LinearLayout header = NativeUi.row(this);
        FrameLayout backBox = new FrameLayout(this);
        backBox.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 21));
        backBox.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(dp(18), dp(18), android.view.Gravity.CENTER));
        backBox.setOnClickListener(v -> finish());
        header.addView(backBox, new LinearLayout.LayoutParams(dp(42), dp(42)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(14), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "HEALTH STATUS"));
        titles.addView(NativeUi.title(this, "健康状态"));
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        // 综合分
        com.google.android.material.card.MaterialCardView scoreCard = NativeUi.card(this);
        LinearLayout scoreBody = NativeUi.column(this);
        scoreBody.setPadding(dp(18), dp(16), dp(18), dp(16));
        LinearLayout scoreRow = NativeUi.row(this);
        LinearLayout scoreTexts = NativeUi.column(this);
        scoreTexts.addView(NativeUi.text(this, "综合健康分", 15,
                NativeUi.color(this, R.color.care_ink), true));
        generatedAt = NativeUi.text(this, "正在计算…", 9, NativeUi.color(this, R.color.care_muted), false);
        scoreTexts.addView(generatedAt);
        scoreSummary = NativeUi.body(this, getString(R.string.analysis_health_status, 5));
        LinearLayout.LayoutParams summaryLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        summaryLp.topMargin = dp(6);
        scoreTexts.addView(scoreSummary, summaryLp);
        scoreRow.addView(scoreTexts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        LinearLayout scoreRight = NativeUi.column(this);
        scoreValue = NativeUi.text(this, "--", 40, NativeUi.color(this, R.color.care_purple_deep), true);
        scoreLabel = NativeUi.text(this, "", 10, NativeUi.color(this, R.color.care_sub), false);
        scoreRight.addView(scoreValue);
        scoreRight.addView(scoreLabel);
        scoreRow.addView(scoreRight);
        scoreBody.addView(scoreRow);
        scoreExplainBox = NativeUi.column(this);
        scoreBody.addView(scoreExplainBox);
        staleHint = NativeUi.text(this, "", 9, NativeUi.color(this, R.color.care_muted), false);
        staleHint.setPadding(0, dp(4), 0, 0);
        scoreBody.addView(staleHint);
        scoreCard.addView(scoreBody);
        root.addView(scoreCard, cardLp());

        root.addView(sectionCard("需要重点关注", riskBox = NativeUi.column(this)), cardLp());
        root.addView(sectionCard("维度评分", dimensionBox = NativeUi.column(this)), cardLp());
        root.addView(sectionCard("AI 深度解析", aiBox = NativeUi.column(this)), cardLp());
        root.addView(sectionCard("康养陪伴方式", careModeBox = NativeUi.column(this)), cardLp());

        MaterialButton briefButton = NativeUi.ghostButton(this, "精简读要（结论 / 依据 / 行动）");
        briefButton.setOnClickListener(v -> showBriefSheet());
        LinearLayout.LayoutParams briefLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        briefLp.topMargin = dp(8);
        root.addView(briefButton, briefLp);

        LinearLayout metricsHolder = sectionCard("指标速览", metricsBox = NativeUi.column(this));
        freshness = NativeUi.text(this, "可穿戴数据：读取中…", 9, NativeUi.color(this, R.color.care_muted), false);
        LinearLayout.LayoutParams freshLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        freshLp.topMargin = dp(6);
        metricsHolder.addView(freshness, freshLp);
        root.addView(metricsHolder, cardLp());

        root.addView(sectionCard("档案短板与补全", weaknessBox = NativeUi.column(this)), cardLp());

        TextView disclaimer = NativeUi.text(this,
                "本页由档案、体检记录与可穿戴数据自动分析生成，仅用于日常康养参考，不构成医疗诊断，不替代医生判断。", 9, NativeUi.color(this, R.color.care_muted), false);
        LinearLayout.LayoutParams disclaimerLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        disclaimerLp.topMargin = dp(14);
        root.addView(disclaimer, disclaimerLp);

        NestedScrollView scroll = NativeUi.scroll(this, root);
        setContentView(scroll);
        pendingOpenBrief = getIntent() != null
                && getIntent().getBooleanExtra(EXTRA_OPEN_BRIEF, false);
        memberId = new SessionStore(this).memberId();
        if (memberId == null) memberId = "";
        loadAll();
    }

    /** 返回 holder（卡片 + 可在卡片下方追加内容的外层容器）。 */
    private LinearLayout sectionCard(String title, LinearLayout content) {
        com.google.android.material.card.MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(18), dp(16), dp(18), dp(16));
        body.addView(NativeUi.text(this, title, 14, NativeUi.color(this, R.color.care_ink), true));
        LinearLayout.LayoutParams contentLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        contentLp.topMargin = dp(8);
        body.addView(content, contentLp);
        card.addView(body);
        LinearLayout holder = NativeUi.column(this);
        holder.addView(card, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        return holder;
    }

    private void loadAll() {
        if (memberId.isEmpty()) {
            scoreSummary.setText("未登录或未选择成员，无法生成健康状态");
            return;
        }
        loadOverview();
        loadAi();
        loadWearables();
        loadCareMode();
    }

    /** 康养陪伴方式：后端按档案自动定位，可手动切换；标签由后端按 lang 返回。 */
    private void loadCareMode() {
        if (memberId.isEmpty() || careModeBox == null) return;
        String lang = new SessionStore(this).language();
        if (lang == null || lang.isEmpty()) lang = "zh-CN";
        new ApiClient(this).get("/api/v1/records/members/" + memberId
                        + "/care-mode?lang=" + android.net.Uri.encode(lang),
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        careModeState = data;
                        renderCareMode();
                    }

                    @Override public void onError(String message) {
                        // 旧后端/网络失败：保持卡片为空，不影响健康状态其它内容。
                    }
                });
    }

    private void renderCareMode() {
        if (careModeBox == null) return;
        careModeBox.removeAllViews();
        if (careModeState == null) return;
        String label = careModeState.optString("care_mode_label", "");
        if (!label.isEmpty()) {
            careModeBox.addView(NativeUi.body(this, label));
        }
        JSONArray options = careModeState.optJSONArray("options");
        String selected = "auto".equals(careModeState.optString("mode"))
                ? "auto" : careModeState.optString("care_mode");
        if (options != null) {
            for (int i = 0; i < options.length(); i++) {
                JSONObject option = options.optJSONObject(i);
                if (option == null) continue;
                final String mode = option.optString("mode", "auto");
                boolean active = mode.equals(selected);
                String text = (active ? "✓ " : "") + option.optString("label", mode);
                MaterialButton button = NativeUi.ghostButton(this, text);
                button.setOnClickListener(v -> updateCareMode(mode));
                LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                        ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                lp.topMargin = dp(6);
                careModeBox.addView(button, lp);
            }
        }
        JSONArray focus = careModeState.optJSONArray("focus");
        if (focus != null && focus.length() > 0) {
            String first = focus.optString(0, "");
            if (!first.isEmpty()) {
                TextView hint = NativeUi.text(this, first, 9, NativeUi.color(this, R.color.care_muted), false);
                LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                        ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                lp.topMargin = dp(6);
                careModeBox.addView(hint, lp);
            }
        }
    }

    private void updateCareMode(String mode) {
        if (memberId.isEmpty() || mode == null || mode.isEmpty()) return;
        String lang = new SessionStore(this).language();
        if (lang == null || lang.isEmpty()) lang = "zh-CN";
        JSONObject body = new JSONObject();
        try {
            body.put("mode", mode);
        } catch (org.json.JSONException ignored) {
            return;
        }
        new ApiClient(this).put("/api/v1/records/members/" + memberId
                        + "/care-mode?lang=" + android.net.Uri.encode(lang), body,
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        careModeState = data;
                        renderCareMode();
                        NativeUi.toast(HealthStatusActivity.this, "已保存");
                    }

                    @Override public void onError(String message) {
                        NativeUi.toast(HealthStatusActivity.this, message == null ? "保存失败" : message);
                    }
                });
    }

    private void loadOverview() {
        if (overviewProgress != null) overviewProgress.cancel();
        final String cacheKey = LastKnownStore.key("health_overview", memberId);
        JSONObject cached = LastKnownStore.get(this, cacheKey);
        // task-25：先渲染最近一次成功响应（含"显示最近记录 · 时间"），再后台刷新；失败保留旧数据。
        if (cached != null) {
            renderOverview(cached);
            if (staleHint != null) {
                staleHint.setText(getString(R.string.lk_cached_at,
                        WearableFreshness.format(LastKnownStore.savedAt(this, cacheKey))));
            }
            // 用户强制规则：健康概览按 2 小时时段预取；当前时段已有快照就直接展示，不重复分析。
            if (AiSlotCache.isCurrentSlot(this, memberId, AiSlotCache.KIND_HEALTH_OVERVIEW)) {
                if (staleHint != null) staleHint.setText("");
                Log.i("HealthStatus", "slot prefetch fresh, skip overview refresh");
                return;
            }
        }
        TextView target = cached != null && staleHint != null ? staleHint : scoreSummary;
        overviewProgress = AnalysisProgress.start(target, getString(cached != null
                ? R.string.lk_refreshing : R.string.lk_loading_health));
        new ApiClient(this).get("/api/v1/records/members/" + memberId + "/health-overview?refresh=true",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        if (overviewProgress != null) {
                            overviewProgress.succeed();
                            overviewProgress = null;
                        }
                        LastKnownStore.put(HealthStatusActivity.this, cacheKey, data);
                        AiSlotCache.markCurrent(HealthStatusActivity.this, memberId,
                                AiSlotCache.KIND_HEALTH_OVERVIEW);
                        renderOverview(data);
                        if (staleHint != null) staleHint.setText("");
                    }

                    @Override public void onError(String message) {
                        JSONObject keep = LastKnownStore.get(HealthStatusActivity.this, cacheKey);
                        if (overviewProgress != null) {
                            overviewProgress.fail(keep != null
                                    ? getString(R.string.lk_refresh_failed_keep)
                                    : getString(R.string.analysis_failed));
                            overviewProgress = null;
                        }
                        if (keep == null) scoreSummary.setText(getString(R.string.analysis_failed));
                    }
                });
    }

    private void renderOverview(JSONObject data) {
        int score = data.optInt("score", 0);
        // task-17：评分标签/颜色全部用后端 score_label + tone，前端不再自行判断"优秀/状态良好"。
        String rawLabel = data.optString("score_label", data.optString("label", ""));
        String label = ScoreLabels.label(this, rawLabel);
        String tone = data.optString("tone", "warn");
        int color = ScoreLabels.toneColor(this, tone);
        scoreValue.setText(String.valueOf(score));
        scoreValue.setTextColor(color);
        scoreLabel.setText(label);
        scoreLabel.setTextColor(color);
        scoreSummary.setText(DisplayText.clean(data.optString("summary", "暂无概览")));
        String gen = data.optString("generated_at", "");
        generatedAt.setText(gen.isEmpty() ? "基于当前档案生成" : "生成于 " + WearableFreshness.formatIso(gen));
        if (scoreExplainBox != null) ScoreExplanation.append(this, scoreExplainBox, data);

        dimensionBox.removeAllViews();
        JSONArray dims = data.optJSONArray("dimensions");
        if (dims != null) {
            for (int i = 0; i < dims.length(); i++) {
                JSONObject item = dims.optJSONObject(i);
                if (item == null) continue;
                // 2026-12-12（R9）：label/detail 是后端动态文本，先清洗再渲染（防 null/JSON 直出）。
                addDimensionRow(dimensionBox,
                        DisplayText.clean(item.optString("label", "维度")),
                        item.optInt("score", 0),
                        DisplayText.clean(item.optString("detail", "")));
            }
        }
        if (dimensionBox.getChildCount() == 0) dimensionBox.addView(mutedLine("暂无维度数据"));

        overviewAbnormal = data.optJSONArray("abnormal_items");
        renderRisk();

        weaknessBox.removeAllViews();
        JSONArray weaknesses = data.optJSONArray("weaknesses");
        if (weaknesses != null) {
            for (int i = 0; i < weaknesses.length(); i++) {
                String w = weaknesses.optString(i, "");
                if (!w.isEmpty()) weaknessBox.addView(bulletLine(w, false));
            }
        }
        JSONArray recs = data.optJSONArray("recommendations");
        if (recs != null && recs.length() > 0) {
            weaknessBox.addView(NativeUi.text(this, "建议优先做", 11,
                    NativeUi.color(this, R.color.care_ink), true));
            for (int i = 0; i < recs.length(); i++) {
                String r = recs.optString(i, "");
                if (!r.isEmpty()) weaknessBox.addView(bulletLine(r, true));
            }
        }
        if (weaknessBox.getChildCount() == 0) weaknessBox.addView(mutedLine("档案较完整，暂无短板提示。"));
    }

    private void renderRisk() {
        if (riskBox == null) return;
        riskBox.removeAllViews();
        int riskCount = 0;
        if (overviewAbnormal != null) {
            for (int i = 0; i < overviewAbnormal.length(); i++) {
                JSONObject item = overviewAbnormal.optJSONObject(i);
                if (item == null) continue;
                String name = item.optString("name", "体检异常");
                String value = item.optString("value_text", "");
                if (value.isEmpty()) {
                    double v = item.optDouble("value_num", Double.NaN);
                    if (!Double.isNaN(v)) value = String.valueOf(v);
                }
                String unit = item.optString("unit", "");
                riskBox.addView(riskRow(name, value + (unit.isEmpty() ? "" : " " + unit),
                        item.optString("flag", "异常"), null));
                riskCount++;
            }
        }
        for (AnomalyNotifier.Anomaly a : wearableAnomalies) {
            riskBox.addView(riskRow(a.label, a.valueText, a.level, a.metric));
            riskCount++;
        }
        if (riskCount == 0) riskBox.addView(mutedLine("暂无异常指标，继续保持日常记录。"));
    }

    private void loadAi() {
        String lang = new SessionStore(this).language();
        if (lang == null || lang.isEmpty()) lang = "zh-CN";
        final String aiKind = AiSlotCache.healthOverviewAiKind(lang);
        final String cacheKey = LastKnownStore.key("health_overview_ai", memberId, lang);
        JSONObject cached = LastKnownStore.get(this, cacheKey);
        if (cached != null) {
            renderAi(cached);
            // 用户强制规则：AI 解读按 2 小时时段预取；当前时段已有快照就直接展示，不重复分析。
            if (AiSlotCache.isCurrentSlot(this, memberId, aiKind)) {
                Log.i("HealthStatus", "slot prefetch fresh, skip ai refresh");
                return;
            }
        }
        TextView aiLoading = null;
        if (cached == null) {
            aiLoading = mutedLine("");
            aiBox.addView(aiLoading);
            if (aiProgress != null) aiProgress.cancel();
            aiProgress = AnalysisProgress.start(aiLoading, getString(R.string.analysis_ai_overview));
        }
        new ApiClient(this).get("/api/v1/records/members/" + memberId
                        + "/health-overview/ai?lang=" + lang,
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        if (aiProgress != null) {
                            aiProgress.succeed();
                            aiProgress = null;
                        }
                        LastKnownStore.put(HealthStatusActivity.this, cacheKey, data);
                        AiSlotCache.markCurrent(HealthStatusActivity.this, memberId, aiKind);
                        renderAi(data);
                    }

                    @Override public void onError(String message) {
                        if (TokenGate.isTokenRequired(message)) {
                            if (aiProgress != null) {
                                aiProgress.fail(getString(R.string.token_required_title));
                                aiProgress = null;
                            }
                            TokenGate.show(HealthStatusActivity.this, message,
                                    HealthStatusActivity.this::loadAi);
                            return;
                        }
                        if (aiProgress != null) {
                            aiProgress.fail(getString(R.string.analysis_failed));
                            aiProgress = null;
                        }
                        if (cached == null) {
                            aiBox.removeAllViews();
                            aiBox.addView(mutedLine(getString(R.string.analysis_failed)));
                        }
                    }
                });
    }

    private void renderAi(JSONObject data) {
        lastAi = data;
        aiBox.removeAllViews();
        boolean available = data.optBoolean("available", true);
        boolean fallback = data.optBoolean("fallback", false);
        if (!available) {
            aiBox.addView(mutedLine("AI 综合解读暂不可用：" + data.optString("error", "未配置")));
            return;
        }
        String overall = data.optString("overall", "");
        String bodyQuality = data.optString("body_quality", "");
        String situation = data.optString("situation", "");
        addAiBlock("总体评价", overall);
        addAiBlock("身体状态", bodyQuality);
        addAiBlock("目前情况", situation);
        addAiList("关键发现", data.optJSONArray("key_findings"), false);
        addAiList("行动建议", data.optJSONArray("suggestions"), false);
        addAiList("需要关注", data.optJSONArray("watch_items"), true);
        if (aiBox.getChildCount() == 0) aiBox.addView(mutedLine("暂无 AI 解析内容"));

        StringBuilder archive = new StringBuilder();
        if (!overall.isEmpty()) archive.append("总体评价：").append(overall).append("\n");
        if (!bodyQuality.isEmpty()) archive.append("身体状态：").append(bodyQuality).append("\n");
        if (!situation.isEmpty()) archive.append("目前情况：").append(situation).append("\n");
        JSONArray findings = data.optJSONArray("key_findings");
        if (findings != null) for (int i = 0; i < findings.length(); i++)
            archive.append("· ").append(findings.optString(i)).append("\n");
        JSONArray suggestions = data.optJSONArray("suggestions");
        if (suggestions != null) for (int i = 0; i < suggestions.length(); i++)
            archive.append("建议：").append(suggestions.optString(i)).append("\n");
        if (fallback) archive.append("（AI 服务暂不可用，以上为规则概览）\n");
        HealthArchiveAuto.save(this, "health_overview", "健康状态综合解读", archive.toString(),
                null, "health_overview");
        if (pendingOpenBrief) {
            pendingOpenBrief = false;
            aiBox.postDelayed(this::showBriefSheet, 300);
        }
        String model = data.optString("model", "");
        if (!model.isEmpty()) {
            TextView meta = NativeUi.text(this, "解析模型：" + model + (fallback ? "（规则兜底）" : ""), 9, NativeUi.color(this, R.color.care_muted), false);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = dp(8);
            aiBox.addView(meta, lp);
        }
    }

    private void addAiBlock(String title, String text) {
        if (text == null || text.trim().isEmpty()) return;
        TextView heading = NativeUi.text(this, title, 11,
                NativeUi.color(this, R.color.care_purple_deep), true);
        LinearLayout.LayoutParams headingLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        headingLp.topMargin = dp(6);
        aiBox.addView(heading, headingLp);
        aiBox.addView(NativeUi.body(this, text.trim()));
    }

    private void addAiList(String title, JSONArray items, boolean orange) {
        if (items == null || items.length() == 0) return;
        TextView heading = NativeUi.text(this, title, 11,
                NativeUi.color(this, orange ? R.color.care_hermes_orange : R.color.care_purple_deep), true);
        LinearLayout.LayoutParams headingLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        headingLp.topMargin = dp(6);
        aiBox.addView(heading, headingLp);
        for (int i = 0; i < items.length(); i++) {
            String item = items.optString(i, "");
            if (!item.isEmpty()) aiBox.addView(bulletLine(item, orange));
        }
    }

    private void loadWearables() {
        new ApiClient(this).get("/api/v1/members/" + memberId + "/wearables/summary?days=1",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        wearableAnomalies.clear();
                        wearableAnomalies.addAll(AnomalyNotifier.fromSummary(data));
                        freshness.setText("可穿戴数据：" + WearableFreshness.updatedLabel(
                                HealthStatusActivity.this, data)
                                + (WearableProfiles.isBandDevice(HealthStatusActivity.this)
                                ? " · 手环心率/血氧为实时点测" : " · 光电估算，血压/血氧/HRV 仅作趋势参考"));
                        renderWearableMetrics(data);
                        renderRisk();
                    }

                    @Override public void onError(String message) {
                        freshness.setText("可穿戴数据：未同步");
                        metricsBox.addView(mutedLine("暂无指标数据，请先在「我的 → 智能穿戴设备」同步。"));
                    }
                });
    }

    private void renderWearableMetrics(JSONObject data) {
        metricsBox.removeAllViews();
        JSONObject types = data.optJSONObject("types");
        if (types == null) {
            metricsBox.addView(mutedLine("暂无指标数据"));
            return;
        }
        boolean band = WearableProfiles.isBandDevice(this);
        boolean capsBp = WearableProfiles.supports(this, "blood_pressure");
        boolean capsHrv = WearableProfiles.supports(this, "hrv");
        boolean capsStress = WearableProfiles.supports(this, "stress");
        boolean capsTemp = WearableProfiles.supports(this, "temperature");
        addMetricRow(types, "heart_rate", "心率", "bpm", 0);
        if (capsBp) addBpRow(data);
        addMetricRow(types, "spo2", "血氧", "%", 0);
        if (capsHrv) addMetricRow(types, "hrv", "HRV", "ms", 0);
        if (capsStress) addMetricRow(types, "stress", "压力", "分", 0);
        if (capsTemp) addMetricRow(types, "temperature", "体温", "℃", 1);
        // 睡眠：手环绑定前的睡眠是设备里遗留的旧数据，不展示。
        boolean showSleep = true;
        JSONObject sleepItem = types.optJSONObject("sleep");
        if (band && sleepItem != null) {
            long boundAt = new RingDeviceStore(getApplicationContext()).boundAt();
            long sleepAt = parseServerUtcMs(sleepItem.optString("latest_at", ""));
            if (boundAt > 0 && sleepAt > 0 && sleepAt < boundAt) showSleep = false;
        }
        if (showSleep) addMetricRow(types, "sleep", "睡眠", "h", 1);
        double steps;
        if (band) {
            RingDeviceStore store = new RingDeviceStore(getApplicationContext());
            boolean today = java.time.LocalDate.now().toString().equals(store.dayTotalDate());
            steps = today && store.dayStepsTotal() >= 0 ? store.dayStepsTotal() : valueOf(types, "steps");
        } else {
            steps = valueOf(types, "steps");
        }
        if (steps > 0) {
            metricsBox.addView(metricRow("步数", String.format(Locale.CHINA, "%,.0f 步", steps), null, false));
        }
        if (metricsBox.getChildCount() == 0) metricsBox.addView(mutedLine("暂无指标数据"));
    }

    private static long parseServerUtcMs(String raw) {
        if (raw == null || raw.trim().isEmpty()) return 0;
        String value = raw.trim();
        try {
            return java.time.OffsetDateTime.parse(value).toInstant().toEpochMilli();
        } catch (Throwable ignored) {
        }
        try {
            return java.time.LocalDateTime.parse(value)
                    .toInstant(java.time.ZoneOffset.UTC).toEpochMilli();
        } catch (Throwable ignored) {
        }
        return 0;
    }

    private void addMetricRow(JSONObject types, String type, String label, String unit, int decimals) {
        JSONObject item = types.optJSONObject(type);
        if (item == null) return;
        double value = item.optDouble("value", item.optDouble("latest", 0));
        if (value == 0) return;
        String valueText = decimals <= 0
                ? String.format(Locale.CHINA, "%.0f %s", value, unit)
                : String.format(Locale.CHINA, "%.1f %s", value, unit);
        boolean abnormal = AnomalyNotifier.isAbnormalDisplay(type, valueText);
        metricsBox.addView(metricRow(label, valueText, type, abnormal));
    }

    private void addBpRow(JSONObject data) {
        JSONObject bp = data.optJSONObject("blood_pressure_latest");
        String text = "";
        if (bp != null) {
            text = bp.optString("value_text", "");
            if (text.isEmpty()) {
                int sys = bp.optInt("systolic", 0);
                int dia = bp.optInt("diastolic", 0);
                if (sys > 0) text = sys + "/" + dia;
            }
        }
        if (text.isEmpty()) {
            JSONObject types = data.optJSONObject("types");
            if (types != null) {
                JSONObject item = types.optJSONObject("blood_pressure");
                if (item != null) text = item.optString("value_text", "");
            }
        }
        if (!text.isEmpty()) {
            text = BpDisplay.calibrated(this, text);
            boolean abnormal = AnomalyNotifier.isAbnormalDisplay("blood_pressure", text);
            metricsBox.addView(metricRow("血压", text + " mmHg", "blood_pressure", abnormal));
        }
    }

    private double valueOf(JSONObject types, String type) {
        JSONObject item = types.optJSONObject(type);
        if (item == null) return 0;
        return item.optDouble("value", item.optDouble("latest", 0));
    }

    private LinearLayout metricRow(String label, String value, String metricKey, boolean abnormal) {
        LinearLayout row = NativeUi.row(this);
        row.setPadding(0, dp(7), 0, dp(7));
        row.addView(NativeUi.text(this, label, 11, NativeUi.color(this, R.color.care_sub), false),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        row.addView(NativeUi.text(this, value, 13,
                NativeUi.color(this, abnormal ? R.color.care_hermes_orange : R.color.care_ink), true));
        if (metricKey != null && !metricKey.isEmpty()) {
            row.setClickable(true);
            row.setOnClickListener(v -> {
                Intent intent = new Intent(this, MetricDetailActivity.class);
                intent.putExtra(MetricDetailActivity.EXTRA_METRIC, metricKey);
                startActivity(intent);
            });
        }
        return row;
    }

    private LinearLayout riskRow(String label, String value, String level, String metricKey) {
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.VERTICAL);
        row.setPadding(0, dp(6), 0, dp(6));
        // task-14：风险等级用分级配色徽标（高=深红、中=橙、低=灰绿），不再统一橙色。
        String grade = RiskStyle.fromLevelText(level);
        LinearLayout line = NativeUi.row(this);
        line.setGravity(android.view.Gravity.CENTER_VERTICAL);
        line.addView(NativeUi.text(this, label, 11, NativeUi.color(this, R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        line.addView(NativeUi.text(this, value, 12, RiskStyle.textColor(this, grade), true));
        row.addView(line);
        if (level != null && !level.isEmpty()) {
            LinearLayout.LayoutParams badgeLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            badgeLp.topMargin = dp(4);
            row.addView(RiskStyle.badge(this, level, grade), badgeLp);
        }
        if (metricKey != null && !metricKey.isEmpty()) {
            row.setClickable(true);
            row.setOnClickListener(v -> {
                Intent intent = new Intent(this, MetricDetailActivity.class);
                intent.putExtra(MetricDetailActivity.EXTRA_METRIC, metricKey);
                startActivity(intent);
            });
        }
        return row;
    }

    private TextView bulletLine(String text, boolean orange) {
        TextView view = NativeUi.body(this, "· " + text);
        if (orange) view.setTextColor(NativeUi.color(this, R.color.care_hermes_orange));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(3);
        view.setLayoutParams(lp);
        return view;
    }

    private TextView mutedLine(String text) {
        return NativeUi.body(this, text);
    }

    private void addDimensionRow(LinearLayout parent, String label, int score, String detail) {
        LinearLayout block = new LinearLayout(this);
        block.setOrientation(LinearLayout.VERTICAL);
        LinearLayout.LayoutParams blockLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        blockLp.topMargin = dp(7);
        LinearLayout line = NativeUi.row(this);
        line.addView(NativeUi.text(this, label, 11, NativeUi.color(this, R.color.care_ink), false),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        int color = score >= 80 ? NativeUi.color(this, R.color.care_green)
                : score >= 55 ? NativeUi.color(this, R.color.care_hermes_orange)
                : NativeUi.color(this, R.color.care_warning);
        line.addView(NativeUi.text(this, score + "/100", 11, color, true));
        block.addView(line);
        ProgressBar bar = new ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal);
        bar.setMax(100);
        bar.setProgress(Math.max(0, Math.min(100, score)));
        bar.setProgressTintList(ColorStateList.valueOf(color));
        LinearLayout.LayoutParams barLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(4));
        barLp.topMargin = dp(4);
        block.addView(bar, barLp);
        if (detail != null && !detail.trim().isEmpty()) {
            block.addView(NativeUi.text(this, detail, 9, NativeUi.color(this, R.color.care_muted), false));
        }
        parent.addView(block, blockLp);
    }

    /** 精简读要：固定 3 段（结论 / 依据 / 行动），底部 Sheet 展示。 */
    private void showBriefSheet() {
        HealthBriefSheet.show(this);
    }

    private int safeScore() {
        try {
            return Integer.parseInt(scoreValue.getText().toString().trim());
        } catch (Exception e) {
            return 0;
        }
    }

    private String scoreLabelText() {
        CharSequence label = scoreLabel.getText();
        return label == null || label.length() == 0
                ? getString(R.string.fb_score_attention) : label.toString();
    }

    private void addBriefSection(LinearLayout parent, String title, String text, boolean orange) {
        TextView heading = NativeUi.text(this, title, 13,
                NativeUi.color(this, orange ? R.color.care_hermes_orange : R.color.care_purple_deep), true);
        LinearLayout.LayoutParams headingLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        headingLp.topMargin = dp(12);
        parent.addView(heading, headingLp);
        TextView body = NativeUi.body(this, text == null ? "—" : text);
        if (orange) body.setTextColor(NativeUi.color(this, R.color.care_ink));
        parent.addView(body);
    }

    private LinearLayout.LayoutParams cardLp() {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        return lp;
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }

    @Override
    protected void onStart() {
        super.onStart();
        // task-30：智能穿戴设备/手环同步成功后立即刷新评分与指标速览（后端 refresh=true 绕过缓存）。
        ringSyncReceiver = new BroadcastReceiver() {
            @Override public void onReceive(Context context, Intent intent) {
                loadOverview();
                loadWearables();
            }
        };
        ContextCompat.registerReceiver(this, ringSyncReceiver,
                new IntentFilter(RingAutoSync.ACTION_RING_SYNCED), ContextCompat.RECEIVER_NOT_EXPORTED);
        // 2026-12-12：与其他页面共用同一个刷新总线（含手动同步/后台同步/页面返回）。
        refreshBusReceiver = new BroadcastReceiver() {
            @Override public void onReceive(Context context, Intent intent) {
                if (WearableRefreshBus.shouldSkip(lastBusRefreshAt)) return;
                lastBusRefreshAt = System.currentTimeMillis();
                loadOverview();
                loadWearables();
            }
        };
        ContextCompat.registerReceiver(this, refreshBusReceiver,
                new IntentFilter(WearableRefreshBus.ACTION_WEARABLE_DATA),
                ContextCompat.RECEIVER_NOT_EXPORTED);
    }

    @Override
    protected void onStop() {
        if (ringSyncReceiver != null) {
            try {
                unregisterReceiver(ringSyncReceiver);
            } catch (Throwable ignored) {
            }
            ringSyncReceiver = null;
        }
        if (refreshBusReceiver != null) {
            try {
                unregisterReceiver(refreshBusReceiver);
            } catch (Throwable ignored) {
            }
            refreshBusReceiver = null;
        }
        super.onStop();
    }

    @Override
    protected void onResume() {
        super.onResume();
        // 回到页面：数据过期（>5 分钟或断连）就重新取数，不再等下一次广播。
        if (lastBusRefreshAt <= 0 || WearableRefreshBus.needsRefresh(this, lastBusRefreshAt)) {
            loadWearables();
        }
    }

    @Override
    protected void onDestroy() {
        if (overviewProgress != null) {
            overviewProgress.cancel();
            overviewProgress = null;
        }
        if (aiProgress != null) {
            aiProgress.cancel();
            aiProgress = null;
        }
        super.onDestroy();
    }
}
