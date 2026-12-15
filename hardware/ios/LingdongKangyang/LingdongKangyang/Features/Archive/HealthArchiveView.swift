import SwiftUI

/// 对照 Android `android-health-archive-real-1.5.171.png`：eyebrow + 标题 + 日周月年胶囊 + 评分卡 + 分析与建议卡（含三项统计）。
struct HealthArchiveView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var period = "day"
    /// 2026-12-15（第 137 轮）：展开中的每日明细（AGENTS.md 1.5.436 要求）
    @State private var expandedDays: Set<String> = []
    @State private var archive: [String: Any] = [:]
    @State private var daily: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?

    private let periods: [(String, String)] = [("day", "日"), ("week", "周"), ("month", "月"), ("year", "年")]

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    periodPills
                    scoreCard
                    analysisCard
                    dailyCard
                    if let errorText {
                        Banner(text: errorText)
                        GhostButton(title: "重试", icon: "arrow.clockwise") {
                            Task { await load() }
                        }
                    }
                    Text("评分随记录动态计算；历史档案仅作健康管理参考。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .refreshable { await load() }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("HEALTH ARCHIVE")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(Tokens.purple)
            Text("历史健康档案")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Tokens.ink)
        }
    }

    private var periodPills: some View {
        SegmentPills(items: periods.map { ($0.0, $0.1) }, selection: $period)
            .onChange(of: period) { _ in
                Task { await load() }
            }
    }

    private var scoreCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(periodScoreTitle)
                    .font(.system(size: 13))
                    .foregroundStyle(Tokens.sub)
                if loading && archive.isEmpty {
                    LoadingBar()
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(scoreText)
                            .font(.system(size: 44, weight: .bold))
                            .foregroundStyle(Tokens.purple)
                        Text("分")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(Tokens.purple)
                    }
                    Text(archive.str("score_label") ?? "状态待评估")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                    Text(summaryLine)
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var analysisCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("本期综合分析与建议")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Tokens.ink)
                ForEach(Array(suggestions.enumerated()), id: \.offset) { _, line in
                    Text("· \(line)")
                        .font(.system(size: 14))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Divider().background(Tokens.border).padding(.vertical, 4)
                statRow("健康事件", eventCount.map { "\($0) 条" } ?? "--")
                statRow("检查报告", checkupCount.map { "\($0) 份" } ?? "--")
                statRow("健康文档", documentCount.map { "\($0) 份" } ?? "--")
            }
        }
    }

    private var dailyCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 6) {
                Text("每日健康记录")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Tokens.ink)
                if daily.isEmpty {
                    Text("暂无每日汇总；当天记录会在 23:50 汇总后出现。")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                } else {
                    ForEach(Array(daily.prefix(10).enumerated()), id: \.offset) { _, item in
                        let key = item.str("id") ?? item.str("event_time")
                            ?? item.str("title") ?? "row"
                        let expanded = expandedDays.contains(key)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.str("title") ?? "每日健康记录")
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.ink)
                            Text(item.str("event_time") ?? "")
                                .font(.system(size: 10))
                                .foregroundStyle(Tokens.sub)
                            if let summary = item.str("summary"), !summary.isEmpty {
                                Text(summary)
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.sub)
                                    .lineLimit(3)
                            }
                            // 2026-12-15（第 137 轮）：对齐 AGENTS.md 1.5.436
                            // 「查看明细 / 收起明细」，展开 details.sections
                            Button {
                                if expanded {
                                    expandedDays.remove(key)
                                } else {
                                    expandedDays.insert(key)
                                }
                            } label: {
                                Text(expanded ? "收起明细" : "查看明细")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(Tokens.purpleDeep)
                            }
                            .buttonStyle(.plain)
                            .padding(.top, 2)

                            if expanded {
                                dailySections(item)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 3)
                    }
                }
            }
        }
    }

    /// 渲染 `details.sections`（饮食/运动/睡眠/病情/用药/检查/档案/穿戴/问询）。
    ///
    /// 2026-12-15（第 137 轮）：AGENTS.md 1.5.436 要求健康档案能展开每日逐项明细，
    /// iOS 此前完全没有这个能力。
    @ViewBuilder
    private func dailySections(_ item: [String: Any]) -> some View {
        let sections = item.obj("details").obj("sections")
        if sections.isEmpty {
            Text("当天没有可展开的逐项明细。")
                .font(.system(size: 10))
                .foregroundStyle(Tokens.muted)
                .padding(.top, 2)
        } else {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(sectionKeys(sections), id: \.self) { key in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Self.sectionLabel(key))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Tokens.purpleDeep)
                        ForEach(Array(sectionLines(sections, key).enumerated()),
                                id: \.offset) { _, line in
                            Text("· " + line)
                                .font(.system(size: 10))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .padding(.top, 4)
        }
    }

    private func sectionKeys(_ sections: [String: Any]) -> [String] {
        sections.keys.sorted()
    }

    /// 一个分组里可能是字符串数组、字典数组或单个字符串，统一成行文本。
    private func sectionLines(_ sections: [String: Any], _ key: String) -> [String] {
        if let list = sections[key] as? [Any] {
            return list.compactMap { el in
                if let t = el as? String { return t }
                if let d = el as? [String: Any] {
                    let parts = ["title", "text", "name", "content", "note"]
                        .compactMap { d.str($0) }
                        .filter { !$0.isEmpty }
                    return parts.isEmpty ? nil : parts.joined(separator: " · ")
                }
                return nil
            }
        }
        if let t = sections.str(key), !t.isEmpty { return [t] }
        return []
    }

    /// 分组键的中文标签（与 Android `details.sections` 口径一致）。
    static func sectionLabel(_ key: String) -> String {
        switch key {
        case "diet", "meal", "meals": return "饮食"
        case "exercise", "activity": return "运动"
        case "sleep": return "睡眠"
        case "condition", "symptom", "symptoms": return "病情与备注"
        case "medication", "medicine": return "用药"
        case "checkup", "checkups", "exam": return "检查"
        case "archive", "document", "documents": return "档案文档"
        case "wearable", "wearables": return "穿戴"
        case "consult", "consultation", "consultations": return "康养问询"
        case "daily_summary", "summary": return "每日健康汇总"
        default: return key
        }
    }

    private func statRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 13))
                .foregroundStyle(Tokens.sub)
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Tokens.ink)
        }
    }

    private var scoreText: String {
        archive.integer("score").map(String.init)
            ?? archive.obj("overview").integer("score").map(String.init)
            ?? "--"
    }

    private var periodScoreTitle: String {
        switch period {
        case "week": return "本周综合评分"
        case "month": return "本月综合评分"
        case "year": return "本年综合评分"
        default: return "今日综合评分"
        }
    }

    private var summaryLine: String {
        if let text = archive.str("summary"), !text.isEmpty { return text }
        if let text = archive.obj("overview").str("summary"), !text.isEmpty { return text }
        return "按你的记录汇总：睡眠、活动、心率与健康事件。"
    }

    private var suggestions: [String] {
        var lines: [String] = []
        if let list = archive["suggestions"] as? [Any] {
            lines = list.compactMap { APIClient.string($0) }
        } else if let list = archive["advice"] as? [Any] {
            lines = list.compactMap { APIClient.string($0) }
        } else if let text = archive.str("suggestions") ?? archive.str("advice") {
            lines = text.split(separator: "\n").map { String($0).trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        }
        return Array(lines.prefix(4))
    }

    private var eventCount: Int? {
        archive.obj("counts").integer("events") ?? archive.integer("health_events") ?? archive.integer("event_count")
    }

    private var checkupCount: Int? {
        archive.obj("counts").integer("checkups") ?? archive.integer("checkup_count") ?? archive.integer("checkups")
    }

    private var documentCount: Int? {
        archive.obj("counts").integer("documents") ?? archive.integer("document_count") ?? archive.integer("documents")
    }

    @MainActor
    private func load() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        do {
            archive = try await session.api.archive(memberId: memberId, period: period)
            let timeline = (try? await session.api.timeline(memberId: memberId)) ?? []
            daily = timeline.filter { $0.str("event_type") == "daily_summary" }
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}
