package com.lingdong.kangyang.voice;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/**
 * 档案驱动的日常活动与一日三餐建议（不依赖网络，先保证可用）。
 *
 * <p>只做日常康养参考：根据年龄、BMI、慢病/既往史、用药与中医体质，给出
 * “适合做什么活动”和“三餐更适合哪些食材”，不诊断、不处方。</p>
 */
public final class PersonalCarePlan {
    public final List<String> activityLines = new ArrayList<>();
    public final List<String> mealLines = new ArrayList<>();
    public final List<String> avoidLines = new ArrayList<>();
    public final List<String> basisLines = new ArrayList<>();
    public String disclaimer = "仅作日常康养参考，具体饮食与运动方案请以医生或营养师意见为准；出现不适及时就医。";

    private PersonalCarePlan() {
    }

    public static PersonalCarePlan build(HealthContext ctx) {
        if (ctx == null) ctx = HealthContext.empty();
        PersonalCarePlan plan = new PersonalCarePlan();
        String all = ctx.conditionText() + " " + ctx.constitution;
        boolean hyper = ctx.hasHypertension();
        boolean lipid = ctx.hasHyperlipidemia();
        boolean liver = ctx.hasHepatitis();
        boolean gout = ctx.hasGout();
        boolean kidney = ctx.hasKidneyIssue();
        boolean gastric = ctx.hasGastricIssue();
        boolean diabetes = ctx.hasDiabetes();
        boolean heart = ctx.hasHeartDisease();
        boolean sleep = ctx.hasSleepIssue();
        boolean damp = all.contains("湿") || all.contains("脾虚");
        boolean cold = all.contains("阳虚") || all.contains("畏寒") || all.contains("寒");
        boolean overweight = ctx.overweight();

        // ---------------- 活动 ----------------
        if (hyper || heart) {
            plan.activityLines.add("快走或八段锦 20–30 分钟/天，每周 5 天；运动前先静坐测血压，避免憋气、突然发力和头低脚高动作。");
        } else if (liver) {
            plan.activityLines.add("八段锦、太极或快走 20–30 分钟/天，以不疲劳、能正常说话为度；避免空腹和熬夜后剧烈运动。");
        } else if (gastric) {
            plan.activityLines.add("饭后 30 分钟慢走 15–20 分钟，避免刚吃完就躺下或剧烈运动。");
        } else {
            plan.activityLines.add("快走 20–30 分钟/天 + 八段锦 10–15 分钟，微微出汗、能正常说话即可。");
        }
        if (damp) plan.activityLines.add("饭后慢走 10 分钟，帮助脾胃运化；久坐每小时起身活动 2 分钟。");
        if (ctx.age >= 65) plan.activityLines.add("起身先坐 30 秒再站，扶稳再走，防跌倒。");
        if (ctx.bmi > 0 && ctx.bmi >= 28 && !hyper) {
            plan.activityLines.add("体重管理期每周累计 150–300 分钟中等强度活动，从每次 10 分钟开始。");
        }

        // ---------------- 三餐 ----------------
        String breakfast;
        if (gastric) breakfast = "小米南瓜粥 + 蒸蛋 + 软烂青菜";
        else if (diabetes) breakfast = "杂粮粥半碗 + 水煮蛋 + 焯青菜（先吃菜和蛋）";
        else breakfast = "小米山药粥 + 水煮蛋 + 焯青菜";
        plan.mealLines.add("早餐：" + breakfast);

        String lunch;
        if (gout) lunch = "杂粮饭 + 鸡蛋/鸡胸肉 + 西兰花（少喝肉汤）";
        else if (liver) lunch = "杂粮饭 + 清蒸鱼/鸡胸肉 + 西兰花";
        else if (lipid) lunch = "杂粮饭 + 深海鱼/豆腐 + 绿叶菜";
        else lunch = "杂粮饭 + 清蒸鱼/鸡胸肉 + 绿叶菜";
        plan.mealLines.add("午餐：" + lunch);

        String dinner;
        if (gastric) dinner = "小米南瓜粥 + 蒸蛋 + 软烂青菜";
        else if (diabetes) dinner = "杂粮饭半碗 + 豆腐 + 菌菇青菜";
        else dinner = "南瓜小米粥 + 豆腐 + 菌菇青菜";
        plan.mealLines.add("晚餐：" + dinner);

        // ---------------- 少碰 ----------------
        if (hyper) plan.avoidLines.add("咸菜、腊肉、香肠、卤味、火锅和重口味外卖");
        if (lipid || heart) plan.avoidLines.add("油炸食品、肥肉、动物内脏、奶油点心");
        if (liver) plan.avoidLines.add("酒精（白酒/啤酒/红酒）、生腌海鲜和霉变食物");
        if (gout) plan.avoidLines.add("海鲜、动物内脏、浓肉汤和啤酒");
        if (diabetes) plan.avoidLines.add("奶茶、含糖饮料、甜点和糖果");
        if (gastric) plan.avoidLines.add("辣椒、浓茶、咖啡、生冷和过酸食物");
        if (damp || cold) plan.avoidLines.add("冰饮、生冷沙拉和过多寒凉水果");
        if (kidney) plan.avoidLines.add("过咸食物及高钾食物（香蕉、橙子、土豆、紫菜等，按肾科医嘱）");
        if (sleep) plan.avoidLines.add("下午后的浓茶、咖啡和酒精，避免影响睡眠");
        if (!ctx.allergies.isEmpty()) {
            StringBuilder allergy = new StringBuilder("已知过敏原：");
            for (int i = 0; i < ctx.allergies.size(); i++) {
                if (i > 0) allergy.append("、");
                allergy.append(ctx.allergies.get(i));
            }
            plan.avoidLines.add(allergy.toString());
        }
        if (plan.avoidLines.isEmpty()) plan.avoidLines.add("过多盐、油炸食品和含糖饮料");

        // ---------------- 依据 ----------------
        Set<String> basis = new LinkedHashSet<>();
        for (String tag : ctx.tags) {
            if (tag != null && !tag.trim().isEmpty()) basis.add(tag.trim());
            if (basis.size() >= 4) break;
        }
        if (!ctx.constitution.isEmpty() && !ctx.constitution.contains("null")) {
            String c = DisplayText.brief(ctx.constitution, 26);
            if (!c.isEmpty()) basis.add(c);
        }
        if (!ctx.conditions.isEmpty() && basis.isEmpty()) {
            for (String c : ctx.conditions) {
                if (c != null && !c.trim().isEmpty()) basis.add(DisplayText.brief(c, 18));
                if (basis.size() >= 3) break;
            }
        }
        if (basis.isEmpty()) plan.basisLines.add("档案信息还不完整，先按通用清淡饮食与规律活动执行");
        else plan.basisLines.add("依据：" + join(basis, " · "));

        return plan;
    }

