package com.lingdong.kangyang.voice;

import android.os.Bundle;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/** 通用「更多指标」详情页：任意后端指标的趋势、统计与参考说明。 */
public class ExtraMetricDetailActivity extends BaseActivity {
    public static final String EXTRA_TYPE = "metric_type";
    public static final String EXTRA_LABEL = "metric_label";
    public static final String EXTRA_UNIT = "metric_unit";

    private String type = "";
    private String label = "";
    private String unit = "";
    private String memberId = "";
    private android.content.BroadcastReceiver refreshBusReceiver;
    private long lastBusRefreshAt;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        type = getIntent() == null ? "" : getIntent().getStringExtra(EXTRA_TYPE);
        label = getIntent() == null ? "指标" : getIntent().getStringExtra(EXTRA_LABEL);
        unit = getIntent() == null ? "" : getIntent().getStringExtra(EXTRA_UNIT);
        memberId = new SessionStore(this).memberId();
        buildUi();
        load();
    }

    @Override
    protected void onStart() {
        super.onStart();
        // 2026-12-12：与首页同一刷新机制——穿戴数据变化后立即重取，不再等用户手动退出重进。
        refreshBusReceiver = new android.content.BroadcastReceiver() {
            @Override public void onReceive(android.content.Context context, android.content.Intent intent) {
                if (WearableRefreshBus.shouldSkip(lastBusRefreshAt)) return;
                lastBusRefreshAt = System.currentTimeMillis();
                load();
            }
        };
        androidx.core.content.ContextCompat.registerReceiver(this, refreshBusReceiver,
                new android.content.IntentFilter(WearableRefreshBus.ACTION_WEARABLE_DATA),
                androidx.core.content.ContextCompat.RECEIVER_NOT_EXPORTED);
    }

    @Override
    protected void onStop() {
        if (refreshBusReceiver != null) {
            try { unregisterReceiver(refreshBusReceiver); } catch (Throwable ignored) { }
            refreshBusReceiver = null;
        }
        super.onStop();
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (lastBusRefreshAt <= 0 || WearableRefreshBus.needsRefresh(this, lastBusRefreshAt)) {
            load();
        }
    }

    private void buildUi() {
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(20), dp(28), dp(20), dp(32));
        root.addView(NativeUi.eyebrow(this, "HEALTH METRIC"));
        root.addView(NativeUi.title(this, label + " 详情"));
        root.addView(NativeUi.body(this, "数据来自号码/智能穿戴设备同步到档案的指标记录，仅作健康趋势参考。"));

        com.google.android.material.card.MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(14), dp(16), dp(16));
        card.addView(body);
        TextView value = NativeUi.text(this, "--", 30,
                NativeUi.color(this, R.color.care_purple_deep), true);
        body.addView(value);
        TextView updated = NativeUi.body(this, getString(R.string.lk_loading, 5));
        body.addView(updated);
        MetricChartView chart = new MetricChartView(this);
        LinearLayout.LayoutParams chartLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(180));
        chartLp.topMargin = dp(12);
        body.addView(chart, chartLp);
        TextView stats = NativeUi.body(this, "");
        LinearLayout.LayoutParams statsLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        statsLp.topMargin = dp(8);
        body.addView(stats, statsLp);
        TextView note = NativeUi.body(this, "说明：该指标来自穿戴设备/档案记录，异常或持续变化请咨询医生。");
        LinearLayout.LayoutParams noteLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        noteLp.topMargin = dp(8);
        body.addView(note, noteLp);
        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.topMargin = dp(16);
        root.addView(card, cardLp);
        setContentView(NativeUi.scroll(this, root));
        this.valueView = value;
        this.updatedView = updated;
        this.chartView = chart;
        this.statsView = stats;
    }

    private TextView valueView;
    private TextView updatedView;
    private TextView statsView;
    private MetricChartView chartView;

    private void load() {
        if (memberId == null || memberId.isEmpty()) {
            updatedView.setText("未登录，无法读取指标");
            return;
        }
        // 与首页同源：本地没有该指标的 5 分钟新鲜值时先拉一次穿戴同步，再取后端最新。
        RingAutoSync.maybeSync(this);
        lastBusRefreshAt = System.currentTimeMillis();
        new ApiClient(this).get("/api/v1/members/" + memberId + "/wearables/metrics?days=30&limit=500",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        render(data);
                    }

                    @Override public void onError(String message) {
                        updatedView.setText("读取失败：" + NativeUi.prettyError(message));
                    }
                });
    }

    private void render(JSONObject data) {
        try {
            JSONArray items = data == null ? null : data.optJSONArray("items");
            if (items == null && data != null) items = data.optJSONArray("metrics");
            List<Float> values = new ArrayList<>();
            List<String> labels = new ArrayList<>();
            String latestAt = "";
            String latestText = "";
            if (items != null) {
                for (int i = 0; i < items.length(); i++) {
                    JSONObject item = items.optJSONObject(i);
                    if (item == null) continue;
                    if (!type.equals(item.optString("metric_type", ""))) continue;
                    double v = item.optDouble("value", Double.NaN);
                    if (Double.isNaN(v) || v == 0) {
                        String text = item.optString("value_text", "");
                        if (!text.isEmpty()) latestText = text;
                        continue;
                    }
                    values.add((float) v);
                    labels.add(WearableFreshness.formatIso(item.optString("start_at", "")));
                    latestAt = item.optString("start_at", "");
                }
            }
            if (values.isEmpty()) {
                valueView.setText(latestText.isEmpty() ? "--" : latestText);
                updatedView.setText("暂无该指标记录");
                return;
            }
            float latest = values.get(values.size() - 1);
            valueView.setText(String.format(Locale.CHINA, "%.1f %s", latest, unit));
            updatedView.setText("最新记录：" + WearableFreshness.formatIso(latestAt));
            float min = values.get(0), max = values.get(0);
            double sum = 0;
            for (float v : values) {
                if (v < min) min = v;
                if (v > max) max = v;
                sum += v;
            }
            chartView.setData(toArray(values), null, labels.toArray(new String[0]), false,
                    label, "", 0, Math.max(1f, max * 1.15f));
            statsView.setText(String.format(Locale.CHINA,
                    "记录数 %d · 平均 %.1f%s · 最低 %.1f%s · 最高 %.1f%s",
                    values.size(), sum / values.size(), unit, min, unit, max, unit));
        } catch (Throwable ignored) {
        }
    }

    private float[] toArray(List<Float> values) {
        float[] out = new float[values.size()];
        for (int i = 0; i < out.length; i++) out[i] = values.get(i);
        return out;
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
