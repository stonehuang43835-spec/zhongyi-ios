import SwiftUI

/// 体检/检查报告的「完整医学解读与康养建议」详情页。
///
/// 2026-12-15 新增，逐条对齐 Android `RecordsCenterActivity.showCheckupAnalysisDialog`（88 行）：
/// MEDICAL REPORT INTERPRETATION → 标题 → 整体评估 → 同类案例 → 逐项指标 → 康养与复查建议。
///
/// <p>**平台惯例差异**：Android 用 `AlertDialog` 承载长文本，
/// iOS 改用独立页面 + 滚动 —— 手机上对话框塞长文本无法阅读。
/// **字段与文案保持逐字一致。**</p>
///
/// <p>**优先分支**：Android `task-17` 规定优先逐项展示 `risk_detail_items`
/// （含 evidence/verified），`risk_detail` 文本仅作兜底。</p>
struct CheckupAnalysisDetailView: View {
    let checkup: [String: Any]
    let analysis: [String: Any]
    let title: String

    private var riskLabel: String {
        let label = analysis.str("risk_label") ?? ""
        if !label.isEmpty { return label }
        // Android 默认值就是「待复核」
        return "待复核"
    }

    private var riskLevel: String {
        (analysis.str("risk_level") ?? "unknown").lowercased()
    }

    private var riskTint: Color {
        switch riskLevel {
        case "high": return Tokens.hermes
        case "medium": return Tokens.purpleDeep
        case "low": return Tokens.green
        default: return Tokens.sub
        }
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    headerCard
                    overallCard
                    cohortCard
                    itemsCard
                    adviceCard
                    disclaimer
                }
                .padding(16)
            }
        }
        .navigationTitle("检查报告医学解读")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var headerCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 6) {
                // Android 的 eyebrow 原文
                Text("MEDICAL REPORT INTERPRETATION")
                    .font(.system(size: 9, weight: .medium))
                    .tracking(1.4)
                    .foregroundStyle(Tokens.purple)
                Text(title)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var overallCard: some View {
        let summary = analysis.str("risk_summary") ?? ""
        HeroCard {
            VStack(alignment: .leading, spacing: 5) {
                // 逐字对齐：「整体评估：」+ riskLabel
                Text("整体评估：" + riskLabel)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(riskTint)
                if !summary.isEmpty {
                    Text(summary)
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder
    private var cohortCard: some View {
        let cohort = (analysis.str("cohort_summary") ?? "").trimmingCharacters(in: .whitespaces)
        let disclaimer = (analysis.str("cohort_disclaimer") ?? "")
            .trimmingCharacters(in: .whitespaces)
        if !cohort.isEmpty || !disclaimer.isEmpty {
            HeroCard {
                VStack(alignment: .leading, spacing: 4) {
                    if !cohort.isEmpty {
                        SectionTitle(title: "同类案例对照")
                        Text(cohort)
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !disclaimer.isEmpty {
                        Text("参考声明：" + disclaimer)
                            .font(.system(size: 9))
                            .foregroundStyle(Tokens.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    /// 逐项指标（Android 优先 `risk_detail_items`，否则 `item_analyses`）。
    @ViewBuilder
    private var itemsCard: some View {
        let riskItems = analysis.listOfDicts("risk_detail_items")
        let itemAnalyses = analysis.listOfDicts("item_analyses")
        let riskDetail = analysis.str("risk_detail") ?? ""

        if !riskItems.isEmpty {
            HeroCard {
                VStack(alignment: .leading, spacing: 6) {
                    SectionTitle(title: "逐项风险明细")
                    ForEach(Array(riskItems.prefix(12).enumerated()), id: \.offset) { _, it in
                        riskDetailItem(it)
                    }
                }
            }
        } else if riskDetail.trimmingCharacters(in: .whitespaces).isEmpty && !itemAnalyses.isEmpty {
            HeroCard {
                VStack(alignment: .leading, spacing: 6) {
                    SectionTitle(title: "各项指标解读")
                    ForEach(Array(itemAnalyses.enumerated()), id: \.offset) { _, it in
                        itemAnalysisRow(it)
                    }
                }
            }
        } else if !riskDetail.isEmpty {
            HeroCard {
                Text(riskDetail)
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private func riskDetailItem(_ it: [String: Any]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Text(it.str("name") ?? it.str("item") ?? "指标")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Tokens.ink)
                if let v = it.str("value"), !v.isEmpty {
                    Text(v)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Tokens.purpleDeep)
                }
                Spacer()
            }
            // Android task-17：必须带 evidence（报告原文行）
            if let ev = it.str("evidence"), !ev.isEmpty {
                Text("依据：" + ev)
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let meaning = it.str("meaning"), !meaning.isEmpty {
                Text(meaning)
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 3)
    }

    @ViewBuilder
    private func itemAnalysisRow(_ it: [String: Any]) -> some View {
        let name = it.str("name") ?? "指标"
        let value = it.str("value") ?? ""
        let unit = it.str("unit") ?? ""
        let status = it.str("status") ?? ""
        // Android 拼接：name：value unit · status
        let line = name + "：" + value
            + (unit.isEmpty ? "" : " " + unit)
            + (status.isEmpty ? "" : " · " + status)
        VStack(alignment: .leading, spacing: 2) {
            Text(line)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Tokens.ink)
                .fixedSize(horizontal: false, vertical: true)
            // 「参考范围：」缺省「见报告」（Android 原文）
            Text("参考范围：" + (it.str("reference") ?? "见报告"))
                .font(.system(size: 10))
                .foregroundStyle(Tokens.sub)
            if let meaning = it.str("meaning"), !meaning.isEmpty {
                Text(meaning)
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let advice = it.str("advice"), !advice.isEmpty {
                Text("建议：" + advice)
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.purpleDeep)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // 逐字对齐 Android：「报告结论还提及：」+ 附加结论
            if let extra = it.str("conclusion_extra") ?? it.str("also_mentioned"),
               !extra.isEmpty {
                Text("报告结论还提及：" + extra)
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 3)
    }

    @ViewBuilder
    private var adviceCard: some View {
        let advice = (analysis["care_advice"] as? [Any] ?? [])
            .compactMap { APIClient.string($0) }
        if !advice.isEmpty {
            HeroCard {
                VStack(alignment: .leading, spacing: 4) {
                    SectionTitle(title: "康养与复查建议")
                    ForEach(Array(advice.enumerated()), id: \.offset) { _, line in
                        Text("· " + line)
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.purpleDeep)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private var disclaimer: some View {
        Text("以上解读基于报告原文自动生成，仅作就医前参考，不构成诊断；"
             + "具体诊疗请以医生意见为准。")
            .font(.system(size: 10))
            .foregroundStyle(Tokens.muted)
            .fixedSize(horizontal: false, vertical: true)
    }
}
