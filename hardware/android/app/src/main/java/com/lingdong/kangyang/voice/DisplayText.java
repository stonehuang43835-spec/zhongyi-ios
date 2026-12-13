package com.lingdong.kangyang.voice;

import java.util.ArrayList;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * 用户可见文本兜底清洗（2026-11-30，规范 V2.0）。
 *
 * <p>后端历史数据/语音结构化字段里可能残留 null、None、undefined、[object Object]、
 * 原始 JSON、内部提示词段落等开发字符串；任何前端页面都不允许直接展示。
 * 本类做统一清洗 + 去重 + 去掉评分机制术语，让报告读起来像专业康养师说的话。</p>
 */
public final class DisplayText {
    /** 明确的空值/开发占位符（整词匹配，避免误伤英文内容）。 */
    private static final Pattern NULL_TOKEN = Pattern.compile(
            "(?i)(?<![A-Za-z])(null|none|undefined|nan|nil)(?![A-Za-z])");
    /** 「睡眠感受：null」这类整段空字段，直接删掉 label+value。 */
    private static final Pattern EMPTY_FIELD = Pattern.compile(
            "([；;，,]?\\s*[^；;。,\\n:：]{1,14}[：:]\\s*)(?i:null|none|undefined|nan|nil)(?=\\s*[；;，,。\\n]|$)");
    /** 健康评分机制说明，不适合给老人看。 */
    private static final Pattern SCORE_MECHANIC = Pattern.compile(
            "[，,]?\\s*扣\\s*\\d+(?:\\.\\d+)?\\s*分(?:且封顶\\s*\\d+(?:\\.\\d+)?\\s*分)?");
    /** 后端历史脏数据可能把 Python dict 直接塞进风险描述，绝不能展示给用户。 */
    private static final Pattern RAW_RISK_DICT = Pattern.compile(
            "\\{[^{}]*['\"](?:risk_level|risk_label|risk_summary)['\"][^{}]*\\}");
    /** 原始 JSON 字段/对象残留。 */
    private static final Pattern RAW_FIELD = Pattern.compile(
            "\\{\\s*['\"]?(condition|year|status|notes|name|dose|frequency|allergen|reaction|value|type)[\"']?\\s*:");
    /** 明显不合理的血压对（如历史脏数据 70/40），不展示给用户，避免造成误解。 */
    private static final Pattern IMPLAUSIBLE_BP = Pattern.compile("(?<!\\d)[4-7]\\d/[2-5]\\d(?!\\d)");
    /** 历史血压对比句：拆成"读数有波动"，不把疑似脏数据的数值摊给用户。 */
    private static final Pattern HIST_BP_DIFF = Pattern.compile(
            "（?曾记录\\d{2,3}/\\d{2,3}与\\d{2,3}/\\d{2,3}差异）?");
    private static final Pattern SAME_DAY_BP_DIFF = Pattern.compile(
            "同一天出现\\d{2,3}/\\d{2,3}与\\d{2,3}/\\d{2,3}mmHg的差异");
    private static final String[] PROMPT_MARKERS = {
            "【语音畅聊模式】", "【日期锚点】", "【长期陪伴记忆", "【系统提示",
            "【内部提示", "【参考资料", "【知识库", "【输出要求", "【角色设定"
    };

    private DisplayText() {
    }

