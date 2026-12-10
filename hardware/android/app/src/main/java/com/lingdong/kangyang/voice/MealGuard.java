package com.lingdong.kangyang.voice;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;

/**
 * 三餐 x 健康档案的本地规则预警。
 *
 * <p>用户上报三餐后，立即对照高血压、糖尿病、高血脂、乙肝/肝脏、痛风/尿酸、
 * 肾病、胃肠、睡眠和中医体质，提示“这一餐哪里不太适合你、下一餐怎么调”。
 * 只做日常饮食提醒，不替代医生或营养师。</p>
 */
public final class MealGuard {
    public static final int LEVEL_NONE = 0;
    public static final int LEVEL_INFO = 1;
    public static final int LEVEL_WARN = 2;
    public static final int LEVEL_HIGH = 3;

    private static final String[] MEAL_LABELS = {"早餐", "午餐", "晚餐", "加餐"};
    private static final String[] MEAL_KEYS = {"breakfast", "lunch", "dinner", "snacks"};

    private static final String[] SALT = {
            "咸菜", "腌", "腊肉", "香肠", "火腿", "培根", "咸鱼", "泡菜", "榨菜",
            "卤", "火锅", "麻辣烫", "方便面", "外卖", "咸蛋", "豆瓣酱", "重口味", "咸",
    };
    private static final String[] FAT = {
            "油炸", "炸鸡", "炸", "肥肉", "五花肉", "内脏", "猪油", "黄油", "奶油",
            "蛋糕", "酥", "烧烤", "动物油", "薯条", "肥肠", "扣肉",
    };
    private static final String[] SUGAR = {
            "奶茶", "甜饮料", "可乐", "果汁", "蛋糕", "甜点", "糖果", "冰淇淋",
            "蜂蜜", "白糖", "含糖", "甜品", "巧克力", "红糖",
    };
    private static final String[] ALCOHOL = {
            "啤酒", "白酒", "红酒", "黄酒", "米酒", "喝酒", "酒局", "敬酒",
    };
    private static final String[] PURINE = {
            "海鲜", "虾", "蟹", "贝", "动物内脏", "浓汤", "肉汤", "火锅", "啤酒", "沙丁鱼",
    };
    private static final String[] SPICY = {
            "辣椒", "麻辣", "辣", "火锅", "烧烤", "浓茶", "咖啡", "烈酒",
    };
    private static final String[] COLD_RAW = {
            "冰", "冷饮", "生冷", "沙拉", "刺身", "生鱼片", "凉拌", "雪糕",
    };
    private static final String[] CAFFEINE = {"浓茶", "咖啡", "奶茶", "能量饮料"};

    private MealGuard() {
    }

