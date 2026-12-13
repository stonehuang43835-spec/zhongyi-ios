package com.lingdong.kangyang.voice;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.core.content.ContextCompat;

import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * 健康分析：把海报四块内容落到一页——综合评分 + 六维雷达、身体信号 + AI 解读、
 * 中医体质 + 五脏六腑、个性化养生方案。
 *
 * <p>数据口径：YC121 可穿戴（心率/血氧/体温/睡眠/步数）+ 档案 + 检查概览 + AI 解读。
 * YC121 该固件 HRV/压力不支持，页面不会伪造这两项；雷达用睡眠/活动/血氧/体温/心率/恢复，
 * 缺失维度标注“待补”。体质/脏腑为中医健康参考，不构成诊断。</p>
 */
public class HealthAnalysisActivity extends BaseActivity {
    private static final String[] RADAR_LABELS = {"睡眠", "活动", "血氧", "体温", "心率", "恢复"};
    private static final String[] ORGAN_LABELS = {"肝", "心", "脾", "肺", "肾", "胆"};
    private static final String[] CONSTITUTIONS = {
            "平和质", "气虚质", "阳虚质", "阴虚质", "痰湿质", "湿热质", "血瘀质", "气郁质", "特禀质"
    };

    private String memberId = "";
    private String lang = "zh-CN";
    private HealthContext ctx = HealthContext.empty();
    private JSONObject summary;
    private JSONObject metrics;
    private JSONObject overview;

    private TextView scoreValue;
    private TextView scoreLabel;
    private TextView scoreSummary;
    private TextView scoreAdequacy;
    private RadarChartView radarChart;
    private LinearLayout radarLegend;
    private LinearLayout signalBox;
    private LinearLayout aiBox;
    private LinearLayout constitutionChips;
    private TextView constitutionText;
    private LinearLayout constitutionBars;
    private LinearLayout constitutionInsight;
    private RadarChartView organChart;
    private LinearLayout organLegend;
    private LinearLayout insightBox;
    private JSONObject tongueItem;
    private LinearLayout dailyBox;
    private JSONArray dailyReports = new JSONArray();
    private com.google.android.material.button.MaterialButton constitutionButton;
    private int[] scaleScores;
    private LinearLayout regimenBox;
    private TextView regimenBasis;
    private boolean firstResume = true;
    /** 统一刷新总线接收器（2026-12-12，与首页同一机制）。 */
    private BroadcastReceiver refreshBusReceiver;
    private long lastBusRefreshAt;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        memberId = new SessionStore(this).memberId();
        if (memberId == null) memberId = "";
        lang = new SessionStore(this).language();
        if (lang == null || lang.isEmpty()) lang = "zh-CN";
        scaleScores = ConstitutionStore.scores(this, memberId);

        LinearLayout page = NativeUi.column(this);
        page.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        page.addView(buildHeader());

