import SwiftUI
import Combine

/// 对照 Android `DailyGuidanceActivity`：六段式方案卡
/// 评估 → 目标 → 日常 → 禁忌 → 监测 → 复评与边界，末尾带边界说明与「问问今天的方案」入口。
struct DailyGuidanceView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var guidance: [String: Any] = [:]
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    headerCard
                    ForEach(Array(segments.enumerated()), id: \.offset) { index, segment in
                        segmentCard(index + 1, segment)
                    }
                    GhostButton(title: "问问今天的方案", icon: "bubble.left.and.bubble.right") {
                        session.pendingChatPrompt = "帮我解释一下今天的康养方案，结合我的档案说说哪些要特别注意。"
                    }
                    if let errorText { Banner(text: errorText) }
                    Text("方案按你的档案与今日数据生成，仅作康养安排参考；复查时间与用药以医生意见为准。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
                .padding(.bottom, 24)
            }
            .refreshable { await load(force: true) }
        }
        .navigationTitle(L10n.t("guidance.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .onReceive(NotificationCenter.default.publisher(for: .aiSlotChanged)) { _ in
            Task { await load() }
        }
    }

    private var headerCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("TODAY'S CARE PLAN")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(Tokens.purple)
                if loading && guidance.isEmpty {
                    LoadingBar()
                } else {
                    Text(guidance.str("headline") ?? "今日康养方案")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        if let slot = guidance.str("slot_label") ?? guidance.str("period"), !slot.isEmpty {
                            Chip(text: slot, tint: Tokens.purple)
                        }
                        Chip(text: "六段式方案", tint: Tokens.green)
                    }
                    Text("结合你的康养档案、近 3 日记录与最近睡眠生成；按六段式执行，仅作日常康养参考，不构成医疗诊断。")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func segmentCard(_ index: Int, _ segment: Segment) -> some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text("\(index)")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 22, height: 22)
                        .background(segment.tint)
                        .clipShape(Circle())
                    Text(segment.title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                }
                Text(segment.body)
                    .font(.system(size: 14))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.leading, 2)
        }
    }

    // MARK: - 六段

    private struct Segment {
        let title: String
        let body: String
        let tint: Color
    }

    private var segments: [Segment] {
        [
            Segment(title: "评估", body: assessment, tint: Tokens.purple),
            Segment(title: "目标", body: goal, tint: Tokens.purple),
            Segment(title: "日常", body: daily, tint: Tokens.purple),
            Segment(title: "禁忌", body: taboo, tint: Tokens.hermes),
            Segment(title: "监测", body: monitoring, tint: Tokens.hermes),
            Segment(title: "复评与边界", body: review, tint: Tokens.green)
        ]
    }

    private var assessment: String {
        let parts = [guidance.str("summary"), guidance.str("headline"), guidance.str("advice")]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
        if parts.isEmpty { return "今天先按既有作息稳住，观察身体反应。" }
        return parts.joined(separator: "。")
    }

    private var goal: String {
        guidance.str("goal") ?? "把今天的作息、饮食和活动稳住，观察身体反应；不追求一次到位。"
    }

    private var daily: String {
        var parts: [String] = []
        if let meals = guidance.str("meals"), !meals.isEmpty {
            var mealText = "饮食：\(meals)"
            // 2026-12-16（需求③，四端一致）：显示三餐依据，让用户看到这是按他的
            // 近 3 天饮食 / 用药 / 过敏配的，不是固定模板。老后端无该字段则不加这一行。
            if let basis = guidance["meals_basis"] as? [Any] {
                let items = basis.compactMap { APIClient.string($0) }.filter { !$0.isEmpty }
                if !items.isEmpty {
                    mealText += "\n依据：" + items.prefix(3).joined(separator: "；")
                }
            }
            parts.append(mealText)
        }
        if let activity = guidance.str("activity"), !activity.isEmpty { parts.append("活动：\(activity)") }
        if let sleep = guidance.str("sleep"), !sleep.isEmpty { parts.append("睡眠：\(sleep)") }
        if let nap = guidance.str("nap"), !nap.isEmpty { parts.append("午休：\(nap)") }
        if parts.isEmpty { return "饮食清淡、少盐少油；活动以慢走为主，量力而行。" }
        return parts.joined(separator: "\n")
    }

    private var taboo: String {
        if let avoid = guidance.str("avoid"), !avoid.isEmpty { return avoid }
        if let list = guidance["taboos"] as? [Any] {
            let items = list.compactMap { APIClient.string($0) }
            if !items.isEmpty { return items.joined(separator: "；") }
        }
        return "明显不适、头晕胸闷或血压异常升高时，先暂停今天的活动安排。"
    }

    private var monitoring: String {
        guidance.str("monitor") ?? "按医嘱测血压并记录；出现持续不适及时联系医生。"
    }

    private var review: String {
        let base = guidance.str("follow_up") ?? "3 天后回看本方案，对比睡眠、血压与活动完成情况。"
        return base + "\n症状加重或出现胸痛、晕厥、呼吸困难，请立即就医或拨打 120。\n本方案仅作日常康养参考，不构成医疗诊断或处方；关键判断以医生整体评估为准。"
    }

    @MainActor
    private func load(force: Bool = false) async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        let slot = AiSlot.current()
        if !force,
           let cached = AiSlotCache.shared.get(kind: .guidance, memberId: memberId,
                                              language: session.language, slot: slot) {
            guidance = cached
            errorText = nil
            return
        }
        loading = true
        defer { loading = false }
        do {
            let data = try await session.api.dailyGuidance(memberId: memberId, refresh: force)
            guidance = data
            AiSlotCache.shared.save(data, kind: .guidance, memberId: memberId,
                                    language: session.language, slot: slot)
        } catch {
            errorText = error.localizedDescription
        }
    }
}
