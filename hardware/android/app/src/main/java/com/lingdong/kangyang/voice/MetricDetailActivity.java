package com.lingdong.kangyang.voice;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.HorizontalScrollView;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.core.content.ContextCompat;
import androidx.core.widget.NestedScrollView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * 单个健康指标的详情页：点首页指标卡进入。
 *
 * <p>参考主流健康 App 的指标详情：大数值 + 更新时间、日/周/月趋势图、统计（平均/最高/最低/次数）、
 * 分期分级与解读建议。数据来自后端 /members/{id}/wearables/metrics（指标明细）；
 * 睡眠结构来自本机 RingDeviceStore（后端 sleep 只存总时长）。</p>
 */
public class MetricDetailActivity extends BaseActivity {
    public static final String EXTRA_METRIC = "metric";

    private String memberId = "";
    private String metric = "heart_rate";
    private int rangeDays = 1;

    private TextView bigValue;
    private TextView bigUnit;
    private TextView updated;
    private TextView classification;
    private TextView chartHint;
    /** task-25：趋势加载/分析统一橙色动态百分比。 */
    private AnalysisProgress chartProgress;
    private LinearLayout statsBox;
    private LinearLayout analysisBox;
    private MetricChartView chart;
    private LinearLayout summaryBox;
    private LinearLayout dayRow;
    private com.google.android.material.card.MaterialCardView summaryCard;
    private com.google.android.material.card.MaterialCardView dayCard;
    private LinearLayout dimensionsBox;
    private com.google.android.material.card.MaterialCardView dimensionsCard;
    private LinearLayout profileTagsRow;
    private LinearLayout profileBox;
    private com.google.android.material.card.MaterialCardView profileCard;
    private HealthContext healthContext;
    private MetricAnalysis.Result lastRich;
    private BpCalibrationStore bpCalibration;
    private LinearLayout calibrationBox;
    private com.google.android.material.card.MaterialCardView calibrationCard;
    private int lastBpSys;
    private int lastBpDia;
    private List<JSONObject> lastPoints;
    private JSONArray lastHistory;
    private final List<TextView> rangeButtons = new ArrayList<>();
    private BroadcastReceiver ringSyncReceiver;
    /** 统一刷新总线接收器（与首页同一机制）。 */
    private BroadcastReceiver refreshBusReceiver;
    private long lastBusRefreshAt;

    @Override
    protected void onStart() {
        super.onStart();
        ringSyncReceiver = new BroadcastReceiver() {
            @Override public void onReceive(Context context, Intent intent) {
                // 所有指标都要在穿戴同步后刷新，不能只刷新血压。
                loadData();
            }
        };
        ContextCompat.registerReceiver(this, ringSyncReceiver,
                new IntentFilter(RingAutoSync.ACTION_RING_SYNCED), ContextCompat.RECEIVER_NOT_EXPORTED);
        // 2026-12-12（用户强制）：下钻页必须与首页同一刷新机制。
        // 旧实现只监听 ACTION_RING_SYNCED，且 onResume 只刷新血压；
        // 结果是首页 82 bpm、点进来详情页还是半小时前的值。
        refreshBusReceiver = new BroadcastReceiver() {
            @Override public void onReceive(Context context, Intent intent) {
                if (WearableRefreshBus.shouldSkip(lastBusRefreshAt)) return;
                lastBusRefreshAt = System.currentTimeMillis();
                loadData();
                android.util.Log.i("MetricDetail", "bus refresh metric=" + metric
                        + " reason=" + (intent == null ? "" : intent.getStringExtra("reason")));
            }
        };
        ContextCompat.registerReceiver(this, refreshBusReceiver,
                new IntentFilter(WearableRefreshBus.ACTION_WEARABLE_DATA),
                ContextCompat.RECEIVER_NOT_EXPORTED);
    }

    @Override
    protected void onStop() {
        if (ringSyncReceiver != null) {
            try { unregisterReceiver(ringSyncReceiver); } catch (Throwable ignored) { }
            ringSyncReceiver = null;
        }
        if (refreshBusReceiver != null) {
            try { unregisterReceiver(refreshBusReceiver); } catch (Throwable ignored) { }
            refreshBusReceiver = null;
        }
        super.onStop();
    }

    @Override
    protected void onResume() {
        super.onResume();
        // 回到页面即按统一机制刷新：数据过期就强制刷新，5 分钟内直接复用当前视图。
        if (lastBusRefreshAt <= 0 || WearableRefreshBus.needsRefresh(this, lastBusRefreshAt)) {
            loadData();
        }
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        metric = getIntent().getStringExtra(EXTRA_METRIC);
        if (metric == null || metric.isEmpty()) metric = "heart_rate";
        memberId = new SessionStore(this).memberId();
        bpCalibration = new BpCalibrationStore(this);
        buildUi();
        renderCachedMetric();
        HealthContext.load(this, context -> {
            healthContext = context;
            if (lastPoints != null) renderRichAnalysis(lastPoints, lastHistory);
        });
        loadData();
    }

