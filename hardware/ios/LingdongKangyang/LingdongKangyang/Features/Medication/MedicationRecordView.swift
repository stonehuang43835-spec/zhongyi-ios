import SwiftUI
import UniformTypeIdentifiers

/// 每日用药记录（iOS）——对齐 Android `MedicationRecordActivity`（590 行）。
///
/// 功能与内容 100% 对齐 Android，布局按 iOS 平台惯例（Form/NavigationStack 风格）。
///
/// 入口：首页 → 我的康养 → AI 今日行动 → 用药提醒。
/// - 按日记录，一天可多条；日期时间默认「现在」，可修改；
/// - 支持上传处方图片/文档，自动解析成文字（复用文档解析链路，`doc_type=prescription`）；
/// - 保存后端自动完成当天「用药提醒」（响应 `reminder_completed`）。
/// 接口：`/api/v1/records/members/{id}/medication-records`（GET/POST/DELETE）。
///
/// ⚠️ 环境说明：Windows 无 Xcode，本文件仅为**静态实现**，编译与真机验证须由 CI（macos-latest）完成。
struct MedicationRecordView: View {
    @EnvironmentObject private var session: SessionStore
    @StateObject private var model = MedicationRecordModel()

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(
                        eyebrow: L10n.t("medication.eyebrow", session.language),
                        title: L10n.t("medication.title", session.language),
                        subtitle: L10n.t("medication.subtitle", session.language))

                    if model.memberId.isEmpty {
                        EmptyState(
                            icon: "person.crop.circle.badge.exclamationmark",
                            title: L10n.t("medication.noMember", session.language))
                    } else {
                        formCard
                        recordsCard
                    }

                    if let toast = model.toast {
                        Banner(text: toast, tone: model.toastIsError ? Tokens.hermes : Tokens.green)
                    }
                }
                .padding(Tokens.padding)
                .padding(.bottom, 28)
            }
        }
        .navigationTitle(L10n.t("medication.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load(session: session) }
    }

    // MARK: - 新增表单

    private var formCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: L10n.t("medication.new", session.language))

            // 日期时间：默认「现在」，点击修改（对应 Android 的 DatePickerHelper + TimePickerDialog）
            Button {
                model.showPicker = true
            } label: {
                HStack(spacing: 6) {
                    Text(model.recordDate + "  " + model.recordTime)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Tokens.purpleDeep)
                    Spacer()
                    Text(L10n.t("medication.editTime", session.language))
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.purple)
                }
            }
            .buttonStyle(.plain)

            InputField(
                placeholder: L10n.t("medication.placeholder", session.language),
                text: $model.content)

            // 已上传文件状态（对应 Android 的「已上传：x（已解析/未识别文字）」）
            // 注意：原先把它写成三层嵌套三元 + 字符串拼接，CI 报
            // "unable to type-check this expression in reasonable time"，
            // 因此抽成 `uploadStatusText` 计算属性（单一表达式，编译器好推断）。
            if !model.pendingFileName.isEmpty {
                Text(uploadStatusText(model.pendingFileName))
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.green)
            }

            // 上传处方（对应 Android pickFile → uploadFile → pollParsed）
            Button {
                model.showFilePicker = true
            } label: {
                Text(model.uploading
                     ? L10n.t("medication.uploading", session.language)
                     : L10n.t("medication.upload", session.language))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Tokens.purpleDeep)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 42)
                    .background(Tokens.lavender)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(model.uploading)

            PrimaryButton(
                title: model.saving
                    ? L10n.t("medication.saving", session.language)
                    : L10n.t("medication.save", session.language),
                enabled: !model.saving && !model.uploading
            ) {
                Task { await model.save(session: session) }
            }
        }
        .padding(Tokens.padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.card)
        .clipShape(RoundedRectangle(cornerRadius: Tokens.radius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Tokens.radius, style: .continuous)
            .stroke(Tokens.border, lineWidth: 1))
        .fileImporter(
            isPresented: $model.showFilePicker,
            allowedContentTypes: [.image, .pdf, .plainText, .data],
            allowsMultipleSelection: false
        ) { result in
            Task { await model.handleFile(result, session: session) }
        }
        .sheet(isPresented: $model.showPicker) {
            MedicationDateTimeSheet(
                date: $model.recordDate,
                time: $model.recordTime,
                language: session.language)
        }
    }

    // MARK: - 记录列表

    private var recordsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L10n.t("medication.records", session.language))
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Tokens.ink)
                Spacer()
                Text("\(model.records.count) " + L10n.t("medication.countUnit", session.language))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Tokens.purpleDeep)
            }

            if model.records.isEmpty {
                Text(L10n.t("medication.empty", session.language))
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
                    .padding(.top, 6)
            } else {
                ForEach(Array(model.records.enumerated()), id: \.offset) { pair in
                    let item = pair.element
                    Divider().overlay(Tokens.border)
                    HStack(alignment: .top, spacing: 8) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text((item.str("record_date") ?? "") + " " + (item.str("record_time") ?? ""))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Tokens.ink)
                            Text((item.str("content")?.isEmpty == false)
                                 ? item.str("content")!
                                 : L10n.t("medication.uploadedPrescription", session.language))
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.sub)
                            if item.str("parsed_text")?.isEmpty == false {
                                Text(L10n.t("medication.parsed", session.language))
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.green)
                            }
                        }
                        Spacer()
                        if let id = item.str("id"), !id.isEmpty {
                            Button(role: .destructive) {
                                model.pendingDeleteId = id
                            } label: {
                                Text(L10n.t("common.delete", session.language))
                                    .font(.system(size: 11))
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(Tokens.hermes)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            if model.loading {
                LoadingBar()
            }
        }
        .padding(Tokens.padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.card)
        .clipShape(RoundedRectangle(cornerRadius: Tokens.radius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Tokens.radius, style: .continuous)
            .stroke(Tokens.border, lineWidth: 1))
        .alert(
            L10n.t("medication.deleteTitle", session.language),
            isPresented: Binding(
                get: { model.pendingDeleteId != nil },
                set: { if !$0 { model.pendingDeleteId = nil } })
        ) {
            Button(L10n.t("common.delete", session.language), role: .destructive) {
                if let id = model.pendingDeleteId {
                    Task { await model.delete(id: id, session: session) }
                }
            }
            Button(L10n.t("common.cancel", session.language), role: .cancel) {
                model.pendingDeleteId = nil
            }
        } message: {
            Text(L10n.t("medication.deleteMessage", session.language))
        }
    }

    /// 「已上传：<文件名>（已解析 / 未识别文字）」。
    ///
    /// 抽成独立方法是为了让编译器能推断 —— 内联的三层三元 + 字符串拼接
    /// 在 CI 上直接报 `unable to type-check this expression in reasonable time`。
    private func uploadStatusText(_ fileName: String) -> String {
        let parsedLabel = model.pendingParsedText.isEmpty
            ? L10n.t("medication.notParsed", session.language)
            : L10n.t("medication.parsed", session.language)
        let prefix = L10n.t("medication.uploaded", session.language)
        return prefix + "：" + fileName + "（" + parsedLabel + "）"
    }
}

