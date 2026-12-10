package com.lingdong.kangyang.voice;

import android.content.Context;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

/**
 * 《慢病与大病全域康养策略矩阵 V1.0》内置知识库。
 *
 * <p>数据来自 assets/strategy_matrix_v1.json（由产品规范 docx 结构化提取）：
 * 七类疾病原型、58 个高频疾病策略卡、通用红旗、多病共存排序与安全底线。
 * 只做康养信息展示与风险提示，不替代医生诊断/处方。</p>
 */
public final class StrategyMatrix {
    private static JSONObject root;

    private StrategyMatrix() {
    }

    public static synchronized void load(Context context) {
        if (root != null || context == null) return;
        try {
            InputStream in = context.getAssets().open("strategy_matrix_v1.json");
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buffer = new byte[8192];
            int n;
            while ((n = in.read(buffer)) > 0) out.write(buffer, 0, n);
            in.close();
            root = new JSONObject(out.toString("UTF-8"));
        } catch (Throwable ignored) {
            root = new JSONObject();
        }
    }

    public static String version(Context context) {
        load(context);
        return root == null ? "" : root.optString("version", "V1.0");
    }

    public static int diseaseCount(Context context) {
        load(context);
        JSONArray array = root == null ? null : root.optJSONArray("diseases");
        return array == null ? 0 : array.length();
    }

    public static List<Disease> match(Context context, HealthContext ctx) {
        load(context);
        if (root == null || ctx == null) return Collections.emptyList();
        String text = ctx.conditionText() + " " + ctx.constitution;
        List<Disease> result = new ArrayList<>();
        JSONArray array = root.optJSONArray("diseases");
        if (array == null) return result;
        for (int i = 0; i < array.length(); i++) {
            JSONObject item = array.optJSONObject(i);
            if (item == null) continue;
            String name = item.optString("disease", "");
            if (!matches(text, name)) continue;
            Disease card = new Disease();
            card.system = item.optString("system", "");
            card.disease = name;
            card.indicators = item.optString("indicators", "");
            card.frequency = item.optString("frequency", "");
            card.warning = item.optString("warning_signs", "");
            card.empathy = item.optString("empathy_forbidden", "");
            card.prototype = prototypeFor(context, name);
            result.add(card);
        }
        // 最多 3 张，优先肿瘤/进展/心脑血管等高风险，再按知识库顺序。
        Collections.sort(result, (a, b) -> Integer.compare(priority(b.prototype), priority(a.prototype)));
        if (result.size() > 3) return new ArrayList<>(result.subList(0, 3));
        return result;
    }

    public static String prototypeFor(Context context, String disease) {
        load(context);
        if (root == null) return "";
        JSONArray array = root.optJSONArray("prototypes");
        if (array == null) return "";
        for (int i = 0; i < array.length(); i++) {
            JSONObject item = array.optJSONObject(i);
            if (item == null) continue;
            String diseases = item.optString("diseases", "");
            if (diseases.contains(disease) || matches(disease, item.optString("name", ""))) {
                return item.optString("name", "");
            }
            // 别名：疾病卡叫“高血压”，原型表也含“高血压”，直接包含即可
            if (diseases.contains(baseName(disease))) return item.optString("name", "");
        }
        // 原型表没有直接列出的常见慢病，按“可控不可根治”处理（血脂、糖尿病前期等）
        if (disease.contains("血脂") || disease.contains("糖尿病前期")) return "可控不可根治";
        if (disease.contains("乙肝")) return "可控不可根治";
        if (disease.contains("脂肪肝")) return "可根治需随访";
        return "";
    }

    public static List<RedFlag> redFlags(Context context) {
        load(context);
        List<RedFlag> result = new ArrayList<>();
        if (root == null) return result;
        JSONArray array = root.optJSONArray("red_flags");
        if (array == null) return result;
        for (int i = 0; i < array.length(); i++) {
            JSONObject item = array.optJSONObject(i);
            if (item == null) continue;
            RedFlag flag = new RedFlag();
            flag.signal = item.optString("signal", "");
            flag.possible = item.optString("possible", "");
            flag.action = item.optString("action", "");
            flag.window = item.optString("window", "");
            result.add(flag);
        }
        return result;
    }

    public static List<String> safetyLines(Context context) {
        load(context);
        List<String> result = new ArrayList<>();
        if (root == null) return result;
        JSONArray array = root.optJSONArray("safety_red_lines");
        if (array == null) return result;
        for (int i = 0; i < array.length(); i++) result.add(array.optString(i, ""));
        return result;
    }

    public static List<String> comorbidityRules(Context context) {
        load(context);
        List<String> result = new ArrayList<>();
        if (root == null) return result;
        JSONArray array = root.optJSONArray("comorbidity_rules");
        if (array == null) return result;
        for (int i = 0; i < array.length(); i++) result.add(array.optString(i, ""));
        return result;
    }

