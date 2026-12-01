import SwiftUI

struct DailyGuidanceView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var guidance: [String: Any] = [:]
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            if loading && guidance.isEmpty {
                                LoadingBar()
                            } else {
                                Text(guidance.str("headline") ?? "今日康养方案")
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundStyle(Tokens.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                                if let slot = guidance.str("slot_label") ?? guidance.str("period"), !slot.isEmpty {
                                    Chip(text: slot)
                                }
                            }
                        }
                    }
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
                    Text("方案按你的档案与今日数据生成，仅作康养安排参考；复查时间与用药以医生意见为准。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
            }
        }
        .navigationTitle(L10n.t("guidance.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private struct Block { let title: String; let body: String }

    private var blocks: [Block] {
        var result: [Block] = []
        let mapping = [
            ("advice", "今天先做什么"),
            ("meals", "三餐建议"),
            ("activity", "活动安排"),
            ("avoid", "少碰清单"),
            ("monitor", "需要关注"),
            ("follow_up", "复查安排"),
            ("summary", "说明")
        ]
        for (key, label) in mapping {
            if let text = guidance.str(key), !text.isEmpty {
                result.append(Block(title: label, body: text))
            }
        }
        for section in guidance.listOfDicts("sections") {
            let title = section.str("title") ?? section.str("name") ?? ""
            let body = section.str("body") ?? section.str("text") ?? section.str("content") ?? ""
            if !title.isEmpty || !body.isEmpty {
                result.append(Block(title: title.isEmpty ? "分项" : title, body: body))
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
            guidance = try await session.api.dailyGuidance(memberId: memberId)
        } catch {
            errorText = error.localizedDescription
        }
    }
}
