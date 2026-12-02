import SwiftUI

struct MetricPoint: Identifiable {
    let id = UUID()
    let value: Double
    let label: String
}

struct MetricLineChart: View {
    let points: [MetricPoint]
    var tint: Color = Tokens.purple

    var body: some View {
        GeometryReader { geo in
            let values = points.map(\.value)
            let minValue = values.min() ?? 0
            let maxValue = values.max() ?? 1
            let span = max(maxValue - minValue, 0.0001)
            ZStack {
                Path { path in
                    for (index, step) in [0.0, 0.5, 1.0].enumerated() {
                        let y = geo.size.height * CGFloat(step)
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: geo.size.width, y: y))
                        _ = index
                    }
                }
                .stroke(Tokens.border, lineWidth: 1)

                Path { path in
                    guard !points.isEmpty else { return }
                    for (index, point) in points.enumerated() {
                        let x = points.count <= 1 ? 0 : geo.size.width * CGFloat(index) / CGFloat(points.count - 1)
                        let ratio = (point.value - minValue) / span
                        let y = geo.size.height * (1 - CGFloat(ratio))
                        if index == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                .stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

                if let maxValuePoint = values.max(), let index = values.firstIndex(of: maxValuePoint) {
                    let x = points.count <= 1 ? 0 : geo.size.width * CGFloat(index) / CGFloat(points.count - 1)
                    Circle()
                        .fill(tint)
                        .frame(width: 6, height: 6)
                        .position(x: x, y: 6)
                }
            }
        }
        .frame(height: 160)
    }
}

struct MetricDetailView: View {
    let metric: MetricKey
    @EnvironmentObject private var session: SessionStore

