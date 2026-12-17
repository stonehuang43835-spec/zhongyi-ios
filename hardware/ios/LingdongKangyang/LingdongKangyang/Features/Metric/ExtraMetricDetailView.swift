import SwiftUI

/// 通用「更多指标」详情（iOS）——对齐 Android `ExtraMetricDetailActivity`（197 行）。
///
/// 与 `MetricDetailView` 的分工（两者不是替代关系）：
/// - `MetricDetailView`：绑定 `MetricKey` 枚举的 10 种固定指标，含血压校准、AI 解读等增强能力；
/// - **本页**：接受**任意** `metric_type` 字符串（`met`/`blood_glucose`/`eda`/`body_fat`/
///   `body_water`/`muscle_mass`/`bone_mass`/`protein`/`respiratory_rate`/`sleep_apnea` 等），
///   只做趋势 + 统计 + 参考说明。Android 用这一页承接「更多指标」入口的任意类型。
///
/// 契约：`GET /api/v1/members/{id}/wearables/metrics?days=30&limit=500`
/// 字段：`items[].metric_type` / `value` / `value_text` / `start_at`
///
/// 与 Android 的行为对齐点：
///   ① 固定拉 30 天 / 500 条；
///   ② `value` 为 0 或缺失时**跳过该点**，但记下 `value_text` 作为兜底展示；
///   ③ 最新值 `%.1f <unit>`；无数据时显示 `value_text` 或 `--`；
///   ④ 统计行「记录数 N · 平均 · 最低 · 最高」；
///   ⑤ 走势图上限取 `max(1, max*1.15)`。
///
/// ⚠️ Windows 无 Xcode，本文件为**静态实现**，编译/真机验证须由 CI（macos-latest）完成。
struct ExtraMetricDetailView: View {
    @EnvironmentObject private var session: SessionStore

    /// 后端 `metric_type`，如 `met`、`body_fat`。
    let metricType: String
    /// 展示名（Android `EXTRA_LABEL`）；为空时用 metricType。
    var metricLabel: String = ""
    /// 单位（Android `EXTRA_UNIT`）。
    var metricUnit: String = ""

    @StateObject private var model = ExtraMetricModel()

    @State private var days = 30

