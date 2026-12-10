package com.lingdong.kangyang.voice;

import android.content.Context;

import org.json.JSONArray;
import org.json.JSONObject;

/**
 * 首页康养准则的本地个性化兜底（专业、时段化、身体状态强绑定）。
 *
 * <p>后端旧版首页 home_headline 在中文下经常给所有时段同一句
 * “今天不用急、先照顾好眼前”，用户看不出 2 小时变化，也没有结合个人状态。
 * 本类只替换明显的通用句：按当前 2 小时时段 + 最近睡眠/血压/步数/今日不适/用药，
 * 给出不同的具体动作；完整方案、AI 问询仍以后端数据为准。</p>
 */
public final class HomeGuidancePersonalizer {
    private HomeGuidancePersonalizer() {
    }

    public static JSONObject apply(Context context, JSONObject data) {
        if (context == null || data == null) return data;
        try {
            String original = DisplayText.clean(data.optString("home_headline", ""));
            if (original.isEmpty()) original = DisplayText.clean(data.optString("headline", ""));
            State state = loadState(context, data);
            boolean ycNoSleep = "yucheng".equalsIgnoreCase(WearableProfiles.current(context).protocol)
                    && state.sleepHours <= 0
                    && (original.contains("午睡") || original.contains("睡眠"));
            if (!isGeneric(original) && !ycNoSleep) return data;

            JSONObject slot = data.optJSONObject("slot");
            int index = slot == null ? GuidanceSlot.indexNow() : slot.optInt("index", GuidanceSlot.indexNow());
            if (index < 0 || index > 11) index = GuidanceSlot.indexNow();
            String slotLabel = slot == null ? "本时段" : slot.optString("label", "本时段");
            if (slotLabel.isEmpty()) slotLabel = "本时段";

            String action = actionFor(index);
            if ((index == 3 || index == 7) && state.hypertension && state.medication) {
                action += "；按医嘱测血压、按时服药";
            } else if ((index == 3 || index == 7) && state.hypertension) {
                action += "；按医嘱测血压";
            } else if ((index == 3 || index == 7) && state.medication) {
                action += "；按处方服药";
            } else if (index == 9 && state.medication) {
                action += "；按处方服药";
            }
            String headline = buildHeadline(slotLabel, index, state);
            if (headline.isEmpty()) headline = slotLabel + "｜" + action;

            JSONArray advice = new JSONArray();
            advice.put(advice("本时段先做", action + "。" + state.actionDetail()));
            String second = state.secondAdvice(index, data);
            if (second != null && !second.trim().isEmpty()) {
                advice.put(advice(state.secondTitle(index), second));
            }
            // 最多两条，避免首页又变成密密麻麻的长文。
            JSONArray limited = new JSONArray();
            for (int i = 0; i < advice.length() && i < 2; i++) limited.put(advice.opt(i));

            JSONObject copy = new JSONObject(data.toString());
            copy.put("home_headline", DisplayText.clean(headline));
            copy.put("home_advice", limited);
            copy.put("_local_personalized", true);
            return copy;
        } catch (Throwable ignored) {
            return data;
        }
    }

    private static JSONObject advice(String title, String body) throws Exception {
        JSONObject o = new JSONObject();
        o.put("title", DisplayText.clean(title));
        o.put("body", DisplayText.clean(body));
        return o;
    }

    private static boolean isGeneric(String text) {
        if (text == null || text.trim().isEmpty()) return true;
        return text.contains("今天不用急")
                || text.contains("先照顾好眼前")
                || text.contains("今天也慢慢来")
                || text.contains("先照顾好自己")
                || text.contains("先做一件小事")
                || text.contains("复查的事我陪你")
                || text.contains("今天先把吃饭、喝水、休息照顾好");
    }