    public static String multiDiseaseEmpathy(Context context) {
        load(context);
        return root == null ? "" : root.optString("multi_disease_empathy", "");
    }

    public static String alertLevels(Context context) {
        load(context);
        return root == null ? "" : root.optString("alert_levels", "");
    }

    private static boolean matches(String text, String disease) {
        if (text == null || disease == null || disease.isEmpty()) return false;
        if (text.contains(disease)) return true;
        String base = baseName(disease);
        if (!base.isEmpty() && text.contains(base)) return true;
        for (String alias : aliases(disease)) {
            if (alias != null && !alias.isEmpty() && text.contains(alias)) return true;
        }
        return false;
    }

    private static String baseName(String disease) {
        return disease.replace("2型", "").replace("3–4期", "").replace("3-4期", "")
                .replace("·", "").replace("治疗后", "").replace("术后", "").trim();
    }

    private static String[] aliases(String disease) {
        if (disease.contains("糖尿病视网膜")) return new String[]{"糖网", "糖尿病视网膜", "视网膜病变"};
        if (disease.contains("2型糖尿病")) return new String[]{"糖尿病", "血糖高"};
        if (disease.contains("糖尿病前期")) return new String[]{"糖尿病前期", "血糖偏高"};
        if (disease.contains("血脂异常")) return new String[]{"高脂血症", "高血脂", "血脂偏高", "血脂"};
        if (disease.contains("慢性乙肝")) return new String[]{"乙肝", "慢性乙肝", "HBV"};
        if (disease.contains("丙肝")) return new String[]{"丙肝", "HCV"};
        if (disease.contains("脂肪肝")) return new String[]{"脂肪肝", "脂肪性肝病"};
        if (disease.contains("肝硬化")) return new String[]{"肝硬化"};
        if (disease.contains("CKD")) return new String[]{"CKD", "慢性肾脏病", "肾功能不全", "肾病"};
        if (disease.contains("肾病综合征")) return new String[]{"肾病综合征", "大量蛋白尿"};
        if (disease.contains("透析")) return new String[]{"透析", "血透", "腹透"};
        if (disease.contains("COPD")) return new String[]{"COPD", "慢阻肺", "肺气肿"};
        if (disease.contains("心衰")) return new String[]{"心衰", "心力衰竭", "心功能不全"};
        if (disease.contains("冠心病")) return new String[]{"冠心病", "心绞痛", "冠脉"};
        if (disease.contains("房颤")) return new String[]{"房颤", "心房颤动"};
        if (disease.contains("脑卒中后")) return new String[]{"脑卒中", "中风", "脑梗", "脑出血"};
        if (disease.contains("PCI")) return new String[]{"PCI", "支架", "搭桥", "冠脉介入"};
        if (disease.contains("甲减")) return new String[]{"甲减", "甲状腺功能减退"};
        if (disease.contains("甲亢")) return new String[]{"甲亢", "甲状腺功能亢进"};
        if (disease.contains("骨质疏松")) return new String[]{"骨质疏松", "骨密度低"};
        if (disease.contains("类风湿")) return new String[]{"类风湿", "RA"};
        if (disease.contains("红斑狼疮")) return new String[]{"红斑狼疮", "狼疮", "SLE"};
        if (disease.contains("强直")) return new String[]{"强直", "强直性脊柱炎"};
        if (disease.contains("银屑病")) return new String[]{"银屑病", "牛皮癣"};
        if (disease.contains("IBD")) return new String[]{"IBD", "炎症性肠病", "溃疡性结肠炎", "克罗恩"};
        if (disease.contains("偏头痛")) return new String[]{"偏头痛"};
        if (disease.contains("失眠")) return new String[]{"失眠", "睡不着", "睡眠差"};
        if (disease.contains("焦虑")) return new String[]{"焦虑", "抑郁", "情绪低落"};
        if (disease.contains("甲状腺结节")) return new String[]{"甲状腺结节", "结节"};
        if (disease.contains("缺铁性贫血")) return new String[]{"缺铁性贫血", "贫血"};
        if (disease.contains("前列腺增生")) return new String[]{"前列腺增生", "排尿不畅"};
        return new String[0];
    }

    private static int priority(String prototype) {
        if (prototype == null) return 0;
        if (prototype.contains("肿瘤")) return 10;
        if (prototype.contains("进展性")) return 9;
        if (prototype.contains("急性事件")) return 8;
        if (prototype.contains("免疫")) return 7;
        if (prototype.contains("可控")) return 6;
        if (prototype.contains("可根治")) return 5;
        return 4;
    }

    public static final class Disease {
        public String system = "";
        public String disease = "";
        public String prototype = "";
        public String indicators = "";
        public String frequency = "";
        public String warning = "";
        public String empathy = "";
    }

    public static final class RedFlag {
        public String signal = "";
        public String possible = "";
        public String action = "";
        public String window = "";
    }
}
