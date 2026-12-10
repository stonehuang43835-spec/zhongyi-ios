package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;

/**
 * 把「检验趋势」计划统一回写到今日康养方案/首页准则：
 *
 * <ul>
 *   <li>不再每天把具体指标（乙肝、抗核抗体、低密度脂蛋白等）的异常/复查写进首屏标题；</li>
 *   <li>每项计划只在**计划复查日前一天**出现；</li>
 *   <li>日常只在**每个自然月第一次打开**时给一次“本月检验趋势小结”；</li>
 *   <li>其他健康提醒（血压、用药等）保留。</li>
 * </ul>
 *
 * 只纠正客户端显示文本，不修改服务端数据；根因 parser 修复仍需部署。
 */
public final class HealthNarrativeCorrector {
    private static final String PREFS = "guidance_correction";
    private static final String KEY_PLANS = "plans_";
    private static final String KEY_MONTH = "plan_notice_month_";
    private static final int MAX_NOTICE_PLANS = 3;

    private static volatile JSONArray memoryPlans;
    private static volatile String memoryMember = "";

    private HealthNarrativeCorrector() {
    }

    public interface Callback {
        void onReady(JSONObject data);
    }

    /** CareFragment 拿到全部趋势计划后缓存。 */
    public static void remember(Context context, List<CareTrendPlanner.Plan> plans) {
        if (context == null || plans == null) return;
        try {
            JSONArray array = new JSONArray();
            for (CareTrendPlanner.Plan plan : plans) {
                if (plan == null) continue;
                JSONObject item = new JSONObject();
                item.put("key", plan.key == null ? "" : plan.key);
                item.put("title", plan.title == null ? "" : plan.title);
                item.put("controlled", plan.controlled);
                item.put("trendText", plan.trendText == null ? "" : plan.trendText);
                item.put("nextDateIso", plan.nextDateIso == null ? "" : plan.nextDateIso);
                item.put("summary", plan.summary == null ? "" : plan.summary);
                item.put("sourceId", plan.sourceId == null ? "" : plan.sourceId);
                array.put(item);
            }
            if (array.length() == 0) return;
            String member = memberId(context);
            memoryPlans = array;
            memoryMember = member;
            SharedPreferences p = prefs(context);
            if (p.getString(KEY_MONTH + member, "").isEmpty()) {
                p.edit().putString(KEY_MONTH + member, monthKey()).apply();
            }
            p.edit().putString(KEY_PLANS + member, array.toString()).apply();
        } catch (Throwable ignored) {
        }
    }

    public static JSONObject correctCached(Context context, JSONObject data) {
        if (context == null || data == null) return data;
        apply(context, data, loadPlans(context));
        return data;
    }