    public String activity() {
        return join(activityLines, "；");
    }

    public String meals() {
        return join(mealLines, "；");
    }

    public String avoid() {
        return join(avoidLines, "、");
    }

    public String basis() {
        return join(basisLines, "；");
    }

    /** 持久化到本地/云端快照表时使用，避免每次登录重新推导。 */
    public JSONObject toJson() {
        JSONObject out = new JSONObject();
        try {
            out.put("activity", toArray(activityLines));
            out.put("meals", toArray(mealLines));
            out.put("avoid", toArray(avoidLines));
            out.put("basis", toArray(basisLines));
            out.put("disclaimer", disclaimer == null ? "" : disclaimer);
        } catch (Exception ignored) {
        }
        return out;
    }

    public static PersonalCarePlan fromJson(JSONObject data) {
        if (data == null) return null;
        try {
            PersonalCarePlan plan = new PersonalCarePlan();
            fill(plan.activityLines, data.optJSONArray("activity"));
            fill(plan.mealLines, data.optJSONArray("meals"));
            fill(plan.avoidLines, data.optJSONArray("avoid"));
            fill(plan.basisLines, data.optJSONArray("basis"));
            String disclaimer = data.optString("disclaimer", "");
            if (!disclaimer.isEmpty()) plan.disclaimer = disclaimer;
            if (plan.activityLines.isEmpty() && plan.mealLines.isEmpty()
                    && plan.avoidLines.isEmpty() && plan.basisLines.isEmpty()) {
                return null;
            }
            return plan;
        } catch (Exception e) {
            return null;
        }
    }

    private static JSONArray toArray(List<String> values) {
        JSONArray array = new JSONArray();
        for (String value : values) {
            if (value != null && !value.trim().isEmpty()) array.put(value);
        }
        return array;
    }

    private static void fill(List<String> target, JSONArray array) {
        if (array == null) return;
        for (int i = 0; i < array.length(); i++) {
            String value = array.optString(i, "");
            if (!value.trim().isEmpty()) target.add(value);
        }
    }

    private static String join(Iterable<String> values, String sep) {
        StringBuilder sb = new StringBuilder();
        for (String value : values) {
            if (value == null || value.trim().isEmpty()) continue;
            if (sb.length() > 0) sb.append(sep);
            sb.append(value.trim());
        }
        return sb.toString();
    }
}
