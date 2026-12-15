import SwiftUI

/// 康养师 · 升级工单（iOS）—— 对齐 Android `CoachEscalationsActivity`（918 行）。
///
/// <p>**2026-12-14 第九轮重写**：此前本页只有 234 行、8 个元素，
/// 而 Android 有 918 行、55 条文案。经逐页元素比对确认这是**实质性功能缺失**，
/// 而非文案差异。本次按 Android 结构补齐：</p>
///
/// ① 工单统计（总数 / 待处理 / 处理中 / 已关闭）
/// ② 状态筛选（全部 / 待处理 / 处理中 / 已关闭）
/// ③ 工单卡片（级别徽标 + 状态徽标 + 原因 + 联系方式 + SLA + 创建时间）
/// ④ 工单详情弹层（级别/状态徽标、工单信息、处理记录时间线）
/// ⑤ 认领（`POST /assign`）
/// ⑥ 处理备注（必填，2000 字内，`POST /notes`）
/// ⑦ 处理结论（可选，500 字内）+ 关闭（`PATCH` 带 status=closed）
///
/// 接口（与 Android 完全一致）：
/// - `GET   /api/v1/clinical/escalations?status=&page=&page_size=`
/// - `GET   /api/v1/clinical/escalations/stats?scope=all`
/// - `GET   /api/v1/clinical/escalations/{id}`
/// - `POST  /api/v1/clinical/escalations/{id}/assign`
/// - `POST  /api/v1/clinical/escalations/{id}/notes`
/// - `PATCH /api/v1/clinical/escalations/{id}`
struct CoachEscalationsManageView: View {
    @EnvironmentObject private var session: SessionStore
    @StateObject private var model = CoachEscalationsManageModel()

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    PageHeader(
                        eyebrow: L10n.t("coach.esc.eyebrow", session.language),
                        title: L10n.t("coach.esc.title", session.language),
                        subtitle: L10n.t("coach.esc.subtitle", session.language))

                    statsCard
                    filterRow

                    if model.loading && model.items.isEmpty {
                        HeroCard { LoadingBar() }
                    } else if let error = model.errorText, model.items.isEmpty {
                        HeroCard {
                            VStack(spacing: 8) {
                                Banner(text: error, tone: Tokens.hermes)
                                GhostButton(title: L10n.t("common.retry", session.language),
                                            icon: "arrow.clockwise") {
                                    Task { await model.reload(session: session) }
                                }
                            }
                        }
                    } else if model.items.isEmpty {
                        HeroCard {
                            EmptyState(icon: "checkmark.seal",
                                       title: L10n.t("coach.esc.empty", session.language))
                        }
                    } else {
                        ForEach(model.items) { item in
                            ticketCard(item)
                        }
                    }

                    if let notice = model.notice {
                        Banner(text: notice, tone: model.noticeIsError ? Tokens.hermes : Tokens.green)
                    }

