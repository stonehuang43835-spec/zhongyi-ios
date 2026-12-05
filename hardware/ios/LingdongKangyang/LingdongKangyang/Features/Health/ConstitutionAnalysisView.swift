import SwiftUI

/// iOS 体质分析页：对齐 Android/Harmony 的「健康数据 → 体质分析」。
/// 当前 Windows 环境无 Xcode，本文件未编译验证。
struct ConstitutionAnalysisView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var overview: [String: Any] = [:]
    @State private var tongue: [[String: Any]] = []
    @State private var ai: [String: Any] = [:]
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if loading && overview.isEmpty {
                        HeroCard { LoadingBar() }
                    }
                    if let errorText { Banner(text: errorText) }
                    scoreCard
                    if !radarValues.isEmpty {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 8) {
                                SectionTitle(title: "六维健康雷达")
                                Text("根据档案、检查与穿戴数据计算，缺失维度按 0 计")
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.sub)
                                ConstitutionRadarView(values: radarValues, labels: radarLabels)
                                    .frame(height: 220)
                            }
                        }
                    }
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionTitle(title: "五脏六腑")
                            Text("脏腑分数由体质倾向与当前状态映射，仅作中医健康参考")
                                .font(.system(size: 10))
                                .foregroundStyle(Tokens.sub)
                            ConstitutionRadarView(
                                values: organValues,
                                labels: ["肝", "心", "脾", "肺", "肾", "胆"],
                                tint: Tokens.hermes
                            )
                            .frame(height: 220)
                        }
                    }
                    tongueCard
                    aiCard
                    Button {
                        Task { await load(force: true) }
                    } label: {
                        Text("刷新体质分析")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Tokens.purple)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Tokens.purpleSoft)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    Text("体质与脏腑为中医健康参考，不构成诊断；如有不适请就医。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("体质分析")
        .navigationBarTitleDisplayMode(.inline)
        .task { if overview.isEmpty { await load(force: false) } }
    }

    private var scoreCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("综合健康评分")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                    Text(overview.str("score_label") ?? "暂无评分")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.purple)
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(overview.str("score") ?? "--")
                        .font(.system(size: 38, weight: .bold))
                        .foregroundStyle(Tokens.hermes)
                    Text("分").font(.system(size: 12)).foregroundStyle(Tokens.sub)
                }
                if let summary = overview.str("summary"), !summary.isEmpty {
                    Text(summary)
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("评分按最近健康记录与风险等级计算，不替代医生判断")
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.sub)
            }
        }
    }

    private var radarValues: [CGFloat] {
        let dims = overview.listOfDicts("dimensions")
        return (0..<6).map { index in
            guard index < dims.count, let score = dims[index].num("score") else { return 0 }
            return CGFloat(max(0, min(100, score)))
        }
    }

    private var radarLabels: [String] {
        let dims = overview.listOfDicts("dimensions")
        return (0..<6).map { index in
            index < dims.count ? (dims[index].str("label") ?? "") : ""
        }
    }

    private var organValues: [CGFloat] {
        var scores: [CGFloat] = [82, 82, 82, 82, 82, 82] // 肝 心 脾 肺 肾 胆
        let text = (overview.str("summary") ?? "") + " "
            + (tongue.first?.str("analysis_summary") ?? "")
        if text.contains("脾") || text.contains("湿") || text.contains("痰") {
            scores[2] -= 12; scores[5] -= 4
        }
        if text.contains("肝") || text.contains("郁") || text.contains("气滞") {
            scores[0] -= 12; scores[5] -= 6
        }
        if text.contains("肾") || text.contains("阳虚") || text.contains("阴虚") { scores[4] -= 12 }
        if text.contains("心") || text.contains("血虚") || text.contains("失眠") { scores[1] -= 10 }
        if text.contains("肺") || text.contains("气短") || text.contains("咳") { scores[3] -= 10 }
        if text.contains("热") {
            scores[0] -= 4; scores[5] -= 6
        }
        if text.contains("血瘀") {
            scores[0] -= 6; scores[1] -= 4
        }
        return scores.map { max(40, min(95, $0)) }
    }

    private var tongueCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "舌象与体质")
                if tongue.isEmpty {
                    Text("还没有舌象记录。拍一张舌象，体质分析会更准确。")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                } else {
                    let latest = tongue[0]
                    Text(latest.str("analysis_summary") ?? latest.str("model_summary") ?? "最近一次舌象已记录")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("舌色 \(latest.str("tongue_color") ?? "--") · 苔色 \(latest.str("coating_color") ?? "--")")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
            }
        }
    }

    private var aiCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "AI 参考")
                let text = ai.str("overall") ?? overview.str("summary") ?? ""
                Text(text.isEmpty ? "暂无 AI 参考" : text)
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @MainActor
    private func load(force: Bool) async {
        guard let memberId = session.memberId, !memberId.isEmpty else {
            errorText = "未登录或未选择成员"
            return
        }
        loading = true
        errorText = nil
        defer { loading = false }
        do {
            async let overviewTask = session.api.healthOverview(memberId: memberId, refresh: force)
            async let tongueTask = session.api.tongueHistory()
            async let aiTask = session.api.healthOverviewAi(memberId: memberId)
            overview = try await overviewTask
            let tonguePayload = try await tongueTask
            tongue = tonguePayload.listOfDicts("items")
            ai = (try? await aiTask) ?? [:]
        } catch {
            errorText = error.localizedDescription
        }
    }
}

/// 六维雷达（SwiftUI 版本）；未编译验证。
struct ConstitutionRadarView: View {
    let values: [CGFloat]
    let labels: [String]
    var tint: Color = Tokens.purple

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let radius = side * 0.34
            ZStack {
                ForEach(0..<4, id: \.self) { ring in
                    polygon(center: center, radius: radius * CGFloat(ring + 1) / 4)
                        .stroke(Tokens.border, lineWidth: 1)
                }
                ForEach(0..<6, id: \.self) { index in
                    Path { path in
                        path.move(to: center)
                        path.addLine(to: point(index: index, center: center, radius: radius))
                    }
                    .stroke(Tokens.border, lineWidth: 1)
                }
                dataPolygon(center: center, radius: radius)
                    .fill(tint.opacity(0.2))
                dataPolygon(center: center, radius: radius)
                    .stroke(tint, lineWidth: 2)
                ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                    Text(label)
                        .font(.system(size: 10))
                        .foregroundStyle(tint)
                        .position(point(index: index, center: center, radius: radius + 18))
                }
            }
        }
    }

    private func point(index: Int, center: CGPoint, radius: CGFloat) -> CGPoint {
        let angle = -CGFloat.pi / 2 + CGFloat(index) * 2 * CGFloat.pi / 6
        return CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
    }

    private func polygon(center: CGPoint, radius: CGFloat) -> Path {
        Path { path in
            for index in 0..<6 {
                let p = point(index: index, center: center, radius: radius)
                if index == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            path.closeSubpath()
        }
    }

    private func dataPolygon(center: CGPoint, radius: CGFloat) -> Path {
        Path { path in
            for index in 0..<6 {
                let value = index < values.count ? max(0, min(100, values[index])) : 0
                let p = point(index: index, center: center, radius: radius * value / 100)
                if index == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            path.closeSubpath()
        }
    }
}