    public static Result analyze(HealthContext ctx, JSONObject report) {
        if (ctx == null) ctx = HealthContext.empty();
        Result result = new Result();
        JSONObject meals = report == null ? null : report.optJSONObject("meals");
        if (meals == null) {
            result.summary = "还没有记录今天的三餐。记录后我会对照你的档案，自动看有没有需要留意的食材。";
            result.advice = "先记录今天吃了什么，才能结合档案给出提醒。";
            return result;
        }
        StringBuilder all = new StringBuilder();
        for (int i = 0; i < MEAL_KEYS.length; i++) {
            String text = meals.optString(MEAL_KEYS[i], "").trim();
            if (!text.isEmpty()) {
                result.hasMeals = true;
                all.append(text).append(' ');
            }
        }
        if (!result.hasMeals) {
            result.summary = "还没有记录今天的三餐。记录后我会对照你的档案，自动看有没有需要留意的食材。";
            result.advice = "先记录今天吃了什么，才能结合档案给出提醒。";
            return result;
        }
        String allText = all.toString();
        List<String> tags = tagsOf(meals);

        if (match(allText, SALT) != null) {
            String where = where(meals, SALT);
            if (ctx.hasHypertension() || ctx.hasKidneyIssue()) {
                result.findings.add(where + "偏咸/高盐。你有"
                        + (ctx.hasHypertension() ? "高血压" : "肾脏相关记录")
                        + "，今天钠摄入容易偏高；下一餐少盐、多绿叶菜，今天多喝温水。");
                result.level = Math.max(result.level, LEVEL_WARN);
            } else {
                result.findings.add(where + "偏咸，下一餐清淡一点即可。");
                result.level = Math.max(result.level, LEVEL_INFO);
            }
        }
        if (match(allText, FAT) != null) {
            String where = where(meals, FAT);
            if (ctx.hasHyperlipidemia() || ctx.hasHeartDisease() || ctx.overweight() || ctx.hasHepatitis()) {
                result.findings.add(where + "偏油/高脂。你有"
                        + (ctx.hasHyperlipidemia() ? "血脂相关记录" : "需要控制油脂的档案记录")
                        + "，这一餐会增加油脂负担；下一餐用蒸煮、少油，多绿叶菜和优质蛋白。");
                result.level = Math.max(result.level, LEVEL_WARN);
            } else {
                result.findings.add(where + "偏油，下一餐清淡一点。");
                result.level = Math.max(result.level, LEVEL_INFO);
            }
        }
        if (match(allText, SUGAR) != null) {
            String where = where(meals, SUGAR);
            if (ctx.hasDiabetes() || ctx.overweight() || ctx.hasHyperlipidemia()) {
                result.findings.add(where + "含糖/精制甜食偏多。你有"
                        + (ctx.hasDiabetes() ? "血糖相关记录" : "体重/血脂管理需求")
                        + "，建议下一餐用白水、无糖茶替代甜饮，甜点减半。");
                result.level = Math.max(result.level, LEVEL_WARN);
            } else {
                result.findings.add(where + "含糖偏多，下一餐减少甜饮/甜点。");
                result.level = Math.max(result.level, LEVEL_INFO);
            }
        }
        if (match(allText, ALCOHOL) != null) {
            String where = where(meals, ALCOHOL);
            if (ctx.hasHepatitis()) {
                result.findings.add(where + "有酒。你的档案有肝脏相关记录，酒精会增加肝脏负担，建议不喝；如已喝，今天不要再喝，并留意不适。");
                result.level = Math.max(result.level, LEVEL_HIGH);
            } else if (ctx.hasHypertension() || ctx.hasHyperlipidemia() || ctx.hasGout()) {
                result.findings.add(where + "有酒。酒精会影响血压/血脂/尿酸控制，建议以水或无糖茶代替。");
                result.level = Math.max(result.level, LEVEL_WARN);
            } else {
                result.findings.add(where + "有酒，建议控制频次和量。");
                result.level = Math.max(result.level, LEVEL_INFO);
            }
        }
        if (ctx.hasGout() && match(allText, PURINE) != null) {
            result.findings.add(where(meals, PURINE) + "属于高嘌呤/浓汤类。你有尿酸/痛风相关记录，今天多喝水，下一餐避开海鲜、内脏和浓肉汤。");
            result.level = Math.max(result.level, LEVEL_WARN);
        }
        if (ctx.hasGastricIssue() && match(allText, SPICY) != null) {
            result.findings.add(where(meals, SPICY) + "偏辣/刺激。你有胃肠相关记录，可能引起反酸或胃部不适；下一餐选温和、软烂的食物。");
            result.level = Math.max(result.level, LEVEL_WARN);
        }
        if ((ctx.hasGastricIssue() || ctx.hasConstitution("脾虚", "湿", "阳虚", "寒"))
                && match(allText, COLD_RAW) != null) {
            result.findings.add(where(meals, COLD_RAW) + "偏生冷。你的档案偏脾胃虚寒/湿，生冷可能影响消化；下一餐尽量温热、熟食。");
            result.level = Math.max(result.level, LEVEL_WARN);
        }
        if (ctx.hasSleepIssue() && match(allText, CAFFEINE) != null) {
            result.findings.add(where(meals, CAFFEINE) + "含咖啡因。你有睡眠相关记录，下午后尽量不喝浓茶/咖啡。");
            result.level = Math.max(result.level, LEVEL_INFO);
        }
        // 过敏原：档案明确记录的食物/药物过敏，优先级最高；只提示避免，不诊断。
        for (String allergy : ctx.allergies) {
            String hit = match(allText, allergyWords(allergy));
            if (hit == null) continue;
            result.findings.add("档案记录过敏：" + allergy + "。这餐里有「" + hit
                    + "」，请勿食用；如误食后出现皮疹、嘴唇肿、胸闷或呼吸困难，立即就医或拨打 120。");
            result.level = LEVEL_HIGH;
        }
        String medication = ctx.medicationText();
        if (medication.contains("华法林") && match(allText, new String[]{"菠菜", "西兰花", "甘蓝", "动物肝脏"}) != null) {
            result.findings.add("你正在服用华法林：绿叶菜不是不能吃，但维生素 K 摄入要稳定，不要突然大量吃菠菜/西兰花或动物肝脏；按医嘱复查凝血指标。");
            result.level = Math.max(result.level, LEVEL_INFO);
        }
        if (match(medication, new String[]{"他汀", "瑞舒伐", "阿托伐", "辛伐"}) != null
                && match(allText, new String[]{"西柚", "柚子", "葡萄柚"}) != null) {
            result.findings.add("你正在服用他汀类降脂药：西柚/柚子可能影响药物代谢，建议避免；具体以医生/药师意见为准。");
            result.level = Math.max(result.level, LEVEL_WARN);
        }
        if (match(medication, new String[]{"硝苯地平", "氨氯地平", "非洛地平"}) != null
                && match(allText, new String[]{"西柚", "柚子", "葡萄柚"}) != null) {
            result.findings.add("你正在服用钙通道阻滞剂类降压药：西柚/柚子可能影响血压，建议避免或先咨询医生。");
            result.level = Math.max(result.level, LEVEL_INFO);
        }
        if (match(medication, new String[]{"降糖", "胰岛素", "二甲双胍", "格列"}) != null
                && match(allText, ALCOHOL) != null) {
            result.findings.add("你正在使用降糖药/胰岛素：酒精可能引起低血糖，建议不喝；如出现心慌、出汗、手抖，先测血糖并尽快就医。");
            result.level = Math.max(result.level, LEVEL_WARN);
        }

        // “吃了什么 + 身体反应”关联：不是诊断，只提示可能相关，持续不适建议就医。
        if (hasSymptom(report, "bloating", "腹胀")
                && (match(allText, COLD_RAW) != null || match(allText, FAT) != null || match(allText, SPICY) != null)) {
            result.findings.add("今天上报了腹胀，同时餐食偏生冷/油腻/辛辣，两者可能相关；下一餐温热、清淡、少量，持续不缓解建议就医。");
            result.level = Math.max(result.level, LEVEL_WARN);
        }
        if (hasSymptom(report, "palpitations", "心慌")
                && (match(allText, CAFFEINE) != null || match(allText, ALCOHOL) != null)) {
            result.findings.add("今天上报了心慌，同时有咖啡因/酒精摄入；今天先停浓茶、咖啡和酒，休息后复测心率，持续或加重及时就医。");
            result.level = Math.max(result.level, LEVEL_WARN);
        }
        if (hasSymptom(report, "poor_sleep", "睡眠差")
                && match(allText, CAFFEINE) != null) {
            result.findings.add("今天有睡眠差，同时喝了含咖啡因饮品；下午后尽量停浓茶/咖啡，观察今晚睡眠。");
            result.level = Math.max(result.level, LEVEL_INFO);
        }

        if (ctx.hasDiabetes() && tags.contains("跳餐")) {
            result.findings.add("今天有跳餐记录。血糖管理期跳餐容易引起血糖波动，建议规律少量进餐，必要时先问医生。");
            result.level = Math.max(result.level, LEVEL_WARN);
        } else if ((ctx.hasHypertension() || ctx.hasHyperlipidemia()) && tags.contains("外卖")) {
            result.findings.add("今天有外卖记录。外卖通常油盐偏高，下一餐尽量清淡、多蔬菜。");
            result.level = Math.max(result.level, LEVEL_INFO);
        }

        if (result.findings.isEmpty()) {
            result.summary = "今天上报的餐食与你的档案没有明显冲突。";
            result.advice = "继续保持少盐、少油、优质蛋白和规律进餐；下一餐有绿叶菜更好。";
        } else {
            result.summary = "有 " + result.findings.size() + " 处需要结合你的档案留意。";
            if (result.level >= LEVEL_HIGH) {
                result.advice = "这条需要优先处理；下一餐和今天其余时间尽量避开同类食物，有不适及时联系医生。";
            } else {
                result.advice = "下一餐少盐少油、多绿叶菜，今天多喝温水；偶尔一次不用焦虑，连续多天这样再调整。";
            }
        }
        result.detail = result.summary + "\n" + joinBullets(result.findings) + "\n" + result.advice;
        return result;
    }

