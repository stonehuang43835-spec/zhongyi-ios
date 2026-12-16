import SwiftUI

/// iOS 复检计划：对齐 Android/Harmony 的「我的 → 复检计划」。
/// 只展示后端报告里的 follow_up 建议，不自动编造日期；Windows 无 Xcode，未编译验证。
struct FollowUpPlanView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var checkups: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?
    /// 2026-12-15（第 150 轮）：由 `CareTrendPlanner` 生成的复查计划
    @State private var carePlans: [CareFollowUpPlan] = []
    /// 提醒创建结果文案（对齐 Android 四种状态）
    @State private var reminderStatus = ""

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    header
                    if loading && checkups.isEmpty {
                        HeroCard { LoadingBar() }
                    }
                    if let errorText {
                        Banner(text: errorText)
                        GhostButton(title: "重试", icon: "arrow.clockwise") { Task { await load() } }
                    }
                    if !loading && checkups.isEmpty && errorText == nil {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("还没有体检/检查报告")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(Tokens.ink)
                                Text("上传报告后，这里会显示医生建议的复查时间与项目。")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.sub)
                            }
                        }
                    }
                    // 2026-12-15（第 150 轮）：复查计划 + 提醒状态（对齐 Android）
                    if !carePlans.isEmpty {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 6) {
                                SectionTitle(title: "复查计划")
                                ForEach(Array(carePlans.enumerated()), id: \.offset) { _, p in
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack {
                                            Text(p.title)
                                                .font(.system(size: 12, weight: .medium))
                                                .foregroundStyle(Tokens.ink)
                                            Spacer()
                                            Text(p.nextDateLabel)
                                                .font(.system(size: 11, weight: .medium))
                                                .foregroundStyle(p.priority == "high"
                                                                 ? Tokens.hermes : Tokens.purpleDeep)
                                        }
                                        if !p.trendText.isEmpty {
                                            Text(p.trendText)
                                                .font(.system(size: 10))
                                                .foregroundStyle(Tokens.sub)
                                        }
                                        Text(p.summary)
                                            .font(.system(size: 11))
                                            .foregroundStyle(Tokens.sub)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.vertical, 2)
                                }
                                if !reminderStatus.isEmpty {
                                    Text(reminderStatus)
                                        .font(.system(size: 10))
                                        .foregroundStyle(Tokens.purpleDeep)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                    ForEach(Array(checkups.enumerated()), id: \.offset) { _, item in
                        card(item)
                    }
                    Text("复检计划仅作康养复查安排参考，不替代医生意见；出现急症请立即就医。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
                .padding(.bottom, 24)
            }
            .refreshable { await load() }
        }
        .navigationTitle("复检计划")
        .navigationBarTitleDisplayMode(.inline)
        .task { if checkups.isEmpty { await load() } }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("FOLLOW-UP PLAN")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(Tokens.purple)
            Text("复检计划")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Tokens.ink)
            Text("按最近报告整理医生给出的复查建议与计划；具体时间、项目以医生意见为准。")
                .font(.system(size: 12))
                .foregroundStyle(Tokens.sub)
        }
    }

    private func card(_ item: [String: Any]) -> some View {
        let analysis = item.obj("analysis")
        let followUp = analysis.str("follow_up") ?? ""
        let risk = analysis.str("risk_label") ?? analysis.str("risk_level") ?? "待解读"
        return HeroCard {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(item.str("checkup_date") ?? "日期未知")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                    Spacer()
                    Text(risk)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(analysis.str("risk_level") == "high" ? Tokens.hermes : Tokens.purple)
                }
                Text(item.str("institution") ?? "体检/检查报告")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tokens.ink)
                Text(followUp.isEmpty ? "该报告未给出明确复查建议；如医生已安排复查，请按医嘱执行。" : followUp)
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let summary = analysis.str("risk_summary"), !summary.isEmpty {
                    Text(summary)
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @MainActor
    private func load() async {
        guard let memberId = session.memberId, !memberId.isEmpty else {
            errorText = "未登录或未选择成员"
            return
        }
        loading = true
        errorText = nil
        defer { loading = false }
        do {
            checkups = try await session.api.checkups(memberId: memberId)
            // 2026-12-15（第 150 轮）：生成复查计划并落地成提醒
            // （对齐 Android `FollowUpPlanActivity` + `FollowUpReminder`）。
            carePlans = CareTrendPlanner.plans(from: checkups)
            if !carePlans.isEmpty {
                reminderStatus = "正在为你设置提前一天的复查提醒…"
                let r = await CareTrendPlanner.syncReminders(
                    memberId: memberId, plans: carePlans,
                    token: session.token, language: session.language)
                if r.0 > 0 {
                    reminderStatus = "已自动创建 \(r.0) 条复查提醒（提前一天）；可在「查看复查提醒」中查看。"
                } else if r.2 > 0 {
                    reminderStatus = "部分提醒设置失败，可到「查看复查提醒」手动添加；计划仍按上方日期执行。"
                } else if r.1 > 0 {
                    reminderStatus = "复查提醒已在提醒列表中，不会重复创建。"
                } else {
                    reminderStatus = "可在「查看复查提醒」中确认复查安排。"
                }
            }
        } catch {
            errorText = error.localizedDescription
        }
    }
}
