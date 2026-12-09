import SwiftUI

/// 从入口直接打开时先拉概览，再交给 `HealthStatusView` 渲染。
struct HealthStatusLoaderView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var overview: [String: Any] = [:]
    @State private var wearable: [String: Any] = [:]
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        Group {
            if overview.isEmpty && loading {
                LoadingBar()
            } else if overview.isEmpty, let errorText {
                VStack(spacing: 12) {
                    Banner(text: errorText)
                    GhostButton(title: "重试", icon: "arrow.clockwise") { Task { await load() } }
                }
                .padding(16)
            } else {
                HealthStatusView(overview: overview, wearable: wearable)
            }
        }
        .task { if overview.isEmpty { await load() } }
    }

    @MainActor
    private func load() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        do {
            overview = try await session.api.healthOverview(memberId: memberId)
            wearable = (try? await session.api.wearableSummary(memberId: memberId, days: 1)) ?? [:]
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}

struct HealthStatusView: View {
    @EnvironmentObject private var session: SessionStore
    let overview: [String: Any]
    var wearable: [String: Any] = [:]

    @State private var aiText: String = ""
    @State private var aiLoading = false
    @State private var aiError: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    scoreCard
                    if !dimensions.isEmpty { dimensionCard }
                    if !advice.isEmpty { adviceCard }
                    if !metricsQuickView.isEmpty { metricsCard }
                    weaknessCard
                    aiCard
                    Text("评分按“风险优先、数据不足不虚高”口径计算；本页只做康养参考，不构成诊断或治疗建议。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
            }
        }
        .navigationTitle(L10n.t("health.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var scoreCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 16) {
                    ZStack {
                        Circle()
                            .stroke(Tokens.border, lineWidth: 10)
                            .frame(width: 104, height: 104)
                        Circle()
                            .trim(from: 0, to: min(1, max(0, CGFloat(score) / 100)))
                            .stroke(scoreTone, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .frame(width: 104, height: 104)
                        VStack(spacing: 0) {
                            Text("\(score)")
                                .font(.system(size: 30, weight: .bold))
                                .foregroundStyle(scoreTone)
                            Text("分").font(.system(size: 11)).foregroundStyle(Tokens.sub)
                        }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(overview.str("score_label") ?? "暂无评分")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Tokens.ink)
                        if let cap = overview.str("risk_cap"), !cap.isEmpty {
                            Chip(text: "风险封顶 \(cap)", tint: Tokens.hermes)
                        }
                        if let adequacy = overview.str("data_adequacy"), !adequacy.isEmpty {
                            Chip(text: "数据完整度：\(adequacy)", tint: Tokens.purple)
                        }
                    }
                    Spacer()
                }
                if let note = overview.str("score_delta_note"), !note.isEmpty {
                    Text(note)
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var dimensionCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "维度")
                ForEach(dimensions, id: \.title) { item in
                    HStack(alignment: .top, spacing: 10) {
                        Text(item.title)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Tokens.ink)
                            .frame(width: 82, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            if !item.value.isEmpty {
                                Text(item.value)
                                    .font(.system(size: 14))
                                    .foregroundStyle(Tokens.purple)
                            }
                            if !item.comment.isEmpty {
                                Text(item.comment)
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.sub)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }
        }
    }

    private var adviceCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "建议")
                ForEach(Array(advice.enumerated()), id: \.offset) { _, line in
                    HStack(alignment: .top, spacing: 8) {
                        Circle().fill(Tokens.purple).frame(width: 6, height: 6).padding(.top, 6)
                        Text(line)
                            .font(.system(size: 14))
                            .foregroundStyle(Tokens.sub)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private var metricsCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "指标速览")
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(metricsQuickView, id: \.title) { item in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.title)
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.sub)
                            HStack(alignment: .firstTextBaseline, spacing: 2) {
                                Text(item.value)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(Tokens.ink)
                                if !item.unit.isEmpty {
                                    Text(item.unit)
                                        .font(.system(size: 10))
                                        .foregroundStyle(Tokens.sub)
                                }
                            }
                            if !item.at.isEmpty {
                                Text(item.at)
                                    .font(.system(size: 9))
                                    .foregroundStyle(Tokens.sub)
                                    .lineLimit(1)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(Tokens.background)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
        }
    }

    private var weaknessCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "档案短板与补全")
                if weaknesses.isEmpty {
                    Text("档案较完整，暂无短板提示。")
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                } else {
                    ForEach(Array(weaknesses.enumerated()), id: \.offset) { _, line in
                        HStack(alignment: .top, spacing: 8) {
                            Circle().fill(Tokens.hermes).frame(width: 6, height: 6).padding(.top, 6)
                            Text(line)
                                .font(.system(size: 14))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
    }

    private struct QuickMetric { let title: String; let value: String; let unit: String; let at: String }

    private var metricsQuickView: [QuickMetric] {
        let meta: [String: (String, String)] = [
            "heart_rate": ("心率", "bpm"), "blood_pressure": ("血压", "mmHg"), "spo2": ("血氧", "%"),
            "hrv": ("HRV", "ms"), "temperature": ("体温", "℃"), "stress": ("压力", ""),
            "sleep": ("睡眠", "h"), "steps": ("步数", "步"), "active_energy": ("卡路里", "kcal"),
            "distance": ("距离", "km")
        ]
        let types = wearable.obj("types").isEmpty ? overview.obj("types") : wearable.obj("types")
        var list: [QuickMetric] = []
        for (key, title) in meta {
            guard let node = types[key] as? [String: Any] else { continue }
            var value = node.wearableLatestText ?? ""
            guard !value.isEmpty else { continue }
            list.append(QuickMetric(title: title.0, value: value, unit: title.1, at: shortTime(node.wearableLatestAt)))
        }
        return list
    }

    private func shortTime(_ raw: String?) -> String {
        guard let raw, raw.count >= 16 else { return "" }
        let sliced = String(raw[raw.index(raw.startIndex, offsetBy: 5)..<raw.index(raw.startIndex, offsetBy: 16)])
        return sliced.replacingOccurrences(of: "T", with: " ")
    }

    private var weaknesses: [String] {
        var lines: [String] = []
        if let list = overview["weaknesses"] as? [Any] {
            for item in list {
                if let text = APIClient.string(item), !text.isEmpty {
                    lines.append(text)
                } else if let dict = item as? [String: Any],
                          let text = dict.str("text") ?? dict.str("title") ?? dict.str("message") {
                    lines.append(text)
                }
            }
        }
        if lines.isEmpty, let text = overview.str("weakness_text"), !text.isEmpty {
            lines = [text]
        }
        return Array(lines.prefix(6))
    }

    private var aiCard: some View {        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "AI 解读")
                if aiLoading {
                    LoadingBar()
                } else if !aiText.isEmpty {
                    Text(aiText)
                        .font(.system(size: 14))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("结合你的档案与最近数据，生成一段通俗解读。")
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                    GhostButton(title: "生成解读", icon: "sparkles") { Task { await loadAi() } }
                }
                if let aiError { Banner(text: aiError) }
            }
        }
    }

    private var score: Int { overview.integer("score") ?? 0 }

    private var scoreTone: Color {
        if score >= 80 { return Tokens.green }
        if score >= 60 { return Tokens.purple }
        return Tokens.hermes
    }

    private struct Dimension { let title: String; let value: String; let comment: String }

    private var dimensions: [Dimension] {
        var list: [Dimension] = []
        for item in overview.listOfDicts("dimensions") {
            let title = item.str("name") ?? item.str("label") ?? item.str("key") ?? ""
            guard !title.isEmpty else { continue }
            let value = item.str("value_text") ?? item.integer("value").map(String.init) ?? item.str("score") ?? ""
            list.append(Dimension(title: title, value: value, comment: item.str("comment") ?? item.str("summary") ?? ""))
        }
        return list
    }

    private var advice: [String] {
        var lines: [String] = []
        if let list = overview["advice"] as? [Any] {
            lines = list.compactMap { APIClient.string($0) }
        } else if let text = overview.str("advice") {
            lines = text.split(separator: "\n").map(String.init).filter { !$0.isEmpty }
        }
        if lines.isEmpty, let summary = overview.str("ai_summary") {
            lines = [summary]
        }
        return Array(lines.prefix(6))
    }

    @MainActor
    private func loadAi() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        aiLoading = true
        defer { aiLoading = false }
        do {
            let data = try await session.api.healthOverviewAi(memberId: memberId)
            aiText = data.str("summary") ?? data.str("text") ?? data.str("content") ?? ""
            if aiText.isEmpty { aiError = "AI 暂未生成解读" }
        } catch {
            aiError = error.localizedDescription
        }
    }
}
