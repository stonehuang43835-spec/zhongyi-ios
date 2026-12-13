import SwiftUI

/// 家人留言与节日（iOS）——逐字对齐 Android `FamilyCareActivity`（195 行）。
///
/// 两块内容：
/// ① 家人留言（`GET/POST /api/v1/care/messages`，最多 20 条）；
/// ② 即将到来（45 天内）的节日/生日（`GET /api/v1/care/celebrations`）。
///
/// ⚠️ Windows 无 Xcode，本文件为**静态实现**，编译/真机验证须由 CI（macos-latest）完成。
struct FamilyCareView: View {
    @EnvironmentObject private var session: SessionStore
    @StateObject private var model = FamilyCareModel()

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    PageHeader(
                        eyebrow: L10n.t("familycare.eyebrow", session.language),
                        title: L10n.t("familycare.title", session.language))
                    Text(model.status)
                        .font(.system(size: 12))
                        .foregroundStyle(model.statusIsError ? Tokens.hermes : Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)

                    messagesCard
                    celebrationsCard
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
            .refreshable { await model.reload(session: session) }
        }
        .navigationTitle(L10n.t("familycare.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load(session: session) }
    }

    // MARK: 家人留言卡

    private var messagesCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: L10n.t("familycare.messages", session.language))

                if model.messages.isEmpty {
                    Text(L10n.t("familycare.messages.empty", session.language))
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                } else {
                    ForEach(Array(model.messages.enumerated()), id: \.offset) { _, item in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(item.who)：\(item.text)")
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(item.when)
                                .font(.system(size: 9))
                                .foregroundStyle(Tokens.muted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 4)
                        Divider().overlay(Tokens.border)
                    }
                }

                InputField(placeholder: L10n.t("familycare.inputHint", session.language),
                           text: $model.draft)
                    .padding(.top, 4)

                PrimaryButton(title: model.sending
                              ? L10n.t("familycare.sending", session.language)
                              : L10n.t("familycare.send", session.language),
                              enabled: !model.sending) {
                    Task { await model.send(session: session) }
                }
            }
        }
    }

    // MARK: 节日卡

    private var celebrationsCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: L10n.t("familycare.celebrations", session.language))

                if model.celebrations.isEmpty {
                    Text(L10n.t("familycare.celebrations.empty", session.language))
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                } else {
                    ForEach(Array(model.celebrations.enumerated()), id: \.offset) { _, item in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.headline(language: session.language))
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(Tokens.ink)
                            Text(item.detail)
                                .font(.system(size: 9))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                            if !item.suggestion.isEmpty {
                                Text(L10n.t("familycare.suggestion", session.language)
                                     + "：" + item.suggestion)
                                    .font(.system(size: 9))
                                    .foregroundStyle(Tokens.purpleDeep)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 6)
                        Divider().overlay(Tokens.border)
                    }
                }
            }
        }
    }
}

// MARK: - 模型

/// 一条留言（对齐 Android renderMessages 的字段）。
struct FamilyCareMessage {
    let who: String
    let text: String
    let when: String
}

/// 一条节日/生日（对齐 Android renderCelebrations 的字段）。
struct FamilyCareCelebration {
    let title: String
    let date: String
    let daysUntil: Int
    let text: String
    let suggestion: String

    var detail: String { date + "  " + text }

    func headline(language: String) -> String {
        let when: String
        if daysUntil == 0 {
            when = L10n.t("familycare.today", language)
        } else {
            when = "\(daysUntil) " + L10n.t("familycare.daysLater", language)
        }
        return title + " · " + when
    }
}

@MainActor
final class FamilyCareModel: ObservableObject {
    @Published var status = ""
    @Published var statusIsError = false
    @Published var messages: [FamilyCareMessage] = []
    @Published var celebrations: [FamilyCareCelebration] = []
    @Published var draft = ""
    @Published var sending = false

    private var session: SessionStore?

    func load(session: SessionStore) async {
        self.session = session
        guard let memberId = session.memberId, !memberId.isEmpty else {
            status = L10n.t("familycare.needLogin", session.language)
            statusIsError = true
            return
        }
        status = L10n.t("familycare.loading", session.language)
        statusIsError = false
        await loadMessages(session: session)
        await loadCelebrations(session: session)
        if !statusIsError {
            status = ""
        }
    }

    func reload(session: SessionStore) async {
        await load(session: session)
    }

    private func loadMessages(session: SessionStore) async {
        do {
            let payload = try await APIClient.payload(
                "/api/v1/care/messages?limit=20",
                token: session.token, language: session.language)
            let data = APIClient.dict(payload)
            messages = data.listOfDicts("items").map { item in
                let who = item.str("from_name") ?? L10n.t("familycare.family", session.language)
                var when = item.str("created_at") ?? ""
                // 对齐 Android：截取 MM-DD HH:MM
                if when.count >= 16 {
                    let start = when.index(when.startIndex, offsetBy: 5)
                    let end = when.index(when.startIndex, offsetBy: 16)
                    when = String(when[start..<end]).replacingOccurrences(of: "T", with: " ")
                }
                return FamilyCareMessage(who: who, text: item.str("text") ?? "", when: when)
            }
        } catch {
            status = L10n.t("familycare.messagesFailed", session.language)
                + "：" + APIClient.clean(error.localizedDescription)
            statusIsError = true
            messages = []
        }
    }

    private func loadCelebrations(session: SessionStore) async {
        do {
            let payload = try await APIClient.payload(
                "/api/v1/care/celebrations",
                token: session.token, language: session.language)
            let data = APIClient.dict(payload)
            celebrations = data.listOfDicts("items").map { item in
                FamilyCareCelebration(
                    title: item.str("title") ?? "",
                    date: item.str("date") ?? "",
                    daysUntil: item.integer("days_until") ?? 0,
                    text: item.str("text") ?? "",
                    suggestion: item.str("suggestion") ?? "")
            }
        } catch {
            celebrations = []
            status = L10n.t("familycare.celebrationsFailed", session.language)
                + "：" + APIClient.clean(error.localizedDescription)
            statusIsError = true
        }
    }

    func send(session: SessionStore) async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            status = L10n.t("familycare.needText", session.language)
            statusIsError = true
            return
        }
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        sending = true
        defer { sending = false }
        do {
            _ = try await APIClient.payload(
                "/api/v1/care/messages",
                method: "POST",
                body: ["member_id": memberId,
                       "text": text,
                       "from_name": session.displayName],
                token: session.token, language: session.language)
            draft = ""
            status = L10n.t("familycare.sent", session.language)
            statusIsError = false
            await loadMessages(session: session)
        } catch {
            status = L10n.t("familycare.sendFailed", session.language)
                + "：" + APIClient.clean(error.localizedDescription)
            statusIsError = true
        }
    }
}
