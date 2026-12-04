import SwiftUI

/// 「我的康养」页：对照 Android `HomeFragment` 的 careOnly 模式（AI 康养 hero + 场景入口 + AI 今日行动 + 待办 + 三餐）。
struct MyCareView: View {
    @Binding var tab: Int
    var onVoice: () -> Void

    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var guidance: [String: Any] = [:]
    @State private var tasks: [[String: Any]] = []
    @State private var loading = false

    private static let scenarios: [(String, String)] = [
        ("报告看不懂", "我有一份体检报告看不懂，想请你帮我看看重点。"),
        ("身体不舒服", "我今天身体有点不舒服，想说说怎么回事。"),
        ("睡不着", "我最近总是睡不踏实。"),
        ("想找人说说", "我想找人说说最近的心情。"),
        ("测体质", "帮我看看我是什么体质，平时该注意什么。")
    ]

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    hero
                    quickActions
                    aiActionCard
                    todoCard
                    mealCard
                    Text("内容用于日常康养参考，不替代专业判断；如有紧急不适，请立即拨打 120。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                }
                .padding(16)
                .padding(.bottom, 120)
            }
        }
        .navigationTitle("我的康养")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    // MARK: - AI 康养 hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("每日康养")
                    .font(.system(size: 11, weight: .medium))
                    .tracking(1.2)
                    .foregroundStyle(Tokens.purple)
                Spacer()
                Image(systemName: "leaf.fill")
                    .font(.system(size: 17))
                    .foregroundStyle(.white.opacity(0.9))
                    .frame(width: 34, height: 34)
                    .background(Tokens.purple)
                    .clipShape(Circle())
            }
            Text("今天，想调养\n哪里？")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(Tokens.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("看得懂报告 · 判断轻重 · 给居家办法 · 听您说说")
                .font(.system(size: 15))
                .foregroundStyle(Tokens.ink)
            Text("我不开药、不下诊断；急症请拨 120，关键判断听医生的。")
                .font(.system(size: 11))
                .foregroundStyle(Tokens.sub)
                .fixedSize(horizontal: false, vertical: true)
            Text(heroBody)
                .font(.system(size: 14))
                .foregroundStyle(Tokens.ink)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                onVoice()
            } label: {
                Text("开始今日康养问询")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .frame(height: 48)
                    .background(Tokens.purple)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            HStack(spacing: 16) {
                NavigationLink { DailyGuidanceView() } label: {
                    Text("查看今日康养方案")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.purple)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                Button {
                    openURL(URL(string: "tel://120")!)
                } label: {
                    Text("紧急情况，拨打 120")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.hermes)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Self.scenarios, id: \.0) { item in
                        Button {
                            session.pendingChatPrompt = item.1
                            tab = 1
                            dismiss()
                        } label: {
                            Text(item.0)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Tokens.purple)
                                .padding(.horizontal, 16)
                                .frame(height: 44)
                                .background(Tokens.card)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(Tokens.border, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                    Button {
                        openURL(URL(string: "tel://120")!)
                    } label: {
                        Text("紧急 · 拨 120")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Tokens.hermes)
                            .padding(.horizontal, 16)
                            .frame(height: 44)
                            .background(Tokens.card)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Tokens.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 2)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [Tokens.purpleSoft.opacity(0.55), Color.white],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Tokens.border, lineWidth: 1))
    }

    // MARK: - 快捷入口（五项，横向）

    private var quickActions: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                Button(action: onVoice) {
                    quickTile("语音问询", "mic.fill", Tokens.purple)
                }
                .buttonStyle(.plain)
                Button {
                    tab = 2
                    dismiss()
                } label: {
                    quickTile("健康档案", "doc.text.fill", Tokens.green)
                }
                .buttonStyle(.plain)
                NavigationLink { GoalsTasksView() } label: {
                    quickTile("今日提醒", "bell.fill", Tokens.hermes)
                }
                .buttonStyle(.plain)
                NavigationLink { FamilyView() } label: {
                    quickTile("家庭", "person.2.fill", Tokens.purple)
                }
                .buttonStyle(.plain)
                NavigationLink { ServiceHubView() } label: {
                    quickTile("全部服务", "square.grid.2x2.fill", Tokens.purple)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func quickTile(_ title: String, _ icon: String, _ tint: Color) -> some View {
        VStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 17))
                .foregroundStyle(tint)
                .frame(width: 38, height: 38)
                .background(tint.opacity(0.12))
                .clipShape(Circle())
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(Tokens.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(width: 98, height: 100)
        .background(Tokens.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Tokens.border, lineWidth: 1))
    }

    // MARK: - AI 今日行动

    private var aiActionCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("AI 今日行动")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Tokens.ink)
                if loading && guidance.isEmpty {
                    Text("正在读取今日行动…")
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.hermes)
                } else if adviceLines.isEmpty {
                    Text("今日暂无行动，稍后会自动更新")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                } else {
                    Text(adviceHeadline)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(Array(adviceLines.enumerated()), id: \.offset) { _, line in
                        HStack(alignment: .top, spacing: 8) {
                            Circle().fill(Tokens.purple).frame(width: 6, height: 6).padding(.top, 6)
                            Text(line)
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                NavigationLink { DailyGuidanceView() } label: {
                    Text("查看今日康养方案")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.purple)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Tokens.purpleSoft.opacity(0.5))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 待办

    private var todoCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("待办")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                    Text("临近复查自动出现")
                        .font(.system(size: 9))
                        .foregroundStyle(Tokens.sub)
                }
                if tasks.isEmpty {
                    Text("暂无临近复查待办")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                } else {
                    ForEach(Array(tasks.prefix(3).enumerated()), id: \.offset) { _, task in
                        HStack(alignment: .top, spacing: 8) {
                            Circle().fill(Tokens.hermes).frame(width: 6, height: 6).padding(.top, 6)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(task.str("title") ?? "康养任务")
                                    .font(.system(size: 13))
                                    .foregroundStyle(Tokens.ink)
                                Text(task.str("due")?.prefix(10).description ?? "")
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.sub)
                            }
                            Spacer()
                        }
                    }
                }
                NavigationLink { GoalsTasksView() } label: {
                    Text("查看全部待办")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.purple)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 适合你的活动与三餐

    private var mealCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 6) {
                Text("适合你的活动与三餐")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Tokens.ink)
                Text(mealsText)
                    .font(.system(size: 13))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text("记录三餐后，我会对照你的档案自动提示。")
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.sub)
                NavigationLink { DailyGuidanceView() } label: {
                    Text("查看今日方案")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.purple)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 文案与数据

    private var heroBody: String {
        guidance.str("advice") ?? "睡眠、饮食、情绪或身体的小不适，说一件就好，我们按康养节奏一步步来。"
    }

    private var adviceHeadline: String {
        guidance.str("headline") ?? "结合昨夜数据与今日安排"
    }

    private var adviceLines: [String] {
        var lines: [String] = []
        for key in ["advice_lines", "actions", "suggestions"] {
            if let list = guidance[key] as? [Any] {
                lines.append(contentsOf: list.compactMap { APIClient.string($0) })
            }
        }
        return Array(lines.prefix(3))
    }

    private var mealsText: String {
        guidance.str("meals") ?? "按档案给出今天的三餐与活动建议。"
    }

    @MainActor
    private func load() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        guidance = (try? await session.api.dailyGuidance(memberId: memberId)) ?? [:]
        tasks = (try? await session.api.tasks(memberId: memberId)) ?? []
    }
}