    /** 通用清洗：null/JSON/内部提示/重复标点/重复句子。 */
    public static String clean(String value) {
        if (value == null) return "";
        String text = value.trim();
        if (text.isEmpty()) return "";
        if (looksLikeRawJson(text)) return "";

        // 1) 内部提示词：命中即视为不可信内容，整段丢弃（与 ChatAdapter 一致）。
        for (String marker : PROMPT_MARKERS) {
            if (text.contains(marker)) return "";
        }
        // 2) 「label：null」整段去掉；再去掉残余 null 词。
        text = EMPTY_FIELD.matcher(text).replaceAll("");
        text = NULL_TOKEN.matcher(text).replaceAll("");
        for (String junk : new String[]{"[object Object]", "[object object]", "undefined", "NaN"}) {
            text = text.replace(junk, "");
        }
        text = RAW_RISK_DICT.matcher(text).replaceAll("");
        if (RAW_FIELD.matcher(text).find()) return "";
        // 3) 评分机制/生硬术语换成平实说法；历史上的异常血压值不展示。
        text = SCORE_MECHANIC.matcher(text).replaceAll("");
        text = HIST_BP_DIFF.matcher(text).replaceAll("（既往血压读数有波动）");
        text = SAME_DAY_BP_DIFF.matcher(text).replaceAll("同一天血压读数波动较大");
        text = IMPLAUSIBLE_BP.matcher(text).replaceAll("一次异常低值");
        text = text.replace("当前综合健康评分", "综合健康分")
                .replace("扣 8 分且封顶 79 分", "")
                .replace("风险封顶", "需要重点留意")
                .replace("非杓型/夜间高血压", "夜间血压偏高")
                .replace("非杓型", "夜间血压节律")
                .replace("动态血压提示", "血压记录提示")
                .replace("中风险检查报告", "需要复查的检查")
                .replace("中风险报告", "需要复查的检查")
                .replace("档案近期有高风险检查报告/事件", "复查提醒")
                .replace("档案有高风险检查", "先说重点")
                .replace("高风险检查报告/事件", "需要复查的检查")
                .replace("高风险检查", "需要优先处理的检查")
                .replace("高风险复查优先", "复查优先")
                .replace("档案提示高风险", "需要优先关注")
                .replace("健康提醒：档案提示", "先说重点：")
                .replace("档案记录：", "健康记录：")
                .replace("档案有血脂偏高记录：", "血脂管理：")
                .replace("原文未明确", "")
                .replace("具体品牌未明确", "")
                .replace("（曾按每日一次讨论）", "")
                .replace("行为依从率", "记录完成率")
                .replace("用药依从率", "用药按时率")
                .replace("电话级提醒", "重点提醒")
                .replace("知识依据：", "")
                .replace("健康事件", "健康记录")
                .replace("待解读", "未识别指标")
                .replace("【HR】", "")
                .replace("低置信度", "尚未核实")
                .replace("多系统健康管理阶段", "需要同时关注多个健康问题的阶段")
                .replace("光电估算", "设备估算")
                .replace("AI 综合解读仅基于", "以上解读仅基于")
                .replace("尚未核实的历史对话信息", "历史对话信息")
                .replace("夜间血压节律血压", "夜间血压节律");
        // 4) 去掉 Markdown 标记，老人家看到的应该是干净的句子。
        text = text.replace("**", "").replace("__", "").replace("`", "")
                .replaceAll("(?m)^#{1,6}\\s*", "");
        // 4.1) 语音 TTS 停顿标记不属于展示文本，历史/实时都禁止出现 [[p=400]]。
        text = text.replaceAll("\\[\\[?p=\\s*\\d{1,4}\\s*\\]\\]?", "");
        // 5) 清理重复标点/空白。不能把换行也压成空格：问询回答必须保留
        // “总体判断 / 依据 / 原因 / 今天可做 / 边界”的段落排版。
        text = text.replaceAll("[；;]{2,}", "；")
                .replaceAll("[，,]{2,}", "，")
                .replaceAll("[。]{2,}", "。")
                .replaceAll("[；;]\\s*[。.]", "。")
                .replaceAll("[\\t ]{2,}", " ")
                .replaceAll("^[；;，,。\\s]+", "")
                .trim();
        return dedupeSentences(text);
    }

    public static String clean(android.content.Context context, String value) {
        return clean(value);
    }

    /** 报告/画像类文本：清洗后再限制展示长度，避免整页都是长句。 */
    public static String report(String value, int maxLen) {
        String text = clean(value);
        if (maxLen > 0 && text.length() > maxLen) {
            text = text.substring(0, maxLen).trim() + "…";
        }
        return text;
    }

    /**
     * 段落排版：把单换行统一成「空一行」的段落间距。
     *
     * <p>2026-12-11 用户要求：康养建议、解读、方案等长文本不能挤成一坨。
     * 这里逐行 trim、丢掉空行，再用两个换行拼接；已经分好的段落保持不重复加空行。
     * 单行文本原样返回，不影响标题/数值。</p>
     */
    public static String paragraphs(String value) {
        String text = clean(value);
        if (text == null || text.isEmpty() || !text.contains("\n")) return text;
        String[] lines = text.replace("\r\n", "\n").replace('\r', '\n').split("\n", -1);
        java.util.List<String> kept = new java.util.ArrayList<>();
        int longest = 0;
        for (String line : lines) {
            String trimmed = line == null ? "" : line.trim();
            if (trimmed.isEmpty()) continue;
            kept.add(trimmed);
            longest = Math.max(longest, trimmed.length());
        }
        if (kept.size() < 2) return text.trim();
        // 全是「心率 75 / HRV 57」这类短标签行时保持紧凑，不加空行。
        if (longest <= 14) {
            StringBuilder compact = new StringBuilder();
            for (String line : kept) {
                if (compact.length() > 0) compact.append('\n');
                compact.append(line);
            }
            return compact.toString();
        }
        StringBuilder out = new StringBuilder();
        for (String line : kept) {
            if (out.length() > 0) out.append("\n\n");
            out.append(line);
        }
        return out.toString();
    }

