import SwiftUI

/// iOS「我的慢病策略」：与 Android/Harmony 共用 strategy_matrix_v1.json。
/// Windows 无 Xcode，本文件未编译验证。
struct DiseaseStrategyView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var diseases: [StrategyDisease] = []
    @State private var redFlags: [StrategyRedFlag] = []
    @State private var matched: [StrategyDisease] = []
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    header
                    if loading && diseases.isEmpty {
                        HeroCard { LoadingBar() }
                    }
                    if let errorText { Banner(text: errorText) }
                    if matched.isEmpty && !loading {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("档案里还没有匹配到明确的慢病诊断")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(Tokens.ink)
                                Text("完善档案中的既往史/慢病标签后，这里会自动显示对应疾病卡；也可以先看下面的通用红旗自查。")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.sub)
                            }
                        }
                    }
                    ForEach(Array(matched.enumerated()), id: \.offset) { _, card in
                        diseaseCard(card)
                    }
                    HeroCard {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("通用红旗 · 立即就医/拨打 120")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Tokens.hermes)
                            ForEach(Array(redFlags.enumerated()), id: \.offset) { _, flag in
                                Text("· \(flag.signal) → \(flag.possible)｜\(flag.action)（\(flag.window)）")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    Text("以上为康养信息与风险提示，不构成诊断或处方；用药与治疗以医生意见为准。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("我的慢病策略")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("MY DISEASE STRATEGY")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(Tokens.purple)
            Text("我的慢病策略")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Tokens.ink)
            Text("按《慢病与大病全域康养策略矩阵 V1.0》匹配档案：关键指标、复查节奏、恶化信号与沟通边界。")
                .font(.system(size: 12))
                .foregroundStyle(Tokens.sub)
        }
    }

    private func diseaseCard(_ card: StrategyDisease) -> some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 4) {
                Text(card.system).font(.system(size: 10)).foregroundStyle(Tokens.purple)
                Text(card.disease).font(.system(size: 16, weight: .semibold)).foregroundStyle(Tokens.ink)
                Text("关键指标：\(card.indicators)").font(.system(size: 12)).foregroundStyle(Tokens.ink)
                Text("复查/自测：\(card.frequency)").font(.system(size: 12)).foregroundStyle(Tokens.ink)
                Text("恶化信号：\(card.warningSigns)").font(.system(size: 12)).foregroundStyle(Tokens.hermes)
                Text("沟通边界：\(card.empathyForbidden)").font(.system(size: 11)).foregroundStyle(Tokens.sub)
            }
        }
    }

    @MainActor
    private func load() async {
        // 2026-12-15：`Bundle.main.url` 依赖 XcodeGen 把 Resources/*.json 按资源打包。
        // 该文件已从 `Core/` 移到 `Resources/strategy_matrix_v1.json`（资源目录）。
        // 这里给出多条兜底路径，避免资源未进 bundle 时整页不可用：
        //   ① Bundle 根（正常路径）
        //   ② Bundle/Resources 子目录
        //   ③ Bundle/Core 子目录（兼容旧布局）
        let data: Data? = {
            if let url = Bundle.main.url(forResource: "strategy_matrix_v1",
                                         withExtension: "json"),
               let d = try? Data(contentsOf: url) {
                return d
            }
            for sub in ["Resources", "Core"] {
                if let url = Bundle.main.url(forResource: "strategy_matrix_v1",
                                             withExtension: "json", subdirectory: sub),
                   let d = try? Data(contentsOf: url) {
                    return d
                }
            }
            return nil
        }()

        guard let data else {
            errorText = "策略矩阵文件缺失（Resources/strategy_matrix_v1.json 未打包进 App）"
            return
        }
        guard let file = try? JSONDecoder().decode(StrategyMatrixFile.self, from: data) else {
            errorText = "策略矩阵解析失败"
            return
        }
        diseases = file.diseases
        redFlags = file.redFlags
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        do {
            let dossier = try await session.api.dossier(memberId: memberId)
            let profile = dossier.obj("profile")
            var tags = profile.listOfDicts("past_history").compactMap { $0.str("name") }
            if let constitution = profile.str("constitution"), constitution.count >= 2 {
                tags.append(constitution)
            }
            matched = diseases.filter { card in
                tags.contains { tag in
                    tag.count >= 2 && (card.disease.contains(tag) || tag.contains(card.disease))
                }
            }
        } catch {
            errorText = error.localizedDescription
        }
    }
}

struct StrategyDisease: Codable, Hashable {
    let system: String
    let disease: String
    let indicators: String
    let frequency: String
    let warningSigns: String
    let empathyForbidden: String

    enum CodingKeys: String, CodingKey {
        case system, disease, indicators, frequency
        case warningSigns = "warning_signs"
        case empathyForbidden = "empathy_forbidden"
    }
}

struct StrategyRedFlag: Codable, Hashable {
    let signal: String
    let possible: String
    let action: String
    let window: String
}

struct StrategyMatrixFile: Codable {
    let diseases: [StrategyDisease]
    let redFlags: [StrategyRedFlag]

    enum CodingKeys: String, CodingKey {
        case diseases
        case redFlags = "red_flags"
    }
}
