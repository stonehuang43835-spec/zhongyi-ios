package com.lingdong.kangyang.voice;

import org.json.JSONArray;
import org.json.JSONObject;

import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * 检验趋势与复查计划（2026-11-30）。
 *
 * <p>把同一指标在多次报告中的值串起来，给用户一句人话结论：
 * 现在在什么范围、是否控制住、要不要担心、下次什么时候复查；
 * 同时生成一个"提前一天提醒"的任务计划，供 {@link FollowUpReminder} 写入提醒。</p>
 */
public final class CareTrendPlanner {
    private static final DateTimeFormatter DATE = DateTimeFormatter.ofPattern("yyyy-MM-dd");
    private static final Pattern VALUE = Pattern.compile("([<>≤≥]?)\\s*(\\d+(?:\\.\\d+)?(?:[EeE][+-]?\\d+)?)");
    private static final Pattern HBV_RAW = Pattern.compile(
            "(?:乙型肝炎病毒|HBV)[^\\n]{0,60}?(?:DNA|病毒DNA)[^\\n]{0,30}?([<>≤≥]?)\\s*(\\d+(?:\\.\\d+)?(?:[EeE][+-]?\\d+)?)",
            Pattern.CASE_INSENSITIVE);
    private static final Pattern HBV_ITEM = Pattern.compile("乙肝|HBV|乙型肝炎", Pattern.CASE_INSENSITIVE);

    private CareTrendPlanner() {
    }

    public static class Plan {
        public String key;
        public String title;
        public String summary;
        public String nextDateLabel;
        public String nextDateIso;
        public String reminderDateIso;
        public String sourceId;
        public String notes;
        public String priority = "medium";
        public boolean controlled;
        /** 人话趋势：如“4月27日 1.87E+04 → 6月29日 <3.00E+01”。 */
        public String trendText = "";
    }

    private static class Obs {
        LocalDate date;
        String display;
        String op;
        Double number;
        String reference;
        boolean abnormal;
    }

    public static List<Plan> analyze(JSONArray checkups, JSONObject wearable) {
        List<Plan> plans = new ArrayList<>();
        if (checkups == null) return plans;
        Plan hbv = hbvPlan(checkups);
        if (hbv != null) plans.add(hbv);
        plans.addAll(otherPlans(checkups, hbv));
        if (plans.size() > 4) plans = new ArrayList<>(plans.subList(0, 4));
        return plans;
    }

    public static String wearableSummary(JSONObject wearable) {
        if (wearable == null) return "";
        List<String> parts = new ArrayList<>();
        double sleep = wearable.optDouble("sleep_avg_hours", Double.NaN);
        double steps = wearable.optDouble("steps_daily_avg", Double.NaN);
        if (!Double.isNaN(sleep) && sleep > 0) parts.add("近 7 天睡眠约 " + String.format(java.util.Locale.CHINA, "%.1f", sleep) + " 小时/天");
        if (!Double.isNaN(steps) && steps > 0) parts.add("步数约 " + String.format(java.util.Locale.CHINA, "%,.0f", steps) + " 步/天");
        if (parts.isEmpty()) return "";
        return "穿戴设备：" + String.join("、", parts) + "；手环数据仅作趋势参考。";
    }