// MARK: - 日期时间选择

/// 对应 Android `DatePickerHelper` + `TimePickerDialog`（页内弹窗，非跳页）。
private struct MedicationDateTimeSheet: View {
    @Binding var date: String
    @Binding var time: String
    /// 由父视图传入，避免本视图自己读 session 造成双重数据源。
    let language: String
    @Environment(\.dismiss) private var dismiss

    @State private var pickedDate = Date()
    @State private var pickedTime = Date()

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                DatePicker("", selection: $pickedDate, displayedComponents: .date)
                    .datePickerStyle(.compact)
                    .labelsHidden()
                DatePicker("", selection: $pickedTime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.compact)
                    .labelsHidden()
                Spacer()
            }
            .padding(Tokens.padding)
            .navigationTitle(L10n.t("medication.editTime", language))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("common.cancel", language)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t("common.confirm", language)) {
                        let df = DateFormatter()
                        df.locale = Locale(identifier: "en_US_POSIX")
                        df.dateFormat = "yyyy-MM-dd"
                        date = df.string(from: pickedDate)
                        df.dateFormat = "HH:mm"
                        time = df.string(from: pickedTime)
                        dismiss()
                    }
                }
            }
            .onAppear {
                let df = DateFormatter()
                df.locale = Locale(identifier: "en_US_POSIX")
                df.dateFormat = "yyyy-MM-dd HH:mm"
                pickedDate = df.date(from: date + " " + time) ?? Date()
                pickedTime = pickedDate
            }
        }
        .presentationDetents([.height(300)])
    }
}

// MARK: - 状态与请求

/// 逐条对齐 Android 的字段与行为：
/// 表单(formDate/formTime/contentInput/pendingDocumentId/pendingParsedText/pendingFileName)、
/// 记录列表、保存/删除、上传后轮询解析（最多 20 次 × 1.5s）。
@MainActor
final class MedicationRecordModel: ObservableObject {
    @Published var memberId = ""
    @Published var records: [[String: Any]] = []
    @Published var recordDate = ""
    @Published var recordTime = ""
    @Published var content = ""
    @Published var pendingDocumentId = ""
    @Published var pendingParsedText = ""
    @Published var pendingFileName = ""
    @Published var uploading = false
    @Published var saving = false
    @Published var loading = false
    @Published var toast: String?
    @Published var toastIsError = false
    @Published var showPicker = false
    @Published var showFilePicker = false
    @Published var pendingDeleteId: String?

    private var token: String { storedToken }
    private var language: String { storedLanguage }
    private var storedToken = ""
    private var storedLanguage = "zh-CN"

