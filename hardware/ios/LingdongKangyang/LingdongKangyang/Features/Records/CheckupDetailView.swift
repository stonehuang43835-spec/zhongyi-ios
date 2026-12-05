import SwiftUI

/// iOS 体检/检查详情：日期、机构、风险、分析摘要、结构化指标。
/// Windows 无 Xcode，未编译验证。
struct CheckupDetailView: View {
    let checkup: [String: Any]

    private var analysis: [String: Any] { checkup.obj("analysis") }
    private var items: [[String: Any]] { checkup.listOfDicts("items") }
    private var risk: String { (analysis.str("risk_level") ?? "").lowercased() }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "CHECKUP DETAIL",
                               title: checkup.str("checkup_date") ?? "体检详情",
                               subtitle: checkup.str("institution") ?? "机构未填写")
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(checkup.str("checkup_type") ?? "体检/检查")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Tokens.purple)
                                Spacer()
                                Chip(text: riskLabel, tint: riskColor)
                            }
                            if let summary = analysis.str("summary") ?? checkup.str("summary"), !summary.isEmpty {
                                Text(summary)
                                    .font(.system(size: 13))
                                    .foregroundStyle(Tokens.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Text("共 \(items.count) 项指标")
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.sub)
                        }
                    }
                    if items.isEmpty {
                        HeroCard {
                            Text("未识别到结构化指标，请查看报告原文或重新解析。")
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.sub)
                        }
                    } else {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 10) {
                                SectionTitle(title: "指标")
                                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                                    itemRow(item)
                                    if item.str("id") != items.last?.str("id") {
                                        Divider()
                                    }
                                }
                            }
                        }
                    }
                    Text("以上为报告结构化结果与康养参考，不构成诊断或处方；具体诊疗以医生意见为准。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("体检详情")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func itemRow(_ item: [String: Any]) -> some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.str("item_name") ?? "未命名指标")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Tokens.ink)
                if let ref = item.str("ref_text") ?? item.str("category"), !ref.isEmpty {
                    Text(ref).font(.system(size: 10)).foregroundStyle(Tokens.sub)
                }
            }
            Spacer()
            Text("\(item.str("value_text") ?? item.str("value_num") ?? "--") \(item.str("unit") ?? "")")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isAbnormal(item) ? Tokens.hermes : Tokens.ink)
        }
    }

    private func isAbnormal(_ item: [String: Any]) -> Bool {
        item.flag("abnormal") || ["high", "low"].contains((item.str("flag") ?? "").lowercased())
    }

    private var riskLabel: String {
        switch risk {
        case "high": return "高风险"
        case "medium": return "中风险"
        case "low": return "低风险"
        default: return "待评估"
        }
    }

    private var riskColor: Color {
        switch risk {
        case "high": return Tokens.hermes
        case "medium": return Tokens.hermes
        case "low": return Tokens.green
        default: return Tokens.sub
        }
    }
}