                    Text(L10n.t("coach.esc.hint", session.language))
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                }
                .padding(Tokens.padding)
                .padding(.bottom, 28)
            }
            .refreshable { await model.reload(session: session) }
        }
        .navigationTitle(L10n.t("coach.esc.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.reload(session: session) }
        // ④ 详情弹层
        .sheet(item: $model.detailItem) { item in
            CoachEscalationDetailSheet(item: item, language: session.language,
                                       onClose: { model.detailItem = nil })
        }
        // ⑥⑦ 处理备注 + 处理结论
        .sheet(isPresented: $model.showCloseSheet) {
            CoachEscalationCloseSheet(model: model, session: session,
                                      language: session.language)
        }
    }

    // MARK: ① 工单统计

    private var statsCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: L10n.t("coach.esc.stats", session.language))
                HStack(spacing: 0) {
                    statCell(L10n.t("coach.esc.stats.total", session.language),
                             model.statsTotal, Tokens.purple)
                    statCell(L10n.t("coach.esc.stats.open", session.language),
                             model.statsOpen, Tokens.hermes)
                    statCell(L10n.t("coach.esc.stats.inProgress", session.language),
                             model.statsInProgress, Tokens.purpleDeep)
                    statCell(L10n.t("coach.esc.stats.closed", session.language),
                             model.statsClosed, Tokens.green)
                }
            }
        }
    }

    private func statCell(_ title: String, _ value: Int, _ tint: Color) -> some View {
        VStack(spacing: 3) {
            Text("\(value)")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(tint)
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(Tokens.sub)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: ② 状态筛选

    private var filterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(CoachEscalationsManageModel.filters, id: \.value) { f in
                    Button {
                        Task { await model.applyFilter(f.value, session: session) }
                    } label: {
                        Text(f.label(language: session.language))
                            .font(.system(size: 11, weight: model.filter == f.value ? .bold : .regular))
                            .foregroundStyle(model.filter == f.value ? Tokens.card : Tokens.sub)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(model.filter == f.value ? Tokens.purple : Tokens.card)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("coach.esc.filter.\(f.value.isEmpty ? "all" : f.value)")
                }
            }
            .padding(.horizontal, 2)
        }
    }

    // MARK: ③ 工单卡片

    private func ticketCard(_ item: CoachEscalationRow) -> some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    if !item.levelLabel(language: session.language).isEmpty {
                        Text(item.levelLabel(language: session.language))
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(item.levelTint)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(item.levelTint.opacity(0.14))
                            .clipShape(Capsule())
                    }
                    Chip(text: item.statusLabel(language: session.language),
                         tint: item.statusTint)
                    if item.isOverdue {
                        Text(L10n.t("coach.esc.overdue", session.language))
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Tokens.card)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Tokens.hermes)
                            .clipShape(Capsule())
                    }
                    Spacer()
                }

                Text(item.reason.isEmpty
                     ? L10n.t("coach.esc.noReason", session.language)
                     : item.reason)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)

                if !item.contact.isEmpty {
                    detailLine(L10n.t("coach.esc.contact", session.language), item.contact)
                }
                detailLine(L10n.t("coach.esc.createdAt", session.language),
                           item.createdText.isEmpty
                           ? L10n.t("coach.esc.timeUnknown", session.language)
                           : item.createdText)
                detailLine(L10n.t("coach.esc.assignee", session.language),
                           item.assignee.isEmpty
                           ? L10n.t("coach.esc.unassigned", session.language)
                           : item.assignee)
                if !item.slaText(language: session.language).isEmpty {
                    detailLine(L10n.t("coach.esc.sla", session.language),
                               item.slaText(language: session.language))
                }

                // 操作按钮
                HStack(spacing: 8) {
                    if item.status == "open" {
                        Button {
                            Task { await model.assign(item, session: session) }
                        } label: {
                            actionLabel(L10n.t("coach.esc.claim", session.language), "hand.raised")
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("coach.esc.claim.\(item.id)")
                    }
                    if item.status != "closed" {
                        Button {
                            model.beginClose(item)
                        } label: {
                            actionLabel(L10n.t("coach.esc.closeAction", session.language),
                                        "checkmark.circle")
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("coach.esc.close.\(item.id)")
                    }
                    Button {
                        Task { await model.openDetail(item, session: session) }
                    } label: {
                        actionLabel(L10n.t("coach.esc.detail", session.language), "doc.text")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("coach.esc.detail.\(item.id)")
                }
                .padding(.top, 2)
            }
        }
    }

    private func detailLine(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Text(label + "：")
                .font(.system(size: 11))
                .foregroundStyle(Tokens.sub)
            Text(value)
                .font(.system(size: 11))
                .foregroundStyle(Tokens.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
    }

    private func actionLabel(_ title: String, _ icon: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 12))
            Text(title).font(.system(size: 12, weight: .medium))
        }
        .foregroundStyle(Tokens.purpleDeep)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 38)
        .background(Tokens.lavender)
        .clipShape(Capsule())
    }
}

// MARK: - ④ 工单详情弹层

