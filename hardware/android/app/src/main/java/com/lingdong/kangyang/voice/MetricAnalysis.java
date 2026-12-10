package com.lingdong.kangyang.voice;

import org.json.JSONArray;
import org.json.JSONObject;

import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Locale;

/**
 * 指标深度分析：多维参考范围 + 个人近 30 天基线/百分位 + 关键发现与改善建议。
 * 纯规则计算，不依赖 AI，输出可直接渲染的结构。
 */
public final class MetricAnalysis {
    public static final int TONE_NEUTRAL = 0;
    public static final int TONE_GOOD = 1;
    public static final int TONE_WARN = 2;
    public static final int TONE_BAD = 3;

    public static final class Dim {
        public final String label;
        public final String value;
        public final String status;
        public final String reference;
        public final int tone;

        Dim(String label, String value, String status, String reference, int tone) {
            this.label = label;
            this.value = value;
            this.status = status;
            this.reference = reference;
            this.tone = tone;
        }
    }

    public static final class Result {
        public final List<Dim> dims = new ArrayList<>();
        public final List<String> findings = new ArrayList<>();
        public final List<String> suggestions = new ArrayList<>();
        public final List<String> notes = new ArrayList<>();
        /** 结合健康档案的个性化提示（慢病/用药/体质）。 */
        public final List<String> personalized = new ArrayList<>();
        /** 档案标签（如 高血压/BMI 超重/长期用药）。 */
        public final List<String> profileTags = new ArrayList<>();
        public String headline = "";
        public String referenceSource = "";

        void addDim(String label, String value, String status, String reference, int tone) {
            dims.add(new Dim(label, value, status, reference, tone));
        }
    }

    private static final class Pt {
        final long millis;
        final float value;
        final int sys;
        final int dia;

        Pt(long millis, float value, int sys, int dia) {
            this.millis = millis;
            this.value = value;
            this.sys = sys;
            this.dia = dia;
        }

        LocalDateTime time() {
            return LocalDateTime.ofInstant(Instant.ofEpochMilli(millis), ZoneId.systemDefault());
        }
    }

    private MetricAnalysis() {
    }

    public static Result analyze(String metric, List<JSONObject> selected, List<JSONObject> history,
                                 JSONObject sleepStructure, HealthContext health) {
        List<Pt> sel = parse(metric, selected);
        List<Pt> his = parse(metric, history);
        Result r = new Result();
        switch (metric) {
            case "heart_rate":
                heartRate(r, sel, his);
                break;
            case "blood_pressure":
                bloodPressure(r, sel, his);
                break;
            case "spo2":
                spo2(r, sel, his);
                break;
            case "hrv":
                hrv(r, sel, his);
                break;
            case "sleep":
                sleep(r, sel, his, sleepStructure);
                break;
            case "stress":
                stress(r, sel, his);
                break;
            case "steps":
                cumulative(r, sel, his, "步数", "步", 6000, 8000, true);
                break;
            case "active_energy":
                cumulative(r, sel, his, "活动消耗", "kcal", 0, 0, false);
                break;
            case "distance":
                cumulative(r, sel, his, "活动距离", "km", 0, 0, false);
                break;
            case "temperature":
                temperature(r, sel);
                break;
            default:
                break;
        }
        if (r.dims.isEmpty() && r.findings.isEmpty()) {
            r.findings.add("暂无可分析的记录。");
        }
        personalize(r, metric, health);
        return r;
    }

