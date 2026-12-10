package com.lingdong.kangyang.voice;

import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.Locale;

/** 今日康养准则：档案 + 近 3 日记录 + 昨夜睡眠 → 当天运动/三餐/补充/不宜/避讳。 */
public class DailyGuidanceActivity extends BaseActivity {
    private LinearLayout contentHost;
    private JSONObject lastData;
    private ServerTts tts;
    private boolean speaking;
    /** 今日准则生成中的「正在分析」提示（爱马仕橙 + 动态百分比）。 */
    private AnalysisProgress guidanceProgress;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), dp(24));

        LinearLayout header = NativeUi.row(this);
        FrameLayout back = new FrameLayout(this);
        back.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 21));
        back.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(dp(20), dp(20), Gravity.CENTER));
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(dp(42), dp(42)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(12), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "TODAY'S CARE PLAN"));
        titles.addView(NativeUi.title(this, UiTranslator.tr(this, "今日康养方案")));
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        VoicePlaybackToggle.attach(header, this, NativeUi.color(this, R.color.care_ink),
                () -> { if (tts != null) tts.stop(); });
        root.addView(header);

        root.addView(NativeUi.body(this,
                UiTranslator.tr(this,
                        "结合你的康养档案、近 3 日记录与最近睡眠生成；按六段式方案执行，仅作日常康养参考，不构成医疗诊断。")));
        contentHost = NativeUi.column(this);
        LinearLayout.LayoutParams hostLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        hostLp.topMargin = dp(12);
        root.addView(contentHost, hostLp);
        setContentView(NativeUi.scroll(this, root));
        SessionStore store = new SessionStore(this);
        tts = new ServerTts(this, store.server(), store.token(), new LocalTts());
        load(false);
    }

    private void load(boolean refresh) {
        final String memberId = new SessionStore(this).memberId();
        if (memberId == null || memberId.isEmpty()) {
            contentHost.removeAllViews();
            contentHost.addView(NativeUi.body(this, getString(R.string.analysis_failed)));
            return;
        }
        final int currentSlot = GuidanceSlot.indexNow();
        final String slotDate = new java.text.SimpleDateFormat("yyyy-MM-dd",
                java.util.Locale.US).format(new java.util.Date());
        JSONObject dbCached = LocalDataDb.get(this).getGuidance(memberId, currentSlot, slotDate);
        JSONObject cached = dbCached != null ? dbCached : DailyGuidanceCache.get(this, memberId);
        boolean valid = dbCached != null || DailyGuidanceCache.isValidForCurrentSlot(this, memberId);
        // 缓存优先渲染（不闪空）；10 分钟内不再请求，超过 10 分钟才后台刷新。
        if (cached != null) render(HealthNarrativeCorrector.correctCached(this, cached));
        long cacheSavedAt = Math.max(DailyGuidanceCache.savedAt(this, memberId),
                LocalDataDb.get(this).getGuidanceGeneratedAt(memberId, currentSlot, slotDate));
        long cacheAge = cached == null ? Long.MAX_VALUE
                : System.currentTimeMillis() - cacheSavedAt;
        int cachedSlot = -1;
        if (cached != null) {
            org.json.JSONObject slotObj = cached.optJSONObject("slot");
            cachedSlot = slotObj == null ? cached.optInt("slot_index", -1)
                    : slotObj.optInt("index", -1);
        }
        boolean slotChanged = cached != null && cachedSlot >= 0 && cachedSlot != GuidanceSlot.indexNow();
        if (!refresh && !slotChanged && valid && cacheAge < AiSnapshotStore.MAX_AGE_MS) return;
        TextView loading = null;
        if (cached == null) {
            // 只有完全没有快照时才显示加载；有旧快照时保持旧内容可见直到新数据回来。
            contentHost.removeAllViews();
            loading = NativeUi.body(this, getString(R.string.analysis_guidance_detail, 5));
            contentHost.addView(loading);
        }
        if (guidanceProgress != null) guidanceProgress.cancel();
        guidanceProgress = loading == null ? null
                : AnalysisProgress.start(loading, getString(R.string.analysis_guidance_detail));
        String lang = new SessionStore(this).language();
        String url = "/api/v1/daily-guidance/members/" + memberId
                + "?lang=" + (lang == null || lang.isEmpty() ? "zh-CN" : lang)
                + "&slot=" + currentSlot
                + "&refresh=" + (refresh || cached != null);
        new ApiClient(this).get(url, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                if (guidanceProgress != null) {
                    guidanceProgress.succeed();
                    guidanceProgress = null;
                }
                HealthNarrativeCorrector.correctAsync(DailyGuidanceActivity.this, data, corrected -> {
                    JSONObject safe = corrected == null ? data : corrected;
                    lastData = safe;
                    DailyGuidanceCache.save(DailyGuidanceActivity.this, memberId, safe);
                    LocalDataDb.get(DailyGuidanceActivity.this).saveGuidance(memberId,
                            currentSlot, slotDate, safe, System.currentTimeMillis());
                    render(safe);
                });
            }

            @Override public void onError(String message) {
                if (guidanceProgress != null) {
                    long savedAt = Math.max(DailyGuidanceCache.savedAt(DailyGuidanceActivity.this, memberId),
                            LocalDataDb.get(DailyGuidanceActivity.this)
                                    .getGuidanceGeneratedAt(memberId, currentSlot, slotDate));
                    guidanceProgress.fail(savedAt > 0
                            ? getString(R.string.gd_kept_previous, WearableFreshness.format(savedAt))
                            : getString(R.string.analysis_failed));
                    guidanceProgress = null;
                }
                JSONObject keep = LocalDataDb.get(DailyGuidanceActivity.this)
                        .getGuidance(memberId, currentSlot, slotDate);
                if (keep == null) keep = DailyGuidanceCache.get(DailyGuidanceActivity.this, memberId);
                if (keep != null) {
                    render(HealthNarrativeCorrector.correctCached(DailyGuidanceActivity.this, keep));
                    return;
                }
                contentHost.removeAllViews();
                contentHost.addView(NativeUi.body(DailyGuidanceActivity.this,
                        getString(R.string.analysis_failed)));
                MaterialButton retry = NativeUi.ghostButton(DailyGuidanceActivity.this,
                        getString(R.string.gd_refresh));
                retry.setOnClickListener(v -> load(true));
                contentHost.addView(retry);
            }
        });
    }

    private void render(JSONObject data) {
        contentHost.removeAllViews();
        if (data == null) {
            contentHost.addView(NativeUi.body(this, getString(R.string.analysis_failed)));
            return;
        }
        lastData = data;
        String date = data.optString("date", "");
        String headline = cleanGuidanceText(data.optString("headline", ""));
        if (headline.isEmpty()) headline = cleanGuidanceText(data.optString("home_headline", ""));

        // 1) 评估：一句话说清当前状态（规范 V2.0 方案卡第 1 段）
        MaterialCardView headCard = NativeUi.card(this);
        LinearLayout headBody = NativeUi.column(this);
        headBody.setPadding(dp(18), dp(16), dp(18), dp(16));
        headBody.addView(NativeUi.text(this,
                GuidanceSlot.rangeLabel(this, data.optJSONObject("slot")) + " · 今日康养方案", 12,
                NativeUi.color(this, R.color.care_hermes_orange), true));
        if (!date.isEmpty()) {
            headBody.addView(NativeUi.text(this, date, 10,
                    NativeUi.color(this, R.color.care_muted), false));
        }
        headBody.addView(NativeUi.text(this, "评估", 12,
                NativeUi.color(this, R.color.care_purple), true));
        headBody.addView(NativeUi.text(this, headline.isEmpty() ? "今天按平时节律安排，先观察身体反应。" : headline,
                19, NativeUi.color(this, R.color.care_purple_deep), true));
        String trendNotice = cleanGuidanceText(data.optString("_trend_notice", ""));
        if (!trendNotice.isEmpty()) {
            TextView trend = NativeUi.text(this, trendNotice, 11,
                    NativeUi.color(this, R.color.care_green), false);
            trend.setLineSpacing(dp(2), 1f);
            trend.setPadding(0, dp(6), 0, 0);
            headBody.addView(trend);
        }
        String personalization = collectListText(data.optJSONArray("personalization"));
        if (personalization.isEmpty()) personalization = cleanGuidanceText(data.optString("personalization", ""));
        if (personalization.isEmpty()) personalization = collectListText(data.optJSONArray("basis"));
        if (personalization.isEmpty()) personalization = cleanGuidanceText(data.optString("basis", ""));
        if (!personalization.isEmpty()) {
            TextView pv = NativeUi.body(this, shortenPlanText(personalization, 72));
            pv.setTextColor(NativeUi.color(this, R.color.care_ink));
            LinearLayout.LayoutParams plp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            plp.topMargin = dp(6);
            headBody.addView(pv, plp);
        }
        long nextUpdate = WearableFreshness.toMillis(data.optString("next_update_at", ""));
        long validUntil = WearableFreshness.toMillis(data.optString("valid_until", ""));
        long next = nextUpdate > 0 ? nextUpdate : validUntil;
        if (next > 0) {
            headBody.addView(NativeUi.text(this,
                    getString(R.string.gd_next_update, WearableFreshness.format(next)), 10,
                    NativeUi.color(this, R.color.care_sub), false));
        }
        LinearLayout actions = NativeUi.row(this);
        LinearLayout.LayoutParams actionsLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        actionsLp.topMargin = dp(10);
        MaterialButton voice = NativeUi.ghostButton(this, "🔊 朗读");
        voice.setOnClickListener(v -> toggleSpeak(voice));
        MaterialButton ask = NativeUi.ghostButton(this, "问康养师");
        ask.setOnClickListener(v -> askCoachAboutPlan());
        MaterialButton refresh = NativeUi.ghostButton(this, "刷新");
        refresh.setOnClickListener(v -> load(true));
        LinearLayout.LayoutParams lp1 = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        lp1.rightMargin = dp(6);
        LinearLayout.LayoutParams lp2 = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        lp2.rightMargin = dp(6);
        actions.addView(voice, lp1);
        actions.addView(ask, lp2);
        actions.addView(refresh, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        headBody.addView(actions, actionsLp);
        headCard.addView(headBody);
        contentHost.addView(headCard, cardLp());

        // 2) 目标：可观察、不承诺疗效
        addPlanTextCard("目标", "把今天的作息、饮食和活动稳住，观察身体反应；不追求一次到位。", false);

        // 3) 日常：吃、动、睡/穴位各一条，含量、时、频次（沿用后端体质/节律方案数据）
        LinearLayout daily = NativeUi.column(this);
        MaterialCardView dailyCard = NativeUi.card(this);
        daily.setPadding(dp(18), dp(16), dp(18), dp(16));
        daily.addView(NativeUi.text(this, "日常", 15,
                NativeUi.color(this, R.color.care_ink), true));
        String exercise = cleanGuidanceText(data.optString("exercise", ""));
        if (!exercise.isEmpty()) daily.addView(planLine("动", exercise, false));
        JSONObject meals = data.optJSONObject("meals");
        if (meals != null) {
            String m = UiTranslator.tr(this, "早：") + cleanGuidanceText(meals.optString("breakfast", ""))
                    + "；" + UiTranslator.tr(this, "午：") + cleanGuidanceText(meals.optString("lunch", ""))
                    + "；" + UiTranslator.tr(this, "晚：") + cleanGuidanceText(meals.optString("dinner", ""));
            daily.addView(planLine("吃", m, false));
        }
        String energy = cleanGuidanceText(data.optString("energy", ""));
        if (!energy.isEmpty()) daily.addView(planLine("饮", energy, false));
        JSONArray slotAdvice = data.optJSONArray("slot_advice");
        if (slotAdvice != null) {
            for (int i = 0; i < slotAdvice.length(); i++) {
                JSONObject item = slotAdvice.optJSONObject(i);
                if (item == null) continue;
                String body = cleanGuidanceText(item.optString("body", ""));
                if (!body.isEmpty()) daily.addView(planLine("时段", body, false));
            }
        } else {
            JSONObject slotItem = data.optJSONObject("slot_advice");
            if (slotItem != null) {
                String body = cleanGuidanceText(slotItem.optString("body", ""));
                if (!body.isEmpty()) daily.addView(planLine("时段", body, false));
            }
        }
        if (daily.getChildCount() > 1) {
            dailyCard.addView(daily);
            contentHost.addView(dailyCard, cardLp());
        }

        // 4) 禁忌：什么情况不能做（明确停止信号）
        StringBuilder taboo = new StringBuilder();
        appendPlanArray(taboo, data.optJSONArray("avoid"));
        appendPlanArray(taboo, data.optJSONArray("taboo"));
        if (taboo.length() == 0) {
            String avoid = cleanGuidanceText(data.optString("avoid", ""));
            String tabooText = cleanGuidanceText(data.optString("taboo", ""));
            if (!avoid.isEmpty()) taboo.append(avoid);
            if (!tabooText.isEmpty()) {
                if (taboo.length() > 0) taboo.append("；");
                taboo.append(tabooText);
            }
        }
        if (taboo.length() > 0) addPlanTextCard("禁忌", taboo.toString(), true);

        // 5) 监测：测什么、多久测、异常怎么办
        addPlanTextCard("监测",
                "按平时习惯记录血压/心率；出现不适先静置 5 分钟复测一次，记下数值和时间。"
                        + "设备数据异常不要慌，先复测；持续异常或明显不适时联系医生。", false);

        // 6) 复评与边界：几天后复看、何时就医、复核句
        StringBuilder review = new StringBuilder();
        appendPlanArray(review, data.optJSONArray("watch"));
        if (review.length() > 0) review.append("\n");
        review.append("3 天后回看本方案；症状加重或出现胸痛、晕厥、呼吸困难，请立即就医或拨打 120。"
                + "\n本方案仅作日常康养参考，不构成医疗诊断或处方；关键判断以医生整体评估为准。");
        addPlanTextCard("复评与边界", review.toString(), true);

        long savedAt = DailyGuidanceCache.savedAt(this, new SessionStore(this).memberId());
        if (savedAt > 0) {
            TextView source = NativeUi.text(this,
                    UiTranslator.tr(this, "参考依据：康养档案 + 近 3 日记录 + 最近睡眠 · 更新于 ")
                            + WearableFreshness.format(savedAt), 10,
                    NativeUi.color(this, R.color.care_muted), false);
            LinearLayout.LayoutParams slp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            slp.topMargin = dp(12);
            contentHost.addView(source, slp);
        }
        String disclaimer = cleanGuidanceText(data.optString("disclaimer", ""));
        if (!disclaimer.isEmpty()) {
            TextView note = NativeUi.text(this, disclaimer, 10,
                    NativeUi.color(this, R.color.care_muted), false);
            LinearLayout.LayoutParams noteLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            noteLp.topMargin = dp(6);
            contentHost.addView(note, noteLp);
        }
        if (data.optBoolean("fallback", false)) {
            contentHost.addView(NativeUi.text(this, "（当前数据不足，以上为规则建议）", 10,
                    NativeUi.color(this, R.color.care_hermes_orange), false));
        }
    }

    private void addPlanTextCard(String title, String text, boolean orange) {
        text = cleanGuidanceText(text);
        if (text == null || text.trim().isEmpty()) return;
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(18), dp(16), dp(18), dp(16));
        body.addView(NativeUi.text(this, title, 15,
                NativeUi.color(this, orange ? R.color.care_hermes_orange : R.color.care_ink), true));
        for (String line : text.split("\\n")) {
            if (line == null || line.trim().isEmpty()) continue;
            TextView tv = NativeUi.body(this, line.trim());
            if (orange) tv.setTextColor(NativeUi.color(this, R.color.care_orange));
            tv.setLineSpacing(dp(2), 1f);
            body.addView(tv);
        }
        card.addView(body);
        contentHost.addView(card, cardLp());
    }

    private TextView planLine(String label, String text, boolean orange) {
        TextView tv = NativeUi.body(this, UiTranslator.tr(this, label) + "｜" + text);
        tv.setTextColor(NativeUi.color(this, orange ? R.color.care_hermes_orange : R.color.care_ink));
        tv.setLineSpacing(dp(2), 1f);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(6);
        tv.setLayoutParams(lp);
        return tv;
    }

    private static void appendPlanArray(StringBuilder sb, JSONArray items) {
        if (items == null || items.length() == 0) return;
        for (int i = 0; i < items.length(); i++) {
            String item = cleanGuidanceText(items.optString(i, ""));
            if (item.isEmpty()) continue;
            if (sb.length() > 0) sb.append("；");
            sb.append(item);
        }
    }

    private static String shortenPlanText(String text, int maxLen) {
        if (text == null) return "";
        String value = DisplayText.clean(text);
        if (value.length() <= maxLen) return value;
        return value.substring(0, maxLen).trim() + "…";
    }

    private static String collectListText(JSONArray items) {
        if (items == null || items.length() == 0) return "";
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < items.length(); i++) {
            String item = cleanGuidanceText(items.optString(i, ""));
            if (item.isEmpty()) continue;
            if (sb.length() > 0) sb.append("；");
            sb.append(item);
        }
        return sb.toString();
    }

    private void askCoachAboutPlan() {
        try {
            ChatFragment.startNewConversationWith(UiTranslator.tr(this, "我想问问今天的康养方案"));
            android.content.Intent intent = new android.content.Intent(this, MainActivity.class);
            intent.putExtra("tab", 1);
            intent.addFlags(android.content.Intent.FLAG_ACTIVITY_CLEAR_TOP
                    | android.content.Intent.FLAG_ACTIVITY_SINGLE_TOP);
            startActivity(intent);
        } catch (Throwable e) {
            android.widget.Toast.makeText(this, "打开问询失败，请返回首页重试",
                    android.widget.Toast.LENGTH_SHORT).show();
        }
    }

    /** task-40：本时段 2–4 条可立即执行建议（标题+正文）。 */

    private static final java.util.regex.Pattern RAW_FIELD_PATTERN = java.util.regex.Pattern.compile(
            "\\{\\s*['\"]?(condition|year|status|notes|name|dose|frequency|allergen|reaction)\\b");
    private static final java.util.regex.Pattern PY_LITERAL_PATTERN = java.util.regex.Pattern.compile(
            "\\b(None|True|False|null)\\b");

    /** 清洗用户可见的准则文本：原始 JSON/dict/list/字段名不能出现。 */
    private static String cleanGuidanceText(String text) {
        if (text == null) return "";
        String value = text.trim();
        if (value.isEmpty()) return "";
        if (value.startsWith("[") || value.startsWith("{")) {
            try {
                String humanized = value.startsWith("[")
                        ? humanizeJsonArray(new org.json.JSONArray(value))
                        : humanizeJsonObject(new org.json.JSONObject(value));
                if (!humanized.isEmpty()) return humanized;
            } catch (Throwable ignored) {
                // 非 JSON，继续兜底清洗
            }
        }
        // 用药清单常带内部括号/截断药名，对老人不友好：改成"按医嘱用药 + 可执行提醒"。
        int medIdx = value.indexOf("你正在用药（");
        if (medIdx >= 0) {
            int end = value.indexOf("）：", medIdx);
            if (end > medIdx) value = "按医嘱用药：" + value.substring(end + 2);
        }
        if (RAW_FIELD_PATTERN.matcher(value).find() || PY_LITERAL_PATTERN.matcher(value).find()
                || value.contains("{'") || value.contains("[{")) {
            value = value.replace("{", "").replace("}", "")
                    .replace("[", "").replace("]", "").replace("'", "")
                    .replace("condition:", "").replace("condition：", "")
                    .replace("year:", "").replace("year：", "")
                    .replace("status:", "").replace("status：", "")
                    .replace("notes:", "").replace("notes：", "")
                    .replace("name:", "").replace("name：", "")
                    .replace("dose:", "").replace("dose：", "")
                    .replace("frequency:", "").replace("frequency：", "")
                    .replace("allergen:", "").replace("allergen：", "")
                    .replace("reaction:", "").replace("reaction：", "")
                    .replace("None", "").replace("True", "").replace("False", "");
            value = value.replaceAll("\\s{2,}", " ").trim();
        }
        return SleepInsight.sanitize(DisplayText.guidance(value));
    }
    private static String humanizeJsonArray(org.json.JSONArray array) {
        StringBuilder out = new StringBuilder();
        for (int i = 0; i < array.length(); i++) {
            Object item = array.opt(i);
            String text = item instanceof org.json.JSONObject
                    ? humanizeJsonObject((org.json.JSONObject) item)
                    : cleanGuidanceText(String.valueOf(item));
            if (!text.isEmpty()) {
                if (out.length() > 0) out.append("；");
                out.append(text);
            }
        }
        return out.toString();
    }

    private static String humanizeJsonObject(org.json.JSONObject object) {
        String primary = firstNonEmpty(
                object.optString("condition", ""), object.optString("name", ""),
                object.optString("label", ""), object.optString("title", ""),
                object.optString("text", ""), object.optString("body", ""));
        if (primary.isEmpty()) return "";
        String year = object.optString("year", "").trim();
        String status = object.optString("status", "").trim();
        String dose = object.optString("dose", "").trim();
        StringBuilder out = new StringBuilder(primary);
        java.util.List<String> extra = new java.util.ArrayList<>();
        if (!year.isEmpty() && !"未明确".equals(year) && !"未知".equals(year)) {
            extra.add(year.endsWith("年") ? year : year + " 年");
        }
        if (!status.isEmpty() && !"未明确".equals(status) && !"未知".equals(status)) extra.add(status);
        if (!dose.isEmpty() && !"未明确".equals(dose) && !"未知".equals(dose) && !"不详".equals(dose)) extra.add(dose);
        if (!extra.isEmpty()) out.append("（").append(String.join("，", extra)).append("）");
        return out.toString();
    }

    private static String firstNonEmpty(String... values) {
        for (String value : values) {
            if (value != null && !value.trim().isEmpty()) return value.trim();
        }
        return "";
    }

    private void addSlotAdviceCard(JSONArray advice) {
        if (advice == null || advice.length() == 0) return;
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(18), dp(16), dp(18), dp(16));
        body.addView(NativeUi.text(this, getString(R.string.gd_slot_advice_title), 15,
                NativeUi.color(this, R.color.care_hermes_orange), true));
        for (int i = 0; i < advice.length(); i++) {
            JSONObject item = advice.optJSONObject(i);
            if (item == null) continue;
            String title = cleanGuidanceText(item.optString("title", ""));
            String content = cleanGuidanceText(item.optString("body", ""));
            if (title.isEmpty() && content.isEmpty()) continue;
            if (!title.isEmpty()) {
                TextView titleView = NativeUi.text(this, title, 12,
                        NativeUi.color(this, R.color.care_ink), true);
                titleView.setPadding(0, dp(8), 0, 0);
                body.addView(titleView);
            }
            if (!content.isEmpty()) {
                TextView contentView = NativeUi.body(this, content);
                contentView.setPadding(0, dp(2), 0, 0);
                body.addView(contentView);
            }
        }
        card.addView(body);
        contentHost.addView(card, cardLp());
    }

    /** task-40：跨时段后进入页面自动重拉（缓存过期/新时段）。 */
    @Override
    protected void onResume() {
        super.onResume();
        if (contentHost == null) return;
        String memberId = new SessionStore(this).memberId();
        if (memberId == null || memberId.isEmpty()) return;
        int currentSlot = GuidanceSlot.indexNow();
        String slotDate = new java.text.SimpleDateFormat("yyyy-MM-dd",
                java.util.Locale.US).format(new java.util.Date());
        boolean hasDb = LocalDataDb.get(this).getGuidance(memberId, currentSlot, slotDate) != null;
        if (!hasDb && (DailyGuidanceCache.get(this, memberId) == null
                || !DailyGuidanceCache.isValidForCurrentSlot(this, memberId))) {
            load(false);
        }
    }

    private TextView mealRow(String label, String text) {
        TextView view = NativeUi.body(this, label + "：" + text);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(4);
        view.setLayoutParams(lp);
        return view;
    }

    private void addTextCard(String title, String text, boolean orange) {
        text = cleanGuidanceText(text);
        if (text.isEmpty()) return;
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(18), dp(16), dp(18), dp(16));
        body.addView(NativeUi.text(this, title, 15, NativeUi.color(this, R.color.care_ink), true));
        TextView content = NativeUi.body(this, text.trim());
        if (orange) content.setTextColor(NativeUi.color(this, R.color.care_hermes_orange));
        body.addView(content);
        card.addView(body);
        contentHost.addView(card, cardLp());
    }

    private void addListCard(String title, JSONArray items, boolean orange) {
        if (items == null || items.length() == 0) return;
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(18), dp(16), dp(18), dp(16));
        body.addView(NativeUi.text(this, title, 15,
                NativeUi.color(this, orange ? R.color.care_hermes_orange : R.color.care_ink), true));
        for (int i = 0; i < items.length(); i++) {
            String item = cleanGuidanceText(items.optString(i, ""));
            if (item.isEmpty()) continue;
            TextView line = NativeUi.body(this, "· " + item);
            if (orange) line.setTextColor(NativeUi.color(this, R.color.care_hermes_orange));
            body.addView(line);
        }
        card.addView(body);
        contentHost.addView(card, cardLp());
    }

    private void toggleSpeak(MaterialButton button) {
        if (lastData == null) return;
        if (speaking) {
            tts.stop();
            speaking = false;
            button.setText("🔊 朗读");
            return;
        }
        StringBuilder text = new StringBuilder();
        text.append("今日康养方案。").append(lastData.optString("headline", "")).append("。");
        JSONArray basis = lastData.optJSONArray("basis");
        if (basis != null) for (int i = 0; i < basis.length(); i++) text.append(basis.optString(i)).append("。");
        text.append("运动：").append(lastData.optString("exercise", "")).append("。");
        JSONObject meals = lastData.optJSONObject("meals");
        if (meals != null) {
            text.append("早餐：").append(meals.optString("breakfast", "")).append("。");
            text.append("午餐：").append(meals.optString("lunch", "")).append("。");
            text.append("晚餐：").append(meals.optString("dinner", "")).append("。");
        }
        text.append("补充：").append(lastData.optString("energy", "")).append("。");
        appendList(text, "不宜：", lastData.optJSONArray("avoid"));
        appendList(text, "避讳：", lastData.optJSONArray("taboo"));
        tts.speak(text.toString());
        speaking = true;
        button.setText("■ 停止");
    }

    private void appendList(StringBuilder sb, String title, JSONArray items) {
        if (items == null || items.length() == 0) return;
        sb.append(title);
        for (int i = 0; i < items.length(); i++) {
            if (i > 0) sb.append("；");
            sb.append(items.optString(i, ""));
        }
        sb.append("。");
    }

    @Override
    protected void onDestroy() {
        if (guidanceProgress != null) {
            guidanceProgress.cancel();
            guidanceProgress = null;
        }
        if (tts != null) {
            tts.stop();
            tts.shutdown();
        }
        super.onDestroy();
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
}
