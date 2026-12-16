import Foundation

/// 慢病策略矩阵 —— **编译期内嵌**，不依赖运行时资源。
///
/// <p>**为什么内嵌**：`xcodebuild test` 阶段反复报
/// `CpResource ... strategy_matrix_v1.json: No such file or directory`，
/// 即使 JSON 已在 `Resources/`、`project.yml` 正确声明 `buildPhase: resources`、
/// 且 `ENABLE_PREVIEWS=NO`；主构建成功而 test 构建失败，命令行完全相同。
/// 在无法访问 macOS 进一步定位的情况下，内嵌是唯一可靠方案。</p>
///
/// <p>**数据一致性**：本文件由 `Resources/strategy_matrix_v1.json` 自动生成，
/// 与 Android / Harmony 共用同一份源数据。修改 JSON 后必须重新生成，
/// 生成脚本：`_scratch/embed_strategy_matrix.py`。</p>
enum StrategyMatrixData {

    static let diseases: [StrategyDisease] = [
        StrategyDisease(
            system: "代谢与内分泌",
            disease: "2型糖尿病",
            indicators: "HbA1c、空腹、餐后2h、体重",
            frequency: "3个月＋每周自测",
            warningSigns: "反复低血糖、足部破溃、视力骤降",
            empathyForbidden: "肯定控糖努力；不说“糖尿病能治好”，不指导调药"),
        StrategyDisease(
            system: "代谢与内分泌",
            disease: "糖尿病前期",
            indicators: "空腹、HbA1c、腰围",
            frequency: "6个月",
            warningSigns: "空腹持续上升",
            empathyForbidden: "强调可逆窗口，不制造焦虑，不卖产品"),
        StrategyDisease(
            system: "代谢与内分泌",
            disease: "高血压",
            indicators: "家庭血压、晨峰",
            frequency: "每日早晚",
            warningSigns: "≥180/110、胸痛、剧烈头痛、视物模糊",
            empathyForbidden: "把测压变成习惯而非任务；不指导停药"),
        StrategyDisease(
            system: "代谢与内分泌",
            disease: "血脂异常",
            indicators: "LDL-C、甘油三酯",
            frequency: "3–6个月",
            warningSigns: "甘油三酯极高伴腹痛（胰腺炎风险）",
            empathyForbidden: "先讲饮食与运动，再谈复查；不承诺“降下来就没事”"),
        StrategyDisease(
            system: "代谢与内分泌",
            disease: "痛风",
            indicators: "尿酸、发作次数、肾功能",
            frequency: "3个月",
            warningSigns: "发热性关节红肿、腰腹绞痛（结石）",
            empathyForbidden: "发作期不指责饮食；不推荐“排酸茶”"),
        StrategyDisease(
            system: "代谢与内分泌",
            disease: "甲减",
            indicators: "TSH、FT4",
            frequency: "6–12个月",
            warningSigns: "明显水肿、嗜睡加重、心率过慢",
            empathyForbidden: "解释“乏力不是懒”；不自行调剂量"),
        StrategyDisease(
            system: "代谢与内分泌",
            disease: "甲亢",
            indicators: "FT3、FT4、心率",
            frequency: "1–3个月",
            warningSigns: "心悸加重、体重骤降、高热",
            empathyForbidden: "提示情绪波动与病相关，减少自责"),
        StrategyDisease(
            system: "代谢与内分泌",
            disease: "骨质疏松",
            indicators: "DXA、跌倒史、身高",
            frequency: "1–2年",
            warningSigns: "新发脆性骨折、身高明显缩短",
            empathyForbidden: "重点防跌倒；不承诺“补钙就好”"),
        StrategyDisease(
            system: "代谢与内分泌",
            disease: "肥胖",
            indicators: "体重、腰围、体脂",
            frequency: "每月",
            warningSigns: "体重快速下降伴乏力（需排查）",
            empathyForbidden: "不谈“自律”，谈可持续的小改变"),
        StrategyDisease(
            system: "心脑血管",
            disease: "冠心病",
            indicators: "症状发作、血压、血脂",
            frequency: "3个月",
            warningSigns: "静息胸痛>15分钟、含服不缓解",
            empathyForbidden: "常备硝酸甘油类用药只提醒携带，不指导使用剂量"),
        StrategyDisease(
            system: "心脑血管",
            disease: "心衰",
            indicators: "每日体重、下肢水肿、BNP",
            frequency: "每日体重",
            warningSigns: "3天增重≥2kg、夜间憋醒、平卧困难",
            empathyForbidden: "把称重说成“帮医生看”；不鼓励多喝水"),
        StrategyDisease(
            system: "心脑血管",
            disease: "房颤",
            indicators: "心率、心律、抗凝监测",
            frequency: "按医嘱",
            warningSigns: "心悸伴晕厥、黑蒙",
            empathyForbidden: "解释“心跳乱”不等于要出事，但晕厥必须就医"),
        StrategyDisease(
            system: "心脑血管",
            disease: "脑卒中后",
            indicators: "血压、肢体功能、吞咽",
            frequency: "每周",
            warningSigns: "FAST 任一出现、突发跌倒",
            empathyForbidden: "肯定每一点进步；不承诺“恢复到从前”"),
        StrategyDisease(
            system: "心脑血管",
            disease: "PCI/搭桥后",
            indicators: "症状、用药依从、血脂",
            frequency: "1、3、6、12个月",
            warningSigns: "胸痛复发、穿刺点肿胀",
            empathyForbidden: "强调二级预防长期性，不劝停抗血小板药"),
        StrategyDisease(
            system: "心脑血管",
            disease: "外周动脉病",
            indicators: "间歇跛行距离、足背动脉",
            frequency: "3–6个月",
            warningSigns: "静息痛、足趾发黑",
            empathyForbidden: "走路疼不是“缺锻炼”，给步行间歇方案"),
        StrategyDisease(
            system: "呼吸系统",
            disease: "COPD",
            indicators: "SpO2、mMRC、急性加重次数",
            frequency: "每月＋季节交替",
            warningSigns: "静息 SpO2<90%、痰量增多变黄绿",
            empathyForbidden: "承认“喘”的挫败感；不鼓励自行加大吸氧"),
        StrategyDisease(
            system: "呼吸系统",
            disease: "哮喘",
            indicators: "峰流速、夜间症状、吸入技术",
            frequency: "每周",
            warningSigns: "说话不成句、急救药越用越勤",
            empathyForbidden: "强调控制而非根治；不建议停药"),
        StrategyDisease(
            system: "呼吸系统",
            disease: "睡眠呼吸暂停",
            indicators: "AHI、体重、日间嗜睡",
            frequency: "6–12个月",
            warningSigns: "夜间憋醒、白天坐着睡",
            empathyForbidden: "去污名：打鼾是病不是丢人"),
        StrategyDisease(
            system: "呼吸系统",
            disease: "肺结核",
            indicators: "痰检、胸片、肝功能",
            frequency: "治疗期每月",
            warningSigns: "咯血、体重骤降、持续高热",
            empathyForbidden: "主动去污名，强调规范疗程可治愈；不歧视不隔离式说教"),
        StrategyDisease(
            system: "呼吸系统",
            disease: "肺炎/肺炎后",
            indicators: "体温、SpO2、咳嗽",
            frequency: "急性期每日",
            warningSigns: "热退后又高热、呼吸急促",
            empathyForbidden: "老人肺炎可能不发烧，提示“精神差”也是信号"),
        StrategyDisease(
            system: "呼吸系统",
            disease: "支气管扩张",
            indicators: "痰量、咯血、急性加重",
            frequency: "3个月",
            warningSigns: "大咯血、反复感染",
            empathyForbidden: "教排痰与体位，不推荐偏方"),
        StrategyDisease(
            system: "消化与肝胆",
            disease: "慢性乙肝",
            indicators: "HBV DNA、ALT、超声/弹性",
            frequency: "3–6个月",
            warningSigns: "ALT持续升高、黄疸、腹胀",
            empathyForbidden: "样本原型：可控不可根治；不承诺清除病毒，不劝停药"),
        StrategyDisease(
            system: "消化与肝胆",
            disease: "丙肝",
            indicators: "HCV RNA、肝功能",
            frequency: "治疗期按医嘱",
            warningSigns: "治疗中肝功能恶化",
            empathyForbidden: "可治愈但要防复发与再感染，不提供用药方案"),
        StrategyDisease(
            system: "消化与肝胆",
            disease: "脂肪肝",
            indicators: "ALT、超声、体重腰围",
            frequency: "6个月",
            warningSigns: "ALT持续升高、右上腹持续痛",
            empathyForbidden: "不谈“自律失败”，谈可逆窗口"),
        StrategyDisease(
            system: "消化与肝胆",
            disease: "肝硬化",
            indicators: "血小板、白蛋白、腹围、大便颜色",
            frequency: "1–3个月",
            warningSigns: "黑便、意识模糊、腹围骤增",
            empathyForbidden: "防消化道出血与肝性脑病；不渲染“肝癌”恐吓"),
        StrategyDisease(
            system: "消化与肝胆",
            disease: "胃溃疡/HP",
            indicators: "症状、呼气试验",
            frequency: "治疗后复查",
            warningSigns: "黑便、呕血、突发剧痛",
            empathyForbidden: "疗程要足；不推荐“养胃偏方”"),
        StrategyDisease(
            system: "消化与肝胆",
            disease: "IBD",
            indicators: "便次血便、CRP、体重",
            frequency: "3个月",
            warningSigns: "血便增多、发热、体重下降",
            empathyForbidden: "去污名，理解“随时找厕所”的窘迫；不建议自行停药"),
        StrategyDisease(
            system: "消化与肝胆",
            disease: "胆囊术后",
            indicators: "腹泻、脂肪耐受",
            frequency: "术后1、3个月",
            warningSigns: "持续右上腹痛、发热",
            empathyForbidden: "解释术后腹泻常见，给少油分餐"),
        StrategyDisease(
            system: "肾脏与泌尿",
            disease: "CKD 3–4期",
            indicators: "eGFR、肌酐、尿蛋白、血钾",
            frequency: "1–3个月",
            warningSigns: "尿量骤减、水肿加重、恶心呕吐",
            empathyForbidden: "延缓而非逆转；不推荐高蛋白进补"),
        StrategyDisease(
            system: "肾脏与泌尿",
            disease: "肾病综合征",
            indicators: "24h 尿蛋白、白蛋白、体重",
            frequency: "1–3个月",
            warningSigns: "水肿迅速加重、少尿",
            empathyForbidden: "解释激素治疗的必要性，不劝停"),
        StrategyDisease(
            system: "肾脏与泌尿",
            disease: "透析",
            indicators: "干体重、透析间期增重、钾磷",
            frequency: "每次透析",
            warningSigns: "漏透析、乏力心悸（高钾）、穿刺点红肿",
            empathyForbidden: "承认“每周三次”的疲惫；不说“没希望”"),
        StrategyDisease(
            system: "肾脏与泌尿",
            disease: "反复尿路感染",
            indicators: "尿常规、症状",
            frequency: "发作时",
            warningSigns: "发热寒战、腰疼（肾盂肾炎）",
            empathyForbidden: "讲饮水与卫生习惯，不长期推荐抗生素"),
        StrategyDisease(
            system: "肾脏与泌尿",
            disease: "前列腺增生",
            indicators: "IPSS、残余尿",
            frequency: "6–12个月",
            warningSigns: "完全尿不出、血尿",
            empathyForbidden: "去羞耻感，用“排尿不畅”而非“那方面”"),
        StrategyDisease(
            system: "肾脏与泌尿",
            disease: "肾结石",
            indicators: "结石大小、疼痛、饮水",
            frequency: "6个月",
            warningSigns: "绞痛伴发热、无尿",
            empathyForbidden: "给饮水与饮食结构，不承诺“喝水就能排”"),
        StrategyDisease(
            system: "神经与精神相关",
            disease: "癫痫",
            indicators: "发作频率、诱因、用药",
            frequency: "每月",
            warningSigns: "发作>5分钟、连续发作、发作后不清醒",
            empathyForbidden: "安全约束（不独游、不驾车）；不贴“羊癫疯”标签"),
        StrategyDisease(
            system: "神经与精神相关",
            disease: "帕金森",
            indicators: "跌倒、吞咽、药效波动",
            frequency: "3个月",
            warningSigns: "频繁跌倒、进食呛咳、发热",
            empathyForbidden: "理解“开关现象”；不承诺逆转"),
        StrategyDisease(
            system: "神经与精神相关",
            disease: "卒中后认知障碍",
            indicators: "认知、情绪、走失风险",
            frequency: "3–6个月",
            warningSigns: "突然加重（可能新发卒中）",
            empathyForbidden: "对家属给照护方法，不诊断“痴呆”"),
        StrategyDisease(
            system: "神经与精神相关",
            disease: "偏头痛",
            indicators: "发作频率、诱因、止痛药天数",
            frequency: "每月",
            warningSigns: "突发剧烈头痛（雷击样）",
            empathyForbidden: "承认“查不出毛病也难受”；防止痛药过量"),
        StrategyDisease(
            system: "神经与精神相关",
            disease: "失眠",
            indicators: "入睡时长、夜醒、日间功能",
            frequency: "每两周",
            warningSigns: "连续多日几乎不睡、伴明显情绪低落",
            empathyForbidden: "先行为调整，不轻易建议长期安眠药"),
        StrategyDisease(
            system: "神经与精神相关",
            disease: "焦虑/抑郁状态",
            indicators: "情绪、睡眠、兴趣、社会功能",
            frequency: "每两周",
            warningSigns: "自伤念头、拒绝进食、完全不出门",
            empathyForbidden: "只描述状态不诊断；不贴“精神病”标签"),
        StrategyDisease(
            system: "骨关节与风湿免疫",
            disease: "膝骨关节炎",
            indicators: "疼痛评分、行走距离、肿胀",
            frequency: "3个月",
            warningSigns: "关节红肿发热、夜间静息痛",
            empathyForbidden: "减重与股四头肌训练；不承诺“练好”"),
        StrategyDisease(
            system: "骨关节与风湿免疫",
            disease: "类风湿",
            indicators: "关节肿痛数、晨僵、CRP",
            frequency: "1–3个月",
            warningSigns: "多关节急性肿胀、发热",
            empathyForbidden: "防自行停改善病情药；不推荐“断根偏方”"),
        StrategyDisease(
            system: "骨关节与风湿免疫",
            disease: "系统性红斑狼疮",
            indicators: "补体、尿蛋白、皮疹、发热",
            frequency: "1–3个月",
            warningSigns: "新发水肿、持续发热、皮疹加重",
            empathyForbidden: "防晒与避孕需医嘱；不制造“绝症”恐惧"),
        StrategyDisease(
            system: "骨关节与风湿免疫",
            disease: "强直性脊柱炎",
            indicators: "晨僵、活动度、影像",
            frequency: "3–6个月",
            warningSigns: "胸廓活动度下降、眼红痛",
            empathyForbidden: "运动是治疗一部分，给具体动作"),
        StrategyDisease(
            system: "骨关节与风湿免疫",
            disease: "银屑病",
            indicators: "皮损面积、关节症状",
            frequency: "3个月",
            warningSigns: "红皮病样、脓疱、关节肿痛",
            empathyForbidden: "去污名（不传染）；不推荐“排毒”"),
        StrategyDisease(
            system: "骨关节与风湿免疫",
            disease: "骨折术后",
            indicators: "负重进度、肿胀、疼痛",
            frequency: "术后1、3、6个月",
            warningSigns: "小腿肿痛（血栓）、伤口渗液",
            empathyForbidden: "康复有阶段，不鼓励“多练”"),
        StrategyDisease(
            system: "骨关节与风湿免疫",
            disease: "颈腰痛",
            indicators: "疼痛、活动受限、麻木",
            frequency: "每月",
            warningSigns: "进行性肌力下降、大小便异常",
            empathyForbidden: "先筛红旗再谈手法；不隔空正骨"),
        StrategyDisease(
            system: "肿瘤类",
            disease: "术后随访",
            indicators: "复查影像、标志物、体重",
            frequency: "3–6个月",
            warningSigns: "新发持续疼痛、体重降>5%、异常出血",
            empathyForbidden: "说“复查结果稳定”，不说“治好了”"),
        StrategyDisease(
            system: "肿瘤类",
            disease: "化疗中",
            indicators: "血常规、体温、口腔与消化道反应",
            frequency: "每周期",
            warningSigns: "发热≥38.3、无法进食、明显出血",
            empathyForbidden: "中性粒发热按急症处理；不推荐“升白偏方”"),
        StrategyDisease(
            system: "肿瘤类",
            disease: "放疗中",
            indicators: "皮肤、吞咽、局部疼痛",
            frequency: "每周",
            warningSigns: "皮肤破溃、吞咽困难加重",
            empathyForbidden: "副作用可管理，不夸大也不轻描"),
        StrategyDisease(
            system: "肿瘤类",
            disease: "靶向/免疫治疗",
            indicators: "皮疹、腹泻、肝功能、咳嗽",
            frequency: "按周期",
            warningSigns: "新发干咳气促（间质性肺炎）、严重腹泻",
            empathyForbidden: "不自行停药；副作用要报治疗团队"),
        StrategyDisease(
            system: "肿瘤类",
            disease: "晚期/安宁",
            indicators: "疼痛、呼吸、进食、意愿",
            frequency: "每周或按需",
            warningSigns: "疼痛失控、呼吸困难、意识改变",
            empathyForbidden: "尊重意愿优先，不劝“再试试”，不做治愈承诺"),
        StrategyDisease(
            system: "五官、血液与其他",
            disease: "糖尿病视网膜病变",
            indicators: "视力、眼底",
            frequency: "6–12个月",
            warningSigns: "视力骤降、视野缺损",
            empathyForbidden: "防跌倒与驾车风险；不承诺“保住视力”"),
        StrategyDisease(
            system: "五官、血液与其他",
            disease: "青光眼",
            indicators: "眼压、视野",
            frequency: "3–6个月",
            warningSigns: "眼痛伴恶心呕吐、虹视",
            empathyForbidden: "急性发作按急诊处理；不推荐眼药水替代"),
        StrategyDisease(
            system: "五官、血液与其他",
            disease: "牙周病",
            indicators: "牙龈出血、松动",
            frequency: "6个月",
            warningSigns: "牙龈脓肿、牙齿松动加重",
            empathyForbidden: "口腔健康与血糖互相影响，讲清关联"),
        StrategyDisease(
            system: "五官、血液与其他",
            disease: "缺铁性贫血",
            indicators: "Hb、铁蛋白、便潜血",
            frequency: "3个月",
            warningSigns: "黑便、乏力加重、心悸",
            empathyForbidden: "老人贫血要查消化道；不长期只补铁"),
        StrategyDisease(
            system: "五官、血液与其他",
            disease: "甲状腺结节",
            indicators: "超声分级、大小",
            frequency: "6–12个月",
            warningSigns: "短期增大、声音嘶哑、吞咽困难",
            empathyForbidden: "多数良性，不制造“癌”的恐慌"),
        StrategyDisease(
            system: "五官、血液与其他",
            disease: "带状疱疹后神经痛",
            indicators: "疼痛评分、睡眠",
            frequency: "每月",
            warningSigns: "疼痛扩散、皮疹再发",
            empathyForbidden: "承认“疼得睡不着”的折磨；不承诺“很快好”"),
    ]