    /** 结合健康档案（慢病/用药/BMI/体质）追加个性化提示与标签。 */
    private static void personalize(Result r, String metric, HealthContext health) {
        if (health == null || !health.loaded) return;
        r.profileTags.addAll(health.tags);
        boolean hypertension = health.hasHypertension();
        boolean heart = health.hasHeartDisease();
        boolean thyroid = health.hasHypothyroid();
        boolean lipid = health.hasHyperlipidemia();
        boolean gastric = health.hasGastricIssue();
        boolean sleepIssue = health.hasSleepIssue();
        boolean overweight = health.overweight();
        boolean betaBlocker = health.hasBetaBlocker();
        String constitution = health.constitution == null ? "" : health.constitution;

        switch (metric) {
            case "heart_rate":
                if (thyroid) {
                    r.personalized.add("档案记录甲状腺功能减退：甲减可使静息心率偏慢，若持续 <55 bpm 或伴乏力/怕冷，建议复查甲功。");
                }
                if (betaBlocker) {
                    r.personalized.add("档案用药含 β 受体阻滞剂（洛尔类）：这类药会降低心率，静息心率偏低多为药理作用，调整需由医生决定。");
                }
                if (heart) {
                    r.personalized.add("有心脏疾病史：心率持续 >100 bpm 或出现胸闷/心悸/气短时请及时就医，运动强度需医生评估。");
                }
                if (hypertension && lipid) {
                    r.personalized.add("合并高血压/高血脂：控制静息心率与规律有氧运动有助于降低心血管风险。");
                }
                break;
            case "blood_pressure":
                if (hypertension) {
                    r.personalized.add("档案有高血压（用药管理中）：家庭血压目标通常 <130/80 mmHg，具体以医生为准；本机记录需与上臂式血压计对照。");
                    r.personalized.add("继续记录晨起与睡前血压，复诊时携带连续 7 天记录；不要因单次偏高自行加药或换药。");
                }
                if (heart) {
                    r.personalized.add("有心脏疾病史：血压明显波动或伴胸痛/胸闷/头晕/视物模糊时请立即就医。");
                }
                if (lipid) {
                    r.personalized.add("合并高血脂：低盐低脂饮食、控制体重，降压与调脂需由医生综合评估。");
                }
                if (!health.medications.isEmpty()) {
                    r.personalized.add("档案记录多种用药（" + health.medications.size() + " 种）：任何增减/替换请先咨询医生，避免药物相互作用。");
                }
                if (gastric) {
                    r.personalized.add("有胃肠敏感/溃疡史：服用降压药注意胃肠道反应，必要时与医生沟通服药时间。");
                }
                break;
            case "spo2":
                if (overweight || sleepIssue) {
                    r.personalized.add("档案提示超重/睡眠不佳：夜间血氧偏低需警惕睡眠呼吸暂停，建议做睡眠监测并侧卧睡姿。");
                }
                if (hypertension) {
                    r.personalized.add("合并高血压：夜间低氧与难治性/夜间高血压相关，建议关注夜间血氧与血压。");
                }
                if (heart) {
                    r.personalized.add("有心脏疾病史：血氧持续 <95% 会增加心脏负担，建议复测并就医。");
                }
                break;
            case "hrv":
                if (heart || health.hasDiabetes()) {
                    r.personalized.add("档案有心脏疾病/糖尿病史：HRV 偏低较常见，重点看个人长期趋势，而非单次值。");
                }
                if (sleepIssue) {
                    r.personalized.add("档案提示睡眠差/多梦/易醒：睡眠不足会显著压低 HRV，建议先改善睡眠再评估。");
                }
                if (constitution.contains("肝郁") || constitution.contains("脾虚")) {
                    r.personalized.add("中医体质倾向" + (constitution.contains("肝郁") ? "肝郁" : "脾虚") + "：可通过规律作息、舒缓运动与情志调节改善自主神经平衡。");
                }
                break;
            case "sleep":
                if (hypertension) {
                    r.personalized.add("合并高血压：睡眠不足与夜间高血压/非杓型血压相关，建议固定作息并关注夜间血压。");
                }
                if (gastric) {
                    r.personalized.add("有胃肠敏感/溃疡史：睡前 3 小时避免进食，晚餐清淡，减少夜间反流/腹胀影响睡眠。");
                }
                if (sleepIssue) {
                    r.personalized.add("档案记录睡眠差、多梦、凌晨易醒：优先固定起床时间、睡前 1 小时不看屏幕，必要时到睡眠专科评估。");
                }
                if (constitution.contains("脾虚") || constitution.contains("阳虚")) {
                    r.personalized.add("中医体质偏脾虚/阳虚：注意腹部与足部保暖，睡前温水泡脚至微微出汗，避免生冷饮食。");
                }
                if (heart) {
                    r.personalized.add("有心脏疾病史：若夜间憋醒、心悸或打鼾严重，建议排查睡眠呼吸暂停对心脏的影响。");
                }
                break;
            case "stress":
                if (hypertension || heart) {
                    r.personalized.add("合并高血压/心脏疾病：长期压力会升高血压与心血管风险，建议每天 10–20 分钟放松训练。");
                }
                if (constitution.contains("肝郁")) {
                    r.personalized.add("中医体质倾向肝郁：情志不畅易致气机郁滞，可尝试疏肝理气的运动（八段锦、快走）与规律作息。");
                }
                break;
            case "steps":
                if (overweight) {
                    String target = health.bmi >= 28 ? "8000–10000 步" : "7000–9000 步";
                    r.personalized.add(String.format(Locale.CHINA, "BMI %.1f（%s）：建议以减重为目标，逐步增加到每日 %s，并配合饮食控制。",
                            health.bmi, health.bmi >= 28 ? "肥胖" : "超重", target));
                }
                if (heart) {
                    r.personalized.add("有心脏疾病史：以舒缓有氧（快走、八段锦）为主，避免突然剧烈运动；运动前后注意血压与不适症状。");
                }
                if (hypertension) {
                    r.personalized.add("合并高血压：规律中等强度活动有助降压，避免清晨血压高峰时段做剧烈运动。");
                }
                break;
            case "active_energy":
            case "distance":
                if (overweight) {
                    r.personalized.add("档案 BMI 偏高：结合饮食与每周 150 分钟中等强度运动，逐步增加活动消耗。");
                }
                if (heart) {
                    r.personalized.add("有心脏疾病史：运动强度循序渐进，出现胸闷/头晕立即停止并就医。");
                }
                break;
            case "temperature":
                if (gastric) {
                    r.personalized.add("有胃肠敏感史：体温数据缺失与智能穿戴设备硬件无关的发热判断，请使用体温计。");
                }
                break;
            default:
                break;
        }
        if (!health.medications.isEmpty() && r.personalized.isEmpty()) {
            r.personalized.add("档案记录长期用药：任何健康指标异常时，请携带用药清单咨询医生，不要自行停药。");
        }
    }