    /** 没有缓存时先拉一次 checkups；失败则保持原文（不编造结论）。 */
    public static void correctAsync(Context context, JSONObject data, Callback callback) {
        if (context == null || data == null) {
            if (callback != null) callback.onReady(data);
            return;
        }
        JSONArray cached = loadPlans(context);
        if (cached != null && cached.length() > 0) {
            apply(context, data, cached);
            if (callback != null) callback.onReady(data);
            return;
        }
        String memberId = memberId(context);
        if (memberId.isEmpty()) {
            if (callback != null) callback.onReady(data);
            return;
        }
        new ApiClient(context).get("/api/v1/records/members/" + memberId + "/checkups?limit=50",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject response) {
                        JSONArray items = response == null ? null : response.optJSONArray("items");
                        List<CareTrendPlanner.Plan> plans = CareTrendPlanner.analyze(items, null);
                        remember(context, plans);
                        apply(context, data, loadPlans(context));
                        if (callback != null) callback.onReady(data);
                    }

                    @Override public void onError(String message) {
                        if (callback != null) callback.onReady(data);
                    }
                });
    }

    private static void apply(Context context, JSONObject data, JSONArray plans) {
        if (data == null || plans == null || plans.length() == 0) return;
        String notice = buildNotice(context, plans);
        // 1) 大标题不再承载任何具体异常指标
        String headline = NativePersonalData.clean(data.optString("headline", ""));
        if (containsTracked(headline, plans)) {
            put(data, "headline",
                    "今天按平时节律安排，继续按医嘱管理；活动以不劳累为度，其他按今日方案执行。");
        }
        String homeHeadline = NativePersonalData.clean(data.optString("home_headline", ""));
        if (containsTracked(homeHeadline, plans)) {
            put(data, "home_headline", "今天按平时节律安排，活动以不劳累为度。");
        }

        // 2) abnormal_alerts 移除具体检验指标；其他提醒保留
        JSONArray abnormal = data.optJSONArray("abnormal_alerts");
        if (abnormal != null) {
            JSONArray kept = new JSONArray();
            for (int i = 0; i < abnormal.length(); i++) {
                String alert = NativePersonalData.clean(abnormal.optString(i, ""));
                if (alert.isEmpty() || containsTracked(alert, plans)) continue;
                kept.put(alert);
            }
            put(data, "abnormal_alerts", kept);
        }

        // 3) 递归清洗其他字段里的具体检验指标分句
        sanitizeObject(data, plans);

        // 4) 只有计划前一天/每月首次打开才有趋势提示
        if (notice.isEmpty()) data.remove("_trend_notice");
        else put(data, "_trend_notice", notice);
    }

    /** 每天最多一条：计划前一天列出明天复查；否则每月第一次打开列一次计划小结。 */
    private static String buildNotice(Context context, JSONArray plans) {
        java.time.LocalDate today = java.time.LocalDate.now();
        List<JSONObject> tomorrow = new ArrayList<>();
        List<JSONObject> all = new ArrayList<>();
        for (int i = 0; i < plans.length(); i++) {
            JSONObject plan = plans.optJSONObject(i);
            if (plan == null) continue;
            all.add(plan);
            try {
                String next = plan.optString("nextDateIso", "");
                if (next.isEmpty()) continue;
                java.time.LocalDate due = java.time.LocalDate.parse(next);
                if (today.equals(due.minusDays(1))) tomorrow.add(plan);
            } catch (Throwable ignored) {
            }
        }
        boolean dayBefore = !tomorrow.isEmpty();
        boolean monthly = false;
        try {
            String member = memberId(context);
            String month = monthKey();
            String last = prefs(context).getString(KEY_MONTH + member, "");
            if (last.isEmpty()) {
                prefs(context).edit().putString(KEY_MONTH + member, month).apply();
            } else if (!month.equals(last)) {
                monthly = true;
                prefs(context).edit().putString(KEY_MONTH + member, month).apply();
            }
        } catch (Throwable ignored) {
        }
        if (dayBefore) {
            StringBuilder sb = new StringBuilder("明天计划复查：");
            appendPlans(sb, tomorrow);
            return sb.toString();
        }
        if (monthly) {
            StringBuilder sb = new StringBuilder("本月检验趋势小结：");
            appendPlans(sb, all);
            return sb.toString();
        }
        return "";
    }

    private static void appendPlans(StringBuilder sb, List<JSONObject> plans) {
        int count = 0;
        for (JSONObject plan : plans) {
            if (count >= MAX_NOTICE_PLANS) break;
            if (count > 0) sb.append("\n");
            sb.append(planLine(plan));
            count++;
        }
    }

    private static String planLine(JSONObject plan) {
        String title = NativePersonalData.clean(plan.optString("title", ""));
        String trend = NativePersonalData.clean(plan.optString("trendText", ""));
        String next = NativePersonalData.clean(plan.optString("nextDateIso", ""));
        boolean controlled = plan.optBoolean("controlled", false);
        if (title.isEmpty()) title = "检验项目";
        StringBuilder sb = new StringBuilder(title);
        if (!trend.isEmpty()) sb.append("：").append(trend);
        if (controlled) sb.append("，已控制");
        else sb.append("，需按计划复查");
        if (!next.isEmpty()) sb.append("，计划 ").append(next).append(" 复查");
        return sb.toString();
    }

    private static void sanitizeObject(Object node, JSONArray plans) {
        if (node instanceof JSONObject) {
            JSONObject object = (JSONObject) node;
            JSONArray names = object.names();
            if (names == null) return;
            for (int i = 0; i < names.length(); i++) {
                String key = names.optString(i, "");
                if ("_trend_notice".equals(key)) continue;
                Object value = object.opt(key);
                if (value instanceof String) {
                    String original = (String) value;
                    String fixed = sanitizeText(original, plans);
                    if (!fixed.equals(original)) put(object, key, fixed);
                } else if (value instanceof JSONObject || value instanceof JSONArray) {
                    sanitizeObject(value, plans);
                }
            }
        } else if (node instanceof JSONArray) {
            JSONArray array = (JSONArray) node;
            for (int i = 0; i < array.length(); i++) {
                Object value = array.opt(i);
                if (value instanceof String) {
                    String original = (String) value;
                    String fixed = sanitizeText(original, plans);
                    if (!fixed.equals(original)) {
                        try { array.put(i, fixed); } catch (Throwable ignored) { }
                    }
                } else if (value instanceof JSONObject || value instanceof JSONArray) {
                    sanitizeObject(value, plans);
                }
            }
        }
    }

    private static String sanitizeText(String text, JSONArray plans) {
        if (text == null || text.isEmpty()) return text;
        if (!containsTracked(text, plans)) return text;
        String fixed = text;
        // 按分句删除包含具体检验指标的分句，保留血压、用药、活动等其他提醒
        String[] clauses = fixed.split("(?<=[；。])");
        StringBuilder kept = new StringBuilder();
        for (String clause : clauses) {
            if (containsTracked(clause, plans)) continue;
            kept.append(clause);
        }
        fixed = kept.toString();
        // 去掉评分扣分机制，用户不需要看
        fixed = fixed.replaceAll(
                "档案提示高风险：?近期有 \\d+ 份中风险检查报告，扣 \\d+ 分且封顶 \\d+ 分，建议按报告要求复查，本时段按报告建议优先复查；?",
                "档案里还有需要按报告复查的项目；");
        fixed = fixed.replaceAll("近期异常指标：\\s*[；。]?", "");
        fixed = fixed.replaceAll("；{2,}", "；").replaceAll("^[；。\\s]+", "")
                .replaceAll("[；\\s]+$", "");
        return fixed;
    }

    private static boolean containsTracked(String text, JSONArray plans) {
        if (text == null || text.isEmpty() || plans == null) return false;
        for (int i = 0; i < plans.length(); i++) {
            JSONObject plan = plans.optJSONObject(i);
            if (plan == null) continue;
            String title = NativePersonalData.clean(plan.optString("title", ""));
            for (String token : tokens(title)) {
                if (token.length() >= 2 && text.contains(token)) return true;
            }
        }
        return false;
    }

    private static String[] tokens(String title) {
        if (title == null) return new String[0];
        String base = title.replaceAll("[（(].*?[）)]", "").trim();
        List<String> list = new ArrayList<>();
        list.add(title);
        if (!base.isEmpty()) list.add(base);
        if (title.contains("HBV") || title.contains("乙肝")) {
            list.add("乙肝"); list.add("HBV"); list.add("乙型肝炎");
        }
        if (title.contains("抗核抗体")) { list.add("抗核抗体"); list.add("ANA"); }
        if (title.contains("类风湿")) { list.add("类风湿因子"); list.add("RF"); }
        if (title.contains("血沉")) { list.add("血沉"); list.add("ESR"); }
        if (title.contains("低密度")) { list.add("低密度脂蛋白"); list.add("LDL"); }
        if (title.contains("尿酸")) list.add("尿酸");
        if (title.contains("肌酐")) list.add("肌酐");
        if (title.contains("谷丙") || title.contains("ALT")) { list.add("谷丙"); list.add("ALT"); }
        if (title.contains("糖化")) list.add("糖化血红蛋白");
        if (title.contains("血糖")) list.add("血糖");
        if (title.contains("肿瘤")) list.add("肿瘤标志");
        return list.toArray(new String[0]);
    }

    private static JSONArray loadPlans(Context context) {
        String member = memberId(context);
        if (memoryPlans != null && member.equals(memoryMember)) return memoryPlans;
        try {
            String raw = prefs(context).getString(KEY_PLANS + member, "");
            if (raw == null || raw.isEmpty()) return null;
            JSONArray plans = new JSONArray(raw);
            memoryPlans = plans;
            memoryMember = member;
            return plans;
        } catch (Throwable ignored) {
            return null;
        }
    }

    private static void put(JSONObject object, String key, Object value) {
        try {
            object.put(key, value);
        } catch (Throwable ignored) {
        }
    }

    private static String monthKey() {
        return new java.text.SimpleDateFormat("yyyy-MM", java.util.Locale.CHINA)
                .format(new java.util.Date());
    }

    private static String memberId(Context context) {
        String member = new SessionStore(context).memberId();
        return member == null ? "" : member;
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext()
                .getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }
}
