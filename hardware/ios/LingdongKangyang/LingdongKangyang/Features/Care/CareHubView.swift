import SwiftUI

/// 康养关怀（与 Android「我的 → 本周小结/报平安/家人留言与节日/紧急求助/方言/隐私/倦怠/转介单」对齐）。
/// 注意：Windows 无 Xcode，本页为静态实现，需 CI/真机验证。
struct CareHubView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var weekly: [String: Any] = [:]
    @State private var messages: [[String: Any]] = []
    @State private var celebrations: [[String: Any]] = []
    @State private var burnout: [String: Any] = [:]
    @State private var referral: [String: Any] = [:]
    @State private var dialect: String = "mandarin"
    @State private var locationEnabled = true
    @State private var answers: [String: Int] = [:]
    @State private var loading = false
    @State private var toast: String?
    @State private var confirmSos = false

    private var api: CareAPI { CareAPI(token: session.token ?? "", language: session.language) }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    weeklyCard
                    checkInCard
                    sosCard
                    dialectCard
                    privacyCard
                    burnoutCard
                    referralCard
                    messagesCard
                    celebrationsCard
                    if let toast { Banner(text: toast) }
                }
                .padding(16)
                .padding(.bottom, 24)
            }
            .refreshable { await load() }
        }
        .navigationTitle("康养关怀")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .alert(L10n.t("care.sos.confirm", session.language), isPresented: $confirmSos) {
            Button(L10n.t("care.withdraw", session.language), role: .cancel) {}
            Button(L10n.t("care.sos.action", session.language), role: .destructive) { Task { await sendSos() } }
        } message: {
            Text(L10n.t("care.sos.hint", session.language))
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("CARE").font(.system(size: 11, weight: .bold)).tracking(1.2)
                .foregroundStyle(Tokens.purple)
            Text(L10n.t("care.title", session.language)).font(.system(size: 26, weight: .bold)).foregroundStyle(Tokens.ink)
            Text("本周小结、报平安、家人留言与节日，都在这里。")
                .font(.system(size: 13)).foregroundStyle(Tokens.sub)
        }
    }

    private var weeklyCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.t("care.week", session.language)).font(.system(size: 15, weight: .semibold))
                Text((weekly["headline"] as? String) ?? (loading ? "正在读取…" : "暂无内容"))
                    .font(.system(size: 17, weight: .medium))
                if let line = weekly["one_line"] as? String, !line.isEmpty {
                    Text(line).font(.system(size: 12)).foregroundStyle(Tokens.sub)
                }
                ForEach(Array(((weekly["items"] as? [String]) ?? []).prefix(5)), id: \.self) { item in
                    Text("· \(item)").font(.system(size: 12))
                }
                if let suggestion = weekly["suggestion"] as? String, !suggestion.isEmpty {
                    Text("下周一条建议：\(suggestion)").font(.system(size: 12)).foregroundStyle(Tokens.sub)
                }
            }
        }
    }

    private var checkInCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.t("care.checkin", session.language)).font(.system(size: 15, weight: .semibold))
                Text(L10n.t("care.checkin.hint", session.language))
                    .font(.system(size: 12)).foregroundStyle(Tokens.sub)
                HStack(spacing: 8) {
                    ForEach([("wake", "care.wake"), ("leave", "care.leave"), ("return", "care.return"), ("safe", "care.safe")], id: \.0) { item in
                        Button(L10n.t(item.1, session.language)) { Task { await checkIn(item.0) } }
                            .buttonStyle(.bordered)
                            .font(.system(size: 12))
                    }
                }
            }
        }
    }

    private var sosCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.t("care.sos", session.language)).font(.system(size: 15, weight: .semibold))
                Text(L10n.t("care.sos.hint", session.language))
                    .font(.system(size: 12)).foregroundStyle(Tokens.sub)
                Button(L10n.t("care.sos.action", session.language)) { confirmSos = true }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .font(.system(size: 12))
            }
        }
    }

    private var dialectCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.t("care.dialect", session.language)).font(.system(size: 15, weight: .semibold))
                Text(L10n.t("care.dialect.hint", session.language))
                    .font(.system(size: 12)).foregroundStyle(Tokens.sub)
                HStack(spacing: 8) {
                    ForEach([("mandarin", "care.dialect.mandarin"), ("yue", "care.dialect.yue"), ("sichuan", "care.dialect.sichuan")], id: \.0) { item in
                        Button(L10n.t(item.1, session.language)) { Task { await saveDialect(item.0) } }
                            .buttonStyle(.bordered)
                            .tint(dialect == item.0 ? Tokens.purple : .gray)
                            .font(.system(size: 12))
                    }
                }
            }
        }
    }

    private var privacyCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.t("care.privacy", session.language)).font(.system(size: 15, weight: .semibold))
                Text(L10n.t("care.privacy.hint", session.language))
                    .font(.system(size: 12)).foregroundStyle(Tokens.sub)
                HStack {
                    Text("\(L10n.t("care.location", session.language))：\(locationEnabled ? L10n.t("care.on", session.language) : L10n.t("care.off", session.language))").font(.system(size: 13))
                    Spacer()
                    Button(locationEnabled ? L10n.t("care.withdraw", session.language) : L10n.t("care.regrant", session.language)) { Task { await togglePrivacy() } }
                        .buttonStyle(.bordered)
                        .font(.system(size: 12))
                }
            }
        }
    }

    private var burnoutCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.t("care.burnout", session.language)).font(.system(size: 15, weight: .semibold))
                Text(L10n.t("care.burnout.hint", session.language))
                    .font(.system(size: 12)).foregroundStyle(Tokens.sub)
                if let last = burnout["last"] as? [String: Any], let score = last["score"] as? Int {
                    Text("最近一次：\(score)/\(burnout["max_score"] as? Int ?? 24)")
                        .font(.system(size: 12)).foregroundStyle(Tokens.sub)
                }
                ForEach(Array(((burnout["questions"] as? [[String: Any]]) ?? []).enumerated()), id: \.offset) { pair in
                    let question = pair.element
                    let id = question["id"] as? String ?? ""
                    VStack(alignment: .leading, spacing: 4) {
                        Text(question["text"] as? String ?? "").font(.system(size: 12))
                        Picker("", selection: Binding(
                            get: { answers[id] ?? 0 },
                            set: { answers[id] = $0 })) {
                            Text("从不").tag(0)
                            Text("偶尔").tag(1)
                            Text("有时").tag(2)
                            Text("经常").tag(3)
                            Text("总是").tag(4)
                        }
                        .pickerStyle(.segmented)
                    }
                }
                Button(L10n.t("care.submit", session.language)) { Task { await submitBurnout() } }
                    .buttonStyle(.bordered)
                    .font(.system(size: 12))
            }
        }
    }

    /// 就医转介单（对齐 Android `ReferralActivity.render` + `share`）。
    ///
    /// 后端 `/api/v1/care/referral` 返回：
    ///   · `sections[{title, lines[]}]` —— 主页内容
    ///   · `questions[]`               —— 「想请教医生」清单
    ///   · `disclaimer`                —— 底部小字
    ///   · `text`                      —— 分享用整页纯文本（Android 直接 ACTION_SEND）
    private var referralCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.t("care.referral", session.language))
                    .font(.system(size: 15, weight: .semibold))
                // 2026-12-15：对齐 Android ReferralActivity 的页面说明
                Text("把家里记的慢病、用药、指标、检查和症状整理成一页，就诊时直接给医生看。")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)

                if let sections = referral["sections"] as? [[String: Any]], !sections.isEmpty {
                    ForEach(Array(sections.enumerated()), id: \.offset) { pair in
                        let section = pair.element
                        Text(section["title"] as? String ?? "")
                            .font(.system(size: 13, weight: .semibold))
                        ForEach((section["lines"] as? [String]) ?? [], id: \.self) { line in
                            Text("· \(line)")
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.sub)
                        }
                    }
                } else {
                    Text("暂时没有可整理的内容。")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                }

                // 2026-12-15：对齐 Android render() 的「想请教医生」节
                if let questions = referral["questions"] as? [String], !questions.isEmpty {
                    Text("想请教医生")
                        .font(.system(size: 13, weight: .semibold))
                        .padding(.top, 4)
                    ForEach(questions, id: \.self) { q in
                        Text("· \(q)")
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                    }
                }

                // 对齐 Android 的 disclaimer 小字
                if let d = referral.str("disclaimer"), !d.isEmpty {
                    Text(d)
                        .font(.system(size: 9))
                        .foregroundStyle(Tokens.muted)
                        .padding(.top, 6)
                }

                // 对齐 Android share()：分享后端给的整页文本
                if !referralShareText.isEmpty {
                    ShareLink(item: referralShareText,
                              preview: SharePreview("就医转介单")) {
                        HStack(spacing: 6) {
                            Image(systemName: "square.and.arrow.up")
                            Text("分享给家人或医生")
                        }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Tokens.purpleDeep)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(Tokens.lavender)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 6)
                } else {
                    Text("还没有内容可以分享")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.muted)
                        .padding(.top, 6)
                }
            }
        }
    }

    /// 后端给的分享文本（Android 用 `page.optString("text","")`）。
    private var referralShareText: String {
        referral.str("text") ?? ""
    }

    private var messagesCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.t("care.messages", session.language)).font(.system(size: 15, weight: .semibold))
                if messages.isEmpty {
                    Text(L10n.t("care.no.messages", session.language))
                        .font(.system(size: 12)).foregroundStyle(Tokens.sub)
                } else {
                    ForEach(Array(messages.prefix(5).enumerated()), id: \.offset) { pair in
                        let item = pair.element
                        Text("\(item["sender_name"] as? String ?? "家人")：\(item["content"] as? String ?? "")")
                            .font(.system(size: 12))
                    }
                }
            }
        }
    }

    private var celebrationsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.t("care.festivals", session.language)).font(.system(size: 15, weight: .semibold))
                if celebrations.isEmpty {
                    Text(L10n.t("care.none.upcoming", session.language))
                        .font(.system(size: 12)).foregroundStyle(Tokens.sub)
                } else {
                    ForEach(Array(celebrations.prefix(5).enumerated()), id: \.offset) { pair in
                        let item = pair.element
                        let days = item["days_until"] as? Int
                        Text("\(item["title"] as? String ?? "") · \(item["date"] as? String ?? "")\(days != nil ? " · \(days!)天后" : "")")
                            .font(.system(size: 12))
                    }
                }
            }
        }
    }

    private func load() async {
        loading = true
        defer { loading = false }
        do {
            weekly = try await api.weeklyStory()
            messages = try await api.messages()
            celebrations = try await api.celebrations()
            burnout = try await api.burnout()
            referral = try await api.referral()
            let dialectData = try await api.dialect()
            dialect = dialectData["dialect"] as? String ?? "mandarin"
            let privacyData = try await api.privacy()
            locationEnabled = ((privacyData["location"] as? [String: Any])?["enabled"] as? Bool) ?? true
        } catch {
            toast = "加载失败：\(error.localizedDescription)"
        }
    }

    private func checkIn(_ type: String) async {
        do {
            _ = try await api.checkIn(type: type)
            toast = "已告诉家人"
        } catch {
            toast = "发送失败，请稍后再试"
        }
    }

    private func saveDialect(_ value: String) async {
        do {
            _ = try await api.saveDialect(value)
            dialect = value
            toast = "已保存"
        } catch {
            toast = "保存失败，请稍后再试"
        }
    }

    private func togglePrivacy() async {
        do {
            if locationEnabled { _ = try await api.withdrawLocation() } else { _ = try await api.grantLocation() }
            locationEnabled.toggle()
            toast = "已保存"
        } catch {
            toast = "保存失败，请稍后再试"
        }
    }

    private func submitBurnout() async {
        do {
            _ = try await api.submitBurnout(answers: answers)
            burnout = try await api.burnout()
            toast = "已提交"
        } catch {
            toast = "提交失败，请稍后再试"
        }
    }

    private func sendSos() async {
        do {
            _ = try await api.sos(message: "我在 iOS 端按了紧急求助")
            toast = "已通知家人"
        } catch {
            toast = "通知失败，请直接拨打家人电话或 120"
        }
    }
}

/// 与 Android 卡片风格一致的白底圆角容器。
private struct Card<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Tokens.card)
            .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