    // ---------------------------------------------------------------
    // 心率
    // ---------------------------------------------------------------
    private static void heartRate(Result r, List<Pt> sel, List<Pt> his) {
        if (sel.isEmpty()) return;
        float latest = sel.get(sel.size() - 1).value;
        List<Float> values = values(sel);
        double avg = average(values);
        float min = min(values);
        float max = max(values);
        float nightAvg = averageOfTimeRange(sel, 0, 6);
        float morningAvg = averageOfTimeRange(sel, 6, 10);

        r.referenceSource = "参考：静息心率 60–100 bpm（运动/情绪可短期升高）";
        r.addDim("最新心率", format(latest) + " bpm", hrStatus(latest), "60–100 bpm", hrTone(latest));
        r.addDim("平均值", String.format(Locale.CHINA, "%.0f bpm", avg), averageStatus(avg, 60, 100),
                "60–100 bpm", averageTone(avg, 60, 100));
        r.addDim("范围", format(min) + "–" + format(max) + " bpm", max - min > 40 ? "波动偏大" : "波动正常", "",
                max - min > 40 ? TONE_WARN : TONE_GOOD);
        if (nightAvg > 0) {
            r.addDim("夜间静息", String.format(Locale.CHINA, "%.0f bpm", nightAvg),
                    nightAvg > 75 ? "偏高" : nightAvg < 45 ? "偏低" : "正常", "50–70 bpm",
                    nightAvg > 75 ? TONE_WARN : TONE_GOOD);
        }
        if (morningAvg > 0) {
            r.addDim("晨起平均", String.format(Locale.CHINA, "%.0f bpm", morningAvg),
                    morningAvg > 85 ? "偏高" : "正常", "60–85 bpm", morningAvg > 85 ? TONE_WARN : TONE_GOOD);
        }
        r.addDim("记录数", sel.size() + " 条", "", "", TONE_NEUTRAL);

        r.findings.add(String.format(Locale.CHINA, "最新 %s bpm，所选时段平均 %.0f bpm，波动范围 %s–%s bpm。",
                format(latest), avg, format(min), format(max)));
        if (nightAvg > 0) {
            r.findings.add(String.format(Locale.CHINA, "夜间（0–6 点）平均心率 %.0f bpm%s。", nightAvg,
                    nightAvg > 75 ? "，偏高提示睡眠质量/压力/恢复不足" : "，处于正常恢复区间"));
        }
        if (his.size() >= 5) {
            r.findings.add(String.format(Locale.CHINA, "本次最新值高于个人近 30 天 %d%% 的记录（个人基线平均 %.0f bpm）。",
                    percentile(latest, his), average(values(his))));
        }
        if (max - min > 60) {
            r.findings.add("时段内心率波动超过 60 bpm，若伴随心悸/胸闷请留意并记录发作时间。");
        }
        if (latest < 50 || avg < 50) {
            r.suggestions.add("静息心率偏慢：若伴头晕、乏力，建议心内科评估；长期运动人群可偏低。");
        } else if (latest > 100 || avg > 100) {
            r.suggestions.add("静息心率偏快：避免咖啡因/熬夜，持续偏快建议查甲功、血常规并心内科就诊。");
        } else {
            r.suggestions.add("保持规律有氧运动与充足睡眠，有助于降低静息心率、提升心率恢复能力。");
        }
        r.notes.add("智能穿戴设备心率为每 5–30 分钟的周期估算值，不是实时连续监测；运动/洗手/佩戴松动时可能出现异常点。");
    }

    // ---------------------------------------------------------------
    // 血压
    // ---------------------------------------------------------------
    private static void bloodPressure(Result r, List<Pt> sel, List<Pt> his) {
        List<Pt> valid = new ArrayList<>();
        for (Pt p : sel) if (p.sys > 0 && p.dia > 0) valid.add(p);
        if (valid.isEmpty()) return;
        Pt last = valid.get(valid.size() - 1);
        List<Float> sysList = new ArrayList<>();
        List<Float> diaList = new ArrayList<>();
        List<Float> pulsePressure = new ArrayList<>();
        for (Pt p : valid) {
            sysList.add((float) p.sys);
            diaList.add((float) p.dia);
            pulsePressure.add((float) (p.sys - p.dia));
        }
        double avgS = average(sysList);
        double avgD = average(diaList);
        int maxS = (int) max(sysList);
        int maxD = (int) max(diaList);
        float pulse = (float) average(pulsePressure);
        float morningS = averageSystolicByHour(valid, 6, 10);
        float nightS = averageSystolicByHour(valid, 22, 30);

        r.referenceSource = "参考：《中国高血压防治指南（2024 年修订版）》诊室血压分级";
        r.addDim("最新血压", last.sys + "/" + last.dia, bpClass(last.sys, last.dia), "正常 <120/80 mmHg",
                bpTone(last.sys, last.dia));
        r.addDim("平均血压", String.format(Locale.CHINA, "%.0f/%.0f", avgS, avgD), bpClass((int) avgS, (int) avgD),
                "正常 <120/80 mmHg", bpTone((int) avgS, (int) avgD));
        r.addDim("最高收缩压", maxS + " mmHg", maxS >= 140 ? "偏高" : "正常", "90–139 mmHg",
                maxS >= 140 ? TONE_WARN : TONE_GOOD);
        r.addDim("最高舒张压", maxD + " mmHg", maxD >= 90 ? "偏高" : "正常", "60–89 mmHg",
                maxD >= 90 ? TONE_WARN : TONE_GOOD);
        r.addDim("脉压差", String.format(Locale.CHINA, "%.0f mmHg", pulse),
                pulse > 60 ? "偏大" : pulse < 25 ? "偏小" : "正常", "30–50 mmHg",
                pulse > 60 ? TONE_WARN : TONE_GOOD);
        if (morningS > 0) {
            r.addDim("晨起平均收缩压", String.format(Locale.CHINA, "%.0f mmHg", morningS),
                    morningS >= 135 ? "偏高" : "正常", "<135 mmHg", morningS >= 135 ? TONE_WARN : TONE_GOOD);
        }
        if (nightS > 0) {
            r.addDim("夜间平均收缩压", String.format(Locale.CHINA, "%.0f mmHg", nightS),
                    nightS >= 120 ? "偏高" : "正常", "<120 mmHg", nightS >= 120 ? TONE_WARN : TONE_GOOD);
        }
        r.addDim("测量次数", valid.size() + " 次", "", "", TONE_NEUTRAL);

        r.findings.add(String.format(Locale.CHINA, "最新 %d/%d mmHg，分级「%s」；平均 %.0f/%.0f mmHg，共 %d 次记录。",
                last.sys, last.dia, bpClass(last.sys, last.dia), avgS, avgD, valid.size()));
        if (his.size() >= 5) {
            r.findings.add(String.format(Locale.CHINA, "收缩压高于个人近 30 天 %d%% 的测量记录。",
                    percentile(last.sys, his)));
        }
        if (pulse > 60) {
            r.findings.add("脉压差偏大（>60 mmHg），提示大动脉弹性下降可能，建议结合年龄与血管评估。");
        }
        if (morningS > 0 && nightS > 0) {
            r.findings.add(String.format(Locale.CHINA, "晨起平均收缩压 %.0f mmHg，夜间 %.0f mmHg%s。", morningS, nightS,
                    morningS - nightS >= 10 ? "，晨峰现象较明显" : "，昼夜节律基本平稳"));
        }
        r.suggestions.add("建议每天固定时间（晨起服药前、睡前）静息测量 2–3 次，连续 7 天记录后带数据由医生复核。");
        if (last.sys >= 140 || last.dia >= 90) {
            r.suggestions.add("多次测量偏高：减少盐摄入、控制体重、规律作息，不要自行调整降压药；伴胸痛/头晕/视物模糊尽早就医。");
        } else if (last.sys < 90 || last.dia < 60) {
            r.suggestions.add("血压偏低：起身宜缓慢、适量补水；反复头晕乏力需就医排查。");
        } else {
            r.suggestions.add("目前处于正常/正常高值范围：保持低盐饮食（<5g/天）、每周 150 分钟中等强度运动。");
        }
        r.suggestions.add("智能穿戴设备血压为周期性估算（实测全天几乎不变），准确的单次血压请使用「静息测一次血压」或上臂式血压计。");
        r.notes.add("智能穿戴设备 PPG 血压不能替代诊室/家庭血压计测量；单次偏高/偏低建议复测后再判断。");
    }

