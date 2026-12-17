import Foundation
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

struct MetricDualLineChart: View {
    let systolic: [MetricPoint]
    let diastolic: [MetricPoint]

    var body: some View {
        GeometryReader { geo in
            let all = systolic.map { $0.value } + diastolic.map { $0.value }
            let minValue = all.min() ?? 0
            let maxValue = all.max() ?? 1
            let span = max(maxValue - minValue, 0.0001)
            ZStack {
                Path { path in
                    for step in [0.0, 0.5, 1.0] {
                        let y = geo.size.height * CGFloat(step)
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: geo.size.width, y: y))
                    }
                }
                .stroke(Tokens.border, lineWidth: 1)
                line(systolic, color: Tokens.purple, geo: geo, minValue: minValue, span: span)
                line(diastolic, color: Tokens.green, geo: geo, minValue: minValue, span: span)
            }
        }
        .frame(height: 160)
    }

    private func line(_ points: [MetricPoint], color: Color, geo: GeometryProxy,
                      minValue: Double, span: Double) -> some View {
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
        .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
    }
}

struct MetricDetailView: View {
    let metric: MetricKey
    @EnvironmentObject private var session: SessionStore

    @State private var days = DemoMode.isEnabled ? 7 : 1
    @State private var items: [[String: Any]] = []
    @State private var dailyItems: [[String: Any]] = []
    @State private var historyItems: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?
    @State private var sleepKind: String?
    @State private var sleepNightHours: Double?
    @State private var sleepNapHours: Double?
    @State private var profileContext: HealthProfileContext?
    @State private var bpCalib: BpCalibrationData?
    @State private var calibRefSys = ""
    @State private var calibRefDia = ""
    @State private var calibMessage: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let errorText {
                        Banner(text: errorText, tone: Tokens.hermes)
                    }
                    valueCard
                    rangePicker
                    chartCard
                    statsCard
                    insightCard
                    // 2026-12-15：补血压/睡眠的深度解读（对齐 Android renderBloodPressure / renderSleep）。
                    // 原先 iOS 只有通用维度，缺分级统计与分场景建议（血压 10 项 + 睡眠 8 项）。
                    if metric == .bloodPressure { bpDeepCard }
                    if metric == .sleep { sleepDeepCard }
                    profileCard
                    if metric == .bloodPressure { bpCalibrationCard }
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
                if loading && displayPoints.isEmpty {
                    LoadingBar()
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(heroText)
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
                    if let stages = sleepStages {
                        Text(stages)
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.sub)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if metric == .sleep {
                        Text(sleepKindLabel)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Tokens.ink)
                    }
                    if metric == .bloodPressure {
                        Text(bpClassText)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(bpTint)
                    }
                    Text(displayPoints.isEmpty ? "该时间段暂无数据" : "共 \(displayPoints.count) 个记录点")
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
                if loading && displayPoints.isEmpty {
                    LoadingBar()
                } else if displayPoints.isEmpty {
                    EmptyState(icon: "chart.line.uptrend.xyaxis", title: "暂无可用数据")
                } else if metric == .bloodPressure {
                    MetricDualLineChart(systolic: bpSysPoints, diastolic: bpDiaPoints)
                    HStack(spacing: 12) {
                        Label("收缩压", systemImage: "circle.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(Tokens.purple)
                        Label("舒张压", systemImage: "circle.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(Tokens.green)
                        Spacer()
                        Text(firstLabel).font(.system(size: 11)).foregroundStyle(Tokens.sub)
                        Text(lastLabel).font(.system(size: 11)).foregroundStyle(Tokens.sub)
                    }
                } else {
                    MetricLineChart(points: displayPoints)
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
                if metric == .bloodPressure {
                    HStack(spacing: 12) {
                        stat("平均", bpAverageText)
                        stat("最高", bpMaxText)
                        stat("最低", bpMinText)
                    }
                } else {
                    HStack(spacing: 12) {
                        stat(L10n.t("metric.average", session.language), averageText)
                        stat(L10n.t("metric.max", session.language), maxText)
                        stat(L10n.t("metric.min", session.language), minText)
                    }
                }
            }
        }
    }

    private var insight: MetricInsight {
        MetricInsightBuilder.build(
            metric: metric,
            items: items,
            days: days,
            sleepNightHours: sleepNightHours,
            sleepNapHours: sleepNapHours,
            sleepKind: sleepKind,
            bpCalibration: bpCalib
        )
    }