        LinearLayout content = NativeUi.column(this);
        content.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 4),
                NativeUi.dp(this, 18), NativeUi.dp(this, 30));
        page.addView(NativeUi.scroll(this, content), new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));
        setContentView(page);

        buildScore(content);
        buildRadar(content);
        buildSignals(content);
        buildProfileInsights(content);
        buildAi(content);
        buildDailyEvidence(content);
        buildConstitution(content);
        buildRegimen(content);
        addDisclaimer(content);
        loadAll();
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (firstResume) {
            firstResume = false;
        }
        // 2026-12-12：体质分析同样与首页共用同一刷新机制——穿戴数据变了就重算，
        // 不再只在「从测体质返回」时才刷新（旧实现导致首页步数/睡眠更新后这里仍是旧值）。
        scaleScores = ConstitutionStore.scores(this, memberId);
        renderConstitution();
        loadContext();
        loadAi();
        loadTongue();
        loadDailyReports();
        if (lastBusRefreshAt <= 0 || WearableRefreshBus.needsRefresh(this, lastBusRefreshAt)) {
            loadWearables();
        }
    }

    @Override
    protected void onStart() {
        super.onStart();
        refreshBusReceiver = new BroadcastReceiver() {
            @Override public void onReceive(Context context, Intent intent) {
                if (WearableRefreshBus.shouldSkip(lastBusRefreshAt)) return;
                lastBusRefreshAt = System.currentTimeMillis();
                loadWearables();
                loadOverview();
            }
        };
        ContextCompat.registerReceiver(this, refreshBusReceiver,
                new IntentFilter(WearableRefreshBus.ACTION_WEARABLE_DATA),
                ContextCompat.RECEIVER_NOT_EXPORTED);
    }

    @Override
    protected void onStop() {
        if (refreshBusReceiver != null) {
            try { unregisterReceiver(refreshBusReceiver); } catch (Throwable ignored) { }
            refreshBusReceiver = null;
        }
        super.onStop();
    }

    private LinearLayout buildHeader() {
        LinearLayout header = NativeUi.row(this);
        header.setGravity(Gravity.CENTER_VERTICAL);
        header.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 14),
                NativeUi.dp(this, 18), NativeUi.dp(this, 6));

        FrameLayout back = new FrameLayout(this);
        back.setBackground(NativeUi.rounded(this,
                NativeUi.color(this, R.color.care_surface), 21));
        back.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(NativeUi.dp(this, 20),
                        NativeUi.dp(this, 20), Gravity.CENTER));
        back.setContentDescription(UiTranslator.tr(this, "返回"));
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(
                NativeUi.dp(this, 42), NativeUi.dp(this, 42)));

        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(NativeUi.dp(this, 12), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "CONSTITUTION ANALYSIS"));
        titles.addView(NativeUi.title(this, "体质分析"));
        header.addView(titles, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        return header;
    }

    // ------------------------------------------------------------------
    // 页面骨架
    // ------------------------------------------------------------------
    private LinearLayout addSection(LinearLayout parent, String title, String subtitle) {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 16),
                NativeUi.dp(this, 18), NativeUi.dp(this, 16));
        body.addView(NativeUi.text(this, title, 15,
                NativeUi.color(this, R.color.care_ink), true));
        if (subtitle != null && !subtitle.isEmpty()) {
            TextView sub = NativeUi.text(this, subtitle, 9,
                    NativeUi.color(this, R.color.care_muted), false);
            sub.setPadding(0, NativeUi.dp(this, 3), 0, NativeUi.dp(this, 6));
            body.addView(sub);
        }
        card.addView(body);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = NativeUi.dp(this, 12);
        parent.addView(card, lp);
        return body;
    }

    private void buildScore(LinearLayout content) {
        LinearLayout body = addSection(content, "综合健康评分", "结合档案、检查报告与可穿戴设备数据");
        LinearLayout row = NativeUi.row(this);
        row.setGravity(Gravity.CENTER_VERTICAL);
        scoreValue = NativeUi.text(this, "--", 42,
                NativeUi.color(this, R.color.care_purple_deep), true);
        LinearLayout texts = NativeUi.column(this);
        texts.setPadding(NativeUi.dp(this, 16), 0, 0, 0);
        scoreLabel = NativeUi.text(this, "读取中…", 14,
                NativeUi.color(this, R.color.care_ink), true);
        TextView hint = NativeUi.text(this, "档案 + 检查 + 穿戴联合评估", 9,
                NativeUi.color(this, R.color.care_muted), false);
        texts.addView(scoreLabel);
        texts.addView(hint);
        row.addView(scoreValue);
        row.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        body.addView(row);

        scoreSummary = NativeUi.text(this, "", 10,
                NativeUi.color(this, R.color.care_ink), false);
        scoreSummary.setLineSpacing(NativeUi.dp(this, 4), 1f);
        scoreSummary.setPadding(0, NativeUi.dp(this, 8), 0, 0);
        body.addView(scoreSummary);

        scoreAdequacy = NativeUi.text(this, "", 9, NativeUi.color(this, R.color.care_muted), false);
        scoreAdequacy.setPadding(0, NativeUi.dp(this, 6), 0, 0);
        body.addView(scoreAdequacy);
    }

    private void buildRadar(LinearLayout content) {
        LinearLayout body = addSection(content, "六维健康雷达",
                "睡眠 / 活动 / 血氧 / 体温 / 心率 / 恢复；无数据维度标「待补」");
        radarChart = new RadarChartView(this);
        body.addView(radarChart, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, NativeUi.dp(this, 250)));
        radarLegend = NativeUi.column(this);
        body.addView(radarLegend);
    }

    private void buildSignals(LinearLayout content) {
        signalBox = addSection(content, "身体信号", "来自可穿戴设备最近一次同步");
    }

    private void buildAi(LinearLayout content) {
        aiBox = addSection(content, "AI 深度解读", "结合健康档案与可穿戴数据生成");
    }

    private void buildProfileInsights(LinearLayout content) {
        LinearLayout body = addSection(content, "结合你的档案",
                "慢病 / 用药 / 生活方式 × 当前穿戴数据");
        insightBox = NativeUi.column(this);
        body.addView(insightBox);
    }

    /** 每日健康数据：最近 7 天症状/睡眠/情绪/饮食，作为体质的第二佐证。 */
    private void buildDailyEvidence(LinearLayout content) {
        LinearLayout body = addSection(content, "每日健康数据（体质佐证）",
                "最近 7 天上报的症状 / 睡眠感受 / 情绪 / 饮食");
        dailyBox = NativeUi.column(this);
        body.addView(dailyBox);
    }

    private void loadDailyReports() {
        if (memberId.isEmpty() || dailyBox == null) return;
        new ApiClient(this).get("/api/v1/records/members/" + memberId
                + "/daily-reports?limit=7", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONArray items = data == null ? null : data.optJSONArray("items");
                if (items == null && data != null) items = data.optJSONArray("reports");
                dailyReports = items == null ? new JSONArray() : items;
                renderDailyEvidence();
                renderConstitution();
                renderRegimen();
            }

            @Override public void onError(String message) {
                if (dailyReports == null) dailyReports = new JSONArray();
                renderDailyEvidence();
                renderConstitution();
            }
        });
    }

    private void renderDailyEvidence() {
        if (dailyBox == null) return;
        dailyBox.removeAllViews();
        if (dailyReports == null || dailyReports.length() == 0) {
            TextView empty = NativeUi.text(this,
                    "最近 7 天暂无每日上报。每天记录症状、睡眠感受和情绪，体质判断会更贴近你当前状态。",
                    10, NativeUi.color(this, R.color.care_sub), false);
            empty.setLineSpacing(NativeUi.dp(this, 3), 1f);
            dailyBox.addView(empty);
            com.google.android.material.button.MaterialButton report =
                    NativeUi.ghostButton(this, "去上报今天的情况");
            report.setOnClickListener(v -> startActivity(
                    new Intent(this, DailyReportActivity.class)));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = NativeUi.dp(this, 8);
            dailyBox.addView(report, lp);
            return;
        }
        JSONObject latest = dailyReports.optJSONObject(0);
        String date = latest == null ? "" : DisplayText.clean(latest.optString("report_date",
                latest.optString("date", "")));
        String symptoms = latest == null ? "" : symptomText(latest);
        String sleep = latest == null ? "" : DisplayText.clean(latest.optString("sleep_feel", ""));
        String mood = latest == null ? "" : DisplayText.clean(latest.optString("mood", ""));
        String notes = latest == null ? "" : DisplayText.clean(latest.optString("notes", ""));
        StringBuilder text = new StringBuilder();
        text.append("最近上报：").append(date.isEmpty() ? "最近一次" : date);
        if (!symptoms.isEmpty()) text.append(" · 症状：").append(briefText(symptoms, 60));
        if (!sleep.isEmpty()) text.append(" · 睡眠：").append(briefText(sleep, 40));
        if (!mood.isEmpty()) text.append(" · 情绪：").append(briefText(mood, 30));
        if (!notes.isEmpty()) text.append(" · 备注：").append(briefText(notes, 50));
        TextView line = NativeUi.text(this, text.toString(), 10,
                NativeUi.color(this, R.color.care_ink), false);
        line.setLineSpacing(NativeUi.dp(this, 3), 1f);
        dailyBox.addView(line);
        TextView count = NativeUi.text(this, "近 7 天共 " + dailyReports.length() + " 天有记录。",
                9, NativeUi.color(this, R.color.care_muted), false);
        count.setPadding(0, NativeUi.dp(this, 5), 0, 0);
        dailyBox.addView(count);
        com.google.android.material.button.MaterialButton more =
                NativeUi.ghostButton(this, "补充/修改今天的情况");
        more.setOnClickListener(v -> startActivity(
                new Intent(this, DailyReportActivity.class)));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(this, 8);
        dailyBox.addView(more, lp);
    }

    private String symptomText(JSONObject report) {
        if (report == null) return "";
        JSONArray symptoms = report.optJSONArray("symptoms");
        if (symptoms == null) return "";
        List<String> names = new ArrayList<>();
        for (int i = 0; i < symptoms.length(); i++) {
            Object item = symptoms.opt(i);
            String name = "";
            if (item instanceof JSONObject) {
                name = ((JSONObject) item).optString("name", "");
            } else if (item != null) {
                name = String.valueOf(item);
            }
            name = DisplayText.clean(name);
            if (!name.isEmpty()) names.add(name);
        }
        return join(names, "、");
    }

    private String dailyText() {
        if (dailyReports == null) return "";
        StringBuilder text = new StringBuilder();
        for (int i = 0; i < dailyReports.length(); i++) {
            JSONObject report = dailyReports.optJSONObject(i);
            if (report == null) continue;
            text.append(symptomText(report)).append(' ');
            text.append(DisplayText.clean(report.optString("sleep_feel", ""))).append(' ');
            text.append(DisplayText.clean(report.optString("mood", ""))).append(' ');
            text.append(DisplayText.clean(report.optString("notes", ""))).append(' ');
            JSONArray wellness = report.optJSONArray("wellness");
            if (wellness != null) {
                for (int j = 0; j < wellness.length(); j++) {
                    text.append(DisplayText.clean(wellness.optString(j, ""))).append(' ');
                }
            }
            JSONObject meals = report.optJSONObject("meals");
            if (meals != null) {
                java.util.Iterator<String> keys = meals.keys();
                while (keys.hasNext()) {
                    String key = keys.next();
                    if ("tags".equals(key)) continue;
                    text.append(DisplayText.clean(meals.optString(key, ""))).append(' ');
                }
            }
        }
        return text.toString();
    }

    /** 每日上报关键词 → 体质分数（第二佐证，权重低于舌象）。 */
    private int[] computeDailyScores() {
        int[] scores = new int[CONSTITUTIONS.length];
        String text = dailyText();
        if (text.isEmpty()) return scores;
        if (containsAny(text, "腹胀", "便溏", "腹泻", "食欲差", "乏力", "气短", "没胃口")) {
            scores[1] += 40;
            scores[4] += 30;
        }
        if (containsAny(text, "怕冷", "手脚凉", "畏寒", "受凉")) scores[2] += 45;
        if (containsAny(text, "口干", "盗汗", "失眠", "多梦", "心烦", "燥热")) {
            scores[3] += 30;
            scores[7] += 20;
        }
        if (containsAny(text, "口苦", "长痘", "大便黏", "小便黄", "口臭")) scores[5] += 40;
        if (containsAny(text, "情绪低落", "焦虑", "胸闷", "叹气", "郁闷", "心烦")) scores[7] += 45;
        if (containsAny(text, "过敏", "喷嚏", "皮疹", "荨麻疹")) scores[8] += 45;
        if (containsAny(text, "刺痛", "瘀", "固定痛")) scores[6] += 40;
        if (containsAny(text, "睡眠差", "易醒", "入睡难")) {
            scores[7] += 25;
            scores[3] += 20;
        }
        for (int i = 0; i < scores.length; i++) scores[i] = Math.min(100, scores[i]);
        return scores;
    }

    private String dailySummaryShort() {
        if (dailyReports == null || dailyReports.length() == 0) return "";
        List<String> words = new ArrayList<>();
        String text = dailyText();
        for (String word : new String[]{"腹胀", "便溏", "乏力", "怕冷", "口干", "失眠", "口苦",
                "情绪低落", "焦虑", "过敏", "刺痛"}) {
            if (text.contains(word)) words.add(word);
        }
        if (words.isEmpty()) return "近 7 天有 " + dailyReports.length() + " 天上报，无明显不适关键词";
        return "近 7 天：" + join(words, "、");
    }

    private void buildConstitution(LinearLayout content) {
        LinearLayout body = addSection(content, "中医体质与五脏六腑",
                "九种体质倾向 + 脏腑功能状态参考，不构成诊断");
        constitutionChips = NativeUi.column(this);
        body.addView(constitutionChips);
        constitutionText = NativeUi.text(this, "", 10,
                NativeUi.color(this, R.color.care_ink), false);
        constitutionText.setPadding(0, NativeUi.dp(this, 8), 0, NativeUi.dp(this, 6));
        body.addView(constitutionText);

        constitutionBars = NativeUi.column(this);
        body.addView(constitutionBars);

        constitutionInsight = NativeUi.column(this);
        body.addView(constitutionInsight);

        organChart = new RadarChartView(this);
        organChart.setAccent(0xFFB4894A);
        body.addView(organChart, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, NativeUi.dp(this, 220)));
        organLegend = NativeUi.column(this);
        body.addView(organLegend);

        TextView hint = NativeUi.text(this,
                "脏腑分数由体质倾向与当前睡眠/心率/血氧/体温映射生成，仅作中医健康参考，"
                        + "不是脏器功能检测；有不适请就医。", 9, NativeUi.color(this, R.color.care_muted), false);
        hint.setPadding(0, NativeUi.dp(this, 6), 0, 0);
        body.addView(hint);

        constitutionButton = NativeUi.ghostButton(this,
                scaleScores != null ? "重新测体质" : "去测体质");
        constitutionButton.setOnClickListener(v -> openConstitutionTest());
        constitutionButton.setVisibility(View.GONE);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(this, 8);
        body.addView(constitutionButton, lp);
    }

    private void buildRegimen(LinearLayout content) {
        LinearLayout body = addSection(content, "个性化养生方案",
                "推拿 / 运动 / 膳食 / 食疗，按体质与慢病档案生成");
        regimenBasis = NativeUi.text(this, "", 9,
                NativeUi.color(this, R.color.care_sub), false);
        regimenBasis.setPadding(0, 0, 0, NativeUi.dp(this, 4));
        body.addView(regimenBasis);
        regimenBox = NativeUi.column(this);
        body.addView(regimenBox);

        LinearLayout buttons = NativeUi.row(this);
        com.google.android.material.button.MaterialButton plan =
                NativeUi.primaryButton(this, "查看今日方案");
        plan.setOnClickListener(v -> startActivity(
                new Intent(this, DailyGuidanceActivity.class)));
        com.google.android.material.button.MaterialButton report =
                NativeUi.ghostButton(this, "记录三餐");
        report.setOnClickListener(v -> startActivity(
                new Intent(this, DailyReportActivity.class)));
        buttons.addView(plan, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        LinearLayout.LayoutParams reportLp = new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        reportLp.leftMargin = NativeUi.dp(this, 8);
        buttons.addView(report, reportLp);
        LinearLayout.LayoutParams buttonsLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        buttonsLp.topMargin = NativeUi.dp(this, 10);
        body.addView(buttons, buttonsLp);
    }

    private void addDisclaimer(LinearLayout content) {
        TextView note = NativeUi.text(this,
                "本页由档案、检查概览、AI 与可穿戴设备数据自动生成，仅用于日常康养参考，"
                        + "不构成诊断或处方；具体用药与治疗请遵医嘱，急症请拨打 120。", 9, NativeUi.color(this, R.color.care_muted), false);
        note.setPadding(0, NativeUi.dp(this, 6), 0, 0);
        content.addView(note);
    }

    // ------------------------------------------------------------------
    // 数据加载
    // ------------------------------------------------------------------
    private void loadAll() {
        if (memberId.isEmpty()) {
            scoreSummary.setText("未登录或未选择成员，无法生成健康分析");
            return;
        }
        loadContext();
        loadOverview();
        loadAi();
        loadWearables();
        loadTongue();
        loadDailyReports();
    }

    private void loadContext() {
        HealthContext.load(this, c -> {
            ctx = c == null ? HealthContext.empty() : c;
            renderConstitution();
            renderRegimen();
            renderProfileInsights();
        });
    }

    private void loadOverview() {
        String key = LastKnownStore.key("health_overview", memberId);
        JSONObject cached = LastKnownStore.get(this, key);
        if (cached != null) renderScore(cached);
        if (cached != null && AiSlotCache.isCurrentSlot(this, memberId,
                AiSlotCache.KIND_HEALTH_OVERVIEW)) {
            return;
        }
        new ApiClient(this).get("/api/v1/records/members/" + memberId
                + "/health-overview?refresh=true", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                if (data == null) return;
                overview = data;
                LastKnownStore.put(HealthAnalysisActivity.this, key, data);
                AiSlotCache.markCurrent(HealthAnalysisActivity.this, memberId,
                        AiSlotCache.KIND_HEALTH_OVERVIEW);
                renderScore(data);
            }

            @Override public void onError(String message) {
                if (cached == null) scoreSummary.setText("读取失败，稍后重试");
            }
        });
    }

    private void renderScore(JSONObject data) {
        if (data == null) return;
        int score = data.optInt("score", -1);
        scoreValue.setText(score >= 0 ? String.valueOf(score) : "--");
        scoreLabel.setText(DisplayText.clean(
                data.optString("score_label", data.optString("score_level", ""))));
        scoreSummary.setText(DisplayText.clean(data.optString("summary", "")));
        JSONObject adequacy = data.optJSONObject("data_adequacy");
        StringBuilder text = new StringBuilder();
        if (adequacy != null) {
            text.append(adequacy.optBoolean("sufficient", true) ? "数据充分" : "数据不足");
            String reasons = join(adequacy.optJSONArray("reasons"), "；");
            if (!reasons.isEmpty()) text.append("：").append(reasons);
        }
        scoreAdequacy.setText(text.toString());
    }

    private void loadAi() {
        if (memberId.isEmpty()) return;
        String kind = AiSlotCache.healthOverviewAiKind(lang);
        String key = LastKnownStore.key("health_overview_ai", memberId, lang);
        JSONObject cached = LastKnownStore.get(this, key);
        if (cached != null) renderAi(cached);
        if (cached != null && AiSlotCache.isCurrentSlot(this, memberId, kind)) return;
        new ApiClient(this).get("/api/v1/records/members/" + memberId
                + "/health-overview/ai?lang=" + android.net.Uri.encode(lang),
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        if (data == null) return;
                        LastKnownStore.put(HealthAnalysisActivity.this, key, data);
                        AiSlotCache.markCurrent(HealthAnalysisActivity.this, memberId, kind);
                        renderAi(data);
                    }

                    @Override public void onError(String message) {
                        if (cached == null) renderAiText(localAiSummary());
                    }
                });
    }

    private void renderAi(JSONObject data) {
        if (data == null || !data.optBoolean("available", true)) {
            renderAiText(localAiSummary());
            return;
        }
        String text = CareOverviewAiFormatter.build(this, data);
        if (text.trim().isEmpty()) text = DisplayText.clean(data.optString("overall", ""));
        if (text.trim().isEmpty()) text = localAiSummary();
        renderAiText(text);
    }

    /** AI 接口不可用时的本地摘要：仍然结合档案 + 当前穿戴数据，不显示“暂无”。 */
    private String localAiSummary() {
        StringBuilder text = new StringBuilder();
        if (overview != null) {
            int score = overview.optInt("score", -1);
            String label = DisplayText.clean(overview.optString("score_label", ""));
            if (score >= 0) {
                text.append("综合评分 ").append(score);
                if (!label.isEmpty()) text.append("（").append(label).append("）");
                text.append("。");
            }
        }
        String data = currentDataText();
        if (!data.isEmpty()) text.append("当前：").append(data).append("。");
        String conditions = ctx == null ? "" : join(ctx.conditions, " ");
        if (conditions.contains("高血压")) text.append("血压需按医嘱复测并记录。");
        if (containsAny(conditions, "冠心病", "心脏")) text.append("运动以不胸闷、不气短为度，胸痛立即就医。");
        if (containsAny(conditions, "乙肝", "肝脏")) text.append("严格戒酒、不熬夜。");
        double sleep = sleepHours();
        if (sleep > 0 && sleep < 6) text.append("昨夜睡眠偏少，先补作息。");
        int steps = localDaySteps();
        if (steps >= 0 && steps < 3000) text.append("今日活动偏少，可分段走动。");
        text.append("优先按复查计划执行；本段为本地规则摘要，AI 服务恢复后会更新。");
        return text.toString();
    }

    private void renderAiText(String text) {
        aiBox.removeAllViews();
        TextView body = NativeUi.text(this,
                text == null || text.trim().isEmpty() ? "暂无 AI 解读" : text,
                10, NativeUi.color(this, R.color.care_ink), false);
        body.setLineSpacing(NativeUi.dp(this, 4), 1f);
        aiBox.addView(body);
        TextView note = NativeUi.text(this, "本段由 AI 或本地规则生成，仅作康养参考，不构成诊断；急症请就医。", 9, NativeUi.color(this, R.color.care_muted), false);
        note.setPadding(0, NativeUi.dp(this, 6), 0, 0);
        aiBox.addView(note);
    }

    // ------------------------------------------------------------------
    // 舌象（体质分析的必填证据）
    // ------------------------------------------------------------------
    private void loadTongue() {
        if (memberId.isEmpty()) return;
        String url = "/api/v1/tongue/history?page=1&page_size=20&member_id="
                + android.net.Uri.encode(memberId);
        new ApiClient(this).get(url, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                tongueItem = pickTongue(data == null ? null : data.optJSONArray("items"));
                renderConstitution();
                renderRegimen();
            }

            @Override public void onError(String message) {
                renderConstitution();
            }
        });
    }

    private JSONObject pickTongue(JSONArray items) {
        if (items == null) return null;
        JSONObject best = null;
        long bestAt = 0;
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            String itemMember = item.optString("member_id", "");
            if (!itemMember.isEmpty() && !itemMember.equals(memberId)) continue;
            long at = tongueTime(item);
            if (best == null || at >= bestAt) {
                best = item;
                bestAt = at;
            }
        }
        return best;
    }

    private long tongueTime(JSONObject item) {
        if (item == null) return 0L;
        long at = WearableFreshness.toMillis(item.optString("analyzed_at", ""));
        if (at <= 0) at = WearableFreshness.toMillis(item.optString("created_at", ""));
        return at;
    }

    private String tongueField(String key) {
        if (tongueItem == null) return "--";
        String value = DisplayText.clean(tongueItem.optString(key, ""));
        return value.isEmpty() ? "--" : value;
    }

    /** 有记录不等于有效：模糊图/识别失败不能拿来算体质。 */
    private boolean isTongueUsable() {
        if (tongueItem == null) return false;
        String color = DisplayText.clean(tongueItem.optString("tongue_color", ""));
        String coating = DisplayText.clean(tongueItem.optString("coating_color", ""));
        String hints = join(tongueItem.optJSONArray("syndrome_hints"), " ");
        String analysis = DisplayText.clean(tongueItem.optString("analysis", ""));
        String all = color + " " + coating + " " + hints + " " + analysis;
        if (all.contains("未能可靠识别") || all.contains("无法识别")
                || all.contains("请重新拍摄") || all.contains("非舌面")) {
            return false;
        }
        return !color.isEmpty() || !coating.isEmpty() || !hints.isEmpty();
    }

    /** 舌象证型 → 九种体质分数（0–100，舌象是最高权重证据）。 */
    private int[] computeTongueScores() {
        int[] scores = new int[CONSTITUTIONS.length];
        if (tongueItem == null || !isTongueUsable()) return scores;
        String text = tongueField("tongue_color") + " " + tongueField("tongue_shape") + " "
                + tongueField("coating_color") + " " + tongueField("coating_texture") + " "
                + join(tongueItem.optJSONArray("syndrome_hints"), " ") + " "
                + DisplayText.clean(tongueItem.optString("analysis", "")) + " "
                + DisplayText.clean(tongueItem.optString("analysis_summary", "")) + " "
                + DisplayText.clean(tongueItem.optString("model_summary", ""));
        if (containsAny(text, "脾", "湿", "痰", "齿痕", "腻", "胖大")) {
            scores[4] += 70;
            scores[1] += 35;
        }
        if (containsAny(text, "阳虚", "淡白", "白滑", "畏寒", "怕冷")) scores[2] += 70;
        if (containsAny(text, "阴虚", "少苔", "裂纹", "燥", "剥苔")) scores[3] += 70;
        if (containsAny(text, "湿热", "黄腻", "口苦", "苔黄")) scores[5] += 70;
        if (containsAny(text, "血瘀", "紫暗", "瘀", "舌下")) scores[6] += 70;
        if (containsAny(text, "肝郁", "气滞", "郁闷", "情志")) scores[7] += 70;
        if (containsAny(text, "过敏", "特禀")) scores[8] += 70;
        boolean balanced = containsAny(text, "淡红", "薄白") && !containsAny(text, "腻", "黄", "裂纹", "齿痕");
        if (balanced && maxOf(scores) == 0) scores[0] += 70;
        for (int i = 0; i < scores.length; i++) scores[i] = Math.min(100, scores[i]);
        return scores;
    }

    private static int maxOf(int[] values) {
        int max = 0;
        for (int value : values) max = Math.max(max, value);
        return max;
    }

    private String tongueSummary() {
        if (tongueItem == null) return "";
        StringBuilder text = new StringBuilder();
        text.append("舌色").append(tongueField("tongue_color"))
                .append("、舌形").append(tongueField("tongue_shape"))
                .append("、苔色").append(tongueField("coating_color"))
                .append("、苔质").append(tongueField("coating_texture"));
        String hints = join(tongueItem.optJSONArray("syndrome_hints"), "、");
        if (!hints.isEmpty()) text.append("；证型提示：").append(hints);
        return text.toString();
    }

    private List<String> tongueSuggestions() {
        List<String> lines = new ArrayList<>();
        if (tongueItem == null) return lines;
        JSONArray array = tongueItem.optJSONArray("suggestions");
        if (array != null) {
            for (int i = 0; i < array.length(); i++) {
                String value = DisplayText.clean(array.optString(i, ""));
                if (!value.isEmpty()) lines.add(value);
            }
        }
        return lines;
    }

    private void loadWearables() {
        if (memberId.isEmpty()) return;
        lastBusRefreshAt = System.currentTimeMillis();
        RingAutoSync.maybeSync(this);
        new ApiClient(this).get("/api/v1/members/" + memberId + "/wearables/summary?days=1&refresh=true",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        summary = data;
                        renderRadar();
                        renderSignals();
                        renderConstitution();
                        renderRegimen();
                        renderProfileInsights();
                        loadMetrics();
                    }

                    @Override public void onError(String message) {
                        signalBox.removeAllViews();
                        signalBox.addView(NativeUi.text(HealthAnalysisActivity.this,
                                "穿戴数据读取失败，请稍后重试；已同步的数据仍会显示。", 9,
                                NativeUi.color(HealthAnalysisActivity.this, R.color.care_muted), false));
                    }
                });
    }

    private void loadMetrics() {
        new ApiClient(this).get("/api/v1/members/" + memberId
                + "/wearables/metrics?days=1&limit=300", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                metrics = data;
                renderRadar();
                renderSignals();
                renderConstitution();
                renderRegimen();
                renderProfileInsights();
            }

            @Override public void onError(String message) {
                // 明细失败不影响 summary 口径。
            }
        });
    }

    /** 「结合你的档案」：把慢病/用药与当前穿戴数据逐条对上，避免通用模板。 */
    private void renderProfileInsights() {
        if (insightBox == null) return;
        insightBox.removeAllViews();
        List<String> lines = profileInsightLines();
        for (String line : lines) {
            TextView item = NativeUi.text(this, "· " + line, 10,
                    NativeUi.color(this, R.color.care_ink), false);
            item.setLineSpacing(NativeUi.dp(this, 3), 1f);
            item.setPadding(0, NativeUi.dp(this, 3), 0, NativeUi.dp(this, 3));
            insightBox.addView(item);
        }
    }

    private List<String> profileInsightLines() {
        List<String> lines = new ArrayList<>();
        String conditions = ctx == null ? "" : join(ctx.conditions, " ");
        String bp = bloodPressureText().isEmpty() ? "暂无血压记录" : bloodPressureText();
        double sleep = sleepHours();
        int steps = localDaySteps();
        double heart = heartRate();
        double spo2 = spo2Value();
        String sleepText = sleep > 0 ? String.format(Locale.CHINA, "%.1f 小时", sleep) : "暂无睡眠记录";
        String stepsText = steps >= 0 ? steps + " 步" : "暂无步数";
        String heartText = heart > 0 ? Math.round(heart) + " bpm" : "暂无心率";

        if (conditions.contains("高血压")) {
            lines.add("高血压：最近血压 " + bp + "；每日固定时间测量并记录，少盐、避免情绪激动和突然用力，按医嘱服药。");
        }
        if (containsAny(conditions, "冠心病", "心脏")) {
            lines.add("冠心病：当前心率 " + heartText + "；运动以不胸闷、不气短为度，出现胸痛/胸闷立即停下并就医。");
        }
        if (containsAny(conditions, "乙肝", "肝脏")) {
            lines.add("肝脏：昨夜睡眠 " + sleepText + "；严格戒酒、避免熬夜，疲劳加重或转氨酶异常时复查。");
        }
        if (containsAny(conditions, "甲减", "甲状腺")) {
            lines.add("甲减：心率 " + heartText + "；若持续乏力、怕冷或体重增加，复查甲功。");
        }
        if (containsAny(conditions, "胃溃疡", "胃肠")) {
            lines.add("胃肠：三餐定时、少辛辣与浓茶咖啡；夜间腹痛或黑便及时就医。");
        }
        if (conditions.contains("高脂")) {
            lines.add("高血脂：今日 " + stepsText + "；每周累计 150 分钟中等强度活动，少吃油炸和动物内脏。");
        }
        if (sleep > 0 && sleep < 6) {
            lines.add("睡眠：昨夜 " + sleepText + "，恢复度偏低；先固定起床时间，下午后少咖啡因。");
        }
        if (spo2 > 0 && spo2 < 95) {
            lines.add("血氧：最近 " + Math.round(spo2) + "%；如伴气短/胸闷，静息复测并就医。");
        }
        if (ctx != null && !ctx.medications.isEmpty()) {
            lines.add("用药：" + briefText(join(ctx.medications, "、"), 50)
                    + "；按医嘱规律服用，不自行停药或加减量。");
        }
        if (lines.isEmpty()) {
            lines.add("档案暂无慢病记录；当前 " + currentDataText()
                    + "。继续保持规律作息与每日记录。");
        }
        while (lines.size() > 6) lines.remove(lines.size() - 1);
        return lines;
    }

    // ------------------------------------------------------------------
    // 六维雷达 / 身体信号
    // ------------------------------------------------------------------
    private void renderRadar() {
        float[] values = computeRadar();
        radarChart.setData(RADAR_LABELS, values);
        radarLegend.removeAllViews();
        for (int rowIndex = 0; rowIndex < 3; rowIndex++) {
            LinearLayout row = NativeUi.row(this);
            row.setPadding(0, NativeUi.dp(this, 3), 0, 0);
            for (int col = 0; col < 2; col++) {
                int index = rowIndex * 2 + col;
                if (index >= RADAR_LABELS.length) break;
                LinearLayout cell = NativeUi.row(this);
                cell.setGravity(Gravity.CENTER_VERTICAL);
                cell.addView(NativeUi.text(this, RADAR_LABELS[index], 9,
                        NativeUi.color(this, R.color.care_sub), false));
                String valueText = values[index] < 0
                        ? "待补" : Math.round(values[index]) + " 分";
                TextView value = NativeUi.text(this, valueText, 10,
                        NativeUi.color(this, values[index] < 0
                                ? R.color.care_muted : R.color.care_purple_deep), true);
                LinearLayout.LayoutParams valueLp = new LinearLayout.LayoutParams(
                        ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                valueLp.leftMargin = NativeUi.dp(this, 6);
                cell.addView(value, valueLp);
                row.addView(cell, new LinearLayout.LayoutParams(
                        0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
            }
            radarLegend.addView(row);
        }
    }

    private float[] computeRadar() {
        JSONObject types = summary == null ? null : summary.optJSONObject("types");
        double sleep = value(types, "sleep", -1);
        double heart = value(types, "heart_rate", -1);
        double spo2 = value(types, "spo2", -1);
        double temperature = value(types, "temperature", -1);
        int steps = localDaySteps();

        float[] values = {-1, -1, -1, -1, -1, -1};
        if (sleep > 0) values[0] = sleepScore(sleep);
        if (steps >= 0) values[1] = activityScore(steps);
        if (spo2 > 0) values[2] = spo2Score(spo2);
        if (temperature > 0) values[3] = temperatureScore(temperature);
        if (heart > 0) values[4] = heartScore(heart);
        if (values[0] >= 0 && values[4] >= 0) {
            values[5] = (values[0] + values[4]) / 2f;
        } else if (values[0] >= 0) {
            values[5] = values[0];
        } else if (values[4] >= 0) {
            values[5] = values[4];
        }
        return values;
    }

    private float sleepScore(double hours) {
        if (hours >= 7 && hours <= 9) return 95;
        if (hours >= 6) return 80;
        if (hours >= 5) return 65;
        if (hours >= 4) return 50;
        if (hours > 9) return 72;
        return 35;
    }

    private float activityScore(int steps) {
        if (steps >= 8000) return 95;
        if (steps >= 6000) return 85;
        if (steps >= 4000) return 70;
        if (steps >= 2000) return 50;
        return 32;
    }

    private float spo2Score(double value) {
        if (value >= 98) return 95;
        if (value >= 96) return 85;
        if (value >= 94) return 65;
        if (value >= 92) return 45;
        return 30;
    }

    private float temperatureScore(double value) {
        if (value >= 36.1 && value <= 37.2) return 95;
        if (value >= 36.0 && value < 36.1) return 85;
        if (value > 37.2 && value <= 37.5) return 70;
        if (value > 37.5) return 40;
        return 58;
    }

    private float heartScore(double value) {
        if (value >= 55 && value <= 75) return 95;
        if (value <= 90) return 80;
        if (value <= 100) return 65;
        if (value > 100) return 40;
        if (value >= 50) return 70;
        return 55;
    }

    private void renderSignals() {
        signalBox.removeAllViews();
        JSONObject types = summary == null ? null : summary.optJSONObject("types");
        if (types == null) {
            signalBox.addView(NativeUi.text(this, "暂无穿戴数据", 9,
                    NativeUi.color(this, R.color.care_muted), false));
            return;
        }
        double heart = value(types, "heart_rate", -1);
        String bpText = bloodPressureText();
        addSignal("血压", bpText.isEmpty() ? "--" : bpText, "mmHg",
                bloodPressureTime(), bloodPressureStatus(bpText));
        addSignal("心率", heart > 0 ? String.valueOf(Math.round(heart)) : "--", "bpm",
                time(types, "heart_rate"), heartStatus(heart));
        double spo2 = value(types, "spo2", -1);
        addSignal("血氧", spo2 > 0 ? String.valueOf(Math.round(spo2)) : "--", "%",
                time(types, "spo2"), spo2Status(spo2));
        double temperature = value(types, "temperature", -1);
        addSignal("体温", temperature > 0 ? String.format(Locale.CHINA, "%.1f", temperature) : "--",
                "°C", time(types, "temperature"), temperatureStatus(temperature));
        double sleep = value(types, "sleep", -1);
        JSONObject sleepItem = types.optJSONObject("sleep");
        String sleepExtra = sleepItem == null ? "" : DisplayText.clean(sleepItem.optString("value_text", ""));
        addSignal("睡眠", sleep > 0 ? String.format(Locale.CHINA, "%.1f", sleep) : "--", "h",
                time(types, "sleep"), sleepStatus(sleep) + (sleepExtra.isEmpty() ? "" : " · " + sleepExtra));
        int steps = localDaySteps();
        addSignal("步数", steps >= 0 ? String.valueOf(steps) : "--", "步",
                "", stepsStatus(steps));
    }

    private void addSignal(String label, String value, String unit, String time, String status) {
        LinearLayout row = NativeUi.row(this);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setPadding(0, NativeUi.dp(this, 7), 0, NativeUi.dp(this, 7));
        LinearLayout left = NativeUi.column(this);
        left.addView(NativeUi.text(this, label, 10,
                NativeUi.color(this, R.color.care_sub), false));
        if (time != null && !time.isEmpty()) {
            left.addView(NativeUi.text(this, time, 9, NativeUi.color(this, R.color.care_muted), false));
        }
        row.addView(left, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        TextView number = NativeUi.text(this, value, 16,
                NativeUi.color(this, R.color.care_ink), true);
        row.addView(number);
        if (unit != null && !unit.isEmpty()) {
            row.addView(NativeUi.text(this, unit, 9,
                    NativeUi.color(this, R.color.care_muted), false));
        }
        if (status != null && !status.isEmpty()) {
            TextView chip = NativeUi.text(this, status, 9, NativeUi.color(this, statusColor(status)), true);
            chip.setPadding(NativeUi.dp(this, 8), NativeUi.dp(this, 2),
                    NativeUi.dp(this, 8), NativeUi.dp(this, 2));
            chip.setBackground(NativeUi.rounded(this,
                    NativeUi.color(this, R.color.care_surface), 10));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.leftMargin = NativeUi.dp(this, 8);
            row.addView(chip, lp);
        }
        signalBox.addView(row);
    }

    private int statusColor(String status) {
        if (status.contains("偏高") || status.contains("偏快") || status.contains("发热")
                || status.contains("不足") || status.contains("偏低")) {
            return status.contains("明显") ? R.color.care_risk_high : R.color.care_hermes_orange;
        }
        return R.color.care_purple_deep;
    }

    private String heartStatus(double value) {
        if (value <= 0) return "待补";
        if (value > 120) return "明显偏快";
        if (value > 100) return "偏快";
        if (value < 50) return "偏慢";
        return "正常";
    }

    private String spo2Status(double value) {
        if (value <= 0) return "待补";
        if (value < 90) return "明显偏低";
        if (value < 95) return "偏低";
        return "正常";
    }

    private String temperatureStatus(double value) {
        if (value <= 0) return "待补";
        if (value >= 38.0) return "发热";
        if (value >= 37.3) return "低热";
        if (value < 36.0) return "偏低";
        return "正常";
    }

    private String sleepStatus(double hours) {
        if (hours <= 0) return "待补";
        if (hours < 6) return "不足";
        if (hours < 7) return "偏少";
        return "正常";
    }

    private String stepsStatus(int steps) {
        if (steps < 0) return "待补";
        if (steps >= 6000) return "达标";
        if (steps >= 3000) return "偏少";
        return "不足";
    }

    private String bloodPressureText() {
        JSONObject bp = summary == null ? null : summary.optJSONObject("blood_pressure_latest");
        if (bp != null) {
            String text = extractBloodPressure(bp.optString("value_text", ""));
            if (!text.isEmpty()) return text;
        }
        JSONObject types = summary == null ? null : summary.optJSONObject("types");
        JSONObject item = types == null ? null : types.optJSONObject("blood_pressure");
        if (item != null) {
            String text = extractBloodPressure(item.optString("latest_text", ""));
            if (!text.isEmpty()) return text;
        }
        JSONObject latest = latestNumericBloodPressure();
        if (latest != null) {
            return extractBloodPressure(latest.optString("value_text", ""));
        }
        return "";
    }

    private String bloodPressureTime() {
        JSONObject bp = summary == null ? null : summary.optJSONObject("blood_pressure_latest");
        if (bp != null && !extractBloodPressure(bp.optString("value_text", "")).isEmpty()) {
            long at = WearableFreshness.toMillis(bp.optString("at", ""));
            return at <= 0 ? "" : WearableFreshness.format(at);
        }
        JSONObject latest = latestNumericBloodPressure();
        if (latest != null) {
            long at = parseMetricMillis(latest.optString("start_at", ""));
            return at <= 0 ? "" : WearableFreshness.format(at);
        }
        return "";
    }

    private JSONObject latestNumericBloodPressure() {
        JSONArray items = metrics == null ? null : metrics.optJSONArray("items");
        if (items == null) return null;
        for (int i = items.length() - 1; i >= 0; i--) {
            JSONObject item = items.optJSONObject(i);
            if (item == null || !"blood_pressure".equals(item.optString("metric_type", ""))) continue;
            if (!extractBloodPressure(item.optString("value_text", "")).isEmpty()) return item;
        }
        return null;
    }

    /** 血压文本只接受“收缩/舒张”数字；后端可能把“一次异常低值”这类非数值文案写进 value_text。 */
    private static String extractBloodPressure(String raw) {
        if (raw == null || raw.isEmpty()) return "";
        Matcher matcher = Pattern.compile("(\\d{2,3})\\s*/\\s*(\\d{2,3})").matcher(raw);
        if (!matcher.find()) return "";
        int systolic = Integer.parseInt(matcher.group(1));
        int diastolic = Integer.parseInt(matcher.group(2));
        if (systolic < 40 || systolic > 300 || diastolic < 20 || diastolic > 200) return "";
        return systolic + "/" + diastolic;
    }

    private String bloodPressureStatus(String text) {
        if (text == null || text.isEmpty() || !text.contains("/")) return "待补";
        try {
            String[] parts = text.split("/", 2);
            int systolic = Integer.parseInt(parts[0].replaceAll("[^0-9]", ""));
            int diastolic = Integer.parseInt(parts[1].replaceAll("[^0-9]", ""));
            if (systolic >= 160 || diastolic >= 100) return "明显偏高";
            if (systolic >= 140 || diastolic >= 90) return "偏高";
            if (systolic < 90 || diastolic < 60) return "偏低";
            return "正常";
        } catch (Throwable ignored) {
            return "待补";
        }
    }

    // ------------------------------------------------------------------
    // 中医体质 / 五脏六腑
    // ------------------------------------------------------------------
    private void renderConstitution() {
        if (constitutionChips == null) return;
        if (tongueItem == null || !isTongueUsable()) {
            constitutionChips.removeAllViews();
            constitutionBars.removeAllViews();
            constitutionInsight.removeAllViews();
            organLegend.removeAllViews();
            organChart.setData(new String[0], new float[0]);
            constitutionText.setText(tongueItem == null
                    ? "体质分析需要舌象依据：请先到「我的 → 舌象观察」完成拍摄/上传，"
                    + "返回本页后自动更新。舌象识别成功前不生成体质结论。"
                    : "最近一次舌象未识别成功。请到「我的 → 舌象观察」重拍，返回本页后自动更新；"
                    + "识别成功前不生成体质结论。");
            if (constitutionButton != null) constitutionButton.setVisibility(View.GONE);
            return;
        }
        String archive = ctx == null || ctx.constitution == null ? "" : ctx.constitution.trim();
        int[] tongueScores = computeTongueScores();
        int[] dailyScores = computeDailyScores();
        int[] dataScores = computeConstitutionScores();
        boolean hasDaily = dailyReports != null && dailyReports.length() > 0;
        int[] scores = new int[dataScores.length];
        if (scaleScores != null && scaleScores.length == dataScores.length) {
            if (hasDaily) {
                for (int i = 0; i < scores.length; i++) {
                    scores[i] = Math.round(tongueScores[i] * 0.4f + dailyScores[i] * 0.2f
                            + scaleScores[i] * 0.25f + dataScores[i] * 0.15f);
                }
            } else {
                for (int i = 0; i < scores.length; i++) {
                    scores[i] = Math.round(tongueScores[i] * 0.5f
                            + scaleScores[i] * 0.3f + dataScores[i] * 0.2f);
                }
            }
        } else {
            if (hasDaily) {
                for (int i = 0; i < scores.length; i++) {
                    scores[i] = Math.round(tongueScores[i] * 0.5f
                            + dailyScores[i] * 0.25f + dataScores[i] * 0.25f);
                }
            } else {
                for (int i = 0; i < scores.length; i++) {
                    scores[i] = Math.round(tongueScores[i] * 0.6f + dataScores[i] * 0.4f);
                }
            }
        }
        int primary = 0;
        for (int i = 1; i < scores.length; i++) {
            if (scores[i] > scores[primary]) primary = i;
        }
        List<Integer> secondary = new ArrayList<>();
        for (int i = 0; i < scores.length; i++) {
            if (i != primary && scores[i] >= 55) secondary.add(i);
        }
        secondary.sort((a, b) -> scores[b] - scores[a]);
        while (secondary.size() > 2) secondary.remove(secondary.size() - 1);

        // 九种体质：当前倾向高亮，兼夹次高亮
        constitutionChips.removeAllViews();
        for (int rowIndex = 0; rowIndex < 3; rowIndex++) {
            LinearLayout row = NativeUi.row(this);
            row.setPadding(0, NativeUi.dp(this, 3), 0, 0);
            for (int col = 0; col < 3; col++) {
                int index = rowIndex * 3 + col;
                if (index >= CONSTITUTIONS.length) break;
                boolean isPrimary = index == primary;
                boolean active = isPrimary || secondary.contains(index);
                TextView chip = NativeUi.text(this, CONSTITUTIONS[index], 9,
                        NativeUi.color(this, active ? R.color.care_white : R.color.care_sub), active);
                chip.setGravity(Gravity.CENTER);
                chip.setPadding(0, NativeUi.dp(this, 7), 0, NativeUi.dp(this, 7));
                chip.setBackground(NativeUi.rounded(this,
                        NativeUi.color(this, isPrimary ? R.color.care_purple
                                : (active ? R.color.care_purple_deep : R.color.care_surface)), 12));
                LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                        0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
                lp.rightMargin = col == 2 ? 0 : NativeUi.dp(this, 6);
                row.addView(chip, lp);
            }
            constitutionChips.addView(row);
        }

        StringBuilder head = new StringBuilder("当前倾向：").append(CONSTITUTIONS[primary]);
        if (!secondary.isEmpty()) {
            head.append("（兼 ");
            for (int i = 0; i < secondary.size(); i++) {
                if (i > 0) head.append("、");
                head.append(CONSTITUTIONS[secondary.get(i)]);
            }
            head.append("）");
        }
        head.append(scaleScores != null
                ? (hasDaily ? "\n依据：舌象 40% + 每日上报 20% + 量表 25% + 穿戴/档案 15%"
                : "\n依据：舌象 50% + 量表 30% + 穿戴/档案 20%")
                : (hasDaily ? "\n依据：舌象 50% + 每日上报 25% + 穿戴/档案 25%"
                : "\n依据：舌象 60% + 穿戴/档案 40%"));
        if (archive.isEmpty()) {
            head.append("\n档案暂无体质记录；以下为按穿戴数据与慢病档案推算的倾向，建议完成一次体质测评。");
        } else {
            head.append("\n档案记录：").append(briefText(archive, 72));
        }
        constitutionText.setText(head.toString());

        // 九种体质评分条
        constitutionBars.removeAllViews();
        for (int i = 0; i < CONSTITUTIONS.length; i++) {
            addConstitutionBar(i, scores[i], i == primary);
        }

        // 特征 / 依据 / 调养
        constitutionInsight.removeAllViews();
        addInsightBlock("体质特征", java.util.Collections.singletonList(
                traitFor(primary) + (secondary.isEmpty() ? ""
                        : " 兼夹" + CONSTITUTIONS[secondary.get(0)] + "倾向。")));
        addInsightBlock("判断依据", constitutionEvidence(primary, secondary, archive));
        addInsightBlock("调养方向", adviceLines(primary, secondary));

        int[] organs = organScores(archive);
        float[] values = new float[6];
        for (int i = 0; i < 6; i++) values[i] = organs[i];
        organChart.setData(ORGAN_LABELS, values);
        organLegend.removeAllViews();
        LinearLayout row = NativeUi.row(this);
        for (int i = 0; i < ORGAN_LABELS.length; i++) {
            LinearLayout cell = NativeUi.column(this);
            cell.addView(NativeUi.text(this, ORGAN_LABELS[i], 9,
                    NativeUi.color(this, R.color.care_sub), false));
            cell.addView(NativeUi.text(this, organs[i] + " 分", 11,
                    NativeUi.color(this, R.color.care_ink), true));
            row.addView(cell, new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        }
        organLegend.addView(row);
        if (constitutionButton != null) {
            constitutionButton.setVisibility(View.VISIBLE);
            constitutionButton.setText(scaleScores != null ? "重新测体质" : "去测体质");
        }
    }

    private void addConstitutionBar(int index, int score, boolean primary) {
        LinearLayout row = NativeUi.row(this);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setPadding(0, NativeUi.dp(this, 4), 0, NativeUi.dp(this, 4));
        TextView name = NativeUi.text(this, CONSTITUTIONS[index], 9,
                NativeUi.color(this, primary ? R.color.care_purple_deep : R.color.care_sub), primary);
        row.addView(name, new LinearLayout.LayoutParams(
                NativeUi.dp(this, 52), ViewGroup.LayoutParams.WRAP_CONTENT));
        LinearLayout track = NativeUi.row(this);
        track.setBackground(NativeUi.rounded(this,
                NativeUi.color(this, R.color.care_border), 4));
        View fill = new View(this);
        fill.setBackground(NativeUi.rounded(this,
                NativeUi.color(this, primary ? R.color.care_purple : R.color.care_purple_deep), 4));
        track.addView(fill, new LinearLayout.LayoutParams(
                0, NativeUi.dp(this, 6), Math.max(0.02f, score / 100f)));
        View rest = new View(this);
        track.addView(rest, new LinearLayout.LayoutParams(
                0, NativeUi.dp(this, 6), Math.max(0.02f, (100 - score) / 100f)));
        LinearLayout.LayoutParams trackLp = new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        trackLp.leftMargin = NativeUi.dp(this, 6);
        row.addView(track, trackLp);
        TextView value = NativeUi.text(this, String.valueOf(score), 9,
                NativeUi.color(this, R.color.care_sub), false);
        value.setGravity(Gravity.END);
        row.addView(value, new LinearLayout.LayoutParams(
                NativeUi.dp(this, 28), ViewGroup.LayoutParams.WRAP_CONTENT));
        constitutionBars.addView(row);
    }

    private void addInsightBlock(String title, List<String> lines) {
        if (lines == null || lines.isEmpty()) return;
        TextView head = NativeUi.text(this, title, 10,
                NativeUi.color(this, R.color.care_purple_deep), true);
        head.setPadding(0, NativeUi.dp(this, 8), 0, NativeUi.dp(this, 2));
        constitutionInsight.addView(head);
        for (String line : lines) {
            if (line == null || line.trim().isEmpty()) continue;
            TextView item = NativeUi.text(this, "· " + line.trim(), 9,
                    NativeUi.color(this, R.color.care_ink), false);
            item.setLineSpacing(NativeUi.dp(this, 3), 1f);
            constitutionInsight.addView(item);
        }
    }

    private int[] computeConstitutionScores() {
        int[] scores = new int[9];
        java.util.Arrays.fill(scores, 30);
        String archive = ctx == null || ctx.constitution == null ? "" : ctx.constitution;
        String conditions = ctx == null ? "" : join(ctx.conditions, " ");
        String text = (archive + " " + conditions + " "
                + (ctx == null ? "" : ctx.fallbackText)).trim();

        if (containsAny(text, "气虚", "乏力", "气短", "中气下陷")) scores[1] += 26;
        if (containsAny(text, "阳虚", "畏寒", "怕冷", "寒")) scores[2] += 26;
        if (containsAny(text, "阴虚", "盗汗", "口干", "五心")) scores[3] += 22;
        if (containsAny(text, "痰湿", "湿", "肥胖", "苔腻", "脾虚")) scores[4] += 24;
        if (containsAny(text, "湿热", "口苦", "苔黄", "化热")) scores[5] += 20;
        if (containsAny(text, "血瘀", "瘀", "刺痛")) scores[6] += 20;
        if (containsAny(text, "肝郁", "气郁", "情志", "抑郁", "郁")) scores[7] += 26;
        if (containsAny(text, "特禀", "过敏")) scores[8] += 26;
        if (containsAny(text, "平和", "正常")) scores[0] += 20;

        double sleep = sleepHours();
        if (sleep > 0 && sleep < 6) {
            scores[1] += 7;
            scores[2] += 5;
            scores[7] += 4;
        }
        if (sleep > 9) scores[4] += 4;
        int steps = localDaySteps();
        if (steps >= 0 && steps < 3000) {
            scores[1] += 5;
            scores[4] += 4;
        }
        if (steps >= 8000) scores[0] += 5;
        double heart = heartRate();
        if (heart > 90) {
            scores[3] += 4;
            scores[5] += 3;
        }
        if (heart > 0 && heart < 55) scores[2] += 5;
        double spo2 = spo2Value();
        if (spo2 > 0 && spo2 < 95) {
            scores[1] += 4;
            scores[4] += 3;
        }
        double temperature = temperatureValue();
        if (temperature > 0 && temperature < 36.0) scores[2] += 5;
        if (ctx != null && ctx.bmi >= 24) scores[4] += 8;
        if (ctx != null && ctx.bmi >= 28) scores[4] += 6;
        if (ctx != null && ctx.age >= 60) {
            scores[1] += 3;
            scores[2] += 4;
        }

        if (conditions.contains("高血压")) {
            scores[7] += 6;
            scores[4] += 4;
        }
        if (containsAny(conditions, "冠心病", "心脏", "心梗")) {
            scores[6] += 8;
            scores[1] += 5;
        }
        if (conditions.contains("高脂")) scores[4] += 8;
        if (containsAny(conditions, "乙肝", "肝脏", "肝功能")) {
            scores[5] += 6;
            scores[7] += 4;
        }
        if (containsAny(conditions, "甲减", "甲状腺")) scores[2] += 8;
        if (containsAny(conditions, "胃溃疡", "胃肠", "胃")) {
            scores[1] += 5;
            scores[2] += 4;
        }
        if (containsAny(conditions, "睡眠差", "失眠", "多梦")) {
            scores[7] += 5;
            scores[3] += 4;
        }

        int maxOther = 0;
        for (int i = 1; i < scores.length; i++) maxOther = Math.max(maxOther, scores[i]);
        scores[0] = Math.max(scores[0], 100 - Math.round(maxOther * 0.8f));
        for (int i = 0; i < scores.length; i++) {
            scores[i] = Math.max(0, Math.min(100, scores[i]));
        }
        return scores;
    }

    private List<String> constitutionEvidence(int primary, List<Integer> secondary, String archive) {
        List<String> lines = new ArrayList<>();
        if (tongueItem != null) {
            lines.add("舌象：" + briefText(tongueSummary(), 82));
        }
        if (dailyReports != null && dailyReports.length() > 0) {
            lines.add("每日上报：" + briefText(dailySummaryShort(), 72));
        }
        if (scaleScores != null) {
            long at = ConstitutionStore.takenAt(this, memberId);
            lines.add("量表：27 题快速测评"
                    + (at > 0 ? "（" + WearableFreshness.format(at) + "）" : "")
                    + "，占 " + (tongueItem != null ? "30%" : "0%"));
        }
        if (!archive.isEmpty()) lines.add("档案：" + briefText(archive, 48));
        String conditions = ctx == null ? "" : join(ctx.conditions, "、");
        if (!conditions.isEmpty()) lines.add("慢病：" + briefText(conditions, 38));
        String data = currentDataText();
        if (!data.isEmpty()) lines.add("穿戴：" + data);
        if (ctx != null) {
            List<String> body = new ArrayList<>();
            if (ctx.age > 0) body.add(ctx.age + " 岁");
            if (ctx.bmi > 0) body.add(String.format(Locale.CHINA, "BMI %.1f", ctx.bmi));
            if (!body.isEmpty()) lines.add("体型：" + join(body, " · "));
        }
        return lines;
    }

    private List<String> adviceLines(int primary, List<Integer> secondary) {
        List<String> lines = new ArrayList<>();
        lines.add(adviceFor(primary));
        String conditions = ctx == null ? "" : join(ctx.conditions, " ");
        if (conditions.contains("高血压")) {
            lines.add("高血压：每日固定时间测血压并记录；少盐、避免情绪激动和突然用力，按医嘱服药。");
        }
        if (containsAny(conditions, "冠心病", "心脏")) {
            lines.add("冠心病：运动以不胸闷、不气短为度；出现胸痛/胸闷立即停下并就医。");
        }
        if (containsAny(conditions, "乙肝", "肝脏")) {
            lines.add("肝脏：严格戒酒、避免熬夜；疲劳加重或转氨酶异常时复查。");
        }
        if (containsAny(conditions, "甲减", "甲状腺")) {
            lines.add("甲减：按医嘱复查甲功；持续乏力、怕冷或体重增加时提前复诊。");
        }
        if (containsAny(conditions, "胃溃疡", "胃肠")) {
            lines.add("胃肠：三餐定时、少辛辣与浓茶咖啡；夜间腹痛或黑便及时就医。");
        }
        if (secondary.size() > 0 && lines.size() < 4) {
            lines.add("兼夹" + CONSTITUTIONS[secondary.get(0)] + "：" + adviceFor(secondary.get(0)));
        }
        while (lines.size() > 4) lines.remove(lines.size() - 1);
        return lines;
    }

    private String traitFor(int index) {
        switch (index) {
            case 1: return "易疲乏、气短、说话没劲，活动后恢复慢。";
            case 2: return "怕冷、手脚凉、精神不振，喜热饮。";
            case 3: return "口干、盗汗、手足心热、睡眠偏浅。";
            case 4: return "身体沉重、腹部松软、易困倦，舌苔偏腻。";
            case 5: return "口苦口黏、易长痘、大便黏滞。";
            case 6: return "面色偏暗、易有瘀斑、刺痛位置固定。";
            case 7: return "情绪郁结、胸闷叹气、睡眠差。";
            case 8: return "易过敏，常见鼻炎、皮疹或食物过敏。";
            default: return "阴阳气血相对平衡，精力与睡眠较稳。";
        }
    }

    private String adviceFor(int index) {
        switch (index) {
            case 1: return "规律作息、少熬夜；八段锦/散步，山药小米粥。";
            case 2: return "注意保暖、温水泡脚；少生冷，生姜红枣茶少量。";
            case 3: return "少辛辣熬夜；银耳百合羹，避免大汗。";
            case 4: return "控油盐糖、增加活动；薏米赤小豆，晚餐七分饱。";
            case 5: return "少酒少辣、清淡饮食；规律运动，避免熬夜。";
            case 6: return "温和有氧、避免久坐；黑木耳/山楂少量。";
            case 7: return "规律运动与呼吸训练；玫瑰花茶，睡前减少屏幕。";
            case 8: return "避开过敏原；新食物少量尝试，必要时遵医嘱备药。";
            default: return "保持规律作息与运动，定期体检。";
        }
    }

    private static boolean containsAny(String text, String... words) {
        if (text == null || text.isEmpty()) return false;
        for (String word : words) {
            if (word != null && !word.isEmpty() && text.contains(word)) return true;
        }
        return false;
    }

    private double sleepHours() {
        return value(summary == null ? null : summary.optJSONObject("types"), "sleep", -1);
    }

    private double heartRate() {
        return value(summary == null ? null : summary.optJSONObject("types"), "heart_rate", -1);
    }

    private double spo2Value() {
        return value(summary == null ? null : summary.optJSONObject("types"), "spo2", -1);
    }

    private double temperatureValue() {
        return value(summary == null ? null : summary.optJSONObject("types"), "temperature", -1);
    }

    private String currentDataText() {
        List<String> parts = new ArrayList<>();
        double sleep = sleepHours();
        if (sleep > 0) parts.add(String.format(Locale.CHINA, "睡眠 %.1fh", sleep));
        int steps = localDaySteps();
        if (steps >= 0) parts.add("步数 " + steps);
        double heart = heartRate();
        if (heart > 0) parts.add("心率 " + Math.round(heart) + "bpm");
        double spo2 = spo2Value();
        if (spo2 > 0) parts.add("血氧 " + Math.round(spo2) + "%");
        double temperature = temperatureValue();
        if (temperature > 0) parts.add(String.format(Locale.CHINA, "体温 %.1f℃", temperature));
        String bp = bloodPressureText();
        if (!bp.isEmpty()) parts.add("血压 " + bp);
        return join(parts, " · ");
    }

    private int[] organScores(String constitution) {
        int[] scores = {82, 82, 82, 82, 82, 82}; // 肝 心 脾 肺 肾 胆
        String text = (constitution == null ? "" : constitution) + " "
                + (ctx == null ? "" : join(ctx.conditions, " "));
        if (text.contains("脾") || text.contains("湿") || text.contains("痰")) {
            scores[2] -= 12;
            scores[5] -= 4;
        }
        if (text.contains("肝") || text.contains("郁") || text.contains("气滞")) {
            scores[0] -= 12;
            scores[5] -= 6;
        }
        if (text.contains("肾") || text.contains("阳虚") || text.contains("阴虚")) {
            scores[4] -= 12;
        }
        if (text.contains("心") || text.contains("血虚") || text.contains("失眠")) {
            scores[1] -= 10;
        }
        if (text.contains("肺") || text.contains("气短") || text.contains("咳")) {
            scores[3] -= 10;
        }
        if (text.contains("热")) {
            scores[0] -= 4;
            scores[5] -= 6;
        }
        if (text.contains("血瘀")) {
            scores[0] -= 6;
            scores[1] -= 4;
        }
        if (text.contains("高血压")) {
            scores[0] -= 4;
            scores[1] -= 4;
        }
        if (text.contains("冠心病") || text.contains("心脏")) scores[1] -= 8;
        if (text.contains("高脂")) {
            scores[2] -= 6;
            scores[0] -= 4;
        }
        if (text.contains("乙肝") || text.contains("肝脏")) scores[0] -= 6;
        if (text.contains("甲减") || text.contains("甲状腺")) {
            scores[4] -= 6;
            scores[2] -= 4;
        }
        if (text.contains("胃")) scores[2] -= 6;

        double sleep = sleepHours();
        if (sleep > 0 && sleep < 6) {
            scores[0] -= 4;
            scores[1] -= 4;
        }
        double spo2 = spo2Value();
        if (spo2 > 0 && spo2 < 95) scores[3] -= 6;
        double heart = heartRate();
        if (heart > 90) scores[1] -= 5;
        double temperature = temperatureValue();
        if (temperature > 37.3) scores[3] -= 5;
        for (int i = 0; i < scores.length; i++) {
            scores[i] = Math.max(40, Math.min(95, scores[i]));
        }
        return scores;
    }

    private void openConstitutionTest() {
        startActivity(new Intent(this, ConstitutionTestActivity.class));
    }

    // ------------------------------------------------------------------
    // 个性化养生方案
    // ------------------------------------------------------------------
    private void renderRegimen() {
        if (regimenBox == null) return;
        regimenBox.removeAllViews();
        if (ctx == null) ctx = HealthContext.empty();
        String tongueLine = tongueSummary();
        regimenBasis.setText(tongueLine.isEmpty() ? basisText(ctx)
                : basisText(ctx) + "\n舌象：" + briefText(tongueLine, 72));
        PersonalCarePlan plan = PersonalCarePlan.build(ctx);
        String constitution = ctx.constitution == null ? "" : ctx.constitution;
        addRegimenBlock("舌象调养", tongueSuggestions());
        addRegimenBlock("推拿按摩", tuinaLines(constitution));
        addRegimenBlock("运动建议", plan.activityLines);
        addRegimenBlock("膳食调养", plan.mealLines);
        addRegimenBlock("少碰", plan.avoidLines);
        addRegimenBlock("针对你的慢病", conditionCareLines());
        addRegimenBlock("中药食疗", foodTherapyLines(constitution));
        TextView note = NativeUi.text(this,
                "食疗为日常饮食参考，不替代药物；孕产期、慢病用药或过敏体质请先咨询医生。", 9, NativeUi.color(this, R.color.care_muted), false);
        note.setPadding(0, NativeUi.dp(this, 4), 0, 0);
        regimenBox.addView(note);
    }

    private String basisText(HealthContext ctx) {
        List<String> parts = new ArrayList<>();
        if (ctx.age > 0) parts.add(ctx.age + " 岁");
        String gender = formatGender(ctx.gender);
        if (!gender.isEmpty()) parts.add(gender);
        if (ctx.bmi > 0) parts.add(String.format(Locale.CHINA, "BMI %.1f", ctx.bmi));
        int conditions = 0;
        for (String condition : ctx.conditions) {
            if (condition == null || condition.trim().isEmpty()) continue;
            parts.add(briefText(condition.trim(), 10));
            if (++conditions >= 3) break;
        }
        if (ctx.constitution != null && !ctx.constitution.trim().isEmpty()) {
            parts.add(briefText(ctx.constitution.trim(), 24));
        }
        String base = parts.isEmpty() ? "依据：健康档案" : "依据：" + join(parts, " · ");
        String current = currentDataText();
        return current.isEmpty() ? base : base + "\n当前：" + current;
    }

    private static String formatGender(String gender) {
        if (gender == null) return "";
        String value = gender.trim();
        if (value.isEmpty()) return "";
        String lower = value.toLowerCase(Locale.ROOT);
        if ("male".equals(lower) || "m".equals(lower) || "男".equals(value)) return "男";
        if ("female".equals(lower) || "f".equals(lower) || "女".equals(value)) return "女";
        return value;
    }

    private static String briefText(String text, int max) {
        String value = DisplayText.clean(text);
        if (value.length() <= max) return value;
        return value.substring(0, max) + "…";
    }

    private void addRegimenBlock(String title, List<String> lines) {
        if (lines == null || lines.isEmpty()) return;
        TextView head = NativeUi.text(this, title, 11,
                NativeUi.color(this, R.color.care_purple_deep), true);
        head.setPadding(0, NativeUi.dp(this, 8), 0, NativeUi.dp(this, 2));
        regimenBox.addView(head);
        int shown = 0;
        for (String line : lines) {
            if (line == null || line.trim().isEmpty()) continue;
            TextView item = NativeUi.text(this, "· " + line.trim(), 10,
                    NativeUi.color(this, R.color.care_ink), false);
            item.setLineSpacing(NativeUi.dp(this, 3), 1f);
            regimenBox.addView(item);
            shown++;
            if (shown >= 4) break;
        }
    }

    /** 慢病要点：与档案逐条对应，不写通用套话。 */
    private List<String> conditionCareLines() {
        List<String> lines = new ArrayList<>();
        String conditions = ctx == null ? "" : join(ctx.conditions, " ");
        if (conditions.contains("高血压")) {
            lines.add("高血压：少盐、每日固定时间测血压；避免清晨剧烈运动和憋气。");
        }
        if (containsAny(conditions, "冠心病", "心脏")) {
            lines.add("冠心病：运动以不胸闷气短为度；胸痛/胸闷立即停下就医。");
        }
        if (containsAny(conditions, "乙肝", "肝脏")) {
            lines.add("肝脏：严格戒酒、不熬夜；疲劳加重或转氨酶异常时复查。");
        }
        if (containsAny(conditions, "甲减", "甲状腺")) {
            lines.add("甲减：按医嘱复查甲功；持续乏力、怕冷或体重增加时提前复诊。");
        }
        if (containsAny(conditions, "胃溃疡", "胃肠")) {
            lines.add("胃肠：三餐定时、少辛辣浓茶；夜间腹痛或黑便及时就医。");
        }
        if (conditions.contains("高脂")) {
            lines.add("高血脂：少油炸和动物内脏；每周累计 150 分钟中等强度活动。");
        }
        return lines;
    }

    private List<String> tuinaLines(String constitution) {
        List<String> lines = new ArrayList<>();
        if (constitution.contains("脾") || constitution.contains("湿") || constitution.contains("痰")) {
            lines.add("摩腹（顺时针）5–10 分钟，饭后 1 小时做；按揉足三里、丰隆各 1–2 分钟。");
        }
        if (constitution.contains("肝") || constitution.contains("郁") || constitution.contains("气滞")) {
            lines.add("按揉太冲、期门各 1–2 分钟；胁肋部从上往下轻推 1–2 分钟，力度以舒适为度。");
        }
        if (constitution.contains("阳虚") || constitution.contains("寒")) {
            lines.add("擦命门、肾俞至局部温热；睡前温水泡脚 15 分钟，水温不超过 40℃。");
        }
        if (constitution.contains("阴虚")) {
            lines.add("按揉太溪、三阴交各 1–2 分钟；避免大汗和高温久泡。");
        }
        if (constitution.contains("血瘀")) {
            lines.add("轻揉血海、膈俞各 1 分钟；避免暴力按压和长时间拔罐。");
        }
        if (lines.isEmpty()) {
            lines.add("揉腹 5 分钟 + 八段锦 10 分钟，早晚各一次，以微微发热、不疲劳为度。");
        }
        return lines;
    }

    private List<String> foodTherapyLines(String constitution) {
        List<String> lines = new ArrayList<>();
        if (constitution.contains("脾") || constitution.contains("湿")) {
            lines.add("山药薏米粥、陈皮水（少量），少食生冷与甜腻。");
        }
        if (constitution.contains("阳虚") || constitution.contains("寒")) {
            lines.add("生姜红枣茶（少量），日常可加山药、南瓜；避免冰饮。");
        }
        if (constitution.contains("阴虚")) {
            lines.add("银耳百合羹、莲子羹，少食辛辣燥热。");
        }
        if (constitution.contains("肝") || constitution.contains("郁")) {
            lines.add("玫瑰花茶（少量）、佛手柑代茶饮，配合规律作息。");
        }
        if (constitution.contains("痰湿")) {
            lines.add("赤小豆薏米水、冬瓜汤，控制油盐与夜宵。");
        }
        if (constitution.contains("血瘀")) {
            lines.add("山楂水（少量）、黑木耳入菜，避免过食寒凉。");
        }
        if (lines.isEmpty()) {
            lines.add("枸杞菊花茶（少量）、山药小米粥，饮食清淡有节。");
        }
        return lines;
    }

    // ------------------------------------------------------------------
    // 工具
    // ------------------------------------------------------------------
    private int localDaySteps() {
        JSONArray items = metrics == null ? null : metrics.optJSONArray("items");
        if (items == null) {
            JSONObject types = summary == null ? null : summary.optJSONObject("types");
            JSONObject steps = types == null ? null : types.optJSONObject("steps");
            return steps == null ? -1 : (int) Math.max(0, steps.optDouble("total", 0));
        }
        long startMs = LocalDate.now().atStartOfDay(ZoneId.systemDefault())
                .toInstant().toEpochMilli();
        long endMs = startMs + 24L * 60 * 60 * 1000;
        double sum = 0;
        boolean found = false;
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null || !"steps".equals(item.optString("metric_type", ""))) continue;
            long at = parseMetricMillis(item.optString("start_at", ""));
            if (at < startMs || at >= endMs) continue;
            sum += item.optDouble("value", 0);
            found = true;
        }
        return found ? (int) Math.max(0, Math.round(sum)) : -1;
    }

    private static long parseMetricMillis(String raw) {
        if (raw == null || raw.trim().isEmpty()) return 0L;
        String value = raw.trim();
        try {
            return OffsetDateTime.parse(value).toInstant().toEpochMilli();
        } catch (Throwable ignored) {
        }
        try {
            return LocalDateTime.parse(value).toInstant(ZoneOffset.UTC).toEpochMilli();
        } catch (Throwable ignored) {
        }
        return 0L;
    }

    private static double value(JSONObject types, String key, double fallback) {
        if (types == null) return fallback;
        JSONObject item = types.optJSONObject(key);
        if (item == null) return fallback;
        double value = item.optDouble("latest", Double.NaN);
        return Double.isNaN(value) ? fallback : value;
    }

    private String time(JSONObject types, String key) {
        if (types == null) return "";
        JSONObject item = types.optJSONObject(key);
        if (item == null) return "";
        long at = WearableFreshness.toMillis(item.optString("latest_at", ""));
        return at <= 0 ? "" : WearableFreshness.format(at);
    }

    private static String join(JSONArray array, String separator) {
        if (array == null) return "";
        StringBuilder out = new StringBuilder();
        for (int i = 0; i < array.length(); i++) {
            String value = DisplayText.clean(array.optString(i, ""));
            if (value.isEmpty()) continue;
            if (out.length() > 0) out.append(separator);
            out.append(value);
        }
        return out.toString();
    }

    private static String join(List<String> parts, String separator) {
        StringBuilder out = new StringBuilder();
        for (String part : parts) {
            if (part == null || part.trim().isEmpty()) continue;
            if (out.length() > 0) out.append(separator);
            out.append(part.trim());
        }
        return out.toString();
    }
}