    // ---------------------------------------------------------------
    // 血氧
    // ---------------------------------------------------------------
    private static void spo2(Result r, List<Pt> sel, List<Pt> his) {
        if (sel.isEmpty()) return;
        List<Float> values = values(sel);
        float latest = values.get(values.size() - 1);
        float min = min(values);
        double avg = average(values);
        int lowCount = 0;
        for (float v : values) if (v < 95) lowCount++;
        double lowRatio = values.isEmpty() ? 0 : lowCount * 100.0 / values.size();

        r.referenceSource = "参考：静息血氧 95%–100%（<90% 属低氧血症范围，需就医）";
        r.addDim("最新血氧", format(latest) + "%", spo2Status(latest), "95%–100%", spo2Tone(latest));
        r.addDim("平均值", String.format(Locale.CHINA, "%.0f%%", avg), spo2Status((float) avg), "95%–100%",
                spo2Tone((float) avg));
        r.addDim("最低值", format(min) + "%", spo2Status(min), "≥95%", spo2Tone(min));
        r.addDim("低于 95% 次数", lowCount + " 次", lowRatio > 20 ? "偏多" : "正常", "占比 <20%",
                lowRatio > 20 ? TONE_WARN : TONE_GOOD);
        r.addDim("记录数", sel.size() + " 条", "", "", TONE_NEUTRAL);

        r.findings.add(String.format(Locale.CHINA, "最新 %s%%，时段平均 %.0f%%，最低 %s%%。", format(latest), avg, format(min)));
        if (lowCount > 0) {
            r.findings.add(String.format(Locale.CHINA, "有 %d 条记录低于 95%%（占 %.0f%%）%s。", lowCount, lowRatio,
                    lowRatio > 20 ? "，建议关注夜间呼吸/睡姿" : "，多数为偶发"));
        }
        if (min < 90) {
            r.findings.add("出现 <90% 的低值：请复测，若多次出现需排查睡眠呼吸暂停或肺部问题。");
            r.suggestions.add("尽快就医评估低氧原因，尤其伴打鼾、憋醒、白天嗜睡时建议做睡眠监测。");
        } else if (min < 95) {
            r.suggestions.add("注意手部保暖与佩戴贴合，睡前避免饮酒；持续偏低建议就医。");
        } else {
            r.suggestions.add("血氧正常：保持有氧运动与良好睡姿，夜间打鼾者可继续观察夜间数据。");
        }
        r.notes.add("智能穿戴设备血氧为反射式光电估算，受手部温度、佩戴位置与运动影响，±2–3% 属常见误差。");
    }

    // ---------------------------------------------------------------
    // HRV
    // ---------------------------------------------------------------
    private static void hrv(Result r, List<Pt> sel, List<Pt> his) {
        if (sel.isEmpty()) return;
        List<Float> values = values(sel);
        float latest = values.get(values.size() - 1);
        double avg = average(values);
        float min = min(values);
        float max = max(values);
        List<Float> hisValues = values(his);
        double baselineAvg = average(hisValues);

        r.referenceSource = "参考：HRV 个体差异大，重点看个人基线变化趋势";
        r.addDim("最新 HRV", format(latest) + " ms", "个体基线参考", "", TONE_NEUTRAL);
        r.addDim("时段平均", String.format(Locale.CHINA, "%.0f ms", avg), "个体基线参考", "", TONE_NEUTRAL);
        if (hisValues.size() >= 5) {
            r.addDim("个人 30 天均值", String.format(Locale.CHINA, "%.0f ms", baselineAvg),
                    Math.abs(avg - baselineAvg) > baselineAvg * 0.25 ? "偏离基线" : "接近基线", "",
                    Math.abs(avg - baselineAvg) > baselineAvg * 0.25 ? TONE_WARN : TONE_GOOD);
            r.addDim("个人范围", format(min(hisValues)) + "–" + format(max(hisValues)) + " ms", "", "", TONE_NEUTRAL);
        }
        r.addDim("波动区间", format(min) + "–" + format(max) + " ms", "", "", TONE_NEUTRAL);

        r.findings.add(String.format(Locale.CHINA, "最新 %s ms，时段平均 %.0f ms，范围 %s–%s ms。", format(latest), avg, format(min), format(max)));
        if (hisValues.size() >= 5) {
            double change = baselineAvg <= 0 ? 0 : (avg - baselineAvg) / baselineAvg * 100;
            r.findings.add(String.format(Locale.CHINA, "与个人近 30 天均值（%.0f ms）相比%s %.0f%%。", baselineAvg,
                    change >= 0 ? "升高" : "降低", Math.abs(change)));
            if (change < -20) {
                r.findings.add("HRV 明显低于个人基线，常提示疲劳、压力或睡眠不足。");
            } else if (change > 20) {
                r.findings.add("HRV 高于个人基线，可能是恢复良好，也可能与测量状态有关，结合主观感受判断。");
            }
        }
        r.suggestions.add("HRV 建议固定时间（晨起静息）对比个人趋势；若持续下降 2 周以上，优先改善睡眠、减少熬夜与高强度训练。");
        r.notes.add("智能穿戴设备 HRV 基于脉搏间期估算，与医疗级心电 HRV 不同，仅用于个人趋势参考。");
    }

