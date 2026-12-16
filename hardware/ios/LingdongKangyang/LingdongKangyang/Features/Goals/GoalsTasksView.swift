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
    // 2026-12-15：补 Android `buildGoalForm` 的分类/单位/备注 + `buildMedicationCard`
    @State private var newGoalCategory = "other"
    @State private var newGoalUnit = ""
    @State private var newGoalNotes = ""

    /// 目标分类（逐字对齐 Android `CATEGORY_LABELS` / `CATEGORY_VALUES`）。
    private let categoryOptions: [(String, String)] = [
        ("血压管理", "bp"), ("血糖管理", "glucose"), ("血脂管理", "lipid"),
        ("尿酸管理", "uric"), ("体重管理", "weight"), ("睡眠改善", "sleep"),
        ("运动目标", "exercise"), ("饮食调理", "diet"), ("过敏防护", "allergy"),
        ("情绪管理", "emotion"), ("其他目标", "other"),
    ]

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // 2026-12-15：无成员档案状态（对齐 Android `renderNoMember`）
                    if !hasMember {
                        noMemberCard
                    } else {
                        summaryCard
                        // 2026-12-15：用药提醒卡（对齐 Android `buildMedicationCard`）
                        medicationCard
                        goalsCard
                        createGoalCard
                        tasksCard
                    }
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

    private var hasMember: Bool {
        !(session.memberId ?? "").isEmpty
    }

    /// 无成员档案（对齐 Android `renderNoMember`）。
    private var noMemberCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("还没有成员档案")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tokens.ink)
                Text("完成资料后会自动建立本人档案，之后即可设置康养目标与日常任务。")
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
                NavigationLink { OnboardingView() } label: {
                    Text("去完善资料")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Tokens.purpleDeep)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(Tokens.lavender)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// 用药提醒（对齐 Android `buildMedicationCard`）。
    private var medicationCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("用药提醒")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                    Text("待完成 \(medicationPending) 项")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Tokens.purpleDeep)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Tokens.lavender)
                        .clipShape(Capsule())
                }
                Text("今天吃了什么药？上传处方或直接填写，保存后自动完成今日用药提醒。"
                     + "可按日期记录，一天可记多次。")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
                NavigationLink { MedicationRecordView() } label: {
                    Text("记录今天的用药")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Tokens.purpleDeep)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(Tokens.lavender)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// 今日用药未完成数（Android `countTasks` 同口径：category == medication 且未完成）。
    private var medicationPending: Int {
        tasks.filter { t in
            let done = t.flag("done") || (t.str("status") ?? "") == "done"
            let cat = (t.str("category") ?? "").lowercased()
            return !done && (cat == "medication" || (t.str("title") ?? "").contains("用药"))
        }.count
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
                    // 逐字对齐 Android：「还没有健康目标，可以先新建一个。」
                    EmptyState(icon: "target", title: "还没有健康目标，可以先新建一个。")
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
                SectionTitle(title: "健康目标")
                // 逐字对齐 Android `buildGoalForm`
                InputField(placeholder: "目标名称（必填，如 收缩压降到 130）", text: $newGoalTitle)

                Text("类型 · " + (categoryOptions.first { $0.1 == newGoalCategory }?.0 ?? "其他目标"))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Tokens.ink)
                // 11 个分类，每行 3 个（Android `addChipRow` 同口径）
                ForEach(Array(stride(from: 0, to: categoryOptions.count, by: 3)), id: \.self) { start in
                    HStack(spacing: 6) {
                        ForEach(Array(categoryOptions[start..<min(start + 3, categoryOptions.count)]),
                                id: \.1) { label, value in
                            Button {
                                newGoalCategory = value
                            } label: {
                                Text(label)
                                    .font(.system(size: 11,
                                                  weight: newGoalCategory == value ? .semibold : .regular))
                                    .foregroundStyle(newGoalCategory == value ? .white : Tokens.purple)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 7)
                                    .background(newGoalCategory == value ? Tokens.purple : Tokens.lavender)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                InputField(placeholder: "目标数值（可留空）", text: $newGoalTarget)
                InputField(placeholder: "单位（如 mmHg、kg）", text: $newGoalUnit)
                InputField(placeholder: "备注（可留空）", text: $newGoalNotes)
                GhostButton(title: creating ? "保存中…" : "保存目标", icon: "plus") {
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
                    // 逐字对齐 Android：「还没有日常任务。目标建立后，任务会在这里按时间跟进。」
                    Text("还没有日常任务。目标建立后，任务会在这里按时间跟进。")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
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
        switch status {
        case "completed", "done": return "已完成"
        case "skipped": return "已跳过"
        case "cancelled": return "已取消"
        // 2026-12-15：补 Android 的另外四种状态
        case "achieved": return "已达成"
        case "archived": return "已归档"
        case "in_progress", "monitoring": return "进行中"
        default:
            if isOverdue(task) { return "已逾期" }
            return "待完成"
        }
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
            // 逐字对齐 Android 的三条操作反馈
            switch action {
            case "complete", "done": errorText = "任务已完成"
            case "skip": errorText = "任务已跳过"
            case "cancel": errorText = "任务已取消"
            default: break
            }
            await load()
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func createGoal() async {
        guard let token = session.token, let memberId = session.memberId else { return }
        // 逐字对齐 Android 的校验文案
        let title = newGoalTitle.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty, !creating else {
            if title.isEmpty { errorText = "请填写目标名称" }
            return
        }
        if !newGoalTarget.isEmpty && Double(newGoalTarget) == nil {
            errorText = "目标数值请填写数字"
            return
        }
        creating = true
        defer { creating = false }
        // 2026-12-15（第 165 轮）：对齐后端 `GoalCreate` ——
        // member_id 走路径参数不进 body；备注字段名是 `note`（不是 notes），
        // 原写法会被 Pydantic 静默忽略。
        var body: [String: Any] = [
            "title": title,
            "category": newGoalCategory,
        ]
        if let value = Double(newGoalTarget) { body["target_value"] = value }
        if !newGoalUnit.isEmpty { body["unit"] = newGoalUnit }
        if !newGoalNotes.isEmpty { body["note"] = newGoalNotes }
        do {
            _ = try await APIClient.payload(
                "/api/v1/records/members/\(memberId)/goals",
                method: "POST",
                body: body,
                token: token,
                language: session.language
            )
            newGoalTitle = ""
            newGoalTarget = ""
            newGoalUnit = ""
            newGoalNotes = ""
            // 逐字对齐 Android：「目标已创建」
            errorText = nil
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