    private static let dayFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd"
        return df
    }()

    private static let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "HH:mm"
        return df
    }()

    /// 对应 Android `resetFormTime()`：默认当前日期时间。
    private func resetFormTime() {
        let now = Date()
        recordDate = Self.dayFormatter.string(from: now)
        recordTime = Self.timeFormatter.string(from: now)
    }

    private func flash(_ text: String, isError: Bool = false) {
        toast = text
        toastIsError = isError
    }

    func load(session: SessionStore) async {
        storedToken = session.token ?? ""
        storedLanguage = session.language
        if memberId.isEmpty { memberId = session.memberId ?? "" }
        if recordDate.isEmpty { resetFormTime() }
        await refreshRecords()
    }

    private func refreshRecords() async {
        guard !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        do {
            let payload = try await APIClient.payload(
                "/api/v1/records/members/\(memberId)/medication-records?limit=100",
                token: token, language: language)
            let dict = APIClient.dict(payload)
            records = dict.listOfDicts("items")
        } catch {
            flash(localized("medication.loadFailed") + "：" + error.localizedDescription, isError: true)
            records = []
        }
    }

    func save(session: SessionStore) async {
        guard !saving else { return }
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty && pendingParsedText.isEmpty && pendingDocumentId.isEmpty {
            flash(localized("medication.needContent"), isError: true)
            return
        }
        saving = true
        defer { saving = false }

        // 字段与 Android 完全一致：content/record_date/record_time/source[/document_id, parsed_text]
        var body: [String: Any] = [
            "content": trimmed.isEmpty ? pendingParsedText : trimmed,
            "record_date": recordDate,
            "record_time": recordTime,
            "source": "manual",
        ]
        if !pendingDocumentId.isEmpty { body["document_id"] = pendingDocumentId }
        if !pendingParsedText.isEmpty { body["parsed_text"] = pendingParsedText }

        do {
            let payload = try await APIClient.payload(
                "/api/v1/records/members/\(memberId)/medication-records",
                method: "POST", body: body, token: token, language: language)
            let data = APIClient.dict(payload)
            let done = data.flag("reminder_completed")
            flash(done ? localized("medication.savedWithReminder") : localized("medication.saved"))
            content = ""
            pendingDocumentId = ""
            pendingParsedText = ""
            pendingFileName = ""
            resetFormTime()
            await refreshRecords()
        } catch {
            flash(APIClient.clean(error.localizedDescription), isError: true)
        }
    }

    func delete(id: String, session: SessionStore) async {
        pendingDeleteId = nil
        do {
            _ = try await APIClient.payload(
                "/api/v1/records/members/\(memberId)/medication-records/\(id)",
                method: "DELETE", token: token, language: language)
            flash(localized("medication.deleted"))
            await refreshRecords()
        } catch {
            flash(APIClient.clean(error.localizedDescription), isError: true)
        }
    }

    // MARK: - 上传处方（对应 Android uploadFile + pollParsed）

    func handleFile(_ result: Result<[URL], Error>, session: SessionStore) async {
        guard case .success(let urls) = result, let url = urls.first else {
            if case .failure(let error) = result {
                flash(localized("medication.uploadFailed") + "：" + error.localizedDescription,
                      isError: true)
            }
            return
        }
        // 安全作用域访问（iOS 选择器返回的 URL 需显式开启）
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        let name = url.lastPathComponent
        uploading = true
        defer { uploading = false }

        do {
            let data = try Data(contentsOf: url)
            let payload = try await APIClient.uploadDocument(
                memberId: memberId,
                fileData: data,
                fileName: name,
                docType: "prescription",     // 与 Android 完全一致
                token: token, language: language)
            let doc = APIClient.dict(payload)
            pendingDocumentId = doc.str("id") ?? ""
            pendingFileName = name
            pendingParsedText = ""
            flash(localized("medication.uploadedParsing"))
            if !pendingDocumentId.isEmpty {
                await pollParsed(documentId: pendingDocumentId, attempt: 0)
            }
        } catch {
            flash(localized("medication.uploadFailed") + "：" + APIClient.clean(error.localizedDescription),
                  isError: true)
        }
    }

    /// 轮询解析结果（Android：最多 20 次、间隔 1.5s；失败静默，不影响手动填写）。
    private func pollParsed(documentId: String, attempt: Int) async {
        guard attempt <= 20 else { return }
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        do {
            let payload = try await APIClient.payload(
                "/api/v1/records/documents/\(documentId)", token: token, language: language)
            let doc = APIClient.dict(payload)
            let status = doc.str("status") ?? ""
            if status == "parsed" || status == "failed" {
                let raw = doc.str("raw_text") ?? ""
                if !raw.isEmpty {
                    pendingParsedText = raw
                    if content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        content = String(raw.prefix(200))
                    }
                } else if status == "failed" {
                    flash(localized("medication.parseFailed"), isError: true)
                }
                return
            }
            await pollParsed(documentId: documentId, attempt: attempt + 1)
        } catch {
            // 静默：解析是增强项（与 Android 一致）
        }
    }

    private func localized(_ key: String) -> String {
        L10n.t(key, storedLanguage)
    }
}