    private static boolean hasSymptom(JSONObject report, String code, String label) {
        if (report == null) return false;
        JSONArray symptoms = report.optJSONArray("symptoms");
        if (symptoms == null) return false;
        for (int i = 0; i < symptoms.length(); i++) {
            JSONObject item = symptoms.optJSONObject(i);
            if (item == null) continue;
            String name = item.optString("name", "");
            if (name.contains(code) || name.contains(label)) return true;
        }
        return false;
    }

    private static String[] allergyWords(String allergy) {
        if (allergy == null || allergy.isEmpty()) return new String[0];
        if (allergy.contains("海鲜") || allergy.contains("水产") || allergy.contains("海产品")) {
            return new String[]{"海鲜", "虾", "蟹", "贝", "生蚝", "鱼", "海参", "鱿鱼"};
        }
        if (allergy.contains("虾")) return new String[]{"虾"};
        if (allergy.contains("蟹")) return new String[]{"蟹"};
        if (allergy.contains("贝")) return new String[]{"贝", "蛤", "蚝", "扇贝"};
        if (allergy.contains("花生")) return new String[]{"花生"};
        if (allergy.contains("坚果")) return new String[]{"花生", "核桃", "杏仁", "腰果", "坚果"};
        if (allergy.contains("牛奶") || allergy.contains("乳")) return new String[]{"牛奶", "奶酪", "奶油", "乳"};
        if (allergy.contains("鸡蛋") || allergy.contains("蛋")) return new String[]{"鸡蛋", "蛋清", "蛋黄", "蛋"};
        if (allergy.contains("小麦") || allergy.contains("麸质")) return new String[]{"小麦", "面条", "面包", "馒头", "面粉", "面"};
        if (allergy.contains("大豆") || allergy.contains("黄豆")) return new String[]{"大豆", "黄豆", "豆腐", "豆浆", "豆"};
        if (allergy.contains("芒果")) return new String[]{"芒果"};
        if (allergy.contains("酒精") || allergy.contains("乙醇")) return ALCOHOL;
        return new String[]{allergy};
    }