    private void buildUi() {
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setPadding(NativeUi.dp(this, 20), NativeUi.dp(this, 12), NativeUi.dp(this, 20), NativeUi.dp(this, 28));
        root.setBackgroundColor(getColor(R.color.care_bg));

        LinearLayout header = NativeUi.row(this);
        FrameLayout backBox = new FrameLayout(this);
        backBox.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 21));
        backBox.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(NativeUi.dp(this, 18), NativeUi.dp(this, 18), Gravity.CENTER));
        backBox.setOnClickListener(v -> finish());
        header.addView(backBox, new LinearLayout.LayoutParams(NativeUi.dp(this, 42), NativeUi.dp(this, 42)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(NativeUi.dp(this, 14), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "METRIC DETAIL"));
        titles.addView(NativeUi.title(this, titleOf(metric)));
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        // 大数值卡
        com.google.android.material.card.MaterialCardView valueCard = NativeUi.card(this);
        LinearLayout valueBody = NativeUi.column(this);
        valueBody.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 16), NativeUi.dp(this, 18), NativeUi.dp(this, 16));
        valueBody.addView(NativeUi.text(this, "最新值", 12,
                NativeUi.color(this, R.color.care_sub), false));
        LinearLayout valueRow = NativeUi.row(this);
        valueRow.setGravity(Gravity.CENTER_VERTICAL);
        bigValue = NativeUi.text(this, "--", 34, NativeUi.color(this, R.color.care_ink), true);
        bigUnit = NativeUi.text(this, unitOf(metric), 12, NativeUi.color(this, R.color.care_sub), false);
        LinearLayout.LayoutParams unitLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        unitLp.leftMargin = NativeUi.dp(this, 6);
        valueRow.addView(bigValue);
        valueRow.addView(bigUnit, unitLp);
        valueBody.addView(valueRow);
        LinearLayout metaRow = NativeUi.row(this);
        metaRow.setGravity(Gravity.CENTER_VERTICAL);
        classification = NativeUi.text(this, "", 11, NativeUi.color(this, R.color.care_purple_deep), true);
        updated = NativeUi.text(this, "正在读取本地最近数据…", 10, NativeUi.color(this, R.color.care_muted), false);
        LinearLayout.LayoutParams updatedLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        updatedLp.leftMargin = NativeUi.dp(this, 10);
        metaRow.addView(classification);
        metaRow.addView(updated, updatedLp);
        LinearLayout.LayoutParams metaLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        metaLp.topMargin = NativeUi.dp(this, 8);
        valueBody.addView(metaRow, metaLp);
        valueCard.addView(valueBody);
        root.addView(valueCard, cardLp());

        // 日/周/月切换
        LinearLayout rangeRow = NativeUi.row(this);
        String[] labels = {"日", "周", "月"};
        int[] days = {1, 7, 30};
        for (int i = 0; i < labels.length; i++) {
            final int day = days[i];
            TextView button = NativeUi.text(this, labels[i], 11,
                    NativeUi.color(this, R.color.care_sub), false);
            button.setGravity(Gravity.CENTER);
            button.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 16));
            button.setPadding(0, NativeUi.dp(this, 7), 0, NativeUi.dp(this, 7));
            button.setOnClickListener(v -> {
                rangeDays = day;
                updateRangeButtons();
                loadData();
            });
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
            if (i > 0) lp.leftMargin = NativeUi.dp(this, 8);
            rangeRow.addView(button, lp);
            rangeButtons.add(button);
        }
        LinearLayout.LayoutParams rangeLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        rangeLp.topMargin = NativeUi.dp(this, 12);
        root.addView(rangeRow, rangeLp);
        updateRangeButtons();

        // 趋势图卡
        com.google.android.material.card.MaterialCardView chartCard = NativeUi.card(this);
        LinearLayout chartBody = NativeUi.column(this);
        chartBody.setPadding(NativeUi.dp(this, 16), NativeUi.dp(this, 14), NativeUi.dp(this, 16), NativeUi.dp(this, 14));
        chartBody.addView(NativeUi.sectionTitle(this, "趋势"));
        chartHint = NativeUi.text(this, "正在读取最近趋势…", 10, NativeUi.color(this, R.color.care_muted), false);
        chartBody.addView(chartHint);
        chart = new MetricChartView(this);
        LinearLayout.LayoutParams chartLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, NativeUi.dp(this, 180));
        chartLp.topMargin = NativeUi.dp(this, 6);
        chartBody.addView(chart, chartLp);
        chartCard.addView(chartBody);
        root.addView(chartCard, cardLp());

        // 统计卡
        com.google.android.material.card.MaterialCardView statsCard = NativeUi.card(this);
        statsBox = NativeUi.column(this);
        statsBox.setPadding(NativeUi.dp(this, 16), NativeUi.dp(this, 14), NativeUi.dp(this, 16), NativeUi.dp(this, 14));
        statsBox.addView(NativeUi.sectionTitle(this, "统计"));
        // 多维分析卡（参考范围 + 状态）
        dimensionsCard = NativeUi.card(this);
        dimensionsBox = NativeUi.column(this);
        dimensionsBox.setPadding(NativeUi.dp(this, 16), NativeUi.dp(this, 14), NativeUi.dp(this, 16), NativeUi.dp(this, 14));
        dimensionsCard.addView(dimensionsBox);
        dimensionsCard.setVisibility(android.view.View.GONE);
        root.addView(dimensionsCard, cardLp());

        // 结合健康档案卡
        profileCard = NativeUi.card(this);
        LinearLayout profileBody = NativeUi.column(this);
        profileBody.setPadding(NativeUi.dp(this, 16), NativeUi.dp(this, 14), NativeUi.dp(this, 16), NativeUi.dp(this, 14));
        profileBody.addView(NativeUi.sectionTitle(this, "结合你的健康档案"));
        HorizontalScrollView tagScroll = new HorizontalScrollView(this);
        tagScroll.setHorizontalScrollBarEnabled(false);
        profileTagsRow = NativeUi.row(this);
        tagScroll.addView(profileTagsRow);
        profileBody.addView(tagScroll, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        profileBox = NativeUi.column(this);
        profileBody.addView(profileBox);
        profileCard.addView(profileBody);
        profileCard.setVisibility(android.view.View.GONE);
        root.addView(profileCard, cardLp());

        // 血压个人校准卡（仅血压详情页显示）
        calibrationCard = NativeUi.card(this);
        calibrationBox = NativeUi.column(this);
        calibrationBox.setPadding(NativeUi.dp(this, 16), NativeUi.dp(this, 14),
                NativeUi.dp(this, 16), NativeUi.dp(this, 14));
        calibrationCard.addView(calibrationBox);
        calibrationCard.setVisibility(android.view.View.GONE);
        root.addView(calibrationCard, cardLp());

        statsCard.addView(statsBox);
        root.addView(statsCard, cardLp());

        // 周/月总结卡 + 天级对比（日视图隐藏）
        summaryCard = NativeUi.card(this);
        summaryBox = NativeUi.column(this);
        summaryBox.setPadding(NativeUi.dp(this, 16), NativeUi.dp(this, 14), NativeUi.dp(this, 16), NativeUi.dp(this, 14));
        summaryCard.addView(summaryBox);
        summaryCard.setVisibility(android.view.View.GONE);
        root.addView(summaryCard, cardLp());

        dayCard = NativeUi.card(this);
        LinearLayout dayBody = NativeUi.column(this);
        dayBody.setPadding(NativeUi.dp(this, 16), NativeUi.dp(this, 14), NativeUi.dp(this, 16), NativeUi.dp(this, 14));
        dayBody.addView(NativeUi.sectionTitle(this, "天级对比"));
        HorizontalScrollView dayScroll = new HorizontalScrollView(this);
        dayScroll.setHorizontalScrollBarEnabled(false);
        dayRow = NativeUi.row(this);
        dayScroll.addView(dayRow);
        LinearLayout.LayoutParams dayScrollLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        dayScrollLp.topMargin = NativeUi.dp(this, 8);
        dayBody.addView(dayScroll, dayScrollLp);
        dayCard.addView(dayBody);
        dayCard.setVisibility(android.view.View.GONE);
        root.addView(dayCard, cardLp());

        // 解读卡
        com.google.android.material.card.MaterialCardView analysisCard = NativeUi.card(this);
        analysisBox = NativeUi.column(this);
        analysisBox.setPadding(NativeUi.dp(this, 16), NativeUi.dp(this, 14), NativeUi.dp(this, 16), NativeUi.dp(this, 14));
        analysisBox.addView(NativeUi.sectionTitle(this, "解读与建议"));
        analysisCard.addView(analysisBox);
        root.addView(analysisCard, cardLp());

        TextView caveat = NativeUi.text(this,
                "智能穿戴设备数据为 PPG 光电估算，血压/血氧/HRV 仅作趋势参考，临床测量优先；建议连续记录看趋势，不以单次值判断。",
                9, NativeUi.color(this, R.color.care_muted), false);
        LinearLayout.LayoutParams caveatLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        caveatLp.topMargin = NativeUi.dp(this, 12);
        root.addView(caveat, caveatLp);

        NestedScrollView scroll = NativeUi.scroll(this, root);
        setContentView(scroll);
    }

    private void updateRangeButtons() {
        int[] days = {1, 7, 30};
        for (int i = 0; i < rangeButtons.size(); i++) {
            TextView button = rangeButtons.get(i);
            boolean active = days[i] == rangeDays;
            button.setTextColor(getColor(active ? R.color.care_white : R.color.care_sub));
            button.setBackground(NativeUi.rounded(this,
                    getColor(active ? R.color.care_purple : R.color.care_surface), 16));
        }
    }

    /**
     * 先用本地最近一次落库值填大数值卡，再后台刷新；避免打开页面先看到“--/正在加载 5%”。
     */
    private void renderCachedMetric() {
        try {
            JSONObject cached = LocalDataDb.get(this).getMetric(memberId, metric);
            if (cached == null) {
                if (updated != null) updated.setText(UiTranslator.tr(MetricDetailActivity.this, "本地暂无缓存，正在同步最新数据…"));
                return;
            }
            String text = cached.optString("value_text", "").trim();
            if (text.isEmpty()) {
                double value = cached.optDouble("value", 0);
                text = formatValue((float) value);
            }
            if (bigValue != null && !text.isEmpty()) bigValue.setText(text);
            if (bigUnit != null) {
                String unit = cached.optString("unit", "").trim();
                if (!unit.isEmpty()) bigUnit.setText(unit);
            }
            long fetchedAt = cached.optLong("fetched_at", 0L);
            if (updated != null) {
                String time = android.text.format.DateFormat.format("HH:mm", fetchedAt).toString();
                updated.setText("本地最近数据 " + time + " · 每10分钟自动更新");
            }
        } catch (Throwable ignored) {
        }
    }

    private void loadData() {
        if (memberId.isEmpty()) return;
        if (chartProgress != null) {
            chartProgress.cancel();
            chartProgress = null;
        }
        chartProgress = null;
        chartHint.setText(UiTranslator.tr(MetricDetailActivity.this, "正在刷新最近趋势…"));
        String url = "/api/v1/members/" + memberId + "/wearables/metrics?days=" + rangeDays
                + "&limit=500&metric_type=" + android.net.Uri.encode(metric);
        new ApiClient(this).get(url, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                final JSONArray items = data.optJSONArray("items");
                if (rangeDays > 1 && !"blood_pressure".equals(metric)) {
                    // 周/月优先用后端日聚合（每天一个点），避免原始点稀疏导致趋势看不到。
                    String dailyUrl = "/api/v1/members/" + memberId + "/wearables/daily?metric_type="
                            + android.net.Uri.encode(metric) + "&days=" + rangeDays;
                    new ApiClient(MetricDetailActivity.this).get(dailyUrl, new ApiClient.JsonCallback() {
                        @Override public void onSuccess(JSONObject daily) {
                            JSONArray series = daily == null ? null : daily.optJSONArray("series");
                            JSONArray merged = mergeDailySeries(items, series);
                            loadHistoryAndRender(merged);
                        }

                        @Override public void onError(String message) {
                            loadHistoryAndRender(items);
                        }
                    });
                } else {
                    loadHistoryAndRender(items);
                }
            }

            @Override public void onError(String message) {
                if (chartProgress != null) {
                    chartProgress.fail("数据加载失败：" + NativeUi.prettyError(message));
                    chartProgress = null;
                } else {
                    chartHint.setText("数据加载失败：" + NativeUi.prettyError(message));
                }
            }
        });
    }

    /** 把 /wearables/daily 的日序列转为与 metrics 相同的点结构，供现有渲染复用。 */
    private JSONArray mergeDailySeries(JSONArray rawItems, JSONArray series) {
        if (series == null || series.length() == 0) return rawItems;
        JSONArray out = new JSONArray();
        java.util.HashSet<String> days = new java.util.HashSet<>();
        for (int i = 0; i < series.length(); i++) {
            JSONObject item = series.optJSONObject(i);
            if (item == null) continue;
            String date = item.optString("date", "");
            if (date.isEmpty() || days.contains(date)) continue;
            days.add(date);
            try {
                JSONObject point = new JSONObject();
                point.put("metric_type", metric);
                point.put("value", item.optDouble("value", 0d));
                point.put("value_text", date);
                point.put("start_at", date + "T00:00:00");
                out.put(point);
            } catch (Exception ignored) {
            }
        }
        return out.length() > 0 ? out : rawItems;
    }

    private void loadHistoryAndRender(final JSONArray items) {
        new ApiClient(MetricDetailActivity.this).get(
                "/api/v1/members/" + memberId + "/wearables/metrics?days=30&limit=500",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject history) {
                        render(items, history.optJSONArray("items"));
                    }

                    @Override public void onError(String message) {
                        render(items, null);
                    }
                });
    }

    private void render(JSONArray items, JSONArray historyItems) {
        if (chartProgress != null) {
            chartProgress.succeed();
            chartProgress = null;
        }
        if (items == null) items = new JSONArray();
        List<JSONObject> points = new ArrayList<>();
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item != null && metric.equals(item.optString("metric_type"))) points.add(item);
        }
        points.sort((a, b) -> a.optString("start_at").compareTo(b.optString("start_at")));
        if (points.isEmpty()) {
            renderEmpty();
            return;
        }
        lastPoints = points;
        lastHistory = historyItems;
        switch (metric) {
            case "blood_pressure":
                renderBloodPressure(points);
                break;
            case "sleep":
                renderSleep(points);
                break;
            case "steps":
            case "active_energy":
            case "distance":
                renderCumulative(points);
                break;
            default:
                renderPointMetric(points);
                break;
        }
        renderRichAnalysis(points, historyItems);
    }

    private void renderEmpty() {
        String name = titleOf(metric);
        bigValue.setText("--");
        classification.setText("");
        updated.setText(getString(R.string.lk_no_record));
        chartHint.setText(getString(R.string.lk_no_record));
        chart.setData(new float[0], null, null, false, "", "", 0, 1);
        statsBox.removeAllViews();
        statsBox.addView(NativeUi.sectionTitle(this, "统计"));
        statsBox.addView(NativeUi.body(this, "还没有采集到" + name + "数据。"));
        analysisBox.removeAllViews();
        analysisBox.addView(NativeUi.sectionTitle(this, "解读与建议"));
        if ("temperature".equals(metric)) {
            analysisBox.addView(NativeUi.body(this,
                    currentDeviceLabel() + " 不支持体温测量，因此没有体温数据。这是硬件限制，不是漏同步。"));
        } else if ("sleep".equals(metric)) {
            analysisBox.addView(NativeUi.body(this,
                    "还没有睡眠记录：请确认晚上佩戴智能穿戴设备，并在第二天打开 App 自动同步。"));
        } else {
            analysisBox.addView(NativeUi.body(this,
                    "建议佩戴智能穿戴设备并打开 App 同步；数据会自动按天归档。"));
        }
    }

    // ---------------------------------------------------------------
    // 点测量指标（心率/血氧/HRV/压力/体温）
    // ---------------------------------------------------------------
    private void renderPointMetric(List<JSONObject> points) {
        List<Float> values = new ArrayList<>();
        List<String> labels = new ArrayList<>();
        for (JSONObject p : points) {
            values.add((float) p.optDouble("value", 0));
            labels.add(labelFor(p.optString("start_at")));
        }
        float latestValue = values.get(values.size() - 1);
        String latestAt = points.get(points.size() - 1).optString("start_at");
        bigValue.setText(formatValue(latestValue));
        updated.setText("更新于 " + WearableFreshness.formatIso(latestAt));

        float min = Float.MAX_VALUE;
        float max = -Float.MAX_VALUE;
        double sum = 0;
        for (float v : values) {
            min = Math.min(min, v);
            max = Math.max(max, v);
            sum += v;
        }
        double avg = sum / values.size();
        classification.setText(classify(metric, latestValue, avg));

        // 图表 min/max 留边
        float chartMin = (float) Math.floor(Math.min(min, latestValue) * 0.85f);
        float chartMax = (float) Math.ceil(Math.max(max, latestValue) * 1.1f + 1);
        chart.setData(toArray(values), null, labels.toArray(new String[0]), false,
                titleOf(metric), "", Math.max(0, chartMin), chartMax);
        chartHint.setText(rangeLabel() + " · 共 " + values.size() + " 条记录，最新 " + labelFor(latestAt));

        java.util.LinkedHashMap<LocalDate, List<Float>> byDay = new java.util.LinkedHashMap<>();
        for (JSONObject p : points) {
            long millis = WearableFreshness.toMillis(p.optString("start_at"));
            if (millis <= 0) continue;
            LocalDate date = Instant.ofEpochMilli(millis).atZone(ZoneId.systemDefault()).toLocalDate();
            byDay.computeIfAbsent(date, k -> new ArrayList<>()).add((float) p.optDouble("value", 0));
        }
        List<DayValue> dayValues = new ArrayList<>();
        for (java.util.Map.Entry<LocalDate, List<Float>> entry : byDay.entrySet()) {
            double dayAvg = 0;
            for (float v : entry.getValue()) dayAvg += v;
            dayAvg /= entry.getValue().size();
            dayValues.add(new DayValue(dateLabel(entry.getKey()),
                    formatValue((float) dayAvg) + unitOf(metric), (float) dayAvg));
        }
        updateRangeExtras(dayValues, "");

        statsBox.removeAllViews();
        statsBox.addView(NativeUi.sectionTitle(this, "统计"));
        addStatRow("最新值", formatValue(latestValue) + unitOf(metric));
        addStatRow("平均值", String.format(Locale.CHINA, "%.1f", avg) + unitOf(metric));
        addStatRow("最高", formatValue(max) + unitOf(metric));
        addStatRow("最低", formatValue(min) + unitOf(metric));
        addStatRow("记录数", values.size() + " 条");

        analysisBox.removeAllViews();
        analysisBox.addView(NativeUi.sectionTitle(this, "解读与建议"));
        for (String line : analysisOf(metric, latestValue, avg, min, max, points.size())) {
            analysisBox.addView(NativeUi.body(this, "· " + line));
        }
    }

    // ---------------------------------------------------------------
    // 血压
    // ---------------------------------------------------------------
    private void renderBloodPressure(List<JSONObject> points) {
        List<Float> sys = new ArrayList<>();
        List<Float> dia = new ArrayList<>();
        List<String> labels = new ArrayList<>();
        List<String> ats = new ArrayList<>();
        float lastSys = 0, lastDia = 0;
        String latestAt = "";
        for (JSONObject p : points) {
            int s = p.optInt("systolic", 0);
            int d = p.optInt("diastolic", 0);
            if (s <= 0 || d <= 0) {
                String text = p.optString("value_text", "");
                String[] parts = text.split("/");
                if (parts.length == 2) {
                    try {
                        s = (int) Float.parseFloat(parts[0].trim());
                        d = (int) Float.parseFloat(parts[1].trim());
                    } catch (NumberFormatException ignored) {
                    }
                }
            }
            if (s <= 0 || d <= 0) continue;
            sys.add((float) s);
            dia.add((float) d);
            labels.add(labelFor(p.optString("start_at")));
            ats.add(p.optString("start_at"));
            lastSys = s;
            lastDia = d;
            latestAt = p.optString("start_at");
        }
        if (sys.isEmpty()) {
            renderEmpty();
            return;
        }
        int rawLastSys = (int) sys.get(sys.size() - 1).floatValue();
        int rawLastDia = (int) dia.get(dia.size() - 1).floatValue();
        boolean calibrated = bpCalibration != null && bpCalibration.hasCalibration();
        if (calibrated) {
            for (int i = 0; i < sys.size(); i++) {
                sys.set(i, (float) bpCalibration.calibratedSys(sys.get(i).intValue()));
                dia.set(i, (float) bpCalibration.calibratedDia(dia.get(i).intValue()));
            }
            lastSys = sys.get(sys.size() - 1);
            lastDia = dia.get(dia.size() - 1);
        }
        lastBpSys = rawLastSys;
        lastBpDia = rawLastDia;
        bigValue.setText(String.format(Locale.CHINA, "%.0f/%.0f", lastSys, lastDia));
        if (AnomalyNotifier.isAbnormalDisplay(metric, bigValue.getText().toString())) {
            bigValue.setTextColor(NativeUi.color(this, R.color.care_hermes_orange));
        }
        updated.setText("更新于 " + WearableFreshness.formatIso(latestAt));
        classification.setText(bpClass(lastSys, lastDia) + (calibrated ? " · 已校准" : ""));
        float min = Float.MAX_VALUE, max = -Float.MAX_VALUE;
        double sumS = 0, sumD = 0;
        for (int i = 0; i < sys.size(); i++) {
            sumS += sys.get(i);
            sumD += dia.get(i);
            min = Math.min(min, Math.min(sys.get(i), dia.get(i)));
            max = Math.max(max, Math.max(sys.get(i), dia.get(i)));
        }
        double avgS = sumS / sys.size();
        double avgD = sumD / dia.size();
        chart.setData(toArray(sys), toArray(dia), labels.toArray(new String[0]), false,
                "收缩压", "舒张压", 40, Math.max(150, max + 20));
        chartHint.setText(rangeLabel() + " · 共 " + sys.size() + " 次，最新 " + labelFor(latestAt));

        java.util.LinkedHashMap<LocalDate, List<Float[]>> byDay = new java.util.LinkedHashMap<>();
        for (int i = 0; i < sys.size(); i++) {
            LocalDate date = dayOf(ats.get(i));
            if (date == null) continue;
            byDay.computeIfAbsent(date, k -> new ArrayList<>()).add(new Float[]{sys.get(i), dia.get(i)});
        }
        List<DayValue> dayValues = new ArrayList<>();
        for (java.util.Map.Entry<LocalDate, List<Float[]>> entry : byDay.entrySet()) {
            double s = 0, d = 0;
            for (Float[] pair : entry.getValue()) {
                s += pair[0];
                d += pair[1];
            }
            s /= entry.getValue().size();
            d /= entry.getValue().size();
            dayValues.add(new DayValue(dateLabel(entry.getKey()),
                    String.format(Locale.CHINA, "%.0f/%.0f", s, d), (float) s));
        }
        updateRangeExtras(dayValues, String.format(Locale.CHINA, "%.0f/%.0f mmHg", avgS, avgD));

        statsBox.removeAllViews();
        statsBox.addView(NativeUi.sectionTitle(this, "统计"));
        addStatRow("最新", String.format(Locale.CHINA, "%.0f/%.0f mmHg", lastSys, lastDia));
        addStatRow("平均", String.format(Locale.CHINA, "%.0f/%.0f mmHg", avgS, avgD));
        addStatRow("最高收缩压", String.format(Locale.CHINA, "%.0f mmHg", maxOf(sys)));
        addStatRow("最高舒张压", String.format(Locale.CHINA, "%.0f mmHg", maxOf(dia)));
        addStatRow("测量次数", sys.size() + " 次");

        analysisBox.removeAllViews();
        analysisBox.addView(NativeUi.sectionTitle(this, "解读与建议"));
        analysisBox.addView(NativeUi.body(this, "· " + bpClass(lastSys, lastDia)
                + "（按中国高血压防治指南诊室血压分级，仅作参考，确诊需医生评估）。"));
        if (lastSys >= 140 || lastDia >= 90) {
            analysisBox.addView(NativeUi.body(this,
                    "· 多次静息测量偏高：建议每天固定时间测 2–3 次，连续 7 天记录后带数据就医复核，不要自行调整降压药。"));
        } else if (lastSys < 90 || lastDia < 60) {
            analysisBox.addView(NativeUi.body(this,
                    "· 血压偏低：注意起身缓慢、补水；如伴头晕乏力请就医。"));
        } else {
            analysisBox.addView(NativeUi.body(this,
                    "· 当前处于正常/正常高值范围，保持低盐饮食、规律作息，并每周固定时间复测。"));
        }
        analysisBox.addView(NativeUi.body(this,
                "· 智能穿戴设备血压为周期性估算值（实测全天几乎不变），需要准确实测请到「我的 → 智能穿戴设备」点「静息测一次血压」。"));
    }

    // ---------------------------------------------------------------
    // 睡眠
    // ---------------------------------------------------------------
    private void renderSleep(List<JSONObject> points) {
        List<Float> hours = new ArrayList<>();
        List<String> labels = new ArrayList<>();
        String latestAt = "";
        float latest = 0;
        for (JSONObject p : points) {
            float h = (float) p.optDouble("value", 0);
            if (h <= 0) continue;
            hours.add(h);
            labels.add(labelDay(p.optString("start_at")));
            latest = h;
            latestAt = p.optString("start_at");
        }
        if (hours.isEmpty()) {
            renderEmpty();
            return;
        }
        bigValue.setText(String.format(Locale.CHINA, "%.1f h", latest));
        updated.setText("更新于 " + WearableFreshness.formatIso(latestAt));

        JSONObject structure = new RingDeviceStore(getApplicationContext()).sleepStructure();
        int deep = structure == null ? -1 : structure.optInt("deep", -1);
        int light = structure == null ? -1 : structure.optInt("light", -1);
        int rem = structure == null ? -1 : structure.optInt("rem", -1);
        int wake = structure == null ? -1 : structure.optInt("wake", -1);
        String stageSource = currentDeviceLabel() + " 光电估算";
        // 系统 Health Connect（华为/三星等）有分期时优先展示，避免把 IZ18 的分期说成唯一真相。
        JSONObject hcStages = new SleepStageStore(getApplicationContext()).latest();
        if (hcStages != null) {
            int hcDeep = hcStages.optInt("deep", -1);
            int hcLight = hcStages.optInt("light", -1);
            int hcRem = hcStages.optInt("rem", -1);
            if (hcDeep > 0 || hcLight > 0 || hcRem >= 0) {
                deep = hcDeep;
                light = hcLight;
                rem = hcRem;
                stageSource = "Health Connect / 手机健康（华为等）"
                        + (hcStages.optString("date", "").isEmpty() ? "" : " · " + hcStages.optString("date", ""));
            }
        }
        if (deep > 0 && latest > 0) {
            double ratio = deep / (latest * 60.0) * 100;
            String deepClass = ratio < 15 ? "偏少" : ratio > 60 ? "偏多" : "正常";
            classification.setText(String.format(Locale.CHINA, "深睡占比 %.0f%% · %s", ratio, deepClass));
        } else {
            classification.setText("");
        }

        chart.setData(toArray(hours), null, labels.toArray(new String[0]), true,
                "睡眠时长", "", 0, Math.max(10, maxOf(hours) + 1));
        chartHint.setText(rangeLabel() + " · 共 " + hours.size() + " 晚，最新 " + labelFor(latestAt));

        java.util.LinkedHashMap<LocalDate, Float> byDay = new java.util.LinkedHashMap<>();
        for (JSONObject p : points) {
            float h = (float) p.optDouble("value", 0);
            LocalDate date = dayOf(p.optString("start_at"));
            if (date == null || h <= 0) continue;
            byDay.put(date, h); // 同一天多条时取后一条（通常更完整）
        }
        List<DayValue> dayValues = new ArrayList<>();
        for (java.util.Map.Entry<LocalDate, Float> entry : byDay.entrySet()) {
            dayValues.add(new DayValue(dateLabel(entry.getKey()),
                    String.format(Locale.CHINA, "%.1f h", entry.getValue()), entry.getValue()));
        }
        updateRangeExtras(dayValues, String.format(Locale.CHINA, "%.1f 小时", averageOf(hours)));

        double sum = 0;
        for (float h : hours) sum += h;
        double avg = sum / hours.size();
        statsBox.removeAllViews();
        statsBox.addView(NativeUi.sectionTitle(this, "统计"));
        addStatRow("最新一晚", String.format(Locale.CHINA, "%.1f 小时", latest));
        addStatRow("平均时长", String.format(Locale.CHINA, "%.1f 小时", avg));
        if (deep > 0) addStatRow("深睡", formatMinutes(deep));
        if (light > 0) addStatRow("浅睡", formatMinutes(light));
        if (rem >= 0) addStatRow("快速眼动", rem == 0 ? "0 分钟" : formatMinutes(rem));
        if (wake >= 0) addStatRow("清醒次数", wake + " 次");
        addStatRow("分期来源", stageSource);
        addStatRow("记录晚数", hours.size() + " 晚");

        analysisBox.removeAllViews();
        analysisBox.addView(NativeUi.sectionTitle(this, "解读与建议"));
        analysisBox.addView(NativeUi.body(this, "· 分期来源：" + stageSource
                + "。不同手表/戒指的深睡、浅睡、REM 算法不同，数值不能逐分钟直接对比；同一设备看 7–30 天趋势更有意义。"));
        if (latest < 6) {
            analysisBox.addView(NativeUi.body(this, "· 睡眠时长偏少（<6h），长期会增加心脑血管与代谢风险。"));
        } else if (latest > 10) {
            analysisBox.addView(NativeUi.body(this, "· 睡眠时长偏长（>10h），如伴白天乏力建议排查睡眠质量问题。"));
        } else {
            analysisBox.addView(NativeUi.body(this, "· 睡眠时长在 6–10 小时正常范围内，继续保持规律作息。"));
        }
        if (deep > 0) {
            double ratio = deep / (latest * 60.0) * 100;
            analysisBox.addView(NativeUi.body(this, String.format(Locale.CHINA,
                    "· 深睡比例约 %.0f%%（参考 20–60%%）；深睡有利于体力恢复，比例过低可尝试睡前减少屏幕/咖啡因。", ratio)));
        }
        if (rem >= 0 && latest > 0) {
            double ratio = rem / (latest * 60.0) * 100;
            String status = rem == 0 ? "可能未开启科学睡眠/PPG" : ratio < 15 ? "偏少" : ratio > 25 ? "偏多" : "正常";
            analysisBox.addView(NativeUi.body(this, String.format(Locale.CHINA,
                    "· 快速眼动约 %.0f%%（参考 15–25%%），%s；REM 与记忆巩固、情绪调节相关，设备估算仅供趋势参考。",
                    ratio, status)));
        }
        if (wake > 1) {
            analysisBox.addView(NativeUi.body(this,
                    "· 夜间清醒 " + wake + " 次，偏多；注意睡前少饮水、保持卧室安静黑暗。"));
        }
        analysisBox.addView(NativeUi.body(this,
                "· 睡眠结构需智能穿戴设备整晚佩戴；如长期打鼾/憋醒，建议做睡眠呼吸监测。"));
    }

    // ---------------------------------------------------------------
    // 步数 / 卡路里 / 距离
    // ---------------------------------------------------------------
    private void renderCumulative(List<JSONObject> points) {
        // 按本地日期聚合（后端记录是增量）
        java.util.LinkedHashMap<String, Float> byDay = new java.util.LinkedHashMap<>();
        for (int i = rangeDays - 1; i >= 0; i--) {
            byDay.put(LocalDate.now().minusDays(i).toString(), 0f);
        }
        for (JSONObject p : points) {
            long millis = WearableFreshness.toMillis(p.optString("start_at"));
            if (millis <= 0) continue;
            String day = Instant.ofEpochMilli(millis).atZone(ZoneId.systemDefault()).toLocalDate().toString();
            if (!byDay.containsKey(day)) continue;
            byDay.put(day, byDay.get(day) + (float) p.optDouble("value", 0));
        }
        float[] values = new float[byDay.size()];
        String[] labels = new String[byDay.size()];
        int idx = 0;
        for (String day : byDay.keySet()) {
            values[idx] = byDay.get(day);
            labels[idx] = day.length() >= 10 ? day.substring(5) : day;
            idx++;
        }
        float latest = 0;
        if (values.length > 0) latest = values[values.length - 1];
        bigValue.setText(metric.equals("distance")
                ? String.format(Locale.CHINA, "%.2f", latest)
                : String.format(Locale.CHINA, "%,.0f", latest));
        updated.setText(rangeDays == 1 ? "今日累计" : "最近一天");
        classification.setText(metric.equals("steps") ? stepClass(latest) : "");
        chart.setData(values, null, labels, true, titleOf(metric), "", 0, Math.max(1, maxOf(values) * 1.15f));
        chartHint.setText(rangeLabel() + " · 按本地日期汇总");

        List<DayValue> cumulativeDays = new ArrayList<>();
        for (java.util.Map.Entry<String, Float> entry : byDay.entrySet()) {
            LocalDate date = LocalDate.parse(entry.getKey());
            cumulativeDays.add(new DayValue(dateLabel(date),
                    formatCumulative(entry.getValue()), entry.getValue()));
        }
        updateRangeExtras(cumulativeDays, "");
        statsBox.removeAllViews();
        statsBox.addView(NativeUi.sectionTitle(this, "统计"));
        double sum = 0;
        for (float v : values) sum += v;
        addStatRow("最近一天", formatCumulative(latest));
        addStatRow("合计", formatCumulative((float) sum));
        addStatRow("日均", formatCumulative((float) (sum / Math.max(1, values.length))));
        addStatRow("有数据天数", countPositive(values) + " 天");
        analysisBox.removeAllViews();
        analysisBox.addView(NativeUi.sectionTitle(this, "解读与建议"));
        if (metric.equals("steps")) {
            if (latest < 3000) {
                analysisBox.addView(NativeUi.body(this, "· 今天步数偏少（<3000），建议增加日常步行，目标 6000–8000 步。"));
            } else if (latest < 6000) {
                analysisBox.addView(NativeUi.body(this, "· 今天步数接近目标，继续增加 1000–2000 步更佳。"));
            } else {
                analysisBox.addView(NativeUi.body(this, "· 今天步数达标，保持规律活动。"));
            }
            analysisBox.addView(NativeUi.body(this,
                    "· 步数只统计智能穿戴设备佩戴时段，放桌上/没戴的时间不计入，数值会比手环略少。"));
        } else {
            analysisBox.addView(NativeUi.body(this,
                    "· 数值为智能穿戴设备按日累计的活动消耗，适合看趋势，不适合精确计算热量。"));
        }
    }

    // ---------------------------------------------------------------
    // 辅助
    // ---------------------------------------------------------------
    private void addStatRow(String label, String value) {
        LinearLayout row = NativeUi.row(this);
        row.setGravity(Gravity.CENTER_VERTICAL);
        LinearLayout.LayoutParams rowLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        rowLp.topMargin = NativeUi.dp(this, 8);
        row.addView(NativeUi.text(this, label, 11, NativeUi.color(this, R.color.care_sub), false),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        row.addView(NativeUi.text(this, value, 12, NativeUi.color(this, R.color.care_ink), true));
        statsBox.addView(row, rowLp);
    }

    /** 周/月总结卡 + 天级对比横向滑动列表；日视图隐藏。 */
    private void updateRangeExtras(List<DayValue> days, String avgText) {
        if (summaryCard == null || dayCard == null) return;
        if (rangeDays == 1 || days == null || days.isEmpty()) {
            summaryCard.setVisibility(android.view.View.GONE);
            dayCard.setVisibility(android.view.View.GONE);
            return;
        }
        summaryCard.setVisibility(android.view.View.VISIBLE);
        dayCard.setVisibility(android.view.View.VISIBLE);
        summaryBox.removeAllViews();
        summaryBox.addView(NativeUi.sectionTitle(this, rangeDays == 7 ? "本周总结" : "本月总结"));
        double sum = 0;
        DayValue max = null;
        DayValue min = null;
        for (DayValue day : days) {
            sum += day.value;
            if (max == null || day.value > max.value) max = day;
            if (min == null || day.value < min.value) min = day;
        }
        double avg = sum / days.size();
        addSummaryLine("平均", avgText == null || avgText.isEmpty() ? formatDayAverage(avg) : avgText);
        if (max != null) addSummaryLine("最高", max.valueText + "（" + max.label + "）");
        if (min != null) addSummaryLine("最低", min.valueText + "（" + min.label + "）");
        addSummaryLine("数据天数", days.size() + " 天");
        if (days.size() >= 2) {
            DayValue last = days.get(days.size() - 1);
            DayValue prev = days.get(days.size() - 2);
            float diff = last.value - prev.value;
            String sign = diff >= 0 ? "+" : "";
            addSummaryLine("较上一日", sign + formatDayDelta(diff) + "（" + prev.label + "→" + last.label + "）");
        }
        dayRow.removeAllViews();
        for (int i = 0; i < days.size(); i++) {
            DayValue day = days.get(i);
            LinearLayout cell = NativeUi.column(this);
            cell.setGravity(Gravity.CENTER);
            cell.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 12));
            cell.setPadding(NativeUi.dp(this, 8), NativeUi.dp(this, 10),
                    NativeUi.dp(this, 8), NativeUi.dp(this, 10));
            cell.addView(NativeUi.text(this, day.label, 9,
                    NativeUi.color(this, R.color.care_sub), false));
            LinearLayout.LayoutParams valueLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            valueLp.topMargin = NativeUi.dp(this, 4);
            cell.addView(NativeUi.text(this, day.valueText, 12,
                    NativeUi.color(this, R.color.care_ink), true), valueLp);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    NativeUi.dp(this, 96), ViewGroup.LayoutParams.WRAP_CONTENT);
            if (i > 0) lp.leftMargin = NativeUi.dp(this, 8);
            dayRow.addView(cell, lp);
        }
    }

    private void addSummaryLine(String label, String value) {
        LinearLayout row = NativeUi.row(this);
        row.setGravity(Gravity.CENTER_VERTICAL);
        LinearLayout.LayoutParams rowLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        rowLp.topMargin = NativeUi.dp(this, 8);
        row.addView(NativeUi.text(this, label, 11, NativeUi.color(this, R.color.care_sub), false),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        row.addView(NativeUi.text(this, value, 12, NativeUi.color(this, R.color.care_ink), true));
        summaryBox.addView(row, rowLp);
    }

    private static final class DayValue {
        final String label;
        final String valueText;
        final float value;

        DayValue(String label, String valueText, float value) {
            this.label = label;
            this.valueText = valueText;
            this.value = value;
        }
    }

    private String dateLabel(LocalDate date) {
        String text = String.format(Locale.CHINA, "%02d-%02d", date.getMonthValue(), date.getDayOfMonth());
        return date.equals(LocalDate.now()) ? text + " 今天" : text;
    }

    private String formatDayAverage(double avg) {
        if (metric.equals("distance")) return String.format(Locale.CHINA, "%.2f km", avg);
        if (metric.equals("sleep")) return String.format(Locale.CHINA, "%.1f h", avg);
        if (metric.equals("temperature")) return String.format(Locale.CHINA, "%.1f ℃", avg);
        if (metric.equals("steps")) return String.format(Locale.CHINA, "%,.0f 步", avg);
        if (metric.equals("active_energy")) return String.format(Locale.CHINA, "%,.0f kcal", avg);
        return String.format(Locale.CHINA, "%.1f", avg) + unitOf(metric);
    }

    private String formatDayDelta(float diff) {
        if (metric.equals("distance")) return String.format(Locale.CHINA, "%.2f km", diff);
        if (metric.equals("sleep")) return String.format(Locale.CHINA, "%.1f h", diff);
        if (metric.equals("steps")) return String.format(Locale.CHINA, "%,.0f 步", diff);
        if (metric.equals("active_energy")) return String.format(Locale.CHINA, "%,.0f kcal", diff);
        return String.format(Locale.CHINA, "%.1f", diff) + unitOf(metric);
    }

    private String titleOf(String key) {
        switch (key) {
            case "heart_rate": return "心率";
            case "blood_pressure": return "血压";
            case "spo2": return "血氧";
            case "hrv": return "HRV（心率变异性）";
            case "temperature": return "体温";
            case "stress": return "压力";
            case "sleep": return "睡眠";
            case "steps": return "步数";
            case "active_energy": return "卡路里";
            case "distance": return "距离";
            default: return "健康指标";
        }
    }

    private String unitOf(String key) {
        switch (key) {
            case "heart_rate": return "bpm";
            case "blood_pressure": return "mmHg";
            case "spo2": return "%";
            case "hrv": return "ms";
            case "temperature": return "℃";
            case "stress": return "分";
            case "sleep": return "h";
            case "steps": return "步";
            case "active_energy": return "kcal";
            case "distance": return "km";
            default: return "";
        }
    }

    private String rangeLabel() {
        if (rangeDays == 1) return "今天";
        if (rangeDays == 7) return "最近 7 天";
        return "最近 30 天";
    }

    private String classify(String key, float latest, double avg) {
        switch (key) {
            case "heart_rate":
                return latest < 50 ? "偏慢" : latest < 60 ? "静息偏慢" : latest <= 100 ? "正常范围" : "偏快";
            case "spo2":
                return latest >= 95 ? "正常" : latest >= 90 ? "偏低" : "明显偏低，请就医";
            case "hrv":
                return "个体差异大，看趋势";
            case "stress":
                return latest < 30 ? "放松" : latest < 60 ? "正常" : latest < 80 ? "中等" : "偏高";
            case "temperature":
                return "";
            default:
                return "";
        }
    }

    private List<String> analysisOf(String key, float latest, double avg, float min, float max, int count) {
        List<String> lines = new ArrayList<>();
        switch (key) {
            case "heart_rate":
                lines.add("最新心率 " + formatValue(latest) + " bpm，范围 " + formatValue(min) + "–" + formatValue(max) + " bpm。");
                if (latest > 100) lines.add("静息心率偏快（>100），如持续存在并伴心悸/胸闷，建议心内科就诊。");
                else if (latest < 50) lines.add("静息心率偏慢（<50），若伴头晕/乏力建议评估；运动人群可偏低。");
                else lines.add("静息心率在 60–100 的正常区间，可结合运动与情绪观察波动。");
                lines.add("智能穿戴设备记录的是每 5–30 分钟的周期值，不是实时连续心率。");
                break;
            case "spo2":
                lines.add("最新血氧 " + formatValue(latest) + "%，范围 " + formatValue(min) + "–" + formatValue(max) + "%。");
                if (latest < 90) lines.add("血氧明显偏低，请复测并尽快就医；智能穿戴设备光电估算受手部温度/晃动影响。");
                else if (latest < 95) lines.add("血氧偏低，注意复测与保暖；如持续偏低请就医。");
                else lines.add("血氧在正常范围（≥95%），继续观察夜间数据。");
                break;
            case "hrv":
                lines.add("最新 HRV " + formatValue(latest) + " ms，平均 " + String.format(Locale.CHINA, "%.0f", avg) + " ms。");
                lines.add("HRV 个体差异大，建议对比自己的长期基线：持续下降常提示疲劳/压力/睡眠不足。");
                break;
            case "stress":
                lines.add("最新压力 " + formatValue(latest) + " 分，平均 " + String.format(Locale.CHINA, "%.0f", avg) + " 分。");
                if (latest >= 80) lines.add("压力偏高，建议安排放松训练、规律作息，必要时寻求心理支持。");
                else if (latest >= 60) lines.add("压力中等，注意劳逸结合与睡眠。");
                else lines.add("压力在放松/正常区间，保持当前节奏。");
                break;
            case "temperature":
                lines.add("最新体温 " + formatValue(latest) + " °C，范围 " + formatValue(min)
                        + "–" + formatValue(max) + " °C。");
                if (latest >= 37.3) {
                    lines.add("体温偏高；先静息复测，若持续偏高或伴畏寒/咳嗽/乏力，建议就医。");
                } else if (latest < 36.0) {
                    lines.add("体温偏低；注意保暖复测，持续偏低并伴乏力/怕冷建议评估。");
                } else {
                    lines.add("体温在常见范围（36.0–37.2 °C），继续按时段观察趋势。");
                }
                lines.add("智能穿戴设备体温为体表估算，发热判断请用体温计；部分型号不支持体温。");
                break;
            default:
                lines.add("最新值 " + formatValue(latest) + unitOf(key) + "，共 " + count + " 条记录。");
                break;
        }
        return lines;
    }

    private String bpClass(float sys, float dia) {
        if (sys < 90 || dia < 60) return "偏低";
        if (sys < 120 && dia < 80) return "正常";
        if (sys < 140 && dia < 90) return "正常高值";
        if (sys < 160 && dia < 100) return "1 级（轻度）";
        if (sys < 180 && dia < 110) return "2 级（中度）";
        return "3 级（重度）";
    }

    private String stepClass(float steps) {
        if (steps <= 0) return "";
        if (steps < 3000) return "偏少";
        if (steps < 6000) return "接近目标";
        return "达标";
    }

    private String labelFor(String iso) {
        long millis = WearableFreshness.toMillis(iso);
        if (millis <= 0) return "";
        LocalDateTime time = LocalDateTime.ofInstant(Instant.ofEpochMilli(millis), ZoneId.systemDefault());
        if (rangeDays == 1) return String.format(Locale.CHINA, "%02d:%02d", time.getHour(), time.getMinute());
        return String.format(Locale.CHINA, "%02d-%02d", time.getMonthValue(), time.getDayOfMonth());
    }

    private String labelDay(String iso) {
        long millis = WearableFreshness.toMillis(iso);
        if (millis <= 0) return "";
        LocalDateTime time = LocalDateTime.ofInstant(Instant.ofEpochMilli(millis), ZoneId.systemDefault());
        return String.format(Locale.CHINA, "%02d-%02d", time.getMonthValue(), time.getDayOfMonth());
    }

    private static LocalDate dayOf(String iso) {
        long millis = WearableFreshness.toMillis(iso);
        if (millis <= 0) return null;
        return Instant.ofEpochMilli(millis).atZone(ZoneId.systemDefault()).toLocalDate();
    }

    private static double averageOf(List<Float> values) {
        if (values == null || values.isEmpty()) return 0;
        double sum = 0;
        for (float v : values) sum += v;
        return sum / values.size();
    }

    private String formatValue(float value) {
        if (metric.equals("temperature")) return String.format(Locale.CHINA, "%.1f", value);
        return String.format(Locale.CHINA, "%.0f", value);
    }

    private String formatMinutes(int minutes) {
        if (minutes <= 0) return "--";
        return (minutes / 60) + "h " + (minutes % 60) + "m";
    }

    private String formatCumulative(float value) {
        if (metric.equals("distance")) return String.format(Locale.CHINA, "%.2f km", value);
        if (metric.equals("active_energy")) return String.format(Locale.CHINA, "%,.0f kcal", value);
        return String.format(Locale.CHINA, "%,.0f 步", value);
    }

    private static float[] toArray(List<Float> values) {
        float[] array = new float[values.size()];
        for (int i = 0; i < values.size(); i++) array[i] = values.get(i);
        return array;
    }

    private static float maxOf(List<Float> values) {
        float max = 0;
        for (float v : values) max = Math.max(max, v);
        return max;
    }

    private static float maxOf(float[] values) {
        float max = 0;
        for (float v : values) max = Math.max(max, v);
        return max;
    }

    private static int countPositive(float[] values) {
        int count = 0;
        for (float v : values) if (v > 0) count++;
        return count;
    }

    /** 多维分析 + 结合健康档案 + 深度解读渲染。 */
    private void renderRichAnalysis(List<JSONObject> points, JSONArray historyItems) {
        List<JSONObject> history = new ArrayList<>();
        if (historyItems != null) {
            for (int i = 0; i < historyItems.length(); i++) {
                JSONObject item = historyItems.optJSONObject(i);
                if (item != null) history.add(item);
            }
        }
        JSONObject structure = new RingDeviceStore(getApplicationContext()).sleepStructure();
        MetricAnalysis.Result rich = MetricAnalysis.analyze(metric, points, history, structure, healthContext);
        lastRich = rich;
        highlightIfAbnormal();
        if ("blood_pressure".equals(metric) && bpCalibration != null) {
            if (lastBpSys > 0) {
                int calSys = bpCalibration.calibratedSys(lastBpSys);
                int calDia = bpCalibration.calibratedDia(lastBpDia);
                rich.dims.add(new MetricAnalysis.Dim("校准置信度",
                        bpCalibration.confidenceLabel(), bpCalibration.hasCalibration() ? "已校准" : "建议校准",
                        "2–3 次血压计对照", bpCalibration.hasCalibration()
                        ? MetricAnalysis.TONE_GOOD : MetricAnalysis.TONE_WARN));
                if (bpCalibration.hasCalibration()) {
                    rich.dims.add(new MetricAnalysis.Dim("校准后估算",
                            String.format(Locale.CHINA, "%d/%d mmHg", calSys, calDia),
                            String.format(Locale.CHINA, "偏移 %+d/%+d", bpCalibration.sysOffset(), bpCalibration.diaOffset()),
                            "个人校准，仅作趋势参考", MetricAnalysis.TONE_WARN));
                    rich.findings.add(String.format(Locale.CHINA,
                            "个人校准后估算 %d/%d mmHg（基于 %d 次血压计对照，偏移 %+d/%+d mmHg，%s）。",
                            calSys, calDia, bpCalibration.sampleCount(), bpCalibration.sysOffset(),
                            bpCalibration.diaOffset(), bpCalibration.calibratedDate()));
                } else {
                    rich.findings.add("尚未做个人校准：智能穿戴设备血压存在个人偏差，建议用上臂式血压计做 2–3 次静息对照后校准。");
                }
            }
        }

        // 多维分析：数值 + 状态 + 参考范围
        dimensionsBox.removeAllViews();
        dimensionsBox.addView(NativeUi.sectionTitle(this, "多维分析"));
        if (rich.headline != null && !rich.headline.isEmpty()) {
            TextView headline = NativeUi.text(this, rich.headline, 13,
                    NativeUi.color(this, R.color.care_purple_deep), true);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = NativeUi.dp(this, 8);
            dimensionsBox.addView(headline, lp);
        }
        if (!rich.dims.isEmpty()) {
            LinearLayout row = null;
            for (int i = 0; i < rich.dims.size(); i++) {
                MetricAnalysis.Dim dim = rich.dims.get(i);
                if (i % 2 == 0) {
                    row = NativeUi.row(this);
                    LinearLayout.LayoutParams rowLp = new LinearLayout.LayoutParams(
                            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                    rowLp.topMargin = NativeUi.dp(this, 8);
                    dimensionsBox.addView(row, rowLp);
                }
                LinearLayout tile = NativeUi.column(this);
                tile.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 12));
                tile.setPadding(NativeUi.dp(this, 10), NativeUi.dp(this, 10),
                        NativeUi.dp(this, 10), NativeUi.dp(this, 10));
                tile.addView(NativeUi.text(this, dim.label, 9,
                        NativeUi.color(this, R.color.care_sub), false));
                LinearLayout.LayoutParams valueLp = new LinearLayout.LayoutParams(
                        ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                valueLp.topMargin = NativeUi.dp(this, 3);
                tile.addView(NativeUi.text(this, dim.value, 14,
                        NativeUi.color(this, R.color.care_ink), true), valueLp);
                if (dim.status != null && !dim.status.isEmpty()) {
                    tile.addView(NativeUi.text(this, dim.status, 9, toneColor(dim.tone), true));
                }
                if (dim.reference != null && !dim.reference.isEmpty()) {
                    tile.addView(NativeUi.text(this, "参考 " + dim.reference, 9, NativeUi.color(this, R.color.care_muted), false));
                }
                LinearLayout.LayoutParams tileLp = new LinearLayout.LayoutParams(
                        0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
                if (i % 2 == 1) tileLp.leftMargin = NativeUi.dp(this, 8);
                row.addView(tile, tileLp);
            }
            dimensionsCard.setVisibility(android.view.View.VISIBLE);
        } else {
            dimensionsCard.setVisibility(android.view.View.GONE);
        }

        // 结合健康档案
        boolean hasProfile = healthContext != null && healthContext.loaded
                && (!rich.profileTags.isEmpty() || !rich.personalized.isEmpty());
        if (hasProfile) {
            profileCard.setVisibility(android.view.View.VISIBLE);
            profileTagsRow.removeAllViews();
            for (int i = 0; i < rich.profileTags.size(); i++) {
                TextView chip = NativeUi.text(this, rich.profileTags.get(i), 9,
                        NativeUi.color(this, R.color.care_purple_deep), false);
                chip.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_lavender), 12));
                chip.setPadding(NativeUi.dp(this, 10), NativeUi.dp(this, 5),
                        NativeUi.dp(this, 10), NativeUi.dp(this, 5));
                LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                        ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                if (i > 0) lp.leftMargin = NativeUi.dp(this, 6);
                profileTagsRow.addView(chip, lp);
            }
            profileBox.removeAllViews();
            for (String line : rich.personalized) {
                TextView body = NativeUi.body(this, "· " + line);
                LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                        ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                lp.topMargin = NativeUi.dp(this, 8);
                profileBox.addView(body, lp);
            }
        } else {
            profileCard.setVisibility(android.view.View.GONE);
        }

        // 深度解读
        analysisBox.removeAllViews();
        analysisBox.addView(NativeUi.sectionTitle(this, "解读与建议"));
        addAnalysisSection("关键发现", rich.findings);
        addAnalysisSection("改善建议", rich.suggestions);
        addAnalysisSection("数据说明", rich.notes);
        if (rich.referenceSource != null && !rich.referenceSource.isEmpty()) {
            TextView source = NativeUi.text(this, rich.referenceSource, 9,
                    NativeUi.color(this, R.color.care_muted), false);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = NativeUi.dp(this, 10);
            analysisBox.addView(source, lp);
        }
        com.google.android.material.button.MaterialButton aiButton =
                NativeUi.primaryButton(this, "AI 深度解读这个指标");
        LinearLayout.LayoutParams aiLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        aiLp.topMargin = NativeUi.dp(this, 14);
        aiButton.setOnClickListener(v -> openAiChat());
        analysisBox.addView(aiButton, aiLp);
        refreshCalibrationCard();
        autoArchiveMetricAnalysis(rich);
    }

    /** 异常数值用爱马仕橙加粗（任何指标）。 */
    private void highlightIfAbnormal() {
        if (bigValue == null) return;
        boolean abnormal = AnomalyNotifier.isAbnormalDisplay(metric, bigValue.getText().toString());
        bigValue.setTextColor(NativeUi.color(this,
                abnormal ? R.color.care_hermes_orange : R.color.care_ink));
        if (classification != null) {
            classification.setTextColor(NativeUi.color(this,
                    abnormal ? R.color.care_hermes_orange : R.color.care_sub));
        }
    }

    /** 详情页深度解读自动归档（同一内容不重复写）。 */
    private void autoArchiveMetricAnalysis(MetricAnalysis.Result rich) {
        try {
            StringBuilder sb = new StringBuilder();
            if (rich.headline != null) sb.append(rich.headline).append("\n");
            if (rich.findings != null && !rich.findings.isEmpty()) {
                sb.append("关键发现：").append(String.join("；", rich.findings)).append("\n");
            }
            if (rich.suggestions != null && !rich.suggestions.isEmpty()) {
                sb.append("建议：").append(String.join("；", rich.suggestions));
            }
            JSONObject details = new JSONObject();
            details.put("metric", metric);
            details.put("headline", rich.headline == null ? "" : rich.headline);
            HealthArchiveAuto.save(this, "metric_analysis",
                    "指标解读：" + metricLabel(metric), sb.toString(), details,
                    "metric_" + metric);
        } catch (Exception ignored) {
        }
    }

    private String metricLabel(String key) {
        if ("heart_rate".equals(key)) return "心率";
        if ("blood_pressure".equals(key)) return "血压";
        if ("spo2".equals(key)) return "血氧";
        if ("hrv".equals(key)) return "HRV";
        if ("temperature".equals(key)) return "体温";
        if ("stress".equals(key)) return "压力";
        if ("sleep".equals(key)) return "睡眠";
        if ("steps".equals(key)) return "步数";
        if ("active_energy".equals(key)) return "卡路里";
        if ("distance".equals(key)) return "距离";
        return key;
    }

    /** 血压个人校准卡：展示偏移/置信度/校准后估算，提供校准/重校/清除。 */
    private void refreshCalibrationCard() {
        if (calibrationCard == null || calibrationBox == null) return;
        if (!"blood_pressure".equals(metric)) {
            calibrationCard.setVisibility(android.view.View.GONE);
            return;
        }
        calibrationCard.setVisibility(android.view.View.VISIBLE);
        calibrationBox.removeAllViews();
        calibrationBox.addView(NativeUi.sectionTitle(this, "血压个人校准"));
        boolean calibrated = bpCalibration != null && bpCalibration.hasCalibration();
        if (calibrated) {
            int calSys = bpCalibration.calibratedSys(lastBpSys);
            int calDia = bpCalibration.calibratedDia(lastBpDia);
            TextView summary = NativeUi.body(this, String.format(Locale.CHINA,
                    "已校准：智能穿戴设备原始 %d/%d mmHg → 校准后 %d/%d mmHg\n个人偏移 %+d/%+d mmHg · %d 次对照 · %s\n校准置信度：%s",
                    lastBpSys, lastBpDia, calSys, calDia, bpCalibration.sysOffset(),
                    bpCalibration.diaOffset(), bpCalibration.sampleCount(),
                    bpCalibration.calibratedDate(), bpCalibration.confidenceLabel()));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = NativeUi.dp(this, 8);
            calibrationBox.addView(summary, lp);
            String lastPair = bpCalibration.lastPairText();
            if (!lastPair.isEmpty()) {
                TextView pairView = NativeUi.text(this, lastPair, 10,
                        NativeUi.color(this, R.color.care_sub), false);
                LinearLayout.LayoutParams pairLp = new LinearLayout.LayoutParams(
                        ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                pairLp.topMargin = NativeUi.dp(this, 4);
                calibrationBox.addView(pairView, pairLp);
            }
            String avgDev = bpCalibration.averageDeviationText();
            if (!avgDev.isEmpty()) {
                calibrationBox.addView(NativeUi.text(this, avgDev, 10,
                        NativeUi.color(this, R.color.care_muted), false));
            }
        } else {
            TextView tips = NativeUi.body(this,
                    "智能穿戴设备血压是光电估算，存在个人偏差（实测可能全天几乎不变）。"
                            + "用上臂式血压计静息测 2–3 次，把读数填进来生成个人校准；校准只影响 App 展示与趋势解读，不改写原始记录。");
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = NativeUi.dp(this, 8);
            calibrationBox.addView(tips, lp);
        }
        LinearLayout buttons = NativeUi.row(this);
        LinearLayout.LayoutParams rowLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        rowLp.topMargin = NativeUi.dp(this, 10);
        com.google.android.material.button.MaterialButton calibrate = NativeUi.primaryButton(this,
                calibrated ? "重新校准" : "校准智能穿戴设备血压");
        calibrate.setOnClickListener(v -> showBpCalibrationDialog());
        buttons.addView(calibrate, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, calibrated ? 1f : 1f));
        if (calibrated) {
            com.google.android.material.button.MaterialButton clear = NativeUi.ghostButton(this, "清除校准");
            LinearLayout.LayoutParams clearLp = new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
            clearLp.leftMargin = NativeUi.dp(this, 8);
            clear.setOnClickListener(v -> {
                bpCalibration.clear();
                refreshCalibrationCard();
                if (lastPoints != null) renderRichAnalysis(lastPoints, lastHistory);
                loadData();
                NativeUi.toast(this, "已清除血压校准");
            });
            buttons.addView(clear, clearLp);
        }
        calibrationBox.addView(buttons, rowLp);
        NativeUi.text(this, "", 1, NativeUi.color(this, R.color.care_bg), false);
    }

    private void showBpCalibrationDialog() {
        if (lastBpSys <= 0 || lastBpDia <= 0) {
            NativeUi.toast(this, "请先等待血压数据加载");
            return;
        }
        LinearLayout form = NativeUi.column(this);
        form.setPadding(NativeUi.dp(this, 20), NativeUi.dp(this, 8), NativeUi.dp(this, 20), 0);
        form.addView(NativeUi.body(this, String.format(Locale.CHINA,
                "智能穿戴设备当前读数：%d/%d mmHg。\n请用上臂式血压计静息测量后，填入血压计读数：", lastBpSys, lastBpDia)));
        final android.widget.EditText sysInput = NativeUi.input(this, "收缩压（高压），如 130", false);
        sysInput.setInputType(android.text.InputType.TYPE_CLASS_NUMBER);
        sysInput.setText(String.valueOf(lastBpSys));
        final android.widget.EditText diaInput = NativeUi.input(this, "舒张压（低压），如 85", false);
        diaInput.setInputType(android.text.InputType.TYPE_CLASS_NUMBER);
        diaInput.setText(String.valueOf(lastBpDia));
        LinearLayout.LayoutParams inputLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        inputLp.topMargin = NativeUi.dp(this, 8);
        form.addView(sysInput, inputLp);
        LinearLayout.LayoutParams inputLp2 = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        inputLp2.topMargin = NativeUi.dp(this, 8);
        form.addView(diaInput, inputLp2);
        new androidx.appcompat.app.AlertDialog.Builder(this)
                .setTitle("校准智能穿戴设备血压")
                .setView(form)
                .setNegativeButton("取消", null)
                .setPositiveButton("保存校准", (dialog, which) -> {
                    int refSys;
                    int refDia;
                    try {
                        refSys = Integer.parseInt(sysInput.getText().toString().trim());
                        refDia = Integer.parseInt(diaInput.getText().toString().trim());
                    } catch (Exception e) {
                        NativeUi.toast(this, "请输入有效的收缩压/舒张压");
                        return;
                    }
                    if (refSys < 60 || refSys > 260 || refDia < 30 || refDia > 160 || refSys <= refDia) {
                        NativeUi.toast(this, "血压数值超出合理范围，请核对后重试");
                        return;
                    }
                    int samples = bpCalibration.sampleCount() + 1;
                    bpCalibration.save(refSys - lastBpSys, refDia - lastBpDia,
                            refSys, refDia, lastBpSys, lastBpDia, samples);
                    refreshCalibrationCard();
                    if (lastPoints != null) renderRichAnalysis(lastPoints, lastHistory);
                    loadData();
                    NativeUi.toast(this, String.format(Locale.CHINA,
                            "校准已保存：偏移 %+d/%+d mmHg", refSys - lastBpSys, refDia - lastBpDia));
                })
                .show();
    }

    /** 携带指标数据、档案标签与系统分析要点，跳转 AI 对话并自动提问。 */
    private void openAiChat() {
        StringBuilder prompt = new StringBuilder();
        prompt.append("请结合我的健康档案和最近数据，对「").append(titleOf(metric))
                .append("」做一次深度解读。\n");
        if (lastRich != null && !lastRich.profileTags.isEmpty()) {
            prompt.append("【个人档案】").append(String.join("；", lastRich.profileTags)).append("\n");
        }
        String displayValue = bigValue.getText().toString();
        if ("blood_pressure".equals(metric) && bpCalibration != null && bpCalibration.hasCalibration()) {
            int calSys = bpCalibration.calibratedSys(lastBpSys);
            int calDia = bpCalibration.calibratedDia(lastBpDia);
            displayValue = String.format(Locale.CHINA, "%d/%d（原始 %d/%d，个人校准 %+d/%+d）",
                    calSys, calDia, lastBpSys, lastBpDia, bpCalibration.sysOffset(), bpCalibration.diaOffset());
        }
        prompt.append("【最近数据】最新值 ").append(displayValue).append(unitOf(metric))
                .append("，更新于 ").append(updated.getText()).append("。\n");
        if (lastRich != null && !lastRich.dims.isEmpty()) {
            prompt.append("【系统分析要点】");
            int count = 0;
            for (MetricAnalysis.Dim dim : lastRich.dims) {
                if (count++ >= 8) break;
                prompt.append(dim.label).append(" ").append(dim.value);
                if (dim.status != null && !dim.status.isEmpty()) prompt.append("（").append(dim.status).append("）");
                prompt.append("；");
            }
            prompt.append("\n");
            if (!lastRich.findings.isEmpty()) {
                prompt.append("【关键发现】").append(String.join("；",
                        lastRich.findings.subList(0, Math.min(3, lastRich.findings.size())))).append("\n");
            }
            if (!lastRich.suggestions.isEmpty()) {
                prompt.append("【已给建议】").append(String.join("；",
                        lastRich.suggestions.subList(0, Math.min(2, lastRich.suggestions.size())))).append("\n");
            }
        }
        if ("blood_pressure".equals(metric) && bpCalibration != null && bpCalibration.hasCalibration()) {
            prompt.append("【血压个人校准】偏移 ").append(String.format(Locale.CHINA, "%+d/%+d", bpCalibration.sysOffset(), bpCalibration.diaOffset()))
                    .append(" mmHg（基于 ").append(bpCalibration.sampleCount()).append(" 次血压计对照，置信度 ")
                    .append(bpCalibration.confidenceLabel()).append("）\n");
        }
        prompt.append("请分点回答：1) 结合我的慢病/用药/体质，这个指标意味着什么；2) 与我的个人趋势/基线对比；")
                .append("哪些情况需要尽快就医；3) 可执行的生活方式与监测建议；4) 下次复诊需要准备什么。")
                .append("用中文、简洁、不要重复罗列我已提供的数据。");
        ChatFragment.setPendingPrompt(prompt.toString(), metricLabel(metric));
        android.content.Intent intent = new android.content.Intent(this, MainActivity.class);
        intent.putExtra("tab", 1);
        intent.addFlags(android.content.Intent.FLAG_ACTIVITY_CLEAR_TOP
                | android.content.Intent.FLAG_ACTIVITY_SINGLE_TOP);
        startActivity(intent);
    }

    private void addAnalysisSection(String title, List<String> lines) {
        if (lines == null || lines.isEmpty()) return;
        TextView heading = NativeUi.text(this, title, 12, NativeUi.color(this, R.color.care_ink), true);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(this, 10);
        analysisBox.addView(heading, lp);
        for (String line : lines) {
            TextView body = NativeUi.body(this, "· " + line);
            LinearLayout.LayoutParams bodyLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            bodyLp.topMargin = NativeUi.dp(this, 6);
            analysisBox.addView(body, bodyLp);
        }
    }

    private int toneColor(int tone) {
        switch (tone) {
            case MetricAnalysis.TONE_GOOD:
                return NativeUi.color(this, R.color.care_green);
            case MetricAnalysis.TONE_WARN:
                return NativeUi.color(this, R.color.care_orange);
            case MetricAnalysis.TONE_BAD:
                return NativeUi.color(this, R.color.care_sos);
            default:
                return NativeUi.color(this, R.color.care_sub);
        }
    }

    private LinearLayout.LayoutParams cardLp() {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(this, 12);
        return lp;
    }

    /** 当前设备展示名：页面文案不得写死型号（2026-12-12 张冠李戴修复）。 */
    private String currentDeviceLabel() {
        String name = "";
        try {
            name = new RingDeviceStore(getApplicationContext()).displayName();
        } catch (Throwable ignored) {
        }
        if (name == null || name.trim().isEmpty()) {
            try {
                name = RingConnectionState.deviceName();
            } catch (Throwable ignored) {
            }
        }
        return name == null || name.trim().isEmpty() ? "该设备" : name.trim();
    }

}
