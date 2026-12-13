package com.lingdong.kangyang.voice;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.core.content.ContextCompat;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

/** 健康历史档案：按日/周/月/年汇总记录与动态综合评分。 */
public class HealthArchiveActivity extends BaseActivity {
    private LinearLayout content;
    private String period = "day";
    /** task-25：档案刷新中的橙色动态百分比 + 历史优先提示。 */
    private AnalysisProgress loadProgress;
    private TextView staleHint;
    /** task-30：设备同步完成后立即刷新档案页。 */
    private BroadcastReceiver ringSyncReceiver;
    /** 统一刷新总线接收器（2026-12-12，与首页同一机制）。 */
    private BroadcastReceiver refreshBusReceiver;
    private long lastBusRefreshAt;
    private final Handler handler = new Handler(Looper.getMainLooper());
    private final Runnable refresh = new Runnable() {
        @Override public void run() {
            load();
            handler.postDelayed(this, 10 * 60 * 1000L);
        }
    };

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), dp(24));
        root.addView(header());
        LinearLayout tabs = NativeUi.row(this);
        String[] labels = {"日", "周", "月", "年"};
        String[] values = {"day", "week", "month", "year"};
        for (int i = 0; i < labels.length; i++) {
            final String value = values[i];
            MaterialButton button = NativeUi.ghostButton(this, labels[i]);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(0,
                    ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
            if (i > 0) lp.leftMargin = dp(6);
            button.setOnClickListener(v -> {
                period = value;
                updateTabStyles(tabs);
                load();
            });
            tabs.addView(button, lp);
        }
        updateTabStyles(tabs);
        tabs.setTag("tabs");
        root.addView(tabs);
        content = NativeUi.column(this);
        content.setPadding(0, dp(14), 0, dp(20));
        root.addView(content, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        setContentView(NativeUi.scroll(this, root));
        // task-30：首屏由 onResume 的强制刷新负责（避免 onCreate+onResume 双请求）。
    }

    private LinearLayout header() {
        LinearLayout row = NativeUi.row(this);
        TextView back = NativeUi.text(this, "‹", 34, NativeUi.color(this, R.color.care_ink), true);
        back.setGravity(Gravity.CENTER);
        back.setOnClickListener(v -> finish());
        row.addView(back, new LinearLayout.LayoutParams(dp(42), dp(46)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(8), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "HEALTH ARCHIVE"));
        titles.addView(NativeUi.title(this, "健康档案"));
        row.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        return row;
    }

    private void updateTabStyles(LinearLayout tabs) {
        for (int i = 0; i < tabs.getChildCount(); i++) {
            if (!(tabs.getChildAt(i) instanceof MaterialButton)) continue;
            MaterialButton button = (MaterialButton) tabs.getChildAt(i);
            String[] values = {"day", "week", "month", "year"};
            boolean selected = period.equals(values[Math.min(i, 3)]);
            button.setBackgroundTintList(android.content.res.ColorStateList.valueOf(
                    NativeUi.color(this, selected ? R.color.care_purple : R.color.care_lavender)));
            button.setTextColor(NativeUi.color(this, selected ? R.color.care_white : R.color.care_purple_deep));
        }
    }

    private void load() {
        String memberId = new SessionStore(this).memberId();
        if (memberId == null || memberId.isEmpty()) {
            content.removeAllViews();
            content.addView(NativeUi.body(this, "还没有健康档案，请先完善档案。"));
            MaterialButton complete = NativeUi.primaryButton(this, "去完善档案");
            complete.setOnClickListener(v -> startActivity(new Intent(this, OnboardingActivity.class)));
            LinearLayout.LayoutParams completeLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            completeLp.topMargin = dp(10);
            content.addView(complete, completeLp);
            return;
        }
        if (loadProgress != null) {
            loadProgress.cancel();
            loadProgress = null;
        }
        final String cacheKey = LastKnownStore.key("archive", memberId, period);
        JSONObject cached = LastKnownStore.get(this, cacheKey);
        // task-25：先渲染最近一次档案快照（不清空），再后台刷新；失败保留旧数据。
        if (cached != null) {
            render(cached);
            staleHint = NativeUi.text(this, getString(R.string.lk_cached_at,
                    WearableFreshness.format(LastKnownStore.savedAt(this, cacheKey))), 9, NativeUi.color(this, R.color.care_muted), false);
            staleHint.setPadding(0, dp(2), 0, dp(6));
            content.addView(staleHint, 0);
            loadDailySummaries(memberId);
        }
        final TextView target;
        if (cached != null && staleHint != null) {
            target = staleHint;
        } else {
            content.removeAllViews();
            target = NativeUi.body(this, getString(R.string.lk_loading_archive, 5));
            content.addView(target);
        }
        // 有缓存时立即展示整页，只在后台静默刷新；不再盖一层“刷新中”遮罩。
        loadProgress = cached == null
                ? AnalysisProgress.start(target, getString(R.string.lk_loading_archive))
                : null;
        new ApiClient(this).get("/api/v1/records/members/" + memberId + "/archive?period=" + period + "&refresh=true",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        if (loadProgress != null) {
                            loadProgress.succeed();
                            loadProgress = null;
                        }
                        LastKnownStore.put(HealthArchiveActivity.this, cacheKey, data);
                        render(data);
                        loadDailySummaries(memberId);
                    }

                    @Override public void onError(String message) {
                        JSONObject keep = LastKnownStore.get(HealthArchiveActivity.this, cacheKey);
                        if (keep != null) {
                            if (loadProgress != null) {
                                loadProgress.fail(getString(R.string.lk_refresh_failed_keep));
                                loadProgress = null;
                            }
                            return;
                        }
                        if (loadProgress != null) {
                            loadProgress.fail();
                            loadProgress = null;
                        }
                        content.removeAllViews();
                        content.addView(NativeUi.body(HealthArchiveActivity.this,
                                "网络或服务暂不可用，已保留本地记录；请稍后重试。"));
                        MaterialButton retry = NativeUi.primaryButton(HealthArchiveActivity.this, "重试");
                        retry.setOnClickListener(v -> load());
                        LinearLayout.LayoutParams retryLp = new LinearLayout.LayoutParams(
                                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                        retryLp.topMargin = dp(10);
                        content.addView(retry, retryLp);
                    }
                });
    }

    private void render(JSONObject data) {
        content.removeAllViews();
        if (data == null) return;
        MaterialCardView scoreCard = NativeUi.card(this);
        LinearLayout scoreBody = NativeUi.column(this);
        scoreBody.setPadding(dp(18), dp(18), dp(18), dp(18));
        scoreBody.addView(NativeUi.text(this, periodLabel() + "综合评分", 11,
                NativeUi.color(this, R.color.care_sub), false));
        // task-17：标签/颜色全部来自后端 score_label + tone，前端不自行判断好坏档位。
        String rawLabel = data.optString("score_label", data.optString("label", ""));
        String label = ScoreLabels.label(this, rawLabel);
        String tone = data.optString("tone", "warn");
        int toneColor = ScoreLabels.toneColor(this, tone);
        TextView score = NativeUi.text(this, data.optInt("score", 0) + " 分", 36, toneColor, true);
        scoreBody.addView(score);
        TextView labelView = NativeUi.text(this, label, 13, toneColor, true);
        scoreBody.addView(labelView);
        scoreBody.addView(NativeUi.body(this, data.optString("summary", "")));
        LinearLayout explainBox = NativeUi.column(this);
        scoreBody.addView(explainBox);
        ScoreExplanation.append(this, explainBox, data);
        scoreCard.addView(scoreBody);
        content.addView(scoreCard);

        MaterialCardView focusCard = NativeUi.card(this);
        LinearLayout focusBody = NativeUi.column(this);
        focusBody.setPadding(dp(18), dp(16), dp(18), dp(16));
        focusBody.addView(NativeUi.sectionTitle(this, "本期综合分析与建议"));
        JSONArray focus = data.optJSONArray("focus");
        if (focus != null) {
            for (int i = 0; i < focus.length(); i++) {
                TextView line = NativeUi.body(this, "· " + focus.optString(i, ""));
                line.setPadding(0, dp(4), 0, 0);
                focusBody.addView(line);
            }
        }
        JSONObject counts = data.optJSONObject("counts");
        if (counts != null) {
            focusBody.addView(infoRow("健康事件", counts.optInt("events", 0) + " 条"));
            focusBody.addView(infoRow("检查报告", counts.optInt("checkups", 0) + " 份（风险报告 "
                    + counts.optInt("abnormal_reports", 0) + " 份）"));
            focusBody.addView(infoRow("健康文档", counts.optInt("documents", 0) + " 份"));
        }
        focusCard.addView(focusBody);
        content.addView(focusCard);

        TextView hint = NativeUi.text(this, "评分随记录动态计算，每 10 分钟刷新；历史档案仅作健康管理参考。",
                9, NativeUi.color(this, R.color.care_muted), false);
        hint.setPadding(0, dp(6), 0, 0);
        content.addView(hint);
    }

    /**
     * 每日健康汇总：后端 23:50 自动写入 health_events.daily_summary，
     * 这里按时间倒序列出最近 30 天，用户可逐日回看。
     */
    private void loadDailySummaries(String memberId) {
        if (content == null || memberId == null || memberId.isEmpty()) return;
        View old = content.findViewWithTag("daily_summary_card");
        if (old != null) content.removeView(old);
        MaterialCardView card = NativeUi.card(this);
        card.setTag("daily_summary_card");
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(18), dp(16), dp(18), dp(16));
        body.addView(NativeUi.sectionTitle(this, "每日健康记录"));
        TextView hint = NativeUi.text(this, "每天 23:50 自动汇总；最近 30 天", 9,
                NativeUi.color(this, R.color.care_muted), false);
        hint.setPadding(0, dp(3), 0, dp(8));
        body.addView(hint);
        MaterialButton todayDetail = NativeUi.ghostButton(this, "查看今日明细");
        todayDetail.setOnClickListener(v -> startActivity(new Intent(this, DailyReportActivity.class)));
        body.addView(todayDetail);
        TextView loading = NativeUi.body(this, "正在读取每日汇总…");
        body.addView(loading);
        card.addView(body);
        content.addView(card);

        new ApiClient(this).get("/api/v1/records/members/" + memberId
                        + "/timeline?limit=30&event_type=daily_summary",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        if (isFinishing() || isDestroyed()) return;
                        JSONObject page = data == null ? null : data.optJSONObject("Data");
                        if (page == null) page = data;
                        JSONArray items = page == null ? null : page.optJSONArray("items");
                        body.removeView(loading);
                        if (items == null || items.length() == 0) {
                            TextView empty = NativeUi.body(HealthArchiveActivity.this,
                                    "还没有每日汇总。今晚 23:50 后会自动生成；也可在“今日情况上报”保存当天状态。");
                            empty.setPadding(0, dp(4), 0, 0);
                            body.addView(empty);
                            return;
                        }
                        for (int i = 0; i < items.length(); i++) {
                            JSONObject item = items.optJSONObject(i);
                            if (item == null) continue;
                            JSONObject details = item.optJSONObject("details");
                            String date = details == null ? "" : details.optString("report_date", "");
                            if (date.isEmpty()) {
                                String eventTime = item.optString("event_time", "");
                                date = eventTime.length() >= 10 ? eventTime.substring(0, 10) : eventTime;
                            }
                            TextView title = NativeUi.text(HealthArchiveActivity.this,
                                    date + " · 每日健康汇总", 12,
                                    NativeUi.color(HealthArchiveActivity.this, R.color.care_purple_deep), true);
                            title.setPadding(0, dp(i == 0 ? 2 : 12), 0, 0);
                            body.addView(title);
                            String summary = item.optString("summary", "").trim();
                            TextView text = NativeUi.body(HealthArchiveActivity.this,
                                    summary.isEmpty() ? "当天无异常上报。" : summary);
                            text.setPadding(0, dp(4), 0, 0);
                            body.addView(text);
                            LinearLayout detailBox = buildDailyDetail(item);
                            detailBox.setVisibility(View.GONE);
                            MaterialButton detailToggle = NativeUi.ghostButton(HealthArchiveActivity.this, "查看明细");
                            detailToggle.setOnClickListener(v -> {
                                boolean open = detailBox.getVisibility() != View.VISIBLE;
                                detailBox.setVisibility(open ? View.VISIBLE : View.GONE);
                                detailToggle.setText(open ? UiTranslator.tr(HealthArchiveActivity.this, "收起明细")
                                        : UiTranslator.tr(HealthArchiveActivity.this, "查看明细"));
                            });
                            body.addView(detailToggle);
                            body.addView(detailBox);
                        }
                    }

                    @Override public void onError(String message) {
                        if (isFinishing() || isDestroyed()) return;
                        body.removeView(loading);
                        body.addView(NativeUi.body(HealthArchiveActivity.this,
                                "每日记录暂时读取失败，稍后下拉刷新重试。"));
                    }
                });
    }

    private LinearLayout buildDailyDetail(JSONObject item) {
        LinearLayout box = NativeUi.column(this);
        box.setPadding(0, dp(4), 0, dp(2));
        JSONObject details = item == null ? null : item.optJSONObject("details");
        JSONObject sections = details == null ? null : details.optJSONObject("sections");
        if (sections == null) {
            box.addView(NativeUi.body(this, "当天没有可展开的逐项明细。"));
            return box;
        }
        String[][] labels = {
                {"records", "逐条记录（日期/时间）"},
                {"diet", "饮食"}, {"activity", "运动"}, {"sleep", "睡眠"},
                {"condition", "病情与备注"}, {"condition_events", "当天事件"},
                {"medication", "用药"}, {"checkups", "检查"}, {"documents", "档案文档"},
                {"wearable", "穿戴数据"}, {"queries", "康养问询"}
        };
        int rendered = 0;
        for (String[] pair : labels) {
            JSONArray values = sections.optJSONArray(pair[0]);
            if (values == null || values.length() == 0) continue;
            TextView heading = NativeUi.text(this, pair[1], 11,
                    NativeUi.color(this, R.color.care_purple_deep), true);
            heading.setPadding(0, dp(5), 0, dp(1));
            box.addView(heading);
            int limit = Math.min(values.length(), 8);
            for (int i = 0; i < limit; i++) {
                String text = dailyDetailText(values.opt(i));
                if (text.isEmpty()) continue;
                TextView line = NativeUi.body(this, "• " + text);
                line.setPadding(0, dp(1), 0, dp(1));
                box.addView(line);
                rendered++;
            }
            if (values.length() > limit) {
                box.addView(NativeUi.body(this, "…另有 " + (values.length() - limit) + " 项"));
            }
        }
        if (rendered == 0) {
            box.addView(NativeUi.body(this, "当天没有可展开的逐项明细。"));
        }
        return box;
    }

    private static String dailyDetailText(Object value) {
        if (value == null) return "";
        String text;
        if (value instanceof JSONObject) {
            JSONObject obj = (JSONObject) value;
            text = obj.optString("text", "");
            if (text.isEmpty()) text = obj.optString("summary", "");
            if (text.isEmpty()) text = obj.optString("title", "");
            if (text.isEmpty()) {
                String name = obj.optString("name", "");
                String val = obj.optString("value", "");
                text = (name + (val.isEmpty() ? "" : " " + val)).trim();
            }
        } else {
            text = String.valueOf(value);
        }
        text = DisplayText.clean(text);
        if (text.length() > 240) text = text.substring(0, 240) + "…";
        return text.trim();
    }

    private View infoRow(String label, String value) {
        LinearLayout row = NativeUi.row(this);
        row.setPadding(0, dp(6), 0, 0);
        row.addView(NativeUi.text(this, label, 11, NativeUi.color(this, R.color.care_sub), false),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        row.addView(NativeUi.text(this, value, 12, NativeUi.color(this, R.color.care_ink), true));
        return row;
    }

    private String periodLabel() {
        if ("week".equals(period)) return "本周";
        if ("month".equals(period)) return "本月";
        if ("year".equals(period)) return "本年";
        return "今日";
    }

    @Override protected void onStart() {
        super.onStart();
        // task-30：智能穿戴设备/手环同步成功后强制刷新档案（后端 refresh=true 绕过 600s 缓存）。
        ringSyncReceiver = new BroadcastReceiver() {
            @Override public void onReceive(Context context, Intent intent) {
                load();
            }
        };
        ContextCompat.registerReceiver(this, ringSyncReceiver,
                new IntentFilter(RingAutoSync.ACTION_RING_SYNCED), ContextCompat.RECEIVER_NOT_EXPORTED);
        // 2026-12-12：与首页共用同一刷新总线（手动同步/后台同步/补同步都走这里）。
        refreshBusReceiver = new BroadcastReceiver() {
            @Override public void onReceive(Context context, Intent intent) {
                if (WearableRefreshBus.shouldSkip(lastBusRefreshAt)) return;
                lastBusRefreshAt = System.currentTimeMillis();
                load();
            }
        };
        ContextCompat.registerReceiver(this, refreshBusReceiver,
                new IntentFilter(WearableRefreshBus.ACTION_WEARABLE_DATA),
                ContextCompat.RECEIVER_NOT_EXPORTED);
    }

    @Override protected void onStop() {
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

    @Override protected void onResume() {
        super.onResume();
        handler.removeCallbacks(refresh);
        handler.postDelayed(refresh, 10 * 60 * 1000L);
        // task-30：每次进入/回到档案页立即刷新，确保设备最新记录出现。
        load();
    }

    @Override protected void onDestroy() {
        handler.removeCallbacks(refresh);
        super.onDestroy();
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