    private var label: String {
        metricLabel.isEmpty ? metricType : metricLabel
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(
                        eyebrow: L10n.t("extraMetric.eyebrow", session.language),
                        title: label + L10n.t("extraMetric.titleSuffix", session.language),
                        subtitle: L10n.t("extraMetric.subtitle", session.language))

                    HeroCard {
                        VStack(alignment: .leading, spacing: 10) {
                            if model.loading && model.points.isEmpty {
                                LoadingBar()
                            } else {
                                HStack(alignment: .firstTextBaseline, spacing: 4) {
                                    Text(model.headline(unit: metricUnit))
                                        .font(.system(size: 30, weight: .bold))
                                        .foregroundStyle(Tokens.purpleDeep)
                                    Spacer()
                                }
                                // 空态时 updatedText 为空串，跳过渲染（避免与 EmptyState 重复）
                                if !model.updatedText(language: session.language).isEmpty {
                                    Text(model.updatedText(language: session.language))
                                        .font(.system(size: 12))
                                        .foregroundStyle(Tokens.sub)
                                }

                                rangePicker

                                if model.points.count >= 2 {
                                    // MetricLineChart 自带 160 高度，不要再套 frame。
                                    MetricLineChart(points: model.points)
                                } else if model.points.isEmpty {
                                    EmptyState(icon: "chart.line.uptrend.xyaxis",
                                               title: L10n.t("extraMetric.noData", session.language))
                                }

                                if !model.statsText(unit: metricUnit,
                                                    language: session.language).isEmpty {
                                    Text(model.statsText(unit: metricUnit,
                                                         language: session.language))
                                        .font(.system(size: 12))
                                        .foregroundStyle(Tokens.ink)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }

                            if let error = model.errorText {
                                Banner(text: error, tone: Tokens.hermes)
                            }

                            Text(L10n.t("extraMetric.note", session.language))
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    if !model.dimensionRows(unit: metricUnit, language: session.language).isEmpty {
                dimensionsCard
            }
            if days > 1 && !dailyAverages.isEmpty {
                dailyStrip
            }
            if let raw = model.latestValueText, !raw.isEmpty, model.points.isEmpty {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 6) {
                                SectionTitle(title: L10n.t("extraMetric.rawTitle", session.language))
                                Text(raw)
                                    .font(.system(size: 13))
                                    .foregroundStyle(Tokens.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .padding(Tokens.padding)
                .padding(.bottom, 28)
            }
            .refreshable { await model.load(session: session, metricType: metricType, days: days) }
        }
        .navigationTitle(label)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: days) { await model.load(session: session, metricType: metricType, days: days) }
    }

    private var rangePicker: some View {
    Picker("", selection: $days) {
        Text(L10n.t("extraMetric.rangeDay", session.language)).tag(1)
        Text(L10n.t("extraMetric.rangeWeek", session.language)).tag(7)
        Text(L10n.t("extraMetric.rangeMonth", session.language)).tag(30)
    }
    .pickerStyle(.segmented)
}

private var dailyAverages: [ExtraDailyAverage] {
    var buckets: [String: [Double]] = [:]
    for point in model.points {
        let day = String(point.label.prefix(10))
        buckets[day, default: []].append(point.value)
    }
    return buckets.keys.sorted().map { key in
        let list = buckets[key] ?? []
        let label = key.count >= 10 ? String(key.suffix(5)) : key
        return ExtraDailyAverage(day: label,
            avg: list.reduce(0, +) / Double(max(list.count, 1)), count: list.count)
    }
}

private var dailyStrip: some View {
    HeroCard {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: L10n.t("extraMetric.dayCompare", session.language))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(dailyAverages, id: \.day) { item in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.day)
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.sub)
                            Text(String(format: "%.1f %@", item.avg, metricUnit))
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(Tokens.ink)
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

private var dimensionsCard: some View {
    HeroCard {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(title: L10n.t("extraMetric.dimensions", session.language))
            ForEach(Array(model.dimensionRows(unit: metricUnit,
                language: session.language).enumerated()), id: \.offset) { _, row in
                HStack {
                    Text(row.0).font(.system(size: 12)).foregroundStyle(Tokens.sub)
                    Spacer()
                    Text(row.1).font(.system(size: 13, weight: .medium)).foregroundStyle(Tokens.ink)
                }
            }
        }
    }
}

}

private struct ExtraDailyAverage {
    let day: String
    let avg: Double
    let count: Int
}

// MARK: - 模型

@MainActor
final class ExtraMetricModel: ObservableObject {
    @Published var points: [MetricPoint] = []
    @Published var latestAt = ""
    @Published var latestValueText: String?
    @Published var loading = false
    @Published var errorText: String?

    private var baselineAverage = 0.0
    private var baselineCount = 0

    private var recordCount = 0
    private var average = 0.0
    private var minimum = 0.0
    private var maximum = 0.0

    /// 对齐 Android `load()` + `render()`：固定 30 天 / 500 条，按 metric_type 过滤。
    func load(session: SessionStore, metricType: String, days: Int) async {
        guard let memberId = session.memberId, !memberId.isEmpty else {
            errorText = L10n.t("extraMetric.noMember", session.language)
            return
        }
        loading = true
        errorText = nil
        baselineAverage = 0
        baselineCount = 0
        defer { loading = false }
        do {
            let items = try await session.api.wearableMetrics(
                memberId: memberId, days: days, limit: 500, metricType: metricType)
            render(items, metricType: metricType)
            if days == 30 {
                baselineAverage = average
                baselineCount = recordCount
            } else {
                let history = (try? await session.api.wearableMetrics(
                    memberId: memberId, days: 30, limit: 500, metricType: metricType)) ?? []
                var sum = 0.0
                var count = 0
                for item in history {
                    if (item.str("metric_type") ?? "") != metricType { continue }
                    if let value = item.num("value"), value != 0 {
                        sum += value
                        count += 1
                    }
                }
                baselineAverage = count > 0 ? sum / Double(count) : 0
                baselineCount = count
            }
        } catch {
            errorText = L10n.t("extraMetric.loadFailed", session.language)
                + "：" + APIClient.clean(error.localizedDescription)
        }
    }

