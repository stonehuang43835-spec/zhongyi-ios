import SwiftUI

struct RecordsCenterView: View {
    @EnvironmentObject private var session: SessionStore

    enum Tab: String, CaseIterable { case checkups = "体检记录", documents = "健康文档", timeline = "时间线" }

    @State private var tab: Tab
    @State private var checkups: [[String: Any]] = []
    @State private var documents: [[String: Any]] = []
    @State private var timeline: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?

    init(initialTab: Tab = .checkups) {
        _tab = State(initialValue: initialTab)
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            VStack(spacing: 12) {
                Picker("类型", selection: $tab) {
                    ForEach(Tab.allCases, id: \.self) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.top, 8)

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if loading && currentItems.isEmpty {
                            LoadingBar()
                        } else if currentItems.isEmpty {
                            HeroCard { EmptyState(icon: emptyIcon, title: "暂无\(tab.rawValue)") }
                        } else {
                            ForEach(Array(currentItems.enumerated()), id: \.offset) { _, item in
                                itemCard(item)
                            }
                        }
                        if let errorText { Banner(text: errorText) }
                    }
                    .padding(16)
                }
                .refreshable { await load() }
            }
        }
        .navigationTitle(L10n.t("records.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var currentItems: [[String: Any]] {
        switch tab {
        case .checkups: return checkups
        case .documents: return documents
        case .timeline: return timeline
        }
    }

    private var emptyIcon: String {
        switch tab {
        case .checkups: return "list.bullet.rectangle"
        case .documents: return "folder"
        case .timeline: return "clock.arrow.circlepath"
        }
    }

    private func itemCard(_ item: [String: Any]) -> some View {
        let title = item.str("title") ?? item.str("name") ?? item.str("institution") ?? item.str("event_type") ?? "记录"
        let subtitle = item.str("summary") ?? item.str("content") ?? item.str("report_text") ?? item.str("description") ?? ""
        let date = item.str("date") ?? item.str("created_at") ?? item.str("occurred_at") ?? ""
        let risk = (item.str("risk_level") ?? item.str("level") ?? "").lowercased()
        let type = item.str("doc_type") ?? item.str("checkup_type") ?? ""
        return HeroCard {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(title)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Tokens.ink)
                        .lineLimit(2)
                    Spacer()
                    if !date.isEmpty {
                        Text(String(date.prefix(10)))
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                    }
                }
                HStack(spacing: 6) {
                    if !type.isEmpty { Chip(text: typeLabel(type), tint: Tokens.purple) }
                    if risk.contains("high") { Chip(text: "高风险", tint: Tokens.hermes) }
                    else if risk.contains("medium") { Chip(text: "中风险", tint: Tokens.purple) }
                }
                if !subtitle.isEmpty {
                    Text(String(subtitle.prefix(160)))
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                        .lineLimit(3)
                }
            }
        }
    }

    private func typeLabel(_ type: String) -> String {
        switch type {
        case "exam": return "体检"
        case "report": return "检查报告"
        case "record": return "病历"
        case "prescription": return "处方"
        case "medication": return "用药"
        case "discharge": return "出院"
        case "vaccine": return "疫苗"
        default: return type.isEmpty ? "文档" : type
        }
    }

    @MainActor
    private func load() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        do {
            async let checkupData = session.api.checkups(memberId: memberId)
            async let documentData = session.api.documents(memberId: memberId)
            async let timelineData = session.api.timeline(memberId: memberId)
            checkups = try await checkupData
            documents = try await documentData
            timeline = try await timelineData
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}