    private static List<String> tagsOf(JSONObject meals) {
        List<String> tags = new ArrayList<>();
        JSONArray array = meals.optJSONArray("tags");
        if (array == null) return tags;
        for (int i = 0; i < array.length(); i++) {
            String tag = array.optString(i, "").trim();
            if (!tag.isEmpty()) tags.add(tag);
        }
        return tags;
    }

    private static String where(JSONObject meals, String[] words) {
        for (int i = 0; i < MEAL_KEYS.length; i++) {
            String text = meals.optString(MEAL_KEYS[i], "").trim();
            String hit = match(text, words);
            if (hit != null) return MEAL_LABELS[i] + "里的「" + hit + "」";
        }
        return "今天的餐食";
    }

    private static String match(String text, String[] words) {
        if (text == null || text.isEmpty()) return null;
        for (String word : words) {
            if (word != null && !word.isEmpty() && text.contains(word)) return word;
        }
        return null;
    }

    private static String joinBullets(List<String> findings) {
        StringBuilder sb = new StringBuilder();
        for (String finding : findings) {
            if (finding == null || finding.trim().isEmpty()) continue;
            if (sb.length() > 0) sb.append('\n');
            sb.append("• ").append(finding.trim());
        }
        return sb.toString();
    }

    public static final class Result {
        public int level = LEVEL_NONE;
        public boolean hasMeals;
        public String summary = "";
        public final List<String> findings = new ArrayList<>();
        public String advice = "";
        public String detail = "";

        /** 首页/上报页的一行摘要。 */
        public String line() {
            if (!hasMeals) return summary;
            if (findings.isEmpty()) return summary;
            return summary + " " + findings.get(0);
        }

        public int colorRes() {
            if (level >= LEVEL_WARN) return R.color.care_hermes_orange;
            if (level == LEVEL_INFO) return R.color.care_warning;
            return R.color.care_green;
        }

        public boolean needsAttention() {
            return level >= LEVEL_WARN;
        }
    }
}