    /** 指南类文本：把具体血压读数改成"血压读数"，避免历史脏数据被当成实时结论。 */
    public static String guidance(String value) {
        String text = clean(value);
        return text.replaceAll("(?<!\\d)\\d{2,3}/\\d{2,3}(?!\\d)", "血压读数");
    }

    /** 一句平易近人的短句，用于卡片摘要。 */
    public static String brief(String value, int maxLen) {
        String text = clean(value);
        int cut = text.indexOf('。');
        if (cut > 8 && cut < 80) text = text.substring(0, cut);
        if (maxLen > 0 && text.length() > maxLen) {
            text = text.substring(0, maxLen).trim() + "…";
        }
        return text;
    }

    private static boolean looksLikeRawJson(String text) {
        if (text.length() < 2) return false;
        char first = text.charAt(0);
        char last = text.charAt(text.length() - 1);
        boolean bracket = (first == '{' && last == '}') || (first == '[' && last == ']');
        return bracket && (text.contains("\":") || text.contains("':") || text.contains(","));
    }

    private static String dedupeSentences(String text) {
        // 保留段落：逐行去重，不能用“整段拼接”把换行吞掉。
        if (text.contains("\n")) {
            String[] lines = text.split("\n", -1);
            StringBuilder out = new StringBuilder();
            for (String line : lines) {
                String cleaned = dedupeFlat(line.trim());
                if (!cleaned.isEmpty()) out.append(cleaned);
                out.append('\n');
            }
            return out.toString().replaceAll("\\n{3,}", "\n\n").trim();
        }
        return dedupeFlat(text);
    }

    private static String dedupeFlat(String text) {
        String[] parts = text.split("(?<=[。；])");
        List<String> kept = new ArrayList<>();
        for (String part : parts) {
            String sentence = part.trim();
            if (sentence.isEmpty()) continue;
            if (!kept.contains(sentence)) kept.add(sentence);
        }
        StringBuilder sb = new StringBuilder();
        for (String sentence : kept) sb.append(sentence);
        return sb.toString().trim();
    }

    /** 健康分摘要的友好版：不展示扣分公式，用一句"发生了什么 + 先做什么"。 */
    public static String friendlyHealthSummary(String memberName, int score, String label,
                                               String riskReason, boolean insufficient,
                                               String strength, String advice) {
        String name = clean(memberName);
        StringBuilder sb = new StringBuilder();
        sb.append(name.isEmpty() ? "你" : name).append("的综合健康分 ").append(score).append(" 分");
        String cleanLabel = clean(label);
        if (!cleanLabel.isEmpty()) sb.append("（").append(cleanLabel).append("）");
        sb.append("。");
        String reason = clean(riskReason);
        if (!reason.isEmpty()) {
            if (reason.contains("报告") || reason.contains("复查")) {
                sb.append("近期检查里有需要重视的地方，建议按报告要求安排复查。");
            } else {
                sb.append(DisplayText.brief(reason, 60)).append("。");
            }
        } else if (insufficient) {
            sb.append("目前记录还不多，评分先作参考，建议先补齐睡眠、活动和检查记录。");
        } else {
            sb.append("整体状态需要持续关注，保持规律记录、按时复查就好。");
        }
        String good = clean(strength);
        if (!good.isEmpty()) sb.append("你已经在做的：").append(DisplayText.brief(good, 40)).append("。");
        String next = clean(advice);
        if (!next.isEmpty()) {
            if (next.contains("风险报告") || next.contains("复查")) {
                next = "先按报告要求去对应专科复查，不要只靠调养。";
            } else {
                next = DisplayText.brief(next, 48);
            }
            next = next.replaceAll("[。；，\\s]+$", "");
            sb.append("今天可以先做：").append(next).append("。");
        }
        return sb.toString();
    }
}