/// 对齐 Android `showDetailDialog`：级别/状态徽标 + 工单信息 + 处理记录时间线。
private struct CoachEscalationDetailSheet: View {
    let item: CoachEscalationRow
    let language: String
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                Tokens.background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 6) {
                                    if !item.levelLabel(language: language).isEmpty {
                                        Text(item.levelLabel(language: language))
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundStyle(item.levelTint)
                                            .padding(.horizontal, 8).padding(.vertical, 3)
                                            .background(item.levelTint.opacity(0.14))
                                            .clipShape(Capsule())
                                    }
                                    Chip(text: item.statusLabel(language: language),
                                         tint: item.statusTint)
                                    Spacer()
                                }
                                Text(item.reason.isEmpty
                                     ? L10n.t("coach.esc.noReason", language) : item.reason)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(Tokens.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }

                        HeroCard {
                            VStack(alignment: .leading, spacing: 6) {
                                SectionTitle(title: L10n.t("coach.esc.info", language))
                                row(L10n.t("coach.esc.createdAt", language),
                                    item.createdText.isEmpty
                                    ? L10n.t("coach.esc.timeUnknown", language)
                                    : item.createdText)
                                row(L10n.t("coach.esc.assignee", language),
                                    item.assignee.isEmpty
                                    ? L10n.t("coach.esc.unassigned", language) : item.assignee)
                                if !item.contact.isEmpty {
                                    row(L10n.t("coach.esc.contact", language), item.contact)
                                }
                                if !item.slaText(language: language).isEmpty {
                                    row(L10n.t("coach.esc.sla", language),
                                        item.slaText(language: language))
                                }
                            }
                        }

                        HeroCard {
                            VStack(alignment: .leading, spacing: 6) {
                                SectionTitle(title: L10n.t("coach.esc.timeline", language))
                                if item.notes.isEmpty {
                                    Text(L10n.t("coach.esc.noNotes", language))
                                        .font(.system(size: 11))
                                        .foregroundStyle(Tokens.muted)
                                } else {
                                    ForEach(Array(item.notes.enumerated()), id: \.offset) { _, n in
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(n.text)
                                                .font(.system(size: 12))
                                                .foregroundStyle(Tokens.ink)
                                                .fixedSize(horizontal: false, vertical: true)
                                            Text((n.author.isEmpty
                                                  ? L10n.t("coach.esc.noteRecord",
                                                           language)
                                                  : n.author) + " · " + n.at)
                                                .font(.system(size: 10))
                                                .foregroundStyle(Tokens.muted)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.vertical, 4)
                                    }
                                }
                            }
                        }
                    }
                    .padding(Tokens.padding)
                }
            }
            .navigationTitle(L10n.t("coach.esc.detail", language))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t("common.done", language)) { onClose() }
                }
            }
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Text(label + "：").font(.system(size: 11)).foregroundStyle(Tokens.sub)
            Text(value).font(.system(size: 12)).foregroundStyle(Tokens.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
    }
}

// MARK: - ⑥⑦ 处理备注 + 处理结论

/// 对齐 Android：处理备注必填（≤2000 字）、处理结论可选（≤500 字），
/// 提交时先 `POST /notes` 再 `PATCH {status: closed}`。
private struct CoachEscalationCloseSheet: View {
    @ObservedObject var model: CoachEscalationsManageModel
    @ObservedObject var session: SessionStore
    let language: String

    var body: some View {
        NavigationStack {
            ZStack {
                Tokens.background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(L10n.t("coach.esc.closeHint", language))
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.sub)
                            .fixedSize(horizontal: false, vertical: true)

                        HeroCard {
                            VStack(alignment: .leading, spacing: 8) {
                                SectionTitle(title: L10n.t("coach.esc.note.title", language))
                                InputField(
                                    placeholder: L10n.t("coach.esc.note.placeholder", language),
                                    text: $model.noteDraft)
                                Text("\(model.noteDraft.count)/2000")
                                    .font(.system(size: 10))
                                    .foregroundStyle(model.noteDraft.count > 2000
                                                     ? Tokens.hermes : Tokens.muted)
                                    .frame(maxWidth: .infinity, alignment: .trailing)

                                SectionTitle(title: L10n.t("coach.esc.conclusion.title", language))
                                    .padding(.top, 4)
                                InputField(
                                    placeholder: L10n.t("coach.esc.conclusion.placeholder", language),
                                    text: $model.conclusionDraft)
                                Text("\(model.conclusionDraft.count)/500")
                                    .font(.system(size: 10))
                                    .foregroundStyle(model.conclusionDraft.count > 500
                                                     ? Tokens.hermes : Tokens.muted)
                                    .frame(maxWidth: .infinity, alignment: .trailing)

                                if !model.closeError.isEmpty {
                                    Banner(text: model.closeError, tone: Tokens.hermes)
                                }

                                PrimaryButton(
                                    title: model.closing
                                    ? L10n.t("coach.esc.closing", language)
                                    : L10n.t("coach.esc.confirmClose", language),
                                    enabled: !model.closing) {
                                    Task { await model.confirmClose(session: session, language: language) }
                                }
                                .padding(.top, 4)
                            }
                        }
                    }
                    .padding(Tokens.padding)
                }
            }
            .navigationTitle(L10n.t("coach.esc.closeAction", language))
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