    // ---------------------------------------------------------------
    // 睡眠
    // ---------------------------------------------------------------
    private static void sleep(Result r, List<Pt> sel, List<Pt> his, JSONObject structure) {
        if (sel.isEmpty()) return;
        List<Float> values = values(sel);
        float latest = values.get(values.size() - 1);
        double avg = average(values);
        List<Float> hisValues = values(his);
        int deep = structure == null ? -1 : structure.optInt("deep", -1);
        int light = structure == null ? -1 : structure.optInt("light", -1);
        int rem = structure == null ? -1 : structure.optInt("rem", -1);
        int wake = structure == null ? -1 : structure.optInt("wake", -1);
        String down = structure == null ? "" : structure.optString("down", "");
        String up = structure == null ? "" : structure.optString("up", "");
        double deepRatio = deep > 0 && latest > 0 ? deep / (latest * 60.0) * 100 : -1;
        double lightRatio = light > 0 && latest > 0 ? light / (latest * 60.0) * 100 : -1;
        double remRatio = rem >= 0 && latest > 0 ? rem / (latest * 60.0) * 100 : -1;
        int score = sleepScore(latest, deepRatio, wake);
        int stars = (int) Math.round(score / 20.0);

        r.referenceSource = "参考：成人 7–9 小时；深睡 20–60%；浅睡 <55%；快速眼动 15%–25%；夜间清醒 ≤1 次";
        r.headline = String.format(Locale.CHINA, "睡眠评分 %d 分 %s", score, starText(stars));
        if (hisValues.size() >= 3) {
            r.headline += String.format(Locale.CHINA, " · 超过个人近 30 天 %d%% 的夜晚", percentile(latest, his));
        }
        r.addDim("睡眠时长", String.format(Locale.CHINA, "%.1f h", latest), sleepDurationStatus(latest), "7–9 h",
                sleepDurationTone(latest));
        if (deepRatio >= 0) {
            r.addDim("深睡比例", String.format(Locale.CHINA, "%.0f%%", deepRatio), deepStatus(deepRatio), "20%–60%",
                    deepTone(deepRatio));
        }
        if (lightRatio >= 0) {
            r.addDim("浅睡比例", String.format(Locale.CHINA, "%.0f%%", lightRatio), lightRatio > 55 ? "偏多" : "正常", "<55%",
                    lightRatio > 55 ? TONE_WARN : TONE_GOOD);
        }
        if (remRatio >= 0) {
            String remStatus = rem == 0 ? "未记录" : remRatio < 15 ? "偏少" : remRatio > 25 ? "偏多" : "正常";
            int remTone = rem == 0 ? TONE_NEUTRAL
                    : (remRatio < 15 || remRatio > 25 ? TONE_WARN : TONE_GOOD);
            r.addDim("快速眼动", rem == 0 ? "0 分钟" : String.format(Locale.CHINA, "%.0f%%", remRatio),
                    remStatus, "15%–25%", remTone);
        }
        if (wake >= 0) {
            r.addDim("清醒次数", wake + " 次", wake <= 1 ? "正常" : "偏多", "0–1 次",
                    wake <= 1 ? TONE_GOOD : TONE_WARN);
        }
        r.addDim("平均时长（30 天）", String.format(Locale.CHINA, "%.1f h", avg), sleepDurationStatus((float) avg), "7–9 h",
                sleepDurationTone((float) avg));
        if (!down.isEmpty() || !up.isEmpty()) {
            r.addDim("入睡 / 醒来", down + (up.isEmpty() ? "" : " → " + up), "", "", TONE_NEUTRAL);
        }
        if (hisValues.size() >= 3) {
            r.addDim("记录晚数", sel.size() + " 晚", "", "", TONE_NEUTRAL);
        }

        String remText = remRatio >= 0 ? String.format(Locale.CHINA, "、快速眼动 %.0f%%", remRatio) : "";
        r.findings.add(String.format(Locale.CHINA, "最近一晚 %.1f 小时（%s），深睡 %.0f%%、浅睡 %.0f%%%s%s。",
                latest, sleepDurationStatus(latest), Math.max(0, deepRatio), Math.max(0, lightRatio),
                remText, wake >= 0 ? "、清醒 " + wake + " 次" : ""));
        if (remRatio > 0 && remRatio < 15) {
            r.findings.add("快速眼动比例偏低（<15%），可能与睡眠碎片化、饮酒、部分药物或压力有关；设备估算仅供趋势参考。");
        } else if (remRatio > 25) {
            r.findings.add("快速眼动比例偏高（>25%），若伴白天困倦或多梦，建议关注睡眠连续性与作息规律。");
        } else if (remRatio == 0) {
            r.findings.add("本次未记录到快速眼动，可能设备未开启科学睡眠/PPG，或返回的是普通睡眠曲线。");
        }
        if (deepRatio >= 0 && deepRatio < 20) {
            r.findings.add("深睡比例偏低（<20%），常见于压力大、睡前使用电子设备、饮酒或睡眠环境不佳。");
        } else if (deepRatio > 60) {
            r.findings.add("深睡比例偏高（>60%），若白天仍感疲惫需排查睡眠质量问题。");
        }
        if (latest < 7) {
            r.findings.add("睡眠时长不足 7 小时，长期可能与代谢、免疫与情绪问题相关。");
        } else if (latest > 9) {
            r.findings.add("睡眠时长超过 9 小时，如伴白天嗜睡建议评估睡眠质量。");
        }
        if (hisValues.size() >= 5) {
            double sd = stdDev(hisValues);
            if (sd > 1.2) {
                r.findings.add(String.format(Locale.CHINA, "近 30 天睡眠时长波动较大（标准差 %.1f 小时），建议固定作息。", sd));
            }
        }
        r.suggestions.add("保持固定入睡/起床时间；睡前 1 小时减少屏幕与咖啡因，卧室保持安静、黑暗、凉爽。");
        if (deepRatio >= 0 && deepRatio < 20) {
            r.suggestions.add("增加日间中等强度运动与日照，有助于提升深睡比例。");
        }
        if (wake > 1) {
            r.suggestions.add("夜间易醒：睡前 2 小时少饮水，避免酒精与过饱，必要时排查睡眠呼吸暂停。");
        }
        if (latest < 7) {
            r.suggestions.add("尽量提前 30–60 分钟上床，白天小睡不超过 30 分钟、避免傍晚补觉。");
        }
        r.notes.add("睡眠由智能穿戴设备传感器估算，结构（深睡/浅睡/快速眼动/清醒）以趋势为准；"
                + "REM 来自精准睡眠曲线，关闭科学睡眠/PPG 时可能为 0；整晚佩戴与贴合度会影响准确性。");
    }