    static let redFlags: [StrategyRedFlag] = [
        StrategyRedFlag(
            signal: "胸痛持续>15分钟、出冷汗",
            possible: "急性冠脉事件",
            action: "立即 120，半坐，禁走动",
            window: "立即"),
        StrategyRedFlag(
            signal: "突发口角歪斜、肢体无力、言语不清",
            possible: "卒中",
            action: "立即 120，记发作时间",
            window: "立即"),
        StrategyRedFlag(
            signal: "呼吸困难、不能平卧、口唇发紫",
            possible: "心衰/肺栓塞/哮喘重度",
            action: "立即 120，半坐位",
            window: "立即"),
        StrategyRedFlag(
            signal: "意识不清、抽搐>5分钟",
            possible: "癫痫持续/低血糖/脑病",
            action: "立即 120，侧卧防误吸",
            window: "立即"),
        StrategyRedFlag(
            signal: "呕血、黑便、大咯血",
            possible: "消化道/呼吸道出血",
            action: "立即 120，禁食禁水",
            window: "立即"),
        StrategyRedFlag(
            signal: "高热≥39℃且精神差",
            possible: "重症感染",
            action: "当日急诊，老人不等待",
            window: "2小时内"),
        StrategyRedFlag(
            signal: "3天体重增≥2kg伴水肿",
            possible: "心衰失代偿",
            action: "当日门诊",
            window: "24小时内"),
        StrategyRedFlag(
            signal: "尿量骤减、无尿",
            possible: "急性肾损伤",
            action: "当日急诊",
            window: "24小时内"),
    ]