    private func render(_ items: [[String: Any]], metricType: String) {
        var values: [Double] = []
        var labels: [String] = []
        var lastAt = ""
        var lastText: String?

        for item in items {
            let type = item.str("metric_type") ?? ""
            if type != metricType { continue }
            let value = item.num("value")
            // Android：NaN 或 0 视为无效点，但 value_text 留作兜底展示。
            if value == nil || value == 0 {
                if let text = item.str("value_text"), !text.isEmpty {
                    lastText = text
                }
                continue
            }
            values.append(value!)
            labels.append(Self.formatIso(item.str("start_at")))
            lastAt = item.str("start_at") ?? ""
        }

        latestValueText = lastText
        latestAt = lastAt

        guard !values.isEmpty else {
            points = []
            recordCount = 0
            errorText = nil
            return
        }

        recordCount = values.count
        average = values.reduce(0, +) / Double(values.count)
        minimum = values.min() ?? 0
        maximum = values.max() ?? 0
        points = zip(values, labels).map { MetricPoint(value: $0.0, label: $0.1) }
    }

    func dimensionRows(unit: String, language: String) -> [(String, String)] {
        guard recordCount > 0 else { return [] }
        var rows: [(String, String)] = [
            (L10n.t("extraMetric.latestValue", language), headline(unit: unit)),
            (L10n.t("extraMetric.avg", language), String(format: "%.1f %@", average, unit)),
            (L10n.t("extraMetric.min", language), String(format: "%.1f %@", minimum, unit)),
            (L10n.t("extraMetric.max", language), String(format: "%.1f %@", maximum, unit)),
            (L10n.t("extraMetric.count", language), "\(recordCount)")
        ]
        if baselineCount >= 3 {
            rows.append((L10n.t("extraMetric.baseline30d", language),
                String(format: "%.1f %@", baselineAverage, unit)))
        }
        return rows
    }

    func headline(unit: String) -> String {
        if let last = points.last {
            let text = last.value == last.value.rounded()
                ? String(Int(last.value))
                : String(format: "%.1f", last.value)
            return unit.isEmpty ? text : "\(text) \(unit)"
        }
        if let raw = latestValueText, !raw.isEmpty { return raw }
        return "--"
    }

    func updatedText(language: String) -> String {
        guard !latestAt.isEmpty else {
            // 2026-12-14 截图实测：这里原本返回「暂无该指标记录」，
            // 与下方 EmptyState 的标题完全重复，同一屏出现两遍。
            // 空态由 EmptyState 统一表达，此处返回空串，由调用方跳过渲染。
            return ""
        }
        return L10n.t("extraMetric.latestAt", language) + "：" + Self.formatIso(latestAt)
    }

    func statsText(unit: String, language: String) -> String {
        guard recordCount > 0 else { return "" }
        return String(format:
            "%@ %d · %@ %.1f%@ · %@ %.1f%@ · %@ %.1f%@",
            L10n.t("extraMetric.count", language), recordCount,
            L10n.t("extraMetric.avg", language), average, unit,
            L10n.t("extraMetric.min", language), minimum, unit,
            L10n.t("extraMetric.max", language), maximum, unit)
    }

    /// 对齐 Android `WearableFreshness.formatIso()` 的显示口径（截到分钟、`T`→空格）。
    static func formatIso(_ iso: String?) -> String {
        guard let iso, !iso.isEmpty, iso != "null" else { return "" }
        let text = iso.replacingOccurrences(of: "T", with: " ")
        return text.count > 16 ? String(text.prefix(16)) : text
    }
}
