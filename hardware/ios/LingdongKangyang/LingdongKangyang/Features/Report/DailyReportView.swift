import SwiftUI

struct DailyReportView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var report: [String: Any] = [:]
    @State private var loading = false
    @State private var errorText: String?

    private let fields: [(String, String)] = [
        ("date", "日期"),
        ("summary", "今日总结"),
        ("health_score", "健康分"),
        ("sleep", "睡眠"),
        ("meals", "饮食"),
        ("exercise", "活动"),
        ("symptoms", "不适"),
        ("mood", "心情"),
        ("medication", "用药"),
        ("suggestions", "建议")
    ]

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    PageHeader(eyebrow: "DAILY REPORT", title: "今日日报",
                               subtitle: "今天的情况、活动与建议汇总，可语音播报。")
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            if loading && report.isEmpty {
                                LoadingBar()
                            } else if report.isEmpty {
                                Text("今天还没有日报")
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(Tokens.ink)
                                Text("完成今日情况上报后，这里会生成可语音播报的日报。")
                                    .font(.system(size: 13))
                                    .foregroundStyle(Tokens.sub)
                            } else {
                                Text(report.str("date") ?? "今日日报")
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundStyle(Tokens.ink)
                                Text(report.str("summary") ?? "已生成今日健康日报")
                                    .font(.system(size: 14))
                                    .foregroundStyle(Tokens.sub)
                                    .fixedSize(horizontal: false, vertical: true)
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
                    NavigationLink { DailyReportFormView() } label: {
                        Text(reportedToday ? "编辑今日情况" : "去上报今日情况")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Tokens.purple)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Tokens.purpleSoft)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    Text("日报由今日上报与穿戴数据生成，仅作康养记录；身体不适请及时就医。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
            }
            .refreshable { await load() }
        }
        .navigationTitle("今日日报")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private struct Block { let title: String; let body: String }

    private var blocks: [Block] {
        fields.compactMap { key, label in
            guard key != "date", key != "summary" else { return nil }
            guard let text = report.str(key), !text.isEmpty else { return nil }
            return Block(title: label, body: text)
        }
    }

    private var reportedToday: Bool {
        !report.isEmpty
    }

    @MainActor
    private func load() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        do {
            report = try await session.api.dailyReportToday(memberId: memberId)
        } catch {
            errorText = error.localizedDescription
        }
    }
}