    private static Plan hbvPlan(JSONArray checkups) {
        Map<String, Obs> byDate = new LinkedHashMap<>();
        for (int i = 0; i < checkups.length(); i++) {
            JSONObject checkup = checkups.optJSONObject(i);
            if (checkup == null) continue;
            LocalDate date = parseDate(NativePersonalData.clean(checkup.optString("checkup_date", "")));
            if (date == null) date = parseDate(NativePersonalData.clean(checkup.optString("created_at", "")));
            String raw = "";
            JSONObject rawObj = checkup.optJSONObject("raw");
            if (rawObj != null) raw = rawObj.optString("report_text", "");
            // 1) 结构化指标
            JSONArray items = checkup.optJSONArray("items");
            if (items != null) {
                for (int j = 0; j < items.length(); j++) {
                    JSONObject item = items.optJSONObject(j);
                    if (item == null) continue;
                    String name = NativePersonalData.clean(item.optString("item_name", ""));
                    if (!HBV_ITEM.matcher(name).find()) continue;
                    Obs obs = parseObs(date, NativePersonalData.clean(item.optString("value_text", "")),
                            NativePersonalData.clean(item.optString("reference", "")), item.optBoolean("abnormal", false));
                    if (obs != null) byDate.put(obs.date + "|" + obs.display, obs);
                }
            }
            // 2) 原文兜底（4 月体检报告的结构化指标可能没抽出来）
            if (raw != null && !raw.isEmpty()) {
                Matcher matcher = HBV_RAW.matcher(raw);
                if (matcher.find()) {
                    String display = (matcher.group(1) == null ? "" : matcher.group(1)) + matcher.group(2);
                    Obs obs = parseObs(date, display, "<30 IU/mL", false);
                    if (obs != null) byDate.put(obs.date + "|" + obs.display, obs);
                }
            }
        }
        List<Obs> list = new ArrayList<>(byDate.values());
        if (list.isEmpty()) return null;
        list.sort(Comparator.comparing(o -> o.date));
        Obs latest = list.get(list.size() - 1);
        Obs prior = list.size() >= 2 ? list.get(list.size() - 2) : null;
        boolean latestControlled = latest.op.contains("<") || (latest.number != null && latest.number <= 30.0);
        boolean priorHigh = prior != null && ((prior.number != null && prior.number > 30.0) || prior.abnormal);
        Plan plan = new Plan();
        plan.key = "hbv-dna";
        plan.title = "乙肝病毒DNA（HBV-DNA）";
        plan.trendText = (prior != null ? monthDay(prior.date) + " " + prior.display + " → " : "")
                + monthDay(latest.date) + " " + displayText(latest);
        plan.sourceId = "followup:hbv:" + latest.date.format(DATE);
        plan.controlled = latestControlled;
        plan.priority = "high";
        StringBuilder summary = new StringBuilder();
        summary.append("乙肝病毒DNA：");
        if (prior != null) {
            summary.append(monthDay(prior.date)).append(" ").append(prior.display)
                    .append(" → ").append(monthDay(latest.date)).append(" ").append(displayText(latest));
        } else {
            summary.append(monthDay(latest.date)).append(" ").append(displayText(latest));
        }
        if (latestControlled) {
            summary.append("（低于检测下限）。");
            if (priorHigh) {
                summary.append("已经从高位降到检测不到，说明病毒复制被抑制住了，目前是控制住的，不用过度担心。");
            } else {
                summary.append("目前处于检测不到的范围，说明控制得比较稳，不用过度担心。");
            }
            summary.append("继续按医嘱抗病毒治疗，不要自行停药或减量；如正在服用韦立德/替诺福韦等药，以医生方案为准。");
        } else {
            summary.append("，仍高于检测下限。");
            summary.append("需要尽快和肝病/感染科医生确认用药方案，不要自行停药或加药。");
        }
        plan.summary = summary.toString();
        LocalDate next;
        if (latestControlled) {
            next = latest.date.plusMonths(6);
            if (next.isBefore(LocalDate.now())) next = LocalDate.now().plusDays(14);
            plan.summary += "建议 " + next.format(DATE) + " 前后复查乙肝病毒DNA。";
        } else {
            next = LocalDate.now().plusDays(14);
            plan.summary += "建议两周内复查乙肝病毒DNA，并尽快复诊。";
        }
        plan.nextDateIso = next.format(DATE);
        plan.nextDateLabel = monthDay(next) + "（" + next.format(DATE) + "）";
        LocalDate remind = next.minusDays(1);
        if (!remind.isAfter(LocalDate.now())) remind = LocalDate.now().plusDays(1);
        plan.reminderDateIso = remind.format(DATE) + "T10:00:00";
        plan.notes = "复查乙肝病毒DNA（HBV-DNA）。计划日期 " + next.format(DATE)
                + "；带上 4 月/6 月报告和正在服用的药盒，按医生要求空腹或按时复诊。";
        return plan;
    }

