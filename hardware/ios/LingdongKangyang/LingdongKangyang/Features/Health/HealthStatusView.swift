import SwiftUI
import Combine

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
        .onReceive(NotificationCenter.default.publisher(for: .aiSlotChanged)) { _ in
            Task { await load() }
        }
    }

    @MainActor
    private func load() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        do {
            let slot = AiSlot.current()
            if let cached = AiSlotCache.shared.get(kind: .healthOverview, memberId: memberId,
                                                    language: session.language, slot: slot) {
                overview = cached
                wearable = (try? await session.api.wearableSummary(memberId: memberId, days: 1)) ?? [:]
                errorText = nil
                return
            }
            let fetched = try await session.api.healthOverview(memberId: memberId)
            overview = fetched
            AiSlotCache.shared.save(fetched, kind: .healthOverview, memberId: memberId,
                                    language: session.language, slot: slot)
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
    /// AI 返回的完整字典（含 Android 的结构化区块）
    @State private var aiRaw: [String: Any] = [:]
    /// 2026-12-15：体质分析（对齐 Android `buildConstitution` / `computeConstitutionScores`）。
    /// Android 的 `HealthAnalysisActivity`（1841 行）有 8 大区块，iOS 原来只有 4 个，
    /// 缺「中医体质与五脏六腑」这一大块。
    @State private var constitution: [String: Any] = [:]
    @State private var constitutionLoaded = false
    /// 2026-12-15：每日健康数据（对齐 Android `buildDailyEvidence` 的 `/daily-reports`）。
    @State private var dailyReports: [[String: Any]] = []
    @State private var dailyLoading = false
    @State private var dailyLoaded = false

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
                    constitutionCard
                    regimenCard
                    dailyEvidenceCard
                    boundaryCard
                    tongueGuideCard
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
        .onReceive(NotificationCenter.default.publisher(for: .aiSlotChanged)) { _ in
            if !aiRaw.isEmpty { Task { await loadAi() } }
        }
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

    // MARK: 中医体质与五脏六腑（对齐 Android `buildConstitution`）

    /// 九种体质（与 Android `CONSTITUTIONS` 数组逐字一致）。
    private static let constitutions = [
        "平和质", "气虚质", "阳虚质", "阴虚质", "痰湿质",
        "湿热质", "血瘀质", "气郁质", "特禀质",
    ]

    /// 每种体质的养生建议（与 Android `adviceFor(index)` 逐条一致，index 从 1 开始）。
    private static let constitutionAdvice: [Int: String] = [
        1: "规律作息、少熬夜；八段锦/散步，山药小米粥。",
        2: "注意保暖、温水泡脚；少生冷，生姜红枣茶少量。",
        3: "少辛辣熬夜；银耳百合羹，避免大汗。",
        4: "控油盐糖、增加活动；薏米赤小豆，晚餐七分饱。",
        5: "少酒少辣、清淡饮食；规律运动，避免熬夜。",
        6: "温和有氧、避免久坐；黑木耳/山楂少量。",
        7: "规律运动与呼吸训练；玫瑰花茶，睡前减少屏幕。",
        8: "避开过敏原；新食物少量尝试，必要时遵医嘱备药。",
    ]

    /// 脏腑顺序（对齐 Android `organScores` 的 Map 顺序）。
    /// 2026-12-15（第 181 轮）：对齐 Android `ORGAN_LABELS`（6 项，含胆，顺序一致）
    private static let organs = ConstitutionBlend.organs

    private var constitutionCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "中医体质与五脏六腑")
                Text("九种体质倾向 + 脏腑功能状态参考，不构成诊断")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)

                if !constitutionLoaded {
                    LoadingBar()
                } else {
                    // 体质标签
                    let primary = constitution.str("primary") ?? ""
                    let secondary = constitution.str("secondary") ?? ""
                    // 2026-12-15（第 124 轮）：补体质类型描述句（Android 分析页原文）
                    let typeHint = constitutionTypeHint(primary)
                    if !typeHint.isEmpty {
                        Text(typeHint)
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !primary.isEmpty {
                        HStack(spacing: 6) {
                            Chip(text: "主要：" + primary, tint: Tokens.purple)
                            if !secondary.isEmpty {
                                Chip(text: "兼夹：" + secondary, tint: Tokens.muted)
                            }
                        }
                    } else {
                        Text("还没有体质评估记录，可去「体质测试」做一次。")
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.sub)
                    }

                    // 九种体质倾向条（对齐 Android `constitutionBars`）
                    let scores = constitutionScores
                    if !scores.isEmpty {
                        ForEach(Array(scores.enumerated()), id: \.offset) { _, item in
                            constitutionBar(name: item.0, value: item.1)
                        }
                    }

                    // 体质建议
                    if let idx = constitutionIndex, let adv = Self.constitutionAdvice[idx] {
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "leaf")
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.green)
                                .padding(.top, 2)
                            Text(adv)
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.top, 2)
                    }

                    // 脏腑状态（用进度条代替 Android 的雷达图，符合 iOS 布局惯例）
                    let organ = organScores
                    if !organ.isEmpty {
                        Text("脏腑功能参考")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Tokens.ink)
                            .padding(.top, 4)
                        ForEach(Array(organ.enumerated()), id: \.offset) { _, item in
                            constitutionBar(name: item.0, value: item.1, tint: Tokens.hermes)
                        }
                    }

                    // 去测体质入口（对齐 Android `constitutionButton`）
                    NavigationLink { ConstitutionTestView() } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "pencil.and.list.clipboard")
                            Text(constitution.str("primary") == nil
                                 ? "去测体质" : "重新测体质")
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.purpleDeep)
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(Tokens.lavender)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)

                    Text("脏腑分数由体质倾向与当前睡眠/心率/血氧/体温映射生成，"
                         + "仅作中医健康参考，不是脏器功能检测；有不适请就医。")
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .task { if !constitutionLoaded { await loadConstitution() } }
    }

    private func constitutionBar(name: String, value: Int,
                                 tint: Color = Tokens.purple) -> some View {
        HStack(spacing: 8) {
            Text(name)
                .font(.system(size: 11))
                .foregroundStyle(Tokens.sub)
                .frame(width: 52, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Tokens.border)
                    Capsule()
                        .fill(tint)
                        .frame(width: geo.size.width * CGFloat(min(max(value, 0), 100)) / 100)
                }
            }
            .frame(height: 6)
            Text("\(value)")
                .font(.system(size: 10))
                .foregroundStyle(Tokens.muted)
                .frame(width: 24, alignment: .trailing)
        }
    }

    private var constitutionScores: [(String, Int)] {
        var out: [(String, Int)] = []
        let raw = constitution.obj("scores")
        for (i, name) in Self.constitutions.enumerated() {
            guard let v = raw.integer("c\(i + 1)") ?? raw.integer(name) else { continue }
            out.append((name, v))
        }
        return out
    }

    private var constitutionIndex: Int? {
        guard let primary = constitution.str("primary"), !primary.isEmpty else { return nil }
        if let i = Self.constitutions.firstIndex(of: primary) {
            // adviceFor 的 index 从 1 开始，且 1 对应「气虚质」（0 是平和质无建议）
            return i == 0 ? nil : i
        }
        return nil
    }

    /// 脏腑分数：**本地计算优先**（对齐 Android `organScores`，基线 82、6 脏腑）。
    ///
    /// 2026-12-15（第 181 轮）：改前只读后端 `constitution.organs`，
    /// 而后端不提供该字段 → 脏腑区块永远不显示。
    /// 现在先用本地算法算，后端若真给了 `organs` 则以后端为准。
    private var organScores: [(String, Int)] {
        // 后端提供则优先（保持「后端为准」的既有语义）
        let remote = constitution.obj("organs")
        var out: [(String, Int)] = []
        for name in Self.organs {
            if let v = remote.integer(name) {
                out.append((name, v))
            }
        }
        if !out.isEmpty { return out }

        // 本地计算
        //
        // 2026-12-15（第 187 轮）修：与 loadConstitution 同一个错 ——
        // 改前读 `overview.num("sleep_hours"/"heart_rate"/"spo2"/"temperature")`，
        // 但后端 /health-overview **不返回**这些键 → 恒 nil，脏腑分恒 82。
        // 改从 `wearable.types.*` 取（键名与后端 METRIC_TYPES 一致：
        // sleep / heart_rate / spo2 / temperature / steps）。
        let archive = constitution.str("primary") ?? overview.str("constitution") ?? ""
        let conditions = (stringList(overview["conditions"])
            + stringList(overview["past_history"])).joined(separator: " ")
        let types = wearable.obj("types")
        let values = ConstitutionBlend.organScores(
            archiveText: archive,
            conditionsText: conditions,
            sleepHours: types.obj("sleep").wearableLatestValue,
            heartRate: types.obj("heart_rate").wearableLatestValue,
            spo2: types.obj("spo2").wearableLatestValue,
            temperature: types.obj("temperature").wearableLatestValue)
        return zip(Self.organs, values).map { ($0, $1) }
    }

    @MainActor
    private func loadConstitution() async {
        guard let memberId = session.memberId, !memberId.isEmpty else {
            constitutionLoaded = true
            return
        }

        // 2026-12-15（第 176 轮）：修 P1 —— 原先读 `constitution` 字典，
        // 但后端 `health-overview` 里它是 **bool**、`/tongue/history` 里根本没有，
        // 于是整块永远空态。改为**本地算分**（对齐 Android 四路加权）。

        // ① 舌象分：取最近一条舌象记录，拼成与 Android 同序的文本
        var tongueText = ""
        var latestTongue: [String: Any] = [:]
        if let data = try? await APIClient.payload(
            "/api/v1/tongue/history?page=1&page_size=20&member_id=\(memberId)",
            token: session.token, language: session.language) {
            let items = APIClient.dict(data).listOfDicts("items")
            if let first = items.first {
                latestTongue = first
                let hints = (first["syndrome_hints"] as? [String]) ?? []
                tongueText = [
                    first.str("tongue_color") ?? "",
                    first.str("tongue_shape") ?? "",
                    first.str("coating_color") ?? "",
                    first.str("coating_texture") ?? "",
                    hints.joined(separator: " "),
                    first.str("analysis") ?? "",
                    first.str("analysis_summary") ?? "",
                    first.str("model_summary") ?? "",
                ].joined(separator: " ")
            }
        }

        // ② 量表分：ConstitutionTestView 写入的 9 项
        var scaleScores: [Int]? = nil
        if let stored = UserDefaults.standard.array(forKey: "constitution_scores") as? [Int],
           stored.count == ConstitutionBlend.typeCount {
            scaleScores = stored
        }

        // ③ 数据分：档案文本 + 穿戴
        //
        // 2026-12-15（第 185 轮）修：改前读 `overview.num("sleep_hours")` 等 6 个键，
        // 但后端 /health-overview **不返回**它们（只有 dimensions 列表与 height_weight:bool）
        // → 穿戴输入恒 nil。改从 `wearableSummary.types.*` 取（现成 wearableLatestValue）。
        // 注意：`wearable` 在本 struct 是**普通属性**（@State 在 HealthStatusLoaderView 里），
        // 这里不能赋值；用局部变量承接（缺就自己拉一次）。
        var localWearable = wearable
        if localWearable.isEmpty {
            localWearable = (try? await session.api.wearableSummary(memberId: memberId, days: 1)) ?? [:]
        }
        var input = ConstitutionBlend.DataInput()
        input.archiveText = constitution.str("primary") ?? overview.str("constitution") ?? ""
        input.conditionsText = stringList(overview["conditions"]).joined(separator: " ")
            + " " + stringList(overview["past_history"]).joined(separator: " ")
        let types = localWearable.obj("types")
        input.sleepHours = types.obj("sleep").wearableLatestValue
        input.heartRate = types.obj("heart_rate").wearableLatestValue
        input.spo2 = types.obj("spo2").wearableLatestValue
        input.temperature = types.obj("temperature").wearableLatestValue
        if let steps = types.obj("steps").wearableLatestValue {
            input.steps = Int(steps)
        }
        // BMI：后端 overview 只给 height_weight:bool，不含数值。
        // 2026-12-15（第 187 轮）：改从 dossier 的 basic_info 取身高体重自算
        // （与 Android `HealthContext.bmi` 同口径），否则 dataScores 的
        // 「BMI≥24 → 痰湿 +8、≥28 → 再 +6」这 14 分永远不生效。
        input.bmi = await basicInfoBMI(memberId: memberId)
        let dataScores = ConstitutionBlend.dataScores(input)

        // ④ 每日上报：用真实的 daily-reports 列表拼文本（对齐 Android `dailyText()`）
        if dailyReports.isEmpty {
            if let data = try? await APIClient.payload(
                "/api/v1/records/members/\(memberId)/daily-reports?limit=7",
                token: session.token, language: session.language) {
                let dict = APIClient.dict(data)
                var items = dict.listOfDicts("items")
                if items.isEmpty { items = dict.listOfDicts("reports") }
                dailyReports = items
            }
        }
        let dailyText = Self.dailyReportText(dailyReports)
        let hasDaily = !dailyReports.isEmpty
        let daily = ConstitutionBlend.dailyScores(from: dailyText)

        // ⑤ 加权混合
        let tongue = ConstitutionBlend.tongueScores(from: tongueText)
        let blended = ConstitutionBlend.blend(tongue: tongue, data: dataScores,
                                              scale: scaleScores, daily: daily,
                                              hasDaily: hasDaily)

        // ⑥ 写回 `constitution` 字典，下游渲染代码不用改
        var c: [String: Any] = [:]
        if !latestTongue.isEmpty { c["latest_tongue"] = latestTongue }
        if let scaleScores {
            // 有量表分也记下，便于排查
            c["scale_scores"] = scaleScores
        }
        var scoresDict: [String: Any] = [:]
        for (i, value) in blended.enumerated() {
            scoresDict["c\(i + 1)"] = value
        }
        c["scores"] = scoresDict
        let pick = ConstitutionBlend.primaryAndSecondary(blended)
        c["primary"] = ConstitutionBlend.types[pick.primary] + "质"
        if !pick.secondary.isEmpty {
            c["secondary"] = pick.secondary
                .map { ConstitutionBlend.types[$0] + "质" }
                .joined(separator: "、")
        }
        // 保留后端可能已有的 organs（若有）
        if let organs = (overview["constitution"] as? [String: Any])?["organs"] {
            c["organs"] = organs
        }
        // 只有真的算出了东西（至少一项 > 0）才覆盖，避免把后端真数据冲掉
        if blended.contains(where: { $0 > 0 }) {
            constitution = c
        }
        constitutionLoaded = true
    }

    /// 由档案 basic_info 的身高体重算 BMI（取不到返回 nil）。
    @MainActor
    private func basicInfoBMI(memberId: String) async -> Double? {
        guard let dossier = try? await session.api.dossier(memberId: memberId) else { return nil }
        let basic = dossier.obj("basic_info")
        guard let height = basic.num("height_cm"), height > 50,
              let weight = basic.num("weight_kg"), weight > 10 else { return nil }
        let meters = height / 100
        return weight / (meters * meters)
    }

    /// 把 7 天每日上报拼成一段文本（对齐 Android `dailyText()` 的取字段范围）。
    ///
    /// 覆盖：症状名、备注、三餐、情绪、睡眠感受、活动。这样症状关键词才能命中。
    private static func dailyReportText(_ reports: [[String: Any]]) -> String {
        var parts: [String] = []
        for report in reports {
            // 症状名（后端 symptoms 为 [{name, severity}]）
            for symptom in report.listOfDicts("symptoms") {
                if let name = symptom.str("name"), !name.isEmpty { parts.append(name) }
            }
            // 三个字符串字段
            for key in ["sleep_feel", "mood", "notes"] {
                if let text = report.str(key), !text.isEmpty { parts.append(text) }
            }
            // wellness 为**字符串数组**（Android `dailyText` 第 371-376 行）
            if let wellness = report["wellness"] as? [Any] {
                for item in wellness {
                    if let text = item as? String, !text.isEmpty { parts.append(text) }
                }
            }
            // meals 为字典（跳过 "tags"，与 Android 第 382 行一致）
            let meals = report.obj("meals")
            for (key, value) in meals where key != "tags" {
                if let text = value as? String, !text.isEmpty { parts.append(text) }
            }
        }
        return parts.joined(separator: " ")
    }

    // MARK: 个性化养生方案（对齐 Android `buildRegimen` / `renderRegimen`）

    /// 由档案推导的养生方案（纯本地计算，与 Android `PersonalCarePlan` 同源）。
    private var carePlan: PersonalCarePlan {
        var ctx = PersonalCarePlan.Context()
        if let age = overview.integer("age") { ctx.age = age }
        if let bmi = overview.num("bmi") { ctx.bmi = bmi }
        ctx.constitution = constitution.str("primary") ?? overview.str("constitution") ?? ""
        ctx.conditions = stringList(overview["conditions"])
            + stringList(overview["past_history"])
        ctx.allergies = stringList(overview["allergies"])
        ctx.tags = stringList(overview["tags"])
        return PersonalCarePlan.build(ctx)
    }

    private func stringList(_ value: Any?) -> [String] {
        if let list = value as? [Any] {
            return list.compactMap { APIClient.string($0) }.filter { !$0.isEmpty }
        }
        if let text = value as? String, !text.isEmpty {
            return text.split(separator: "\n").map(String.init).filter { !$0.isEmpty }
        }
        return []
    }

    private var regimenCard: some View {
        let plan = carePlan
        return HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "个性化养生方案")
                Text("推拿 / 运动 / 膳食 / 食疗，按体质与慢病档案生成")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)

                // 依据（对齐 Android `regimenBasis`）
                ForEach(Array(plan.basisLines.enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }

                // 七类区块（对齐 Android `addRegimenBlock`，每块最多 4 条）
                regimenBlock("舌象调养", tongueSuggestions)
                regimenBlock("推拿按摩", tuinaLines)
                regimenBlock("运动建议", plan.activityLines)
                regimenBlock("膳食调养", plan.mealLines)
                regimenBlock("少碰", plan.avoidLines)
                regimenBlock("针对你的慢病", conditionCareLines(plan: plan))
                regimenBlock("中药食疗", foodTherapyLines)

                Text(plan.disclaimer)
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)

                // 两个入口（对齐 Android 的「查看今日方案」「记录三餐」）
                HStack(spacing: 8) {
                    NavigationLink { DailyGuidanceView() } label: {
                        Text("查看今日方案")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(Tokens.purple)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    NavigationLink { DailyReportView() } label: {
                        Text("记录三餐")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Tokens.purpleDeep)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(Tokens.lavender)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 4)
            }
        }
    }

    /// 单个养生区块（对齐 Android `addRegimenBlock`：标题 + 最多 4 条，空则整块不显示）。
    @ViewBuilder
    private func regimenBlock(_ title: String, _ lines: [String]) -> some View {
        let shown = lines.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.prefix(4)
        if !shown.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Tokens.purpleDeep)
                    .padding(.top, 4)
                ForEach(Array(shown.enumerated()), id: \.offset) { _, line in
                    Text("· " + line.trimmingCharacters(in: .whitespaces))
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// 舌象调养（优先用体检/舌象历史里的建议）。
    private var tongueSuggestions: [String] {
        var out: [String] = []
        if let list = constitution["suggestions"] as? [Any] {
            out = list.compactMap { APIClient.string($0) }
        }
        if out.isEmpty, let text = constitution.str("suggestions") {
            out = text.split(separator: "\n").map(String.init)
        }
        return out
    }


    /// 体质类型描述句（Android `HealthAnalysisActivity` 的体质描述原文）。
    ///
    /// 2026-12-15（第 124 轮）：iOS 只有问卷题，分析页缺类型描述。
    private func constitutionTypeHint(_ primary: String) -> String {
        if primary.contains("阳虚") { return "怕冷、手脚凉、精神不振，喜热饮。" }
        if primary.contains("气虚") { return "易疲乏、气短、说话没劲，活动后恢复慢。" }
        if primary.contains("痰湿") { return "身体沉重、腹部松软、易困倦，舌苔偏腻。" }
        if primary.contains("阴虚") { return "手足心热、口干、睡不安稳，喜冷饮。" }
        if primary.contains("湿热") { return "面垢油光、口苦口干、大便黏滞。" }
        if primary.contains("血瘀") { return "面色偏暗、口唇色暗、易有瘀斑。" }
        if primary.contains("气郁") { return "情绪低落、胸胁胀满、喜叹气。" }
        if primary.contains("特禀") { return "易过敏、打喷嚏、皮肤易起疹。" }
        if primary.contains("平和") { return "阴阳气血调和，体态适中，面色红润。" }
        return ""
    }

    /// 舌象引导（Android 原文，未识别成功时提示重拍）。
    @ViewBuilder
    private var tongueGuideCard: some View {
        if tongueSuggestions.isEmpty {
            HeroCard {
                VStack(alignment: .leading, spacing: 4) {
                    Text("最近一次舌象未识别成功。请到「我的 → 舌象观察」重拍，返回本页后自动更新；")
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("返回本页后自动更新。舌象识别成功前不生成体质结论。")
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// 推拿按摩（对齐 Android `tuinaLines(constitution)`）。
    private var tuinaLines: [String] {
        let c = constitution.str("primary") ?? ""
        var out: [String] = []
        if c.contains("气虚") || c.contains("阳虚") {
            out.append("按揉足三里、气海各 1 分钟，每日 1–2 次；以温热感为度。")
        }
        if c.contains("痰湿") || c.contains("湿热") {
            out.append("顺时针摩腹 3–5 分钟，按揉丰隆、阴陵泉各 1 分钟。")
        }
        if c.contains("血瘀") {
            out.append("轻揉血海、三阴交各 1 分钟；避免用力过猛。")
        }
        if c.contains("气郁") {
            out.append("按揉太冲、期门各 1 分钟，配合深呼吸放松。")
        }
        if out.isEmpty {
            out.append("按揉足三里 1 分钟 + 摩腹 3 分钟，每日 1 次，力度以舒适为度。")
        }
        return out
    }

    /// 针对慢病（对齐 Android `conditionCareLines()`）。
    ///
    /// 2026-12-15（第 124 轮）：原实现只有一句通用模板，
    /// 而 Android 按**具体病种**给不同建议（高血压/冠心病/肝脏/甲减/胃肠/高血脂）。
    private func conditionCareLines(plan: PersonalCarePlan) -> [String] {
        var out: [String] = []
        let conds = stringList(overview["conditions"])
        for c in conds.prefix(4) {
            out.append(chronicAdvice(c))
        }
        if out.isEmpty {
            out.append("暂无慢病记录；保持规律作息与每周 150 分钟中等强度活动。")
        }
        return out
    }

    /// 按病种返回具体注意事项（Android `conditionCareLines` 原文）。
    private func chronicAdvice(_ raw: String) -> String {
        let c = raw
        if c.contains("高血压") {
            return "高血压：少盐、每日固定时间测血压；避免清晨剧烈运动和憋气。"
        }
        if c.contains("冠心") || c.contains("心梗") || c.contains("心绞痛") {
            return "冠心病：运动以不胸闷气短为度；胸痛/胸闷立即停下就医。"
        }
        if c.contains("肝") {
            return "肝脏：严格戒酒、不熬夜；疲劳加重或转氨酶异常时复查。"
        }
        if c.contains("甲减") || c.contains("甲状腺") {
            return "甲减：按医嘱复查甲功；持续乏力、怕冷或体重增加时提前复诊。"
        }
        if c.contains("胃肠") || c.contains("胃") || c.contains("肠") {
            return "胃肠：三餐定时、少辛辣浓茶；夜间腹痛或黑便及时就医。"
        }
        if c.contains("血脂") || c.contains("高脂") {
            return "高血脂：少油炸和动物内脏；每周累计 150 分钟中等强度活动。"
        }
        if c.contains("糖尿病") || c.contains("血糖") {
            return "糖尿病：规律监测血糖、控制精制糖；足部护理并定期查眼底。"
        }
        // 未知病种：保留通用模板
        return raw + "：按医嘱规律用药与复查，日常以清淡饮食、规律作息为主。"
    }

    /// 中药食疗（对齐 Android `foodTherapyLines(constitution)`）。
    private var foodTherapyLines: [String] {
        let c = constitution.str("primary") ?? ""
        if c.contains("气虚") {
            return ["山药小米粥、黄芪炖鸡（少量），每周 2–3 次。"]
        }
        if c.contains("阳虚") {
            return ["生姜红枣茶少量、羊肉萝卜汤（少量），注意保暖。"]
        }
        if c.contains("阴虚") {
            return ["银耳百合羹、桑葚少量，避免辛辣与熬夜。"]
        }
        if c.contains("痰湿") {
            return ["薏米赤小豆粥、冬瓜汤，晚餐七分饱。"]
        }
        if c.contains("湿热") {
            return ["绿豆汤少量、苦瓜、冬瓜，少酒少辣。"]
        }
        if c.contains("血瘀") {
            return ["黑木耳、山楂少量，温和有氧配合。"]
        }
        if c.contains("气郁") {
            return ["玫瑰花茶、佛手柑少量，配合呼吸训练。"]
        }
        if c.contains("特禀") {
            return ["新食物少量尝试，记录反应；避开已知过敏原。"]
        }
        return ["均衡饮食即可：粗细搭配、少油少盐、每日蔬果 500g 左右。"]
    }

    // MARK: 每日健康数据（体质佐证）—— 对齐 Android `buildDailyEvidence`

    private var dailyEvidenceCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "每日健康数据（体质佐证）")
                Text("最近 7 天上报的症状 / 睡眠感受 / 情绪 / 饮食")
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.muted)
                    .fixedSize(horizontal: false, vertical: true)

                if dailyLoading {
                    LoadingBar()
                } else if dailyReports.isEmpty {
                    Text("最近 7 天暂无每日上报。每天记录症状、睡眠感受和情绪，"
                         + "体质判断会更贴近你当前状态。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                    NavigationLink { DailyReportView() } label: {
                        Text("去上报今天的情况")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Tokens.purpleDeep)
                            .padding(.horizontal, 12)
                            .frame(height: 34)
                            .background(Tokens.lavender)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                } else {
                    // 最近一次上报摘要（对齐 Android 的「最近上报：… · 症状：…」）
                    let latest = dailyReports[0]
                    Text(dailySummaryLine(latest))
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    // 最近 7 天列表（Android 只显示最新一条摘要，这里补充日期列表）
                    ForEach(Array(dailyReports.prefix(7).enumerated()), id: \.offset) { _, item in
                        HStack(spacing: 6) {
                            Circle().fill(Tokens.purple).frame(width: 4, height: 4)
                            Text(dailyDate(item))
                                .font(.system(size: 10))
                                .foregroundStyle(Tokens.sub)
                            if !dailySymptoms(item).isEmpty {
                                Text("· " + dailySymptoms(item))
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.muted)
                                    .lineLimit(1)
                            }
                            Spacer()
                        }
                    }
                }
            }
        }
        .task { if !dailyLoaded { await loadDailyReports() } }
    }

    /// 「最近上报：日期 · 症状：… · 睡眠：… · 情绪：… · 备注：…」（对齐 Android `renderDailyEvidence`）
    private func dailySummaryLine(_ report: [String: Any]) -> String {
        var parts: [String] = []
        let date = dailyDate(report)
        parts.append("最近上报：" + (date.isEmpty ? "最近一次" : date))
        let symptoms = dailySymptoms(report)
        if !symptoms.isEmpty { parts.append("症状：" + brief(symptoms, 60)) }
        if let sleep = report.str("sleep_feel"), !sleep.isEmpty {
            parts.append("睡眠：" + brief(sleep, 40))
        }
        if let mood = report.str("mood"), !mood.isEmpty {
            parts.append("情绪：" + brief(mood, 30))
        }
        if let notes = report.str("notes"), !notes.isEmpty {
            parts.append("备注：" + brief(notes, 50))
        }
        return parts.joined(separator: " · ")
    }

    private func dailyDate(_ report: [String: Any]) -> String {
        report.str("report_date") ?? report.str("date") ?? ""
    }

    /// 症状名拼接（对齐 Android `symptomText`：兼容字符串数组与 `{name:...}` 对象数组）
    private func dailySymptoms(_ report: [String: Any]) -> String {
        guard let list = report["symptoms"] as? [Any] else { return "" }
        var names: [String] = []
        for item in list {
            if let text = APIClient.string(item), !text.isEmpty {
                names.append(text)
            } else if let dict = item as? [String: Any],
                      let name = dict.str("name"), !name.isEmpty {
                names.append(name)
            }
        }
        return names.joined(separator: "、")
    }

    private func brief(_ text: String, _ limit: Int) -> String {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.count > limit ? String(t.prefix(limit)) + "…" : t
    }

    @MainActor
    private func loadDailyReports() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        dailyLoading = true
        defer {
            dailyLoading = false
            dailyLoaded = true
        }
        if let data = try? await APIClient.payload(
            "/api/v1/records/members/\(memberId)/daily-reports?limit=7",
            token: session.token, language: session.language) {
            let dict = APIClient.dict(data)
            var items = dict.listOfDicts("items")
            if items.isEmpty { items = dict.listOfDicts("reports") }
            dailyReports = items
        }
    }

    /// AI 深度解析（对齐 Android：5 个结构化区块 + 解析模型 + 生成时间）。
    private var aiCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "AI 深度解析")

                if aiLoading {
                    Text("正在计算…")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                    LoadingBar()
                } else if !aiRaw.isEmpty {
                    aiBlock("总体评价", aiRaw.str("overall") ?? "")
                    aiBlock("身体状态", aiRaw.str("body_quality") ?? "")
                    aiBlock("目前情况", aiRaw.str("situation") ?? "")
                    aiListBlock("关键发现", aiRaw.listOfDicts("key_findings"))
                    aiListBlock("行动建议", aiRaw.listOfDicts("suggestions"))

                    if !aiText.isEmpty {
                        Text(aiText)
                            .font(.system(size: 13))
                            .foregroundStyle(Tokens.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    // 解析模型 + 生成时间
                    let model = aiRaw.str("model") ?? ""
                    if !model.isEmpty {
                        Text("解析模型：" + model
                             + (aiRaw.flag("fallback") ? "（规则兜底）" : ""))
                            .font(.system(size: 9))
                            .foregroundStyle(Tokens.muted)
                    }
                    let gen = aiRaw.str("generated_at") ?? ""
                    Text(gen.isEmpty ? "基于当前档案生成" : "生成于 " + String(gen.prefix(16)))
                        .font(.system(size: 9))
                        .foregroundStyle(Tokens.muted)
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

    /// 单个文字区块（空内容不渲染）。
    @ViewBuilder
    private func aiBlock(_ title: String, _ body: String) -> some View {
        if !body.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tokens.purpleDeep)
                Text(body)
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// 列表区块（兼容字符串数组与对象数组）。
    @ViewBuilder
    private func aiListBlock(_ title: String, _ items: [[String: Any]]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tokens.purpleDeep)
                ForEach(Array(items.prefix(8).enumerated()), id: \.offset) { _, it in
                    Text("· " + (it.str("text") ?? it.str("title")
                                 ?? it.str("content") ?? it.str("label") ?? ""))
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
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
            let slot = AiSlot.current()
            let data: [String: Any]
            if let cached = AiSlotCache.shared.get(kind: .healthOverviewAi, memberId: memberId,
                                                    language: session.language, slot: slot) {
                data = cached
            } else {
                let fetched = try await session.api.healthOverviewAi(memberId: memberId, refresh: true)
                AiSlotCache.shared.save(fetched, kind: .healthOverviewAi, memberId: memberId,
                                        language: session.language, slot: slot)
                data = fetched
            }
            aiRaw = data
            aiText = data.str("summary") ?? data.str("text") ?? data.str("content") ?? ""
            let hasBlocks = !(data.str("overall") ?? "").isEmpty
                || !(data.str("body_quality") ?? "").isEmpty
                || !(data.str("situation") ?? "").isEmpty
                || !data.listOfDicts("key_findings").isEmpty
                || !data.listOfDicts("suggestions").isEmpty
            if aiText.isEmpty && !hasBlocks { aiError = "暂无 AI 解析内容" }
        } catch {
            aiError = error.localizedDescription
        }
    }

    /// 合规边界与舌象引导（对齐 Android `HealthAnalysisActivity` 的免责与舌象提示）。
    ///
    /// 2026-12-15（第 122 轮）：这些原文 Android 有、iOS 缺。
    @ViewBuilder
    private var boundaryCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 6) {
                Text("说明与边界")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tokens.purpleDeep)
                Text("本段由 AI 或本地规则生成，仅作康养参考，不构成诊断；急症请就医。")
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Text("不构成诊断或处方；具体用药与治疗请遵医嘱，急症请拨打 120。")
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Text("食疗为日常饮食参考，不替代药物；孕产期、慢病用药或过敏体质请先咨询医生。")
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Text("体质分析需要舌象依据：请先到「我的 → 舌象观察」完成拍摄/上传，返回本页后自动更新。")
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.muted)
                    .fixedSize(horizontal: false, vertical: true)
                if !overview.isEmpty && (overview.integer("score") ?? 0) == 0 {
                    Text("未登录或未选择成员，无法生成健康分析")
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.hermes)
                }
                if aiError != nil || !wearable.isEmpty {
                    Text("穿戴数据读取失败，请稍后重试；已同步的数据仍会显示。")
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

}