    // MARK: - 多病共存 / 安全底线（2026-12-15 第 169 轮补齐）
    //
    // 这三项数据一直在 Resources/strategy_matrix_v1.json 里，
    // 但此前的 Swift 字面量只生成了 diseases 与 redFlags，
    // 导致 iOS 策略页缺「多病共存排序」「安全底线」两块。
    static let version = "V1.0"

    /// 多病共存排序原则（JSON `comorbidity_rules`）。
    static let comorbidityRules: [String] = [
        "安全优先：任何可能引发急性事件的冲突先解决（限水脱水、限食低血糖等）。",
        "主治优先：以用户正在随访的科室方案为准，康养建议只补充不替代。",
        "可执行优先：冲突无法两全时给折中方案，例如“蛋白减量但保证优质蛋白”。",
        "排序：先查药物相互作用，再查饮食冲突，再查运动强度，最后按最可能急性事件排序。",
]

    /// 安全底线（JSON `safety_red_lines`）。
    static let safetyLines: [String] = [
        "不处方、不下终诊、不制造依赖（全域底线）。",
        "肿瘤类不许说“痊愈/战胜”，不替医生谈预后。",
        "传染病类不许制造污名，不使用“别传给孩子”等措辞。",
        "进展性不可逆类不许说“没希望”，改为“拖慢进展、保住功能”。",
        "康复类不许承诺恢复程度，改为“每一点进步都算”。",
        "免疫炎症类不许建议自行停药，强调 flare 风险由医生判断。",
        "功能性与自限性类不许夸大风险，避免制造慢性焦虑。",
        "红旗出现时安全优先：先 120/急诊，再谈病名和安慰。",
]

    /// 多病共存时的共情表达（JSON `multi_disease_empathy`）。
    static let multiDiseaseEmpathy = "多病患者最常说“一身毛病治不过来”。不要逐病解释，而是收缩成有限任务：“这个月只盯血压和血糖两件，其他先维持。”"
}