    private static List<Plan> otherPlans(JSONArray checkups, Plan hbv) {
        Map<String, List<Obs>> byName = new LinkedHashMap<>();
        Map<String, String> category = new LinkedHashMap<>();
        for (int i = 0; i < checkups.length(); i++) {
            JSONObject checkup = checkups.optJSONObject(i);
            if (checkup == null) continue;
            LocalDate date = parseDate(NativePersonalData.clean(checkup.optString("checkup_date", "")));
            if (date == null) date = parseDate(NativePersonalData.clean(checkup.optString("created_at", "")));
            JSONArray items = checkup.optJSONArray("items");
            if (items != null) {
                for (int j = 0; j < items.length(); j++) {
                    JSONObject item = items.optJSONObject(j);
                    if (item == null) continue;
                    String name = NativePersonalData.clean(item.optString("item_name", ""));
                    String cat = categoryFor(name);
                    if (cat == null) continue;
                    String valueText = NativePersonalData.clean(item.optString("value_text", ""));
                    if (valueText.isEmpty() && !item.isNull("value_num")) {
                        valueText = String.valueOf(item.optDouble("value_num", Double.NaN));
                        if (valueText.endsWith(".0")) valueText = valueText.substring(0, valueText.length() - 2);
                    }
                    Obs obs = parseObs(date, valueText,
                            NativePersonalData.clean(item.optString("reference", "")), item.optBoolean("abnormal", false));
                    if (obs == null) continue;
                    byName.computeIfAbsent(name, k -> new ArrayList<>()).add(obs);
                    category.put(name, cat);
                }
            }
            JSONObject rawObj = checkup.optJSONObject("raw");
            String raw = rawObj == null ? "" : rawObj.optString("report_text", "");
            if (raw != null && !raw.isEmpty()) addRawObservations(byName, category, date, raw);
        }
        List<Plan> result = new ArrayList<>();
        for (Map.Entry<String, List<Obs>> entry : byName.entrySet()) {
            List<Obs> list = entry.getValue();
            list.sort(Comparator.comparing(o -> o.date));
            Obs latest = list.get(list.size() - 1);
            Obs prior = list.size() >= 2 ? list.get(list.size() - 2) : null;
            boolean priorAbnormal = prior != null && prior.abnormal;
            if (!latest.abnormal && !priorAbnormal) continue;
            if ("乙肝病毒DNA（HBV-DNA）".equals(entry.getKey())) continue;
            String cat = category.get(entry.getKey());
            int months = "rheum".equals(cat) ? 3 : ("lipid".equals(cat) || "tumor".equals(cat) ? 6 : 3);
            boolean controlled = !latest.abnormal && priorAbnormal;
            Plan plan = new Plan();
            plan.key = cat + ":" + entry.getKey();
            plan.title = entry.getKey();
            plan.controlled = controlled;
            plan.priority = latest.abnormal ? "high" : "medium";
            StringBuilder trend = new StringBuilder();
            if (prior != null) trend.append(monthDay(prior.date)).append(" ").append(prior.display).append(" → ");
            trend.append(monthDay(latest.date)).append(" ").append(displayText(latest));
            plan.trendText = trend.toString();
            StringBuilder s = new StringBuilder(entry.getKey()).append("：");
            if (prior != null) {
                s.append(monthDay(prior.date)).append(" ").append(prior.display)
                        .append(" → ").append(monthDay(latest.date)).append(" ").append(displayText(latest)).append("。");
            } else {
                s.append(monthDay(latest.date)).append(" ").append(displayText(latest)).append("。");
            }
            LocalDate next = latest.date.plusMonths(months);
            boolean overdue = next.isBefore(LocalDate.now());
            if (controlled) {
                s.append("最新结果已回到参考范围，说明这项在好转，不用过度担心；仍建议按时复查确认。");
            } else if (overdue) {
                s.append("最新报告仍提示异常，已经超过建议复查时间，建议这两周内尽快到");
                if ("rheum".equals(cat)) s.append("风湿免疫科");
                else if ("lipid".equals(cat)) s.append("心内科或全科");
                s.append("复查，具体以医生意见为准。");
            } else {
                s.append("最新报告仍提示异常，建议 ").append(months).append(" 个月内复查");
                if ("rheum".equals(cat)) s.append("风湿免疫科");
                s.append("，具体以医生意见为准。");
            }
            if (overdue) next = LocalDate.now().plusDays(14);
            plan.summary = s.toString();
            plan.nextDateIso = next.format(DATE);
            plan.nextDateLabel = monthDay(next) + "（" + next.format(DATE) + "）";
            LocalDate remind = next.minusDays(1);
            if (!remind.isAfter(LocalDate.now())) remind = LocalDate.now().plusDays(1);
            plan.reminderDateIso = remind.format(DATE) + "T10:00:00";
            plan.sourceId = "followup:" + cat + ":" + entry.getKey().hashCode() + ":" + latest.date.format(DATE);
            plan.notes = "复查" + entry.getKey() + "。计划日期 " + next.format(DATE)
                    + "；带上近期报告；具体复查时间以医生意见为准。";
            result.add(plan);
        }
        result.sort((a, b) -> Boolean.compare(a.controlled, b.controlled));
        return result;
    }

