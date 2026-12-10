package com.lingdong.kangyang.voice;

/**
 * 语音问询的本地路由规则（纯 Java，可离线单测）。
 *
 * 2026-12-05 用户反馈：对小安说“我今天腰疼，眼睛有点干涩，帮我分析下原因”，
 * 客户端却回答“暂时查不到”。根因是 {@link #looksLikeDataQuery} 把“今天”
 * 同时当成查询词和数据词，任何含“今天”且不含建议词的句子都会被当成数据查询；
 * 后端的 /voice/command 已经返回 needs_ai_chat=true，但客户端没有消费这个标记，
 * 直接播了“没查到”。
 *
 * 规则：
 * - 数据查询必须有“指标/档案”名词（血压、睡眠、体检……），“今天/昨天”只能做时间词；
 * - 含症状/分析语义且没有具体指标时，一律不算数据查询，转健康/知识库 AI 问询；
 * - 心情/情绪同样不落数据查询。
 */
public final class VoiceRouteRules {

    private VoiceRouteRules() {
    }

    private static final String ADVICE =
            "注意什么|要注意|怎么办|如何调理|怎么调理|怎么吃|怎么运动|建议|评估|适合|吃什么|饮食上|"
            + "怎么控制|怎么改善|能喝酒|需要吃|停药|可以停药";

    private static final String QUERY =
            "查询|查一下|查查|查找|看看|看一下|查看|最近|最新|历史|记录|数据|报告|体检|档案|昨天|今天|今日|"
            + "前天|今年|去年|上周|本月|上次|最后一次|什么时候|哪天|多少|多久|多长时间|几点|怎么样|如何|"
            + "好吗|好不好|咋样|高吗|正常吗|值|结果|日期|哪里|哪儿|什么地方|在哪|哪个地方|哪些|我的|有没有|"
            + "是否|做了什么|做了些什么|做些什么|干了什么|干了些什么|干些什么|做了啥|干了啥|做了哪些|"
            + "干了哪些|去了哪里|去哪儿|干什么了|干嘛了|忙了什么";

    private static final String DATA =
            "血压|血糖|睡眠|睡了|睡得|睡多久|睡得好|午睡|午觉|心率|血氧|体温|体重|体检|报告|高风险|风险|指标|项目|"
            + "数据|记录|档案|步数|走了|运动|活动|饮食|吃饭|午餐|午饭|晚餐|早饭|早餐|地点|地方|今天|今日|昨天|"
            + "化验|检查|因子|抗体|血沉|CRP|C反应|蛋白|酶|胆固醇|甘油三酯|尿酸|肌酐|转氨酶|甲功|肿瘤标志|维生素|"
            + "类风湿|糖化|血常规|尿常规|骨密度|凝血|B超|CT|核磁";

    private static final String METRIC_ONLY =
            "血压|血糖|心率|血氧|体温|体重|睡眠|睡得|步数|HRV|hrv|压力|体检|检查报告|检查结果|指标|档案";

    /** 症状/分析/情绪语义：没有具体指标时不能走“查数据”。 */
    private static final String SYMPTOM =
            "疼|痛|酸|麻|胀|晕|干涩|眼干|眼涩|视物模糊|耳鸣|不舒服|难受|症状|分析|原因|要紧|严重|"
            + "水肿|抽筋|便秘|腹泻|恶心|反酸|烧心|心情|情绪|焦虑|难过|烦躁|低落|失眠|睡不着";

    private static final String DEFINITION =
            "是什么|什么是|啥意思|定义|原理|有什么区别|区别|有什么用|有用吗|怎么回事|有哪些|症状|表现|"
            + "正常范围|标准范围|多少算高|多少算正常";

    private static final String PERSONAL = "我的|我最近|我的报告|数值|正常吗|高吗|偏低|偏高";

    private static final String ACTIVITY = "活动|安排|待办|计划|做了什么|吃了什么|饮食记录|用药记录|提醒";

