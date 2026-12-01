import SwiftUI

struct EscalationsView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var items: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?
    @State private var selected: EscalationBox?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    HeroCard {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("专业会诊")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(Tokens.ink)
                            Text("需要医生介入的情况会转成会诊单；这里可以查看进度与结论。")
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if loading && items.isEmpty {
                        LoadingBar()
                    } else if items.isEmpty {
                        HeroCard { EmptyState(icon: "person.2.badge.gearshape", title: "暂无会诊单") }
                    } else {
                        ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                            Button { selected = EscalationBox(value: item) } label: { row(item) }
                                .buttonStyle(.plain)
                        }
                    }
                    if let errorText { Banner(text: errorText) }
                }
                .padding(16)
            }
            .refreshable { await load() }
        }
        .navigationTitle("专业会诊")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .sheet(item: $selected) { box in
            detail(box.value)
        }
    }

    private func row(_ item: [String: Any]) -> some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(item.str("title") ?? item.str("reason") ?? "会诊单")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Tokens.ink)
                        .lineLimit(2)
                    Spacer()
                    if let status = item.str("status") {
                        Chip(text: Self.statusLabel(status), tint: status.contains("closed") || status.contains("done") ? Tokens.green : Tokens.purple)
                    }
                }
                if let at = item.str("created_at") {
                    Text(String(at.prefix(16)))
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
            }
        }
    }

    private func detail(_ item: [String: Any]) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(item.keys.sorted().enumerated()), id: \.offset) { _, key in
                        if let text = APIClient.string(item[key]), !text.isEmpty {
                            HStack(alignment: .top, spacing: 10) {
                                Text(key)
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.sub)
                                    .frame(width: 96, alignment: .leading)
                                Text(text)
                                    .font(.system(size: 13))
                                    .foregroundStyle(Tokens.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer()
                            }
                        }
                    }
                }
                .padding(16)
            }
            .navigationTitle("会诊详情")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private static func statusLabel(_ raw: String) -> String {
        switch raw.lowercased() {
        case "open": return "待处理"
        case "in_progress", "processing": return "处理中"
        case "closed", "done", "resolved": return "已结束"
        case "": return "会诊单"
        default: return raw
        }
    }
    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let payload = try await APIClient.payload(
                "/api/v1/clinical/escalations?limit=20", token: session.token, language: session.language)
            if let dict = payload as? [String: Any] {
                items = dict.listOfDicts("items")
            } else if let list = payload as? [Any] {
                items = list.compactMap { $0 as? [String: Any] }
            }
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}

private struct EscalationBox: Identifiable {
    let value: [String: Any]
    var id: String { value.str("id") ?? UUID().uuidString }
}
