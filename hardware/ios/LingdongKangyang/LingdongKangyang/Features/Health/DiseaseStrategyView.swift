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

                    // 2026-12-15（第 169 轮）：对齐 Android —— 多病共存排序 + 安全底线
                    HeroCard {
                        VStack(alignment: .leading, spacing: 6) {
                            SectionTitle(title: "多病共存怎么排序")
                            ForEach(Array(StrategyMatrixData.comorbidityRules.enumerated()), id: \.offset) { _, line in
                                Text("• " + line)
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.sub)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            if !StrategyMatrixData.multiDiseaseEmpathy.isEmpty {
                                Text(StrategyMatrixData.multiDiseaseEmpathy)
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.purpleDeep)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(.top, 4)
                            }
                            Text("安全底线")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Tokens.hermes)
                                .padding(.top, 6)
                            ForEach(Array(StrategyMatrixData.safetyLines.enumerated()), id: \.offset) { _, line in
                                Text("• " + line)
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.sub)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    // 2026-12-15（第 184 轮）：对齐 Android 的
                    // 「让 AI 结合我的策略解释」按钮。
                    // iOS 走既有的 `session.pendingChatPrompt` 机制：
                    // MainTabView 会切到问询 tab，ChatTabView 会自动发送。
                    Button {
                        session.pendingChatPrompt = aiStrategyPrompt
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                            Text("让 AI 结合我的策略解释")
                        }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(Tokens.purple)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)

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

    /// 拼出与 Android 一致的问询 prompt（DiseaseStrategyActivity:124-131）。
    private var aiStrategyPrompt: String {
        var text = "请按《慢病与大病全域康养策略矩阵 V1.0》回答我的问题。我的匹配疾病："
        if matched.isEmpty {
            text += "暂未匹配"
        } else {
            text += matched.map { card in
                card.disease + "（" + card.prototype + "，关键指标：" + card.indicators
                    + "；复查频率：" + card.frequency + "）"
            }.joined(separator: "")
        }
        text += "。只做康养解释，不给处方/停药建议，先讲安全红旗，再讲今天能做什么。"
        return text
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
        // 2026-12-15：改为**编译期内嵌数据**，不再依赖运行时 JSON 资源。
        //
        // 原因：`xcodebuild test` 反复报
        //   CpResource .../strategy_matrix_v1.json: No such file or directory
        // 即使 JSON 已在 Resources/、project.yml 正确声明 buildPhase: resources、
        // ENABLE_PREVIEWS=NO 都无效；而主构建成功、命令行完全相同。
        // 数据源仍是同一份 strategy_matrix_v1.json（由
        // `_scratch/embed_strategy_matrix.py` 生成 StrategyMatrixData.swift）。
        diseases = StrategyMatrixData.diseases
        redFlags = StrategyMatrixData.redFlags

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
