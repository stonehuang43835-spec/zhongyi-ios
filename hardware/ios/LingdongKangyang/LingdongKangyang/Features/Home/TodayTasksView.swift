import SwiftUI

/// 2026-12-16 用户需求：首页「今日记录」上方的按日待办。
/// 面检和舌检 + 早餐/午餐/晚餐从服务端真实记录判定完成状态；复检待办来自健康任务。
struct TodayTasksView: View {
    let memberId: String

    @EnvironmentObject private var session: SessionStore
    @State private var items: [[String: Any]] = []
    @State private var summary: [String: Any] = [:]
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("待办任务")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                    if !summary.isEmpty {
                        Text("已完成 \(summary.intValue("done")) / \(summary.intValue("total"))")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Tokens.purpleDeep)
                    }
                    Button {
                        Task { await load() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.sub)
                    }
                    .buttonStyle(.plain)
                }
                Text("面检和舌检 · 三餐 · 复检")
                    .font(.system(size: 9))
                    .foregroundStyle(Tokens.muted)
                if loading && items.isEmpty {
                    LoadingBar()
                }
                if let errorText {
                    Text(errorText)
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.hermes)
                }
                if items.isEmpty && !loading && errorText == nil {
                    Text("今天暂时没有待办。")
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.sub)
                }
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    taskRow(item)
                }
            }
        }
        .task { await load() }
    }

    @ViewBuilder
    private func taskRow(_ item: [String: Any]) -> some View {
        let done = (item["done"] as? Bool) ?? false
        let title = (item["title"] as? String) ?? ""
        let subtitle = (item["subtitle"] as? String) ?? ""
        let action = (item["action"] as? String) ?? ""
        let content = HStack(alignment: .top, spacing: 8) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 14))
                .foregroundStyle(done ? Tokens.green : Tokens.hermes)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tokens.ink)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer()
            if !done {
                Text(action == "recheck" ? "查看" : "去记录")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Tokens.hermes)
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())

        if action == "first_check" {
            NavigationLink { FirstCheckView() } label: { content }
                .buttonStyle(.plain)
        } else if action == "report" {
            NavigationLink { DailyReportFormView() } label: { content }
                .buttonStyle(.plain)
        } else if action == "recheck" {
            NavigationLink { GoalsTasksView() } label: { content }
                .buttonStyle(.plain)
        } else {
            content
        }
    }

    private func load() async {
        guard !memberId.isEmpty else { return }
        loading = true
        errorText = nil
        defer { loading = false }
        do {
            let api = CareAPI(token: session.token ?? "", language: session.language)
            let data = try await api.todayTasks(memberId: memberId)
            items = (data["items"] as? [[String: Any]]) ?? []
            summary = (data["summary"] as? [String: Any]) ?? [:]
        } catch {
            errorText = "今日待办读取失败：" + error.localizedDescription
        }
    }
}

private extension Dictionary where Key == String, Value == Any {
    func intValue(_ key: String) -> Int {
        if let value = self[key] as? Int { return value }
        if let value = self[key] as? Double { return Int(value) }
        if let value = self[key] as? String { return Int(value) ?? 0 }
        return 0
    }
}