    // ---------------------------------------------------------------
    // 压力
    // ---------------------------------------------------------------
    private static void stress(Result r, List<Pt> sel, List<Pt> his) {
        if (sel.isEmpty()) return;
        List<Float> values = values(sel);
        float latest = values.get(values.size() - 1);
        double avg = average(values);
        float max = max(values);
        float morning = averageOfTimeRange(sel, 6, 12);
        float afternoon = averageOfTimeRange(sel, 12, 18);
        float evening = averageOfTimeRange(sel, 18, 24);

        r.referenceSource = "参考：0–29 放松，30–59 正常，60–79 中等，80–100 偏高";
        r.addDim("最新压力", format(latest) + " 分", stressStatus(latest), "0–59 正常", stressTone(latest));
        r.addDim("平均压力", String.format(Locale.CHINA, "%.0f 分", avg), stressStatus((float) avg), "0–59 正常",
                stressTone((float) avg));
        r.addDim("最高压力", format(max) + " 分", stressStatus(max), "", stressTone(max));
        if (morning > 0) r.addDim("上午平均", String.format(Locale.CHINA, "%.0f 分", morning), stressStatus(morning), "", stressTone(morning));
        if (afternoon > 0) r.addDim("下午平均", String.format(Locale.CHINA, "%.0f 分", afternoon), stressStatus(afternoon), "", stressTone(afternoon));
        if (evening > 0) r.addDim("晚间平均", String.format(Locale.CHINA, "%.0f 分", evening), stressStatus(evening), "", stressTone(evening));
        r.addDim("记录数", sel.size() + " 条", "", "", TONE_NEUTRAL);

        r.findings.add(String.format(Locale.CHINA, "最新压力 %s 分（%s），时段平均 %.0f 分，最高 %s 分。",
                format(latest), stressStatus(latest), avg, format(max)));
        if (morning > 0 && evening > 0 && evening - morning > 10) {
            r.findings.add("晚间压力明显高于上午，可能与工作累积、睡眠不足或情绪负荷有关。");
        }
        if (max >= 80) {
            r.findings.add("出现高压力值（≥80），建议关注当时的睡眠、心率与情绪状态。");
        }
        r.suggestions.add("压力偏高时尝试 4-7-8 呼吸、散步或冥想 10 分钟；规律作息与运动是最有效的长期减压方式。");
        if (latest >= 60) {
            r.suggestions.add("持续处于中等以上压力超过 2 周，建议与家人/心理咨询师沟通，必要时就医评估。");
        }
        r.notes.add("智能穿戴设备压力指数由 HRV/心率等特征估算，仅反映生理唤醒水平，不等于心理诊断。");
    }

