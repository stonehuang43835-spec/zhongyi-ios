import SwiftUI

/// 体检/检查报告的「完整医学解读与康养建议」详情页。
///
/// 2026-12-15 新增，对齐 Android `RecordsCenterActivity.showCheckupAnalysisDialog`（88 行）：
/// 整体评估 → 各项指标解读 → 同类案例 → 康养建议 → 安全提示。
///
/// <p>Android 用 AlertDialog 承载，iOS 改用独立页面 ——
/// 手机屏幕小，长文本塞对话框难以阅读，页面 + 滚动更符合平台惯例；
/// 字段与文案保持逐字一致。</p>
struct CheckupAnalysisDetailView: View {
    let checkup: [String: Any]
    let analysis: [String: Any]
    let title: String

    private var riskLabel: String {
        let label = analysis.str("risk_label") ?? checkup.str("risk_label") ?? ""
        if !label.isEmpty { return label }
        let level = (analysis.str("risk_level") ?? checkup.str("risk_level") ?? "").lowercased()
        switch level {
        case "high": return "高风险"
        case "medium": return "中风险"
        case "low": return "低风险"
        case "none": return "未见明显风险"
        default: return "待解读"
        }
    }

    private var riskTint: Color {
        let level = (analysis.str("risk_level") ?? checkup.str("risk_level") ?? "").lowercased()
        switch level {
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
                    itemsCard
                    cohortCard
                    adviceCard
                    disclaimer
                }
                .padding(16)
            }
        }
        .navigationTitle("医学解读")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var headerCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    Text("风险分级：" + riskLabel)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(riskTint)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Tokens.lavender)
                        .clipShape(Capsule())
                    Spacer()
                }
            }
        }
    }

    @ViewBuilder
    private var overallCard: some View {
        let overall = analysis.str("overall") ?? analysis.str("risk_detail")
            ?? analysis.str("risk_summary") ?? checkup.str("summary") ?? ""
        if !overall.isEmpty {
            HeroCard {
                VStack(alignment: .leading, spacing: 5) {
                    SectionTitle(title: "整体评估：")
                    Text(overall)
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder
    private var itemsCard: some View {
        let items = analysis.listOfDicts("item_analyses")
        if !items.isEmpty {
            HeroCard {
                VStack(alignment: .leading, spacing: 6) {
                    SectionTitle(title: "各项指标解读")
                    ForEach(Array(items.enumerated()), id: \.offset) { _, it in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 5) {
                                Text(it.str("name") ?? it.str("item") ?? "")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Tokens.ink)
                                if let v = it.str("value"), !v.isEmpty {
                                    Text(v)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(Tokens.purpleDeep)
                                }
                                if let u = it.str("unit"), !u.isEmpty {
                                    Text(u).font(.system(size: 10))
                                        .foregroundStyle(Tokens.muted)
                                }
                                Spacer()
                                if let r = it.str("risk_label") ?? it.str("risk"), !r.isEmpty {
                                    Text(r).font(.system(size: 10))
                                        .foregroundStyle(Tokens.sub)
                                }
                            }
                            // Android 要求每个结构化项必须带 evidence（报告原文行）
                            if let ev = it.str("evidence"), !ev.isEmpty {
                                Text("依据：" + ev)
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.sub)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            if let note = it.str("note") ?? it.str("advice"), !note.isEmpty {
                                Text(note)
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.vertical, 3)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var cohortCard: some View {
        let cohort = analysis.str("cohort_summary") ?? checkup.str("cohort_summary") ?? ""
        let outlook = analysis.str("trend_outlook") ?? ""
        let guide = analysis.str("control_guidance") ?? ""
        if !cohort.isEmpty || !outlook.isEmpty || !guide.isEmpty {
            HeroCard {
                VStack(alignment: .leading, spacing: 5) {
                    SectionTitle(title: "同类案例参考")
                    if !cohort.isEmpty {
                        Text(cohort).font(.system(size: 11)).foregroundStyle(Tokens.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !outlook.isEmpty {
                        Text("发展趋势：" + outlook)
                            .font(.system(size: 11)).foregroundStyle(Tokens.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !guide.isEmpty {
                        Text("如何控制与复查：" + guide)
                            .font(.system(size: 11)).foregroundStyle(Tokens.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var adviceCard: some View {
        let advice = (analysis["care_advice"] as? [Any] ?? [])
            .compactMap { APIClient.string($0) }
        if !advice.isEmpty {
            HeroCard {
                VStack(alignment: .leading, spacing: 4) {
                    SectionTitle(title: "康养建议")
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