    /** 12 个 2 小时时段的具体动作，句式和重点不同，避免一个调子。 */
    private static String actionFor(int index) {
        switch (index) {
            case 0:
            case 1:
            case 2:
                return "保持睡眠环境安静；起夜先坐30秒再站，开小灯、扶稳慢走";
            case 3:
                return "起床先坐30秒，喝200毫升温水，再吃早餐";
            case 4:
                return "先做今天最重要的一件事；每坐45–60分钟起身活动2–3分钟";
            case 5:
                return "起身走动2–3分钟、喝水；午饭前不空腹喝浓茶咖啡";
            case 6:
                return "午饭七分饱，先吃菜和蛋白再吃主食；饭后30分钟慢走10–15分钟";
            case 7:
                return "补200毫升温水，起身活动2分钟";
            case 8:
                return "起身活动2分钟；加餐选无糖酸奶或少量坚果，不喝含糖饮料";
            case 9:
                return "晚餐七分饱、少盐少油；饭后慢走10–15分钟，不立即躺下";
            case 10:
                return "停止浓茶咖啡、减少屏幕；温水泡脚或腹式呼吸5分钟";
            default:
                return "准备入睡，卧室保持安静；不再进食和剧烈运动";
        }
    }

    private static String buildHeadline(String slotLabel, int index, State state) {
        String base;
        switch (index) {
            case 0:
            case 1:
            case 2:
                base = "安心睡眠，起夜先坐稳";
                break;
            case 3:
                base = "先补水，再测血压、吃早餐";
                break;
            case 4:
                base = "专注一件事，每小时起身";
                break;
            case 5:
                base = "起身走动，午饭前别空腹喝浓茶";
                break;
            case 6:
                base = "午餐七分饱，饭后慢走";
                break;
            case 7:
                base = "补温水、起身活动，按医嘱测血压";
                break;
            case 8:
                base = "起身活动，选对加餐";
                break;
            case 9:
                base = "晚餐清淡早吃，饭后慢走";
                break;
            case 10:
                base = "减少屏幕，做呼吸放松";
                break;
            default:
                base = "准备入睡，不再进食";
                break;
        }
        String headline = slotLabel + "｜" + base;
        if (state.symptom != null) {
            headline = slotLabel + "｜今日上报" + state.symptom + "：先休息、监测";
        } else if (state.nightShort && index >= 3 && index <= 8) {
            headline = slotLabel + "｜昨夜睡眠" + SleepInsight.formatHours(state.sleepHours)
                    + "小时：轻缓活动，午后补休";
        } else if (state.nap && index >= 6 && index <= 8) {
            headline = slotLabel + "｜今日午睡" + SleepInsight.formatHours(state.sleepHours)
                    + "小时：午后正常活动，今晚按时睡";
        } else if (state.bpVeryHigh) {
            headline = slotLabel + "｜血压" + state.bp + "：先坐下复测，不缓解联系家人";
        } else if (state.hypertension && (index == 3 || index == 7)) {
            headline = slotLabel + "｜按医嘱测血压，避免突然用力";
        } else if (state.medication && (index == 3 || index == 9 || index == 10)) {
            headline = slotLabel + "｜按处方时间用药，不自行加减";
        }
        return DisplayText.brief(headline, 48);
    }

    private static final class State {
        boolean nap;
        boolean nightShort;
        boolean hypertension;
        boolean highLipids;
        boolean medication;
        boolean bpVeryHigh;
        double sleepHours;
        String sleepLabel = "";
        String bp = "";
        String steps = "";
        String symptom;

        String actionDetail() {
            StringBuilder sb = new StringBuilder();
            // 午睡/夜间不足已在标题里写过，第一条不再重复同一数据，避免三行都说 0.5 小时。
            if (sleepHours > 0 && !nap && !nightShort) {
                sb.append(sleepPhrase()).append("。");
            }
            if (symptom != null) {
                sb.append("今日上报").append(symptom).append("，本时段以休息为主。");
            }
            return DisplayText.brief(sb.toString(), 110);
        }