    /**
     * 是否为“查我的最近一次数据/报告”类问句。
     *
     * @param isRecord 调用方已判定的“记录/上报”语义（记录优先，不当查询）
     */
    public static boolean looksLikeDataQuery(String text, boolean isRecord) {
        if (isRecord) {
            return false;
        }
        String n = text == null ? "" : text;
        boolean analysis = n.contains("分析") && !n.matches(".*(不分析|不用分析|不需要分析|无需分析|别分析|不要分析).*");
        if (analysis) {
            return false;
        }
        boolean explicit = n.matches(".*(" + QUERY + ").*") && n.matches(".*(" + DATA + ").*")
                && !n.matches(".*(" + ADVICE + ").*");
        boolean metric = n.matches(".*(" + METRIC_ONLY + ").*")
                && !n.matches(".*(注意什么|要注意|怎么办|如何调理|怎么调理|建议|评估|适合|吃什么|饮食上|"
                + "怎么控制|怎么改善|停药|可以停药|不好|睡得差|失眠|睡不着|为什么).*")
                && !isRecord;
        boolean definitional = n.matches(".*(" + DEFINITION + ").*")
                && !n.matches(".*(" + PERSONAL + ").*")
                && !n.matches(".*(" + ACTIVITY + ").*");
        // 症状/分析/情绪问法：没有具体指标时不查数据，转健康/知识库 AI。
        if (n.matches(".*(" + SYMPTOM + ").*") && !n.matches(".*(" + METRIC_ONLY + ").*")) {
            return false;
        }
        return (explicit || metric) && !definitional;
    }

    /** 健康/康养/症状/分析类对话：应走知识库+大模型，不得落“没查到”。 */
    public static boolean isHealthChat(String text) {
        String n = text == null ? "" : text;
        return n.matches(".*(健康|康养|医学|医疗|饮食|血压|血糖|睡眠|心率|血氧|体温|用药|吃药|药|营养|运动|"
                + "锻炼|养生|身体|不舒服|头晕|乏力|症状|吃什么|注意什么|怎么办|如何|为什么|能不能|可以吗|建议|"
                + "最近|眼睛|眼干|眼涩|干涩|视物模糊|耳鸣|麻木|抽筋|水肿|便秘|腰|疼|痛|"
                + "肚子胀|腹胀|胃胀|放屁|排气|嗳气|反酸|烧心|消化不良|腹痛|肚子疼|胃疼|恶心|呕吐|打嗝|肠鸣|"
                + "积食|大便|小便|尿频|尿急|心情|情绪|焦虑|难过|烦躁|分析|原因|简短|详细|短一点|详细点).*");
    }

    /** 健康主题（不一定是提问）：用于未知意图时优先给健康 AI 一次机会。 */
    public static boolean isHealthTopic(String text) {
        String n = text == null ? "" : text;
        return n.matches(".*(健康|康养|医学|医疗|饮食|血压|血糖|血脂|血氧|睡眠|失眠|睡不着|睡不好|早醒|夜醒|"
                + "心慌|心悸|心率|体温|发热|发烧|用药|吃药|服药|药物|药|营养|养生|身体|不舒服|头晕|头疼|头痛|"
                + "乏力|没精神|恶心|症状|复查|体检|报告|化验|疾病|医生|医院|减肥|体重|情绪|焦虑|抑郁|康复|中医|"
                + "舌象|体质|过敏|疼痛|疼|痛|咳嗽|感冒|胃|肝|肾|心脏|关节|腰|腿|肩|颈|尿|排便|便秘|腹泻|结节|"
                + "胆固醇|尿酸|血压高|眼睛|眼干|眼涩|干涩|视物模糊|耳鸣|麻木|抽筋|水肿|"
                + "肚子胀|腹胀|胃胀|放屁|排气|嗳气|反酸|烧心|消化不良|腹痛|肚子疼|胃疼|呕吐|打嗝|肠鸣|积食|"
                + "大便|小便|尿频|尿急|分析|原因|"
                + "太极|八段锦|五禽戏|艾灸|拔罐|推拿|穴位|经络|方剂|中成药|功效|组成|证型).*");
    }

    /** “分析”类问题（否定除外）：必须走对话框模式，不能被 Qwen/数据短答截走。 */
    public static boolean isAnalysisQuestion(String text) {
        String n = text == null ? "" : text;
        if (!n.contains("分析")) {
            return false;
        }
        return !n.matches(".*(不分析|不用分析|不需要分析|无需分析|不必分析|别分析|不要分析).*");
    }

    /** “简短/详细”选择词：必须送回后端对话框，不能被本地/LLM 截走。 */
    public static boolean isChoiceWord(String text) {
        String n = text == null ? "" : text.replaceAll("[\\s，。！？、,.!?~～]+", "");
        return n.equals("简短") || n.equals("详细") || n.equals("短一点") || n.equals("长一点")
                || n.equals("简单点") || n.equals("详细点") || n.equals("完整") || n.equals("全部");
    }

    /** 定义/科普型问题（是什么/什么是/区别…）：优先本地知识库，别交给 Qwen 自由发挥。 */
    public static boolean isDefinitionQuestion(String text) {
        String n = text == null ? "" : text;
        return n.matches(".*(是什么|什么是|啥意思|定义|原理|有什么区别|区别|有什么用|有用吗|怎么回事|有哪些|症状|表现|正常范围|标准范围).*");
    }
}