    // ---------------------------------------------------------------
    // 步数/热量/距离
    // ---------------------------------------------------------------
    private static void cumulative(Result r, List<Pt> sel, List<Pt> his, String name, String unit,
                                   float goalMin, float goalMax, boolean hasGoal) {
        // 按本地日期汇总（记录为增量）
        java.util.LinkedHashMap<LocalDate, Float> byDay = new java.util.LinkedHashMap<>();
        LocalDate today = LocalDate.now();
        for (Pt p : sel) {
            LocalDate date = p.time().toLocalDate();
            byDay.put(date, byDay.getOrDefault(date, 0f) + p.value);
        }
        if (byDay.isEmpty()) return;
        List<LocalDate> dates = new ArrayList<>(byDay.keySet());
        Collections.sort(dates);
        List<Float> daily = new ArrayList<>();
        for (LocalDate d : dates) daily.add(byDay.get(d));
        float latest = daily.get(daily.size() - 1);
        double avg = average(daily);
        float max = max(daily);
        LocalDate maxDay = dates.get(daily.indexOf(max));
        int goalDays = 0;
        for (float v : daily) if (hasGoal && v >= goalMin) goalDays++;

        r.referenceSource = hasGoal
                ? "参考：成人每日 6000–8000 步（中国居民膳食指南建议活动量）"
                : ("kcal".equals(unit)
                ? "参考：成人每日身体活动消耗约 300–500 kcal（按活动量调整）"
                : ("km".equals(unit)
                ? "参考：每日 6000–8000 步约 4–6 km（中国居民膳食指南建议活动量）" : ""));
        r.addDim("今日/最近一天", fmtCumulative(latest, unit), hasGoal ? (latest >= goalMin ? "达标" : latest >= goalMin * 0.5 ? "接近目标" : "偏少") : "",
                hasGoal ? format((int) goalMin) + "–" + format((int) goalMax) + " 步" : "",
                hasGoal ? (latest >= goalMin ? TONE_GOOD : TONE_WARN) : TONE_NEUTRAL);
        r.addDim("日均", fmtCumulative((float) avg, unit), "", "", TONE_NEUTRAL);
        r.addDim("最高一天", fmtCumulative(max, unit) + "（" + shortDate(maxDay) + "）", "", "", TONE_NEUTRAL);
        if (hasGoal) {
            r.addDim("达标天数", goalDays + "/" + daily.size() + " 天", goalDays * 2 >= daily.size() ? "达标率良好" : "达标率偏低",
                    "≥50% 天数", goalDays * 2 >= daily.size() ? TONE_GOOD : TONE_WARN);
        }
        r.addDim("记录天数", daily.size() + " 天", "", "", TONE_NEUTRAL);

        r.findings.add(String.format(Locale.CHINA, "%s最近一天 %s，日均 %s，最高 %s（%s）。", name, fmtCumulative(latest, unit),
                fmtCumulative((float) avg, unit), fmtCumulative(max, unit), shortDate(maxDay)));
        if (hasGoal) {
            if (latest < goalMin) {
                r.findings.add(String.format(Locale.CHINA, "最近一天未达 %s 步目标，缺口约 %s 步。", format((int) goalMin),
                        format((int) Math.max(0, goalMin - latest))));
            } else if (latest > goalMax) {
                r.findings.add("最近一天活动量较高，注意补水与拉伸，避免运动过量。");
            }
            r.suggestions.add("把目标拆成每日 3 段 10–15 分钟快走，更容易稳定达到 6000–8000 步。");
        } else {
            r.suggestions.add("保持每日规律活动；如以减脂为目标，可逐步增加活动消耗并配合饮食管理。");
        }
        if (hasGoal) {
            r.notes.add("步数为智能穿戴设备佩戴时段的手部动作估算，未佩戴时段不计入，数值通常低于手环/手机。");
        } else if ("kcal".equals(unit)) {
            r.notes.add("活动消耗为智能穿戴设备估算的日常活动热量，不含基础代谢；未佩戴时段不计入。");
        } else if ("km".equals(unit)) {
            r.notes.add("活动距离由步数与步幅估算，未佩戴/室内活动可能不计入，仅作趋势参考。");
        }
    }

    /** 体温：有数据时按体表估算给出趋势；IZ18 不支持体温，其他支持型号才走这里。 */
    private static void temperature(Result r, List<Pt> sel) {
        if (sel.isEmpty()) {
            r.findings.add("暂无可分析的体温记录。");
            return;
        }
        List<Float> values = values(sel);
        float latest = values.get(values.size() - 1);
        double avg = average(values);
        float max = max(values);
        float min = min(values);
        boolean high = latest >= 37.3;
        boolean low = latest < 36.0;
        r.referenceSource = "参考：体表/腋下体温因部位而异，36.0–37.2 °C 为常见范围；发热判断以体温计为准";
        r.addDim("最新体温", String.format(Locale.CHINA, "%.1f °C", latest),
                high ? "偏高" : low ? "偏低" : "正常范围", "36.0–37.2 °C",
                high ? TONE_WARN : (low ? TONE_WARN : TONE_GOOD));
        r.addDim("平均体温", String.format(Locale.CHINA, "%.1f °C", avg), "", "", TONE_NEUTRAL);
        r.addDim("范围", String.format(Locale.CHINA, "%.1f–%.1f °C", min, max), "", "", TONE_NEUTRAL);
        r.addDim("记录数", sel.size() + " 条", "", "", TONE_NEUTRAL);
        r.findings.add(String.format(Locale.CHINA, "最近体温 %.1f °C，平均 %.1f °C，范围 %.1f–%.1f °C。",
                latest, avg, min, max));
        if (high) {
            r.findings.add("体温偏高；请先静息复测，若持续 ≥37.3 °C 或伴畏寒、咳嗽、乏力，建议就医。");
        } else if (low) {
            r.findings.add("体温偏低；注意保暖、复测，若持续偏低并伴乏力/怕冷，建议评估甲状腺等问题。");
        } else {
            r.findings.add("当前体温在常见范围内，继续按时段观察趋势即可。");
        }
        r.notes.add("智能穿戴设备体温为体表估算，受环境温度、佩戴松紧与运动影响；"
                + "IZ18 不支持体温，本页仅在支持体温的型号上展示。");
    }

    // ---------------------------------------------------------------
    // 解析与统计工具
    // ---------------------------------------------------------------
    private static List<Pt> parse(String metric, List<JSONObject> items) {
        List<Pt> points = new ArrayList<>();
        if (items == null) return points;
        for (JSONObject item : items) {
            if (item == null || !metric.equals(item.optString("metric_type"))) continue;
            long millis = WearableFreshness.toMillis(item.optString("start_at"));
            if (millis <= 0) continue;
            int sys = item.optInt("systolic", 0);
            int dia = item.optInt("diastolic", 0);
            if ("blood_pressure".equals(metric) && (sys <= 0 || dia <= 0)) {
                String text = item.optString("value_text", "");
                String[] parts = text.split("/");
                if (parts.length == 2) {
                    try {
                        sys = (int) Float.parseFloat(parts[0].trim());
                        dia = (int) Float.parseFloat(parts[1].trim());
                    } catch (NumberFormatException ignored) {
                    }
                }
            }
            float value = (float) item.optDouble("value", 0);
            points.add(new Pt(millis, value, sys, dia));
        }
        points.sort((a, b) -> Long.compare(a.millis, b.millis));
        return points;
    }