        String sleepPhrase() {
            if (nap) {
                return "今日午睡" + SleepInsight.formatHours(sleepHours) + "小时";
            }
            if (nightShort) {
                return "昨夜睡眠" + SleepInsight.formatHours(sleepHours) + "小时";
            }
            if (sleepLabel != null && !sleepLabel.isEmpty()) {
                return "最近" + sleepLabel + "约" + SleepInsight.formatHours(sleepHours) + "小时";
            }
            return "最近睡眠约" + SleepInsight.formatHours(sleepHours) + "小时";
        }

        String secondTitle(int index) {
            if (symptom != null) return "结合今日不适";
            if (nightShort || nap) return "结合最近睡眠";
            if (bp != null && !bp.isEmpty()) return "结合血压记录";
            if (medication) return "结合用药";
            if (index >= 6 && index <= 9) return "结合今日饮食";
            return "本时段注意";
        }

        String secondAdvice(int index, JSONObject data) {
            if (symptom != null) {
                return "今天上报“" + symptom + "”：先坐下休息、少量多次喝温水；若持续加重，或出现胸痛、气短、意识不清，及时联系家人/就医。";
            }
            if (bpVeryHigh) {
                return "血压记录" + bp + "偏高：先安静坐5分钟复测；若仍很高，或伴胸痛、呼吸困难、言语不清，立即联系家人/120。";
            }
            if (nightShort) {
                return "本时段只做轻缓活动，午后闭目15–20分钟；下午后不喝浓茶咖啡，晚间提前减少屏幕。";
            }
            if (nap) {
                return "午后不必再补长觉，按正常节奏活动；今晚按平时时间入睡。";
            }
            if (hypertension) {
                String bpPart = (bp.isEmpty() || bp.contains("血压读数"))
                        ? "本时段按医嘱测一次血压"
                        : "最近血压记录" + bp + "，按医嘱复测";
                return bpPart + "；少盐、避免情绪激动和突然用力，按处方服药。";
            }
            if (highLipids) {
                return "档案有血脂偏高：本时段及晚餐少油、少盐、少油炸和加工肉；按医嘱用药，不用保健品替代药物。";
            }
            if (medication) {
                return "正在用药：按处方时间和剂量执行，不自行增减、叠加或双倍补服；漏服按医嘱处理。";
            }
            JSONObject meals = data.optJSONObject("meals");
            String meal = "";
            if (meals != null) {
                if (index >= 3 && index <= 5) meal = meals.optString("breakfast", "");
                else if (index >= 6 && index <= 8) meal = meals.optString("lunch", "");
                else if (index >= 9) meal = meals.optString("dinner", "");
            }
            meal = DisplayText.clean(meal);
            if (!meal.isEmpty() && index >= 3) {
                return DisplayText.brief("按档案安排：" + meal, 80);
            }
            if (index < 3) {
                return "夜间不进食、不运动；如出现胸痛、呼吸困难、意识不清或摔倒，立即叫家人并拨打120。";
            }
            return "久坐每小时起身2分钟；有头晕、胸闷、心慌时先停下休息，不缓解时联系家人/就医。";
        }
    }

