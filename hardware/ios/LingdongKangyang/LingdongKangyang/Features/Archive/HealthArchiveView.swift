import SwiftUI

struct HealthArchiveView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var period = "day"
    @State private var archive: [String: Any] = [:]
    @State private var loading = false
    @State private var errorText: String?

    private let periods: [(String, String)] = [("day", "日"), ("week", "周"), ("month", "月"), ("year", "年")]

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Picker("周期", selection: $period) {
                        ForEach(periods, id: \.0) { item in
                            Text(item.1).tag(item.0)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: period) { _ in Task { await load() } }

                    heroCard
                    ForEach(blocks, id: \.title) { block in
                        HeroCard {
                            VStack(alignment: .leading, spacing: 8) {
                                SectionTitle(title: block.title)
                                Text(block.body)
                                    .font(.system(size: 14))
                                    .foregroundStyle(Tokens.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    if let errorText { Banner(text: errorText) }
                    Text("档案内容与安卓、鸿蒙同一份数据；AI 解读仅作康养参考。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
            }
            .refreshable { await load() }
        }
        .navigationTitle("完整档案")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var heroCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                if loading && archive.isEmpty {
                    LoadingBar()
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(archive.integer("score").map(String.init) ?? archive.obj("overview").integer("score").map(String.init) ?? "--")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(Tokens.purple)
                        Text(archive.str("score_label") ?? archive.obj("overview").str("score_label") ?? "档案概览")
                            .font(.system(size: 14))
                            .foregroundStyle(Tokens.sub)
                        Spacer()
                    }
                    if let risk = archive.obj("overview").str("risk_cap"), !risk.isEmpty {
                        Chip(text: "风险封顶 \(risk)", tint: Tokens.hermes)
                    }
                    Text(archive.str("summary") ?? archive.obj("overview").str("summary") ?? "按周期汇总的档案数据")
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private struct Block { let title: String; let body: String }

    private var blocks: [Block] {
        let mapping: [(String, String)] = [
            ("checkups_summary", "体检与检查"),
            ("documents_summary", "健康文档"),
            ("timeline_summary", "时间线"),
            ("medications", "用药"),
            ("conditions", "慢病"),
            ("allergies", "过敏"),
            ("trends", "趋势"),
            ("advice", "建议"),
            ("report", "AI 综合解读")
        ]
        var result: [Block] = []
        for (key, label) in mapping {
            if let text = archive.str(key), !text.isEmpty {
                result.append(Block(title: label, body: text))
            }
        }
        return result
    }

    @MainActor
    private func load() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        do {
            archive = try await session.api.archive(memberId: memberId, period: period)
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}