    private static List<Float> values(List<Pt> points) {
        List<Float> values = new ArrayList<>();
        for (Pt p : points) values.add(p.value);
        return values;
    }

    private static double average(List<Float> values) {
        if (values.isEmpty()) return 0;
        double sum = 0;
        for (float v : values) sum += v;
        return sum / values.size();
    }

    private static float min(List<Float> values) {
        float min = Float.MAX_VALUE;
        for (float v : values) min = Math.min(min, v);
        return values.isEmpty() ? 0 : min;
    }

    private static float max(List<Float> values) {
        float max = -Float.MAX_VALUE;
        for (float v : values) max = Math.max(max, v);
        return values.isEmpty() ? 0 : max;
    }

    private static double stdDev(List<Float> values) {
        double avg = average(values);
        double sum = 0;
        for (float v : values) sum += (v - avg) * (v - avg);
        return Math.sqrt(sum / Math.max(1, values.size()));
    }

    private static float averageOfTimeRange(List<Pt> points, int startHour, int endHour) {
        double sum = 0;
        int count = 0;
        for (Pt p : points) {
            int hour = p.time().getHour();
            boolean in = endHour <= startHour ? (hour >= startHour || hour < endHour) : (hour >= startHour && hour < endHour);
            if (in) {
                sum += p.value;
                count++;
            }
        }
        return count == 0 ? 0 : (float) (sum / count);
    }

    private static float averageSystolicByHour(List<Pt> points, int startHour, int endHour) {
        double sum = 0;
        int count = 0;
        for (Pt p : points) {
            int hour = p.time().getHour();
            boolean in = endHour <= startHour ? (hour >= startHour || hour < endHour) : (hour >= startHour && hour < endHour);
            if (in) {
                sum += p.sys;
                count++;
            }
        }
        return count == 0 ? 0 : (float) (sum / count);
    }

    /** 百分位：历史记录中低于当前值的比例。 */
    private static int percentile(float value, List<Pt> history) {
        if (history == null || history.isEmpty()) return 0;
        int below = 0;
        for (Pt p : history) if (p.value < value) below++;
        return Math.round(below * 100f / history.size());
    }

    private static String format(float value) {
        return String.format(Locale.CHINA, "%.0f", value);
    }

    private static String fmtCumulative(float value, String unit) {
        if ("km".equals(unit)) return String.format(Locale.CHINA, "%.2f km", value);
        if ("kcal".equals(unit)) return String.format(Locale.CHINA, "%,.0f kcal", value);
        return String.format(Locale.CHINA, "%,.0f", value) + " " + unit;
    }

    private static String shortDate(LocalDate date) {
        return String.format(Locale.CHINA, "%02d-%02d", date.getMonthValue(), date.getDayOfMonth());
    }

    private static int sleepScore(float hours, double deepRatio, int wake) {
        double score = 100;
        score -= Math.min(30, Math.abs(hours - 8) * 10);
        if (deepRatio >= 0) score -= Math.min(20, Math.abs(deepRatio - 30) * 0.6);
        if (wake > 1) score -= Math.min(15, (wake - 1) * 5);
        score = Math.max(40, Math.min(100, score));
        return (int) Math.round(score);
    }

    private static String starText(int stars) {
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < 5; i++) sb.append(i < stars ? "★" : "☆");
        return sb.toString();
    }

    private static String hrStatus(float v) {
        return v < 50 ? "偏慢" : v < 60 ? "静息偏慢" : v <= 100 ? "正常范围" : "偏快";
    }

    private static int hrTone(float v) {
        return v < 50 || v > 100 ? TONE_WARN : TONE_GOOD;
    }

    private static String averageStatus(double v, double min, double max) {
        return v < min ? "偏低" : v > max ? "偏高" : "正常";
    }

    private static int averageTone(double v, double min, double max) {
        return v < min || v > max ? TONE_WARN : TONE_GOOD;
    }

    private static String spo2Status(float v) {
        return v >= 95 ? "正常" : v >= 90 ? "偏低" : "明显偏低";
    }

    private static int spo2Tone(float v) {
        return v >= 95 ? TONE_GOOD : v >= 90 ? TONE_WARN : TONE_BAD;
    }

    private static String sleepDurationStatus(float hours) {
        return hours < 6 ? "偏少" : hours < 7 ? "略少" : hours <= 9 ? "正常" : "偏多";
    }

    private static int sleepDurationTone(float hours) {
        return hours < 6 || hours > 10 ? TONE_WARN : TONE_GOOD;
    }

    private static String deepStatus(double ratio) {
        return ratio < 15 ? "偏少" : ratio < 20 ? "略少" : ratio <= 60 ? "正常" : "偏多";
    }

    private static int deepTone(double ratio) {
        return ratio < 15 || ratio > 60 ? TONE_WARN : TONE_GOOD;
    }

    private static String stressStatus(float v) {
        return v < 30 ? "放松" : v < 60 ? "正常" : v < 80 ? "中等" : "偏高";
    }

    private static int stressTone(float v) {
        return v < 60 ? TONE_GOOD : v < 80 ? TONE_WARN : TONE_BAD;
    }

    private static String bpClass(int sys, int dia) {
        if (sys < 90 || dia < 60) return "偏低";
        if (sys < 120 && dia < 80) return "正常";
        if (sys < 140 && dia < 90) return "正常高值";
        if (sys < 160 && dia < 100) return "1 级（轻度）";
        if (sys < 180 && dia < 110) return "2 级（中度）";
        return "3 级（重度）";
    }

    private static int bpTone(int sys, int dia) {
        if (sys < 90 || dia < 60) return TONE_WARN;
        if (sys < 120 && dia < 80) return TONE_GOOD;
        if (sys < 140 && dia < 90) return TONE_WARN;
        return TONE_BAD;
    }
}
