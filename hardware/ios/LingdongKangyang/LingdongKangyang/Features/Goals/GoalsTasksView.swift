import SwiftUI

/// 对照 Android `GoalsTasksActivity`：
/// 顶部统计（待完成/已完成）→ 健康目标（进度条 + 目标值）→ 新建目标（名称/目标数值）
/// → 随访任务（状态 chip：待完成/已逾期/已完成；动作：完成/跳过/取消）。
struct GoalsTasksView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var goals: [[String: Any]] = []
    @State private var tasks: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?
    @State private var busyId: String?
    @State private var newGoalTitle = ""
    @State private var newGoalTarget = ""
    @State private var creating = false

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    summaryCard
                    goalsCard
                    createGoalCard
                    tasksCard
                    if let errorText { Banner(text: errorText) }
                }
                .padding(16)
                .padding(.bottom, 24)
            }
            .refreshable { await load() }
        }
        .navigationTitle("目标与任务")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    // MARK: - 统计

    private var summaryCard: some View {
        HeroCard {
            HStack(spacing: 12) {
                metric("\(pendingCount)", "待完成任务", Tokens.hermes)
                Divider().frame(height: 34).background(Tokens.border)
                metric("\(doneCount)", "已完成", Tokens.green)
                Divider().frame(height: 34).background(Tokens.border)
                metric("\(goals.count)", "健康目标", Tokens.purple)
            }
        }
    }

    private func metric(_ value: String, _ label: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(tint)
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(Tokens.sub)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var pendingCount: Int {
        tasks.filter { ($0.str("status") ?? "pending") != "completed" && ($0.str("status") ?? "") != "cancelled" }.count
    }

    private var doneCount: Int {
        tasks.filter { $0.str("status") == "completed" }.count
    }

    // MARK: - 目标

    private var goalsCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "健康目标")
                if loading && goals.isEmpty {
                    LoadingBar()
                } else if goals.isEmpty {
                    EmptyState(icon: "target", title: "还没有健康目标", message: "在下方填写目标名称与目标值，或让 AI 帮你建立。")
                } else {
                    ForEach(Array(goals.enumerated()), id: \.offset) { _, goal in
                        goalRow(goal)
                    }
                }
            }
        }
    }

    private func goalRow(_ goal: [String: Any]) -> some View {
        let progress = goal.integer("progress") ?? 0
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(goal.str("title") ?? "健康目标")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Tokens.ink)
                Spacer()
                Text("\(progress)%")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(progress >= 100 ? Tokens.green : Tokens.purple)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Tokens.border)
                    Capsule()
                        .fill(progress >= 100 ? Tokens.green : Tokens.purple)
                        .frame(width: proxy.size.width * CGFloat(min(max(progress, 0), 100)) / 100)
                }
            }
            .frame(height: 6)
            if let target = goal.str("target_text") ?? goal.str("target"), !target.isEmpty {
                Text(target)
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
            }
        }
        .padding(.vertical, 4)
    }

    private var createGoalCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "新建康养目标")
                InputField(placeholder: "目标名称（如 收缩压降到 130）", text: $newGoalTitle)
                InputField(placeholder: "目标数值（可留空）", text: $newGoalTarget)
                GhostButton(title: creating ? "创建中…" : "创建目标", icon: "plus") {
                    Task { await createGoal() }
                }
            }
        }
    }

    // MARK: - 任务

    private var tasksCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "随访任务")
                if loading && tasks.isEmpty {
                    LoadingBar()
                } else if tasks.isEmpty {
                    EmptyState(icon: "checklist", title: "暂无待办任务")
                } else {
                    ForEach(Array(tasks.enumerated()), id: \.offset) { _, task in
                        taskRow(task)
                    }
                }
            }
        }
    }

    private func taskRow(_ task: [String: Any]) -> some View {
        let id = task.str("id") ?? ""
        let status = task.str("status") ?? "pending"
        let done = status == "completed"
        let cancelled = status == "cancelled"
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                Text(task.str("title") ?? "任务")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(done || cancelled ? Tokens.sub : Tokens.ink)
                    .strikethrough(done)
                Spacer()
                Chip(text: statusLabel(task), tint: statusTint(task))
            }
            HStack {
                if let due = task.str("due_at") ?? task.str("due"), !due.isEmpty {
                    Text(String(due.prefix(10)))
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                Spacer()
                if !done && !cancelled && !id.isEmpty {
                    actionButton("完成", Tokens.purple, filled: true) { Task { await act(id, "complete") } }
                    actionButton("跳过", Tokens.purple, filled: false) { Task { await act(id, "skip") } }
                    actionButton("取消", Tokens.hermes, filled: false) { Task { await act(id, "cancel") } }
                }
                if busyId == id { ProgressView().tint(Tokens.purple) }
            }
        }
        .padding(.vertical, 4)
    }

    private func actionButton(_ title: String, _ tint: Color, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(filled ? .white : tint)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(filled ? tint : tint.opacity(0.12))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func statusLabel(_ task: [String: Any]) -> String {
        let status = task.str("status") ?? "pending"
        if status == "completed" { return "已完成" }
        if status == "skipped" { return "已跳过" }
        if status == "cancelled" { return "已取消" }
        if isOverdue(task) { return "已逾期" }
        return "待完成"
    }

    private func statusTint(_ task: [String: Any]) -> Color {
        let status = task.str("status") ?? "pending"
        if status == "completed" { return Tokens.green }
        if status == "cancelled" || status == "skipped" { return Tokens.sub }
        if isOverdue(task) { return Tokens.hermes }
        return Tokens.purple
    }

    private func isOverdue(_ task: [String: Any]) -> Bool {
        guard let due = task.str("due_at") ?? task.str("due") else { return false }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        guard let date = formatter.date(from: String(due.prefix(10))) else { return false }
        return date < Calendar.current.startOfDay(for: Date())
    }

    // MARK: - 数据

    @MainActor
    private func act(_ taskId: String, _ action: String) async {
        guard let token = session.token else { return }
        busyId = taskId
        defer { busyId = nil }
        do {
            _ = try await APIClient.payload(
                "/api/v1/records/tasks/\(taskId)/\(action)",
                method: "POST",
                token: token,
                language: session.language
            )
            await load()
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func createGoal() async {
        guard let token = session.token, let memberId = session.memberId else { return }
        guard !newGoalTitle.trimmingCharacters(in: .whitespaces).isEmpty, !creating else { return }
        creating = true
        defer { creating = false }
        var body: [String: Any] = ["member_id": memberId, "title": newGoalTitle]
        if let value = Double(newGoalTarget) { body["target_value"] = value }
        do {
            _ = try await APIClient.payload(
                "/api/v1/records/goals",
                method: "POST",
                body: body,
                token: token,
                language: session.language
            )
            newGoalTitle = ""
            newGoalTarget = ""
            await load()
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func load() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        do {
            async let goalsData = session.api.goals(memberId: memberId)
            async let tasksData = session.api.tasks(memberId: memberId)
            goals = try await goalsData
            tasks = try await tasksData
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}