    /** 结构化指标漏抽时，从报告原文兜底抓常见异常指标（ANA/RF/ESR/血脂等）。 */
    private static void addRawObservations(Map<String, List<Obs>> byName, Map<String, String> category,
                                           LocalDate date, String raw) {
        if (date == null || raw == null) return;
        addRawPattern(byName, category, date, raw, "抗核抗体",
                Pattern.compile("抗核抗体[^\\n]{0,50}?(1\\s*[:：]\\s*\\d+\\s*\\+?)"), "rheum");
        addRawPattern(byName, category, date, raw, "类风湿因子",
                Pattern.compile("类风湿因子[^\\n]{0,40}?(\\d+(?:\\.\\d+)?)\\s*IU/mL", Pattern.CASE_INSENSITIVE), "rheum");
        addRawPattern(byName, category, date, raw, "血沉",
                Pattern.compile("血沉[^\\n]{0,40}?(\\d+(?:\\.\\d+)?)\\s*mm/h", Pattern.CASE_INSENSITIVE), "rheum");
        addRawPattern(byName, category, date, raw, "低密度脂蛋白",
                Pattern.compile("低密度脂蛋白[^\\n]{0,40}?(\\d+(?:\\.\\d+)?)"), "lipid");
    }

    private static void addRawPattern(Map<String, List<Obs>> byName, Map<String, String> category,
                                      LocalDate date, String raw, String name, Pattern pattern, String cat) {
        Matcher matcher = pattern.matcher(raw);
        if (!matcher.find()) return;
        Obs obs = new Obs();
        obs.date = date;
        obs.display = matcher.group(1).replaceAll("\\s+", "");
        obs.op = "";
        obs.abnormal = true;
        Matcher value = VALUE.matcher(obs.display);
        if (value.find()) {
            try { obs.number = Double.parseDouble(value.group(2)); } catch (Exception ignored) { obs.number = null; }
        }
        List<Obs> list = byName.computeIfAbsent(name, k -> new ArrayList<>());
        for (Obs existing : list) {
            if (existing.date.equals(date) && existing.display.equals(obs.display)) return;
        }
        list.add(obs);
        category.put(name, cat);
    }

    private static String categoryFor(String name) {
        if (name == null) return null;
        if (name.contains("抗核抗体") || name.contains("ANA") || name.contains("类风湿")
                || name.contains("RF") || name.contains("血沉") || name.contains("ESR")) return "rheum";
        if (name.contains("低密度脂蛋白") || name.contains("LDL") || name.contains("总胆固醇")
                || name.contains("甘油三酯")) return "lipid";
        if (name.contains("尿酸")) return "uric";
        if (name.contains("肌酐")) return "renal";
        if (name.contains("谷丙") || name.contains("ALT") || name.contains("谷草") || name.contains("AST")) return "liver";
        if (name.contains("糖化") || name.contains("空腹血糖") || name.contains("血糖")) return "glucose";
        if (name.contains("甲胎蛋白") || name.contains("癌胚抗原") || name.contains("肿瘤标志")) return "tumor";
        return null;
    }

    private static Obs parseObs(LocalDate date, String valueText, String reference, boolean abnormal) {
        if (date == null) return null;
        String text = NativePersonalData.clean(valueText);
        if (text.isEmpty()) return null;
        Matcher matcher = VALUE.matcher(text);
        if (!matcher.find()) return null;
        Obs obs = new Obs();
        obs.date = date;
        obs.op = matcher.group(1) == null ? "" : matcher.group(1);
        obs.display = obs.op + matcher.group(2);
        try {
            obs.number = Double.parseDouble(matcher.group(2));
        } catch (NumberFormatException ignored) {
            obs.number = null;
        }
        obs.reference = reference;
        obs.abnormal = abnormal;
        if (!abnormal && obs.number != null && reference != null) {
            Matcher range = Pattern.compile("([<>≤≥]?)\\s*(\\d+(?:\\.\\d+)?)").matcher(reference);
            if (range.find()) {
                try {
                    double bound = Double.parseDouble(range.group(2));
                    String op = range.group(1);
                    if ("<".equals(op) || "≤".equals(op)) {
                        obs.abnormal = obs.number > bound;
                    }
                } catch (NumberFormatException ignored) {
                }
            }
        }
        return obs;
    }

    private static String displayText(Obs obs) {
        if (obs == null) return "";
        return obs.display;
    }

    private static String monthDay(LocalDate date) {
        return date.getMonthValue() + "月" + date.getDayOfMonth() + "日";
    }

    private static LocalDate parseDate(String value) {
        if (value == null) return null;
        String text = value.trim();
        if (text.length() < 10) return null;
        try {
            return LocalDate.parse(text.substring(0, 10), DATE);
        } catch (Exception ignored) {
            return null;
        }
    }
}