    private var personalBaseline: Double? {
        if metric == .bloodPressure || metric == .sleep || metric == .steps
            || metric == .activeEnergy || metric == .distance {
            return nil
        }
        let values = historyItems.compactMap { item -> Double? in
            guard (item.str("metric_type") ?? "") == metric.rawValue else { return nil }
            guard let value = item.num("value"), value != 0 else { return nil }
            return value
        }
        guard values.count >= 3 else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    private var insightCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: L10n.t("metric.insight.title", session.language))
                ForEach(Array(insight.dims.enumerated()), id: \.offset) { _, dim in
                    HStack(alignment: .firstTextBaseline) {
                        Text(dim.title)
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.sub)
                            .frame(width: 72, alignment: .leading)
                        Text(dim.value)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Tokens.ink)
                        Spacer(minLength: 4)
                        if !dim.status.isEmpty {
                            Text(dim.status)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(dim.status.contains("偏高") || dim.status.contains("低")
                                                 || dim.status.contains("高血压") ? Tokens.hermes : Tokens.sub)
                        }
                    }
                }
                if let baseline = personalBaseline {
                    HStack(alignment: .firstTextBaseline) {
                        Text(L10n.t("extraMetric.baseline30d", session.language))
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.sub)
                            .frame(width: 96, alignment: .leading)
                        Text(String(format: "%.1f %@", baseline, metric.unit))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Tokens.ink)
                        Spacer(minLength: 4)
                    }
                }
                ForEach(insight.findings, id: \.self) { line in
                    Text("• \(line)")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(insight.suggestions, id: \.self) { line in
                    Text("建议：\(line)")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.purpleDeep)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(insight.reference)
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(insight.notes, id: \.self) { line in
                    Text(line)
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var profileTags: [String] { profileContext?.tags ?? [] }
    private var profileLines: [String] { profileContext?.personalized(metric: metric) ?? [] }

    // MARK: - 血压深度解读（对齐 Android renderBloodPressure + bpClass）

    /// 2026-12-15（CI 修复）：原来这里有一个孤立的 `@ViewBuilder` 标在了
    /// 返回数组的计算属性上，CI 报
    /// `buildExpression requires that '[(sys: Double, dia: Double)]' conform to 'View'`。
    /// 数组不是 View，不能加 `@ViewBuilder`。
    private var bpReadings: [(sys: Double, dia: Double)] {
        items.compactMap { BpGrader.parse($0) }
    }

    private var bpDeepCard: some View {
        let readings = bpReadings
        let calibrated = bpCalib != nil
        let result = BpGrader.analyze(readings, calibrated: calibrated)
        return HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "血压解读")
                if readings.isEmpty {
                    Text("还没有采集到血压数据。")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                } else {
                    if let last = readings.last {
                        Text(BpGrader.classify(sys: last.sys, dia: last.dia)
                             + (calibrated ? " · 已校准" : ""))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Tokens.purpleDeep)
                    }
                    ForEach(Array(result.dims.enumerated()), id: \.offset) { _, dim in
                        statRow(dim.0, dim.1)
                    }
                    ForEach(result.findings, id: \.self) { line in
                        Text("· " + line)
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    ForEach(result.suggestions, id: \.self) { line in
                        Text("建议：" + line)
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.purpleDeep)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(result.reference)
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: - 睡眠深度解读（对齐 Android renderSleep）

    private var sleepDeepCard: some View {
        // 每晚时长（小时）：优先 duration_hours，回退 minutes/60
        let nights: [Double] = items.compactMap { item in
            if let h = item.num("duration_hours"), h > 0 { return h }
            if let m = item.num("duration_minutes"), m > 0 { return m / 60 }
            if let m = item.num("minutes"), m > 0 { return m / 60 }
            return nil
        }.reversed()
        let deepRatio = items.first.flatMap { item -> Double? in
            guard let d = item.num("deep_minutes"), let total = item.num("duration_minutes"),
                  total > 0 else { return nil }
            return d / total
        }
        let awake = items.first.flatMap { $0.integer("awake_count") }
        let source = items.first.flatMap { $0.str("stage_source") ?? $0.str("source") }
        let result = SleepAnalyzer.analyze(nights: Array(nights),
                                           deepRatio: deepRatio,
                                           awakeCount: awake,
                                           source: source)
        return HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "睡眠解读")
                ForEach(Array(result.dims.enumerated()), id: \.offset) { _, dim in
                    statRow(dim.0, dim.1)
                }
                ForEach(result.findings, id: \.self) { line in
                    Text("· " + line)
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(result.suggestions, id: \.self) { line in
                    Text("建议：" + line)
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.purpleDeep)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !result.reference.isEmpty {
                    Text(result.reference)
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.sub)
                }
            }
        }
    }

    /// 2026-12-15（CI 修复）：原实现只有 `if` 语句、没有 `return`，
    /// CI 报 `function declares an opaque return type, but has no return
    /// statements in its body`。补 `@ViewBuilder` 让 if 分支成为表达式。
    @ViewBuilder
    private var profileCard: some View {
        if !profileTags.isEmpty || !profileLines.isEmpty {
            HeroCard {
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(title: L10n.t("metric.profile.title", session.language))
                    if !profileTags.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(profileTags, id: \.self) { tag in
                                    Chip(text: tag, tint: Tokens.purple)
                                }
                            }
                        }
                    }
                    ForEach(profileLines, id: \.self) { line in
                        Text("• \(line)")
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var bpCalibrationCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "血压个人校准")
                Text("原始戒指值 \(bpRawText) · 校准后 \(bpDisplayText)")
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.ink)
                Text("可信度：\(BpCalibrationStore.confidence(bpCalib))"
                     + (bpCalib.map { " · 样本 \($0.samples) 次" } ?? ""))
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                HStack(spacing: 8) {
                    TextField("参考收缩压", text: $calibRefSys)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.roundedBorder)
                    TextField("参考舒张压", text: $calibRefDia)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.roundedBorder)
                }
                HStack(spacing: 8) {
                    Button("校准") { applyBpCalibration() }
                        .buttonStyle(.borderedProminent)
                    Button("清除") { clearBpCalibration() }
                        .buttonStyle(.bordered)
                }
                if let calibMessage {
                    Text(calibMessage)
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.hermes)
                }
                Text("校准只影响 App 展示/趋势/AI 提示，不改写后端原始血压。")
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.muted)
            }
        }
    }

    private func applyBpCalibration() {
        guard let raw = bpPairs.last else {
            calibMessage = "暂无可校准的原始血压"
            return
        }
        guard let refSys = Int(calibRefSys), let refDia = Int(calibRefDia),
              refSys >= 60, refSys <= 260, refDia >= 30, refDia <= 160,
              refSys > refDia else {
            calibMessage = "请输入有效参考血压（收缩>舒张）"
            return
        }
        let data = BpCalibrationData(
            sysOffset: refSys - Int(raw.sys),
            diaOffset: refDia - Int(raw.dia),
            refSys: refSys, refDia: refDia,
            samples: (bpCalib?.samples ?? 0) + 1,
            at: Date().timeIntervalSince1970
        )
        BpCalibrationStore.save(data)
        bpCalib = data
        calibMessage = "已保存校准"
        // BP-002：校准必须上传服务端，ESP/Web/综合评估才会用同一套偏移。
        Task {
            await BpCalibrationStore.syncToServer(
                memberId: session.memberId, token: session.token,
                language: session.language, data: data)
        }
    }

    private func clearBpCalibration() {
        BpCalibrationStore.clear()
        bpCalib = nil
        calibRefSys = ""
        calibRefDia = ""
        calibMessage = "已清除校准"
        Task {
            await BpCalibrationStore.syncToServer(
                memberId: session.memberId, token: session.token,
                language: session.language, data: nil)
        }
    }

    private var summaryCard: some View {        HeroCard {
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
        for point in displayPoints {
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
        let filtered = displayPoints.filter { $0.value == target }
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

    private var isCumulative: Bool {
        metric == .steps || metric == .activeEnergy || metric == .distance
    }

    private var displayPoints: [MetricPoint] {
        if isCumulative, days > 1, !dailyItems.isEmpty {
            return dailyItems.compactMap { item in
                guard let value = item.num("value") else { return nil }
                let date = item.str("date") ?? ""
                let label = date.count >= 10 ? String(date.suffix(5)) : date
                return MetricPoint(value: value, label: label)
            }
            .sorted { $0.label < $1.label }
        }
        return points
    }

    private var values: [Double] {
        if isCumulative, days > 1, !dailyItems.isEmpty {
            return displayPoints.map { $0.value }
        }
        return metricItems.compactMap { item in
            item.num("value") ?? item.num("value_num")
        }
    }

    /// /wearables/metrics 按 start_at 倒序返回；iOS 必须先升序，否则“最新”取到最旧一条。
    private var metricItems: [[String: Any]] {
        items.filter { $0.wearableMetricType == metric.rawValue }
            .sorted { ($0.wearableLatestAt ?? "") < ($1.wearableLatestAt ?? "") }
    }

    private var points: [MetricPoint] {
        metricItems.compactMap { item in
            guard let value = item.num("value") ?? item.num("value_num") else { return nil }
            let raw = item.wearableLatestAt ?? ""
            let sliced = raw.count >= 16
                ? String(raw[raw.index(raw.startIndex, offsetBy: 5)..<raw.index(raw.startIndex, offsetBy: 16)])
                : raw
            let label = sliced.replacingOccurrences(of: "T", with: " ")
            return MetricPoint(value: value, label: label)
        }
    }

    private var latest: [String: Any]? {
        metricItems.last
    }

    private var latestText: String {
        if metric == .bloodPressure { return bpDisplayText }
        if isCumulative, days > 1, let last = displayPoints.last {
            return "\(format(last.value)) \(metric.unit)"
        }
        return latest?.wearableLatestText ?? "--"
    }

    /// 睡眠大数字只显示小时数，深睡/浅睡/快速眼动放到下面一行；其他指标仍用 value_text。
    private var heroText: String {
        if isCumulative {
            let total = days == 1 ? values.reduce(0, +) : (displayPoints.last?.value ?? 0)
            if total > 0 { return format(total) }
        }
        if metric == .sleep {
            if let night = sleepNightHours, night > 0 { return format(night) }
            if let nap = sleepNapHours, nap > 0 { return format(nap) }
            if let value = latest?.num("value") { return format(value) }
        }
        return latestText
    }

    private var sleepKindLabel: String {
        if let night = sleepNightHours, night > 0 {
            return L10n.t("sleep.night", session.language)
        }
        if sleepKind == "nap" {
            return L10n.t("sleep.nap", session.language)
        }
        return L10n.t("sleep.none", session.language)
    }

    /// 后端 sleep.value_text（深睡 / 浅睡 / 快速眼动）用于睡眠结构副标题。
    private var sleepStages: String? {
        guard metric == .sleep else { return nil }
        let text = (latest?.wearableLatestText ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.contains("深睡") || text.contains("浅睡") else { return nil }
        return text
    }

    private var latestTime: String { displayPoints.last?.label ?? "" }
    private var linearPoints: [MetricPoint] { displayPoints }
    private var firstLabel: String { linearPoints.first?.label ?? "" }
    private var lastLabel: String { linearPoints.last?.label ?? "" }

    // MARK: - 血压（中国高血压防治指南诊室标准）

    private var bpPairs: [(sys: Double, dia: Double)] {
        metricItems.compactMap { item in
            let sys = item.num("systolic") ?? item.num("value") ?? 0
            let dia = item.num("diastolic") ?? 0
            guard sys > 0, dia > 0 else { return nil }
            return (sys, dia)
        }
    }

    private var bpRawText: String {
        guard let pair = bpPairs.last else { return "--" }
        return "\(Int(pair.sys))/\(Int(pair.dia))"
    }

    private var bpDisplayPair: (sys: Int, dia: Int)? {
        guard let pair = bpPairs.last else { return nil }
        return BpCalibrationStore.apply(sys: Int(pair.sys), dia: Int(pair.dia), calibration: bpCalib)
    }

    private var bpDisplayText: String {
        guard let pair = bpDisplayPair else { return "--" }
        return "\(pair.sys)/\(pair.dia)"
    }

    private var calibratedBpPairs: [(sys: Double, dia: Double)] {
        bpPairs.map { pair in
            let out = BpCalibrationStore.apply(sys: Int(pair.sys), dia: Int(pair.dia), calibration: bpCalib)
            return (Double(out.sys), Double(out.dia))
        }
    }

    private var bpSysPoints: [MetricPoint] {
        bpChartPoints { $0.0 }
    }

    private var bpDiaPoints: [MetricPoint] {
        bpChartPoints { $0.1 }
    }

    private func bpChartPoints(_ pick: ((Double, Double)) -> Double) -> [MetricPoint] {
        metricItems.compactMap { item in
            let sys = item.num("systolic") ?? item.num("value") ?? 0
            let dia = item.num("diastolic") ?? 0
            guard sys > 0, dia > 0 else { return nil }
            let raw = item.wearableLatestAt ?? ""
            let sliced = raw.count >= 16
                ? String(raw[raw.index(raw.startIndex, offsetBy: 5)..<raw.index(raw.startIndex, offsetBy: 16)])
                : raw
            return MetricPoint(value: pick((sys, dia)), label: sliced.replacingOccurrences(of: "T", with: " "))
        }
    }

    private var bpClassText: String {
        guard let pair = calibratedBpPairs.last else { return "暂无血压读数" }
        let sys = pair.sys, dia = pair.dia
        if sys >= 180 || dia >= 110 { return "重度高血压范围，建议尽快就医" }
        if sys >= 160 || dia >= 100 { return "中度高血压范围，建议心内科评估" }
        if sys >= 140 || dia >= 90 { return "高血压范围，建议复测并就医评估" }
        if sys >= 120 || dia >= 80 { return "正常高值，继续监测" }
        if sys < 90 || dia < 60 { return "偏低，注意体位性头晕" }
        return "正常范围"
    }

    private var bpTint: Color {
        guard let pair = calibratedBpPairs.last else { return Tokens.sub }
        return (pair.sys >= 140 || pair.dia >= 90) ? Tokens.hermes : Tokens.ink
    }

    private var bpAverageText: String {
        guard !calibratedBpPairs.isEmpty else { return "--" }
        let sys = calibratedBpPairs.map { $0.sys }.reduce(0, +) / Double(calibratedBpPairs.count)
        let dia = calibratedBpPairs.map { $0.dia }.reduce(0, +) / Double(calibratedBpPairs.count)
        return "\(Int(sys.rounded()))/\(Int(dia.rounded()))"
    }

    private var bpMaxText: String {
        guard let pair = calibratedBpPairs.max(by: { $0.sys < $1.sys }) else { return "--" }
        return "\(Int(pair.sys.rounded()))/\(Int(pair.dia.rounded()))"
    }

    private var bpMinText: String {
        guard let pair = calibratedBpPairs.min(by: { $0.sys < $1.sys }) else { return "--" }
        return "\(Int(pair.sys.rounded()))/\(Int(pair.dia.rounded()))"
    }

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
        if metric == .bloodPressure {
            return "帮我解读一下我的血压：最新 \(bpDisplayText) mmHg（原始戒指值 \(bpRawText)），平均 \(bpAverageText)，最高 \(bpMaxText)，最低 \(bpMinText)。结合我的健康档案，告诉我需要注意什么、要不要复查。"
        }
        let stats = "最近\(days == 1 ? "一天" : days == 7 ? "一周" : "一个月")最新值 \(latestText)\(metric.unit)，平均 \(averageText)，最高 \(maxText)，最低 \(minText)。"
        return "帮我解读一下我的\(metric.title)：\(stats)结合我的健康档案，告诉我需要注意什么、要不要复查。"
    }

    @MainActor
    private func load() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        do {
            items = try await session.api.wearableMetrics(memberId: memberId, days: days,
                                                          limit: 500, metricType: metric.rawValue)
            if days == 30 {
                historyItems = items
            } else {
                historyItems = (try? await session.api.wearableMetrics(
                    memberId: memberId, days: 30, limit: 500,
                    metricType: metric.rawValue)) ?? []
            }
            dailyItems = []
            if days > 1, isCumulative {
                dailyItems = (try? await session.api.wearableDaily(
                    memberId: memberId, metricType: metric.rawValue, days: days)) ?? []
            }
            if metric == .sleep {
                let summary = try? await session.api.wearableSummary(memberId: memberId, days: 1)
                let node = summary?.obj("types").obj("sleep")
                sleepKind = node?.str("sleep_kind")
                sleepNightHours = node?.num("sleep_night_hours")
                sleepNapHours = node?.num("sleep_nap_hours")
            }
            if let dossier = try? await session.api.dossier(memberId: memberId) {
                profileContext = HealthProfileContext.parse(dossier)
            }
            if metric == .bloodPressure {
                bpCalib = BpCalibrationStore.load()
                if let calib = bpCalib {
                    calibRefSys = "\(calib.refSys)"
                    calibRefDia = "\(calib.refDia)"
                    // BP-002：上次上传失败（断网/未登录）时补同步一次，
                    // 保证 ESP/Web/综合评估与 iOS 展示同口径。
                    let snapshot = calib
                    Task {
                        await BpCalibrationStore.syncToServer(
                            memberId: memberId, token: session.token,
                            language: session.language, data: snapshot)
                    }
                }
            }
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}
