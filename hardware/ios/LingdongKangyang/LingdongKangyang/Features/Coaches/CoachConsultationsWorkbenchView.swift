import SwiftUI

/// 康养师 · 咨询工作台（iOS）——对齐 Android `CoachConsultationsActivity`。
///
/// 与 iOS 已有的 `CoachConsultationsView`（**用户侧**「我的咨询」，走 `/api/v1/coach-consultations`）
/// 完全不是一回事：本页是**康养师视角**，走 `/api/v1/professional/consultations`。
///
/// 能力：列表（待接 / 进行中 / 已结束）、进入会话、结束咨询。
///
/// ⚠️ Windows 无 Xcode，本文件为**静态实现**，编译/真机验证须由 CI（macos-latest）完成。
struct CoachConsultationsWorkbenchView: View {
    @EnvironmentObject private var session: SessionStore
    @StateObject private var model = CoachConsultationsWorkbenchModel()

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    PageHeader(
                        eyebrow: L10n.t("coach.consult.eyebrow", session.language),
                        title: L10n.t("coach.consult.title", session.language))

                    // 状态筛选（对齐 Android 的分组展示）
                    SegmentPills(items: [
                        ("open", L10n.t("coach.consult.filter.open", session.language)),
                        ("active", L10n.t("coach.consult.filter.active", session.language)),
                        ("closed", L10n.t("coach.consult.filter.closed", session.language)),
                    ], selection: $model.filter)
                    .padding(.top, 8)

                    if model.loading && model.items.isEmpty {
                        LoadingBar()
                    } else if model.filtered.isEmpty {
                        HeroCard {
                            EmptyState(icon: "bubble.left.and.bubble.right",
                                       title: L10n.t("coach.consult.empty", session.language))
                        }
                    } else {
                        ForEach(model.filtered, id: \.id) { item in
                            NavigationLink {
                                CoachConsultationChatView(consultationId: item.id,
                                                          initialTitle: item.title)
                            } label: {
                                row(item)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("coach.workbench.consult.\(item.id)")
                        }
                    }

                    if let error = model.errorText {
                        Banner(text: error, tone: Tokens.hermes)
                    }
                }
                .padding(Tokens.padding)
                .padding(.bottom, 28)
            }
            .refreshable { await model.load(session: session) }
        }
        .navigationTitle(L10n.t("coach.consult.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load(session: session) }
    }

    private func row(_ item: CoachConsultationRow) -> some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(item.title)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Tokens.ink)
                        .lineLimit(1)
                    Spacer()
                    Chip(text: item.statusLabel(language: session.language),
                         tint: item.statusTint)
                }
                if !item.question.isEmpty {
                    Text(item.question)
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                        .lineLimit(2)
                }
                HStack {
                    if !item.memberName.isEmpty {
                        Text(item.memberName)
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.purple)
                    }
                    Spacer()
                    if !item.createdAt.isEmpty {
                        Text(item.createdAt)
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                    }
                }
            }
        }
    }
}

/// 一行咨询（对齐 Android `CoachConsultationsActivity` 的列表项字段）。
struct CoachConsultationRow: Identifiable {
    let id: String
    let title: String
    let question: String
    let status: String
    let memberName: String
    let createdAt: String

    var statusTint: Color {
        switch status {
        case "open", "pending": return Tokens.hermes
        case "replied", "in_progress": return Tokens.green
        default: return Tokens.sub
        }
    }

    func statusLabel(language: String) -> String {
        switch status {
        case "open": return L10n.t("coach.consult.status.open", language)
        case "pending": return L10n.t("coach.consult.status.pending", language)
        case "replied": return L10n.t("coach.consult.status.replied", language)
        case "in_progress": return L10n.t("coach.consult.status.inProgress", language)
        case "closed": return L10n.t("coach.consult.status.closed", language)
        case "cancelled": return L10n.t("coach.consult.status.cancelled", language)
        default: return status
        }
    }
}

@MainActor
final class CoachConsultationsWorkbenchModel: ObservableObject {
    @Published var items: [CoachConsultationRow] = []
    @Published var loading = false
    @Published var errorText: String?
    /// 对齐 Android 的三态筛选。
    @Published var filter = "open"

    var filtered: [CoachConsultationRow] {
        switch filter {
        case "open":
            return items.filter { $0.status == "open" || $0.status == "pending" }
        case "active":
            return items.filter { $0.status == "replied" || $0.status == "in_progress" }
        default:
            return items.filter { $0.status == "closed" || $0.status == "cancelled" }
        }
    }

    func load(session: SessionStore) async {
        guard let token = session.token, !token.isEmpty else { return }
        loading = true
        errorText = nil
        defer { loading = false }
        do {
            let payload = try await APIClient.payload(
                "/api/v1/professional/consultations?limit=50",
                token: token, language: session.language)
            let data = APIClient.dict(payload)
            items = data.listOfDicts("items").compactMap { item in
                guard let id = item.str("id"), !id.isEmpty else { return nil }
                let title = item.str("title") ?? item.str("coach_name")
                    ?? L10n.t("coach.consult.untitled", session.language)
                var createdAt = item.str("created_at") ?? ""
                createdAt = createdAt.replacingOccurrences(of: "T", with: " ")
                if createdAt.count > 16 { createdAt = String(createdAt.prefix(16)) }
                return CoachConsultationRow(
                    id: id,
                    title: title,
                    question: item.str("question") ?? "",
                    status: item.str("status") ?? "open",
                    memberName: item.str("member_name") ?? item.str("user_name") ?? "",
                    createdAt: createdAt)
            }
        } catch {
            errorText = APIClient.clean(error.localizedDescription)
            items = []
        }
    }
}
