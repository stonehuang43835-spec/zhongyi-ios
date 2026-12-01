import SwiftUI

struct GoalsTasksView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var goals: [[String: Any]] = []
    @State private var tasks: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?
    @State private var busyId: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    goalsCard
                    tasksCard
                    if let errorText { Banner(text: errorText) }
                }
                .padding(16)
            }
            .refreshable { await load() }
        }
        .navigationTitle("目标与任务")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var goalsCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "健康目标")
                if loading && goals.isEmpty {
                    LoadingBar()
                } else if goals.isEmpty {
                    EmptyState(icon: "target", title: "还没有健康目标", message: "可在问询页说出目标，AI 会帮你建立。")
                } else {
                    ForEach(Array(goals.enumerated()), id: \.offset) { _, goal in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(goal.str("title") ?? "健康目标")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(Tokens.ink)
                                Spacer()
                                if let progress = goal.integer("progress") {
                                    Chip(text: "\(progress)%")
                                }
                            }
                            if let target = goal.str("target_text") ?? goal.str("target"), !target.isEmpty {
                                Text(target)
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.sub)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
    }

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
        let done = task.str("status") == "completed"
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(task.str("title") ?? "任务")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(done ? Tokens.sub : Tokens.ink)
                    .strikethrough(done)
                Spacer()
                if let due = task.str("due_at") ?? task.str("due"), !due.isEmpty {
                    Text(String(due.prefix(10)))
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
            }
            if !done, !id.isEmpty {
                HStack(spacing: 8) {
                    Button("完成") { Task { await act(id, "complete") } }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(Tokens.purple)
                        .clipShape(Capsule())
                    Button("跳过") { Task { await act(id, "skip") } }
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.purple)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(Tokens.purpleSoft.opacity(0.5))
                        .clipShape(Capsule())
                    if busyId == id { ProgressView().tint(Tokens.purple) }
                }
            }
        }
        .padding(.vertical, 4)
    }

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
