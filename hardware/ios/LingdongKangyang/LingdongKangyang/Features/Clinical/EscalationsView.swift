import SwiftUI

struct EscalationsView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var items: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?
    @State private var selected: EscalationBox?
    // 2026-12-15（第 83 轮）：提交求助表单（对齐 Android）
    @State private var formLevel = "urgent"
    @State private var formReason = ""
    @State private var formContact = ""
    @State private var submitting = false
    @State private var submitStatus: String?
    @State private var showSubmitForm = false

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    HeroCard {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("转人工 · 安全求助")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(Tokens.ink)
                            Text("需要支持与转接")
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    // 2026-12-15：对齐 Android —— 心理危机提示 + 求助记录分节
                    HeroCard {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("心理危机")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Tokens.hermes)
                            Text("若出现危及自身或他人的情况，请立即拨打 120 或联系当地心理危机干预热线。")
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    submitFormCard
                    Text("我的求助记录")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                        .padding(.top, 4)
                    if loading && items.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("正在为你连接康养师…")
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.sub)
                            LoadingBar()
                        }
                    } else if items.isEmpty {
                        HeroCard { EmptyState(icon: "person.2.badge.gearshape",
                                   title: "还没有求助记录。遇到需要支持的时候，可以在这里提交。") }
                    } else {
                        ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                            Button { selected = EscalationBox(value: item) } label: { row(item) }
                                .buttonStyle(.plain)
                        }
                    }
                    if let errorText {
                        Banner(text: errorText.isEmpty ? "求助记录暂不可用" : errorText)
                    }
                }
                .padding(16)
            }
            .refreshable { await load() }
        }
        .navigationTitle("求助申请")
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
                        Chip(text: Self.Text("状态：" + statusLabel(status)), tint: status.contains("closed") || status.contains("done") ? Tokens.green : Tokens.purple)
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
    /// 提交求助（POST /api/v1/clinical/escalations）。
    /// 对齐 Android：level / source="chat" / reason / contact(可选)。
    private func submitEscalation() async {
        let text = formReason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            submitStatus = "请先写下需要帮助的内容"
            return
        }
        submitting = true
        submitStatus = nil
        defer { submitting = false }

        var body: [String: Any] = [
            "level": formLevel,
            "source": "chat",
            "reason": text,
        ]
        let phone = formContact.trimmingCharacters(in: .whitespacesAndNewlines)
        if !phone.isEmpty { body["contact"] = phone }

        do {
            let raw = try await APIClient.payload(
                "/api/v1/clinical/escalations",
                method: "POST",
                body: body,
                token: session.token,
                language: session.language)
            let data = APIClient.dict(raw)
            let newId = data.str("id") ?? "已创建"
            submitStatus = "已提交，工单号：" + newId
            formReason = ""
            formContact = ""
            showSubmitForm = false
            await load()
        } catch {
            submitStatus = "提交信息格式有误"
        }
    }

    /// 提交求助表单（对齐 Android `UserEscalationActivity` 的表单）。
    @ViewBuilder
    private var submitFormCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    withAnimation { showSubmitForm.toggle() }
                } label: {
                    HStack {
                        Text(showSubmitForm ? "收起求助表单" : "提交求助")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Tokens.purpleDeep)
                        Spacer()
                        Image(systemName: showSubmitForm ? "chevron.up" : "chevron.down")
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                    }
                }
                .buttonStyle(.plain)

                if showSubmitForm {
                    // level 选择（Android：urgent 默认 / crisis）
                    HStack(spacing: 8) {
                        levelChip("urgent", "尽快")
                        levelChip("crisis", "我想申请")
                    }

                    TextField("现在最需要帮助的是什么？", text: $formReason, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .padding(8)
                        .background(Tokens.lavender)
                        .clipShape(RoundedRectangle(cornerRadius: 10))

                    TextField("联系电话（选填，方便康养师联系）", text: $formContact)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .keyboardType(.phonePad)
                        .padding(8)
                        .background(Tokens.lavender)
                        .clipShape(RoundedRectangle(cornerRadius: 10))

                    Button {
                        Task { await submitEscalation() }
                    } label: {
                        Text(submitting ? "提交中…" : "提交求助")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .background(Tokens.purple)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(submitting)

                    if let submitStatus {
                        Text(submitStatus)
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func levelChip(_ value: String, _ label: String) -> some View {
        Button {
            formLevel = value
        } label: {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(formLevel == value ? .white : Tokens.purpleDeep)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(formLevel == value ? Tokens.purple : Tokens.lavender)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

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