    @State private var days = DemoMode.isEnabled ? 7 : 1
    @State private var items: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    valueCard
                    rangePicker
                    chartCard
                    statsCard
                    if days > 1 { summaryCard }
                    if days > 1 && !dailyAverages.isEmpty { dailyStrip }
                    aiCard
                    Text("该指标来自可穿戴设备的光电估算，不是临床测量值；异常请以医院检测为准。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
            }
        }
        .navigationTitle(metric.title)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: days) { await load() }
    }

    private var valueCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 6) {
                if loading && points.isEmpty {
                    LoadingBar()
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(latestText)
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(Tokens.ink)
                        Text(metric.unit)
                            .font(.system(size: 13))
                            .foregroundStyle(Tokens.sub)
                        Spacer()
                        Text(latestTime)
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.sub)
                    }
                    Text(points.isEmpty ? "该时间段暂无数据" : "共 \(points.count) 个记录点")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                }
            }
        }
    }

    private var rangePicker: some View {
        Picker("范围", selection: $days) {
            Text("日").tag(1)
            Text("周").tag(7)
            Text("月").tag(30)
        }
        .pickerStyle(.segmented)
    }

    private var chartCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "趋势")
                if loading && points.isEmpty {
                    LoadingBar()
                } else if points.isEmpty {
                    EmptyState(icon: "chart.line.uptrend.xyaxis", title: "暂无可用数据")
                } else {
                    MetricLineChart(points: points)
                    HStack {
                        Text(firstLabel).font(.system(size: 11)).foregroundStyle(Tokens.sub)
                        Spacer()
                        Text(lastLabel).font(.system(size: 11)).foregroundStyle(Tokens.sub)
                    }
                }
            }
        }
    }

    private var statsCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "统计")
                HStack(spacing: 12) {
                    stat(L10n.t("metric.average", session.language), averageText)
                    stat(L10n.t("metric.max", session.language), maxText)
                    stat(L10n.t("metric.min", session.language), minText)
                }
            }
        }
    }

    private var summaryCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: days == 7 ? "本周总结" : "本月总结")
                statRow("平均", averageText)
                statRow("最高", "\(maxText)（\(maxDay)）")
                statRow("最低", "\(minText)（\(minDay)）")
                statRow("数据天数", "\(dailyAverages.count) 天")
                statRow("较上一日", deltaText)
            }
        }
    }

    private var dailyStrip: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "天级对比")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(dailyAverages, id: \.day) { item in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.day)
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.sub)
                                Text(format(item.avg))
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(Tokens.ink)
                                Text("\(item.count) 次")
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.sub)
                            }
                            .frame(width: 78, alignment: .leading)
                            .padding(10)
                            .background(Tokens.background)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                }
            }
        }
    }

    private func statRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.system(size: 13)).foregroundStyle(Tokens.sub)
            Spacer()
            Text(value).font(.system(size: 14, weight: .medium)).foregroundStyle(Tokens.ink)
        }
    }

    private struct DailyAverage { let day: String; let avg: Double; let count: Int }

    private var dailyAverages: [DailyAverage] {
        var buckets: [String: [Double]] = [:]
        for point in points {
            let day = String(point.label.prefix(5))
            buckets[day, default: []].append(point.value)
        }
        return buckets.keys.sorted().map { key in
            let list = buckets[key] ?? []
            return DailyAverage(day: key, avg: list.reduce(0, +) / Double(max(list.count, 1)), count: list.count)
        }
    }

    private var maxDay: String { peakDay(max: true) }
    private var minDay: String { peakDay(max: false) }

    private func peakDay(max isMax: Bool) -> String {
        guard let target = isMax ? values.max() : values.min() else { return "--" }
        let filtered = points.filter { $0.value == target }
        return filtered.first.map { String($0.label.prefix(5)) } ?? "--"
    }

    private var deltaText: String {
        guard dailyAverages.count >= 2 else { return "--" }
        let last = dailyAverages[dailyAverages.count - 1].avg
        let previous = dailyAverages[dailyAverages.count - 2].avg
        let diff = last - previous
        if abs(diff) < 0.05 { return "持平" }
        return "\(diff > 0 ? "+" : "")\(format(diff))\(metric.unit)"
    }

    private var aiCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "AI 解读")
                Text("把这个指标交给 AI 康养师，结合你的档案一起看。")
                    .font(.system(size: 13))
                    .foregroundStyle(Tokens.sub)
                GhostButton(title: "去问询页继续问", icon: "sparkles") {
                    session.pendingChatPrompt = aiPrompt
                }
            }
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 12)).foregroundStyle(Tokens.sub)
            Text(value).font(.system(size: 17, weight: .semibold)).foregroundStyle(Tokens.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 数据

    private var values: [Double] {
        items.compactMap { item in
            guard let type = item.str("metric_type") ?? item.str("type"), type == metric.rawValue else { return nil }
            return item.num("value") ?? item.num("value_num")
        }
    }

    private var points: [MetricPoint] {
        let filtered = items.filter { ($0.str("metric_type") ?? $0.str("type")) == metric.rawValue }
        return filtered.compactMap { item in
            guard let value = item.num("value") ?? item.num("value_num") else { return nil }
            let raw = item.str("measured_at") ?? item.str("at") ?? item.str("recorded_at") ?? ""
            let sliced = raw.count >= 16
                ? String(raw[raw.index(raw.startIndex, offsetBy: 5)..<raw.index(raw.startIndex, offsetBy: 16)])
                : raw
            let label = sliced.replacingOccurrences(of: "T", with: " ")
            return MetricPoint(value: value, label: label)
        }
    }

    private var latest: [String: Any]? {
        items.last { ($0.str("metric_type") ?? $0.str("type")) == metric.rawValue }
    }

    private var latestText: String {
        guard let latest else { return "--" }
        if let text = latest.str("value_text"), !text.isEmpty { return text }
        if let value = latest.num("value") {
            return value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
        }
        return "--"
    }

    private var latestTime: String { points.last?.label ?? "" }
    private var firstLabel: String { points.first?.label ?? "" }
    private var lastLabel: String { points.last?.label ?? "" }

    private var averageText: String {
        guard !values.isEmpty else { return "--" }
        return format(values.reduce(0, +) / Double(values.count))
    }
    private var maxText: String { format(values.max()) }
    private var minText: String { format(values.min()) }

    private func format(_ value: Double?) -> String {
        guard let value else { return "--" }
        return value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
    }

    private var aiPrompt: String {
        let stats = "最近\(days == 1 ? "一天" : days == 7 ? "一周" : "一个月")最新值 \(latestText)\(metric.unit)，平均 \(averageText)，最高 \(maxText)，最低 \(minText)。"
        return "帮我解读一下我的\(metric.title)：\(stats)结合我的健康档案，告诉我需要注意什么、要不要复查。"
    }

    @MainActor
    private func load() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        do {
            items = try await session.api.wearableMetrics(memberId: memberId, days: days, limit: 500)
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}