    private static State loadState(Context context, JSONObject data) {
        State state = new State();
        try {
            String memberId = new SessionStore(context).memberId();
            if (memberId == null || memberId.isEmpty()) return state;
            JSONObject snapshot = LocalDataDb.get(context).getHealthSnapshot(memberId);
            JSONObject summary = snapshot == null ? null : snapshot.optJSONObject("summary");
            JSONObject types = summary == null ? null : summary.optJSONObject("types");
            if (types != null) {
                JSONObject sleep = types.optJSONObject("sleep");
                if (sleep != null) {
                    double hours = sleep.optDouble("latest", 0);
                    if (hours > 0) {
                        state.sleepHours = hours;
                        state.sleepLabel = SleepInsight.labelFromAt(sleep.optString("latest_at", ""));
                        state.nap = SleepInsight.isNap(state.sleepLabel);
                        state.nightShort = !state.nap && state.sleepLabel.contains("夜间") && hours < 6;
                    }
                }
                JSONObject bp = types.optJSONObject("blood_pressure");
                if (bp == null) bp = summary == null ? null : summary.optJSONObject("blood_pressure_latest");
                if (bp != null) {
                    String text = bp.optString("value_text", "");
                    if (text.isEmpty()) text = bp.optString("latest_text", "");
                    double systolic = bp.optDouble("systolic", 0);
                    double diastolic = bp.optDouble("diastolic", 0);
                    if (text.isEmpty() && systolic > 0) {
                        text = Math.round(systolic) + "/" + Math.round(diastolic);
                    }
                    state.bp = DisplayText.clean(text);
                    state.bpVeryHigh = systolic >= 180 || diastolic >= 110;
                }
                JSONObject steps = types.optJSONObject("steps");
                if (steps == null) steps = summary == null ? null : summary.optJSONObject("steps");
                if (steps != null) {
                    String sy = DisplayText.clean(steps.optString("latest", ""));
                    if (sy.isEmpty()) sy = DisplayText.clean(steps.optString("value_text", ""));
                    state.steps = sy;
                }
                if (state.bp.isEmpty() || state.steps.isEmpty()) {
                    LocalDataDb db = LocalDataDb.get(context);
                    if (state.bp.isEmpty()) {
                        JSONObject m = db.getMetric(memberId, "blood_pressure");
                        if (m != null) state.bp = DisplayText.clean(m.optString("value_text", ""));
                    }
                    if (state.steps.isEmpty()) {
                        JSONObject m = db.getMetric(memberId, "steps");
                        if (m != null) state.steps = DisplayText.clean(m.optString("value_text", ""));
                    }
                }
            }
            // 有些旧快照的 summary.types 为空，但 health_metrics 表有最新值：再兜底一次。
            LocalDataDb db = LocalDataDb.get(context);
            if (state.sleepHours <= 0) {
                JSONObject m = db.getMetric(memberId, "sleep");
                if (m != null) {
                    double h = m.optDouble("value", 0);
                    if (h > 0) {
                        state.sleepHours = h;
                        state.sleepLabel = SleepInsight.labelFromAt(m.optString("latest_at", ""));
                        state.nap = SleepInsight.isNap(state.sleepLabel);
                        state.nightShort = !state.nap && state.sleepLabel.contains("夜间") && h < 6;
                    }
                }
            }
            if (state.bp.isEmpty()) {
                JSONObject m = db.getMetric(memberId, "blood_pressure");
                if (m != null) state.bp = DisplayText.clean(m.optString("value_text", ""));
            }
            if (state.steps.isEmpty()) {
                JSONObject m = db.getMetric(memberId, "steps");
                if (m != null) state.steps = DisplayText.clean(m.optString("value_text", ""));
            }
            JSONObject report = DailyReportStore.lastReport(context);
            if (report == null) report = DailyReportStore.loadDraft(context);
            JSONArray symptoms = report == null ? null : report.optJSONArray("symptoms");
            if (symptoms != null) {
                for (int i = 0; i < symptoms.length(); i++) {
                    JSONObject item = symptoms.optJSONObject(i);
                    String name = item == null ? DisplayText.clean(symptoms.optString(i, ""))
                            : DisplayText.clean(item.optString("name", item.optString("title", "")));
                    if (!name.isEmpty() && !"无不适".equals(name) && !"无".equals(name)) {
                        state.symptom = name;
                        break;
                    }
                }
            }
            String personalization = safeJoin(data.optJSONArray("personalization"))
                    + " " + safeJoin(data.optJSONArray("basis"));
            state.hypertension = personalization.contains("高血压");
            state.highLipids = personalization.contains("血脂") || personalization.contains("高脂");
            state.medication = personalization.contains("用药") || personalization.contains("药物")
                    || personalization.contains("服药");
        } catch (Throwable ignored) {
        }
        return state;
    }

    private static String safeJoin(JSONArray array) {
        if (array == null) return "";
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < array.length(); i++) {
            String value = DisplayText.clean(array.optString(i, ""));
            if (!value.isEmpty()) sb.append(value).append(' ');
        }
        return sb.toString();
    }
}
