import SwiftUI

/// 个人建档四步向导（2026-12-12 三端统一，见 docs/onboarding-parity-spec-2026-12-12.md）。
///
/// 与 Android `OnboardingActivity`、HarmonyOS `Index.onboardingView()` 完全一致：
///   STEP 01 基本信息与家庭 / STEP 02 健康情况 / STEP 03 病例记录 / STEP 04 体检记录（含文件上传）
///
/// 旧实现只有 1 屏（姓名/性别/生日/身高/体重/城市），并把
/// `medical_history`、`checkups`、`cases` 硬编码成空数组，
/// 导致用户在别的端能录的期初资料在 iOS 上完全录不了。
struct OnboardingView: View {
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss

    // MARK: - STEP 01
    @State private var mode = "personal"
    @State private var familyName = ""
    @State private var familySize = "3"
    @State private var name = ""
    @State private var gender = ""
    @State private var birthDate = Date(timeIntervalSince1970: 631_152_000)
    @State private var phone = ""
    @State private var height = ""
    @State private var weight = ""
    @State private var city = ""

    // MARK: - STEP 02 / 03 / 04
    @State private var conditions: [ConditionRow] = [ConditionRow()]
    @State private var cases: [CaseRow] = [CaseRow()]
    @State private var checkups: [CheckupRow] = [CheckupRow()]
    @State private var uploading = false
    /// 2026-12-15：体检文件上传（对齐 Android 的 `选择文件上传` → 20MB 校验 → 后台解析）。
    @State private var importingCheckupFile = false
    @State private var uploadNote: String?
    /// 保存成功后记录的 memberId（Android 要求「请先保存档案，再上传体检文件」）。
    @State private var savedMemberId = ""
    /// 2026-12-15：是否已完成建档（读 `/onboarding/status`，对齐 Android 的 `completed`）。
    @State private var didLoadCompleted = false
    /// 2026-12-16：首次建档保存后，等用户上传完资料再点「完成」时进入关注权重。
    @State private var firstCompletionPending = false
    @State private var showFocusWeights = false

    // MARK: - 流程状态
    @State private var step = 0
    @State private var loading = false
    @State private var errorText: String?
    @State private var message: String?

    /// **进度标签**用的步名 —— 对齐 Android `setStep()` 里
    /// `String[] names = {"基本信息", "健康情况", "病例记录", "体检记录"}`
    /// （注意：这是 `步骤 N / 4 步 · xxx` 里的短名，**不是**步骤卡片主标题）。
    ///
    /// 卡片主标题另有其名（对齐 Android `buildXxxStep()` 的 17pt 加粗文本）：
    /// `基本信息与家庭` / `健康情况` / `病例记录` / `体检记录` —— 见 `stepHeading`。
    private let stepTitles = ["基本信息", "健康情况", "病例记录", "体检记录"]

    /// 步骤卡片主标题（Android 四个 `buildXxxStep()` 的 heading）。
    private let stepHeading = ["基本信息与家庭", "健康情况", "病例记录", "体检记录"]

    /// 步骤卡片提示语（Android 四个 `buildXxxStep()` 的 hint）。
    private let stepHints = [
        "姓名必填，其余可稍后补充。",
        "记录长期关注的情况、过敏或日常用药，可留空。",
        "记录值得留档的就诊经历与结果，可留空。",
        "填写最近一次体检的日期、机构与小结，异常项可逐行填写。",
    ]
    private let statusOptions = ["稳定", "观察中", "已康复", "需关注"]

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    // 2026-12-15：补状态卡片（对齐 Android `bannerHost`）：
                    // 未完善 →「完善档案，让康养问询更贴合你」+「分 4 步补齐…」
                    // 已完善 →「档案已完善」+「家庭模式 · 家庭名，可随时回来补充。」
                    statusBanner
                    stepContent
                    if let errorText { Banner(text: errorText) }
                    if let message { Banner(text: message, tone: Tokens.green) }
                    navButtons
                    Text("档案用于生成个性化康养建议；不采集身份证号、住址等无关信息。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
            }
        }
        .navigationTitle("建档")
        .navigationBarTitleDisplayMode(.inline)
        // 2026-12-15：先读 `/onboarding/status` 判断是否已完善（对齐 Android）。
        .task { await loadStatus() }
        // 2026-12-15：体检文件选择（对齐 Android 的 `选择文件上传`）。
        .fileImporter(isPresented: $importingCheckupFile,
                      allowedContentTypes: [.pdf, .image, .plainText],
                      allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first { Task { await uploadCheckupFile(url) } }
            case .failure:
                uploadNote = "没有找到可用的文件选择器"
            }
        }
        .sheet(isPresented: $showFocusWeights) {
            NavigationStack {
                FocusWeightView(memberId: savedMemberId) {
                    showFocusWeights = false
                    dismiss()
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("稍后") { showFocusWeights = false }
                    }
                }
            }
        }
    }

    // MARK: - 头部

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("WELCOME").font(.system(size: 9, weight: .medium)).tracking(1.4)
                .foregroundStyle(Tokens.purple)
            Text("完善健康档案").font(.system(size: 22, weight: .bold))
                .foregroundStyle(Tokens.ink)
            // 2026-12-15：补齐 Android 的副标题「完善档案，让康养问询更贴合你」
            // 与步骤说明「分 4 步补齐个人、健康情况、病例与体检信息。」。
            Text("完善档案，让康养问询更贴合你")
                .font(.system(size: 12))
                .foregroundStyle(Tokens.sub)
                .fixedSize(horizontal: false, vertical: true)
            Text("分 4 步补齐个人、健康情况、病例与体检信息。")
                .font(.system(size: 11))
                .foregroundStyle(Tokens.muted)
                .fixedSize(horizontal: false, vertical: true)
            Text("步骤 \(step + 1) / 4 · \(stepTitles[step])")
                .font(.system(size: 12)).foregroundStyle(Tokens.purple)
        }
    }

    // MARK: - 分步内容

    @ViewBuilder
    private var stepContent: some View {
        // 2026-12-15：补步骤卡片的 eyebrow / 主标题 / 提示语 ——
        // 对齐 Android 四个 `buildXxxStep()` 里的
        //   NativeUi.eyebrow("STEP 0N") + 17pt 加粗 heading + body hint
        // iOS 原来只有内容，没有这三行标题区。
        VStack(alignment: .leading, spacing: 6) {
            Text(String(format: "STEP %02d", step + 1))
                .font(.system(size: 9, weight: .medium))
                .tracking(1.4)
                .foregroundStyle(Tokens.purple)
            Text(stepHeading[step])
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Tokens.ink)
            Text(stepHints[step])
                .font(.system(size: 11))
                .foregroundStyle(Tokens.sub)
                .fixedSize(horizontal: false, vertical: true)
        }
        switch step {
        case 0: personalSection
        case 1: healthSection
        case 2: caseSection
        default: checkupSection
        }
    }

    private var personalSection: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("使用方式").font(.system(size: 12)).foregroundStyle(Tokens.sub)
                Picker("使用方式", selection: $mode) {
                    Text("个人使用").tag("personal")
                    Text("家庭共享").tag("family")
                }
                .pickerStyle(.segmented)

                if mode == "family" {
                    InputField(placeholder: "家庭名称（默认 我的家庭）", text: $familyName)
                    InputField(placeholder: "家庭人数（2–20）", text: $familySize)
                        .keyboardType(.numberPad)
                }

                InputField(placeholder: "姓名", text: $name)

                Text("性别").font(.system(size: 12)).foregroundStyle(Tokens.sub)
                // 2026-12-13（REC-011 口径对齐）：规范里 gender 是**非必填**，
                // 三端必须一致——用户没选就提交空串（后端按 unknown 处理），
                // 不得替他预设 female（Android 是空则不提交该字段，Harmony 默认空串）。
                Picker("性别", selection: $gender) {
                    Text("男").tag("male")
                    Text("女").tag("female")
                    Text("不便说明").tag("other")
                }
                .pickerStyle(.segmented)

                DatePicker("出生日期", selection: $birthDate, displayedComponents: .date)
                    .font(.system(size: 14))

                InputField(placeholder: "手机号", text: $phone)
                    .keyboardType(.phonePad)

                HStack(spacing: 10) {
                    InputField(placeholder: "身高 cm", text: $height).keyboardType(.decimalPad)
                    InputField(placeholder: "体重 kg", text: $weight).keyboardType(.decimalPad)
                }
                InputField(placeholder: "所在城市", text: $city)
            }
        }
    }

    private var healthSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("记录长期关注的情况、过敏或日常用药，可留空。")
                .font(.system(size: 12)).foregroundStyle(Tokens.sub)
            ForEach(conditions.indices, id: \.self) { index in
                HeroCard {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("健康情况").font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Tokens.ink)
                            Spacer()
                            Button("删除") { conditions.remove(at: index) }
                                .font(.system(size: 11)).foregroundStyle(.red)
                        }
                        InputField(placeholder: "情况名称（如 高血压、过敏）",
                                   text: $conditions[index].condition)
                        InputField(placeholder: "年份（可留空）", text: $conditions[index].year)
                        Picker("状态", selection: $conditions[index].status) {
                            ForEach(statusOptions, id: \.self) { Text($0).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        InputField(placeholder: "备注（可留空）", text: $conditions[index].notes)
                    }
                }
            }
            addButton("＋ 添加一条健康情况") { conditions.append(ConditionRow()) }
        }
    }

    private var caseSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("记录值得留档的就诊经历与结果，可留空。")
                .font(.system(size: 12)).foregroundStyle(Tokens.sub)
            ForEach(cases.indices, id: \.self) { index in
                HeroCard {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("病例").font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Tokens.ink)
                            Spacer()
                            Button("删除") { cases.remove(at: index) }
                                .font(.system(size: 11)).foregroundStyle(.red)
                        }
                        InputField(placeholder: "日期（如 2024-05-01，可留空）",
                                   text: $cases[index].date)
                        InputField(placeholder: "病例名称", text: $cases[index].title)
                        InputField(placeholder: "经过与描述（可留空）",
                                   text: $cases[index].description)
                        InputField(placeholder: "结果与后续（可留空）",
                                   text: $cases[index].outcome)
                    }
                }
            }
            addButton("＋ 添加一条病例") { cases.append(CaseRow()) }
        }
    }

    private var checkupSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("填写最近一次体检的日期、机构与小结，异常项可逐行填写。")
                .font(.system(size: 12)).foregroundStyle(Tokens.sub)
            ForEach(checkups.indices, id: \.self) { index in
                HeroCard {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("体检记录").font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Tokens.ink)
                            Spacer()
                            Button("删除") { checkups.remove(at: index) }
                                .font(.system(size: 11)).foregroundStyle(.red)
                        }
                        InputField(placeholder: "体检日期（如 2024-05-01，可留空）",
                                   text: $checkups[index].date)
                        InputField(placeholder: "体检机构（可留空）",
                                   text: $checkups[index].institution)
                        InputField(placeholder: "体检小结（可留空）",
                                   text: $checkups[index].summary)
                        InputField(placeholder: "异常项（每行一项，可留空）",
                                   text: $checkups[index].abnormal)
                    }
                }
            }
            addButton("＋ 添加一条体检记录") { checkups.append(CheckupRow()) }

            HeroCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("体检文件（可选）").font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Tokens.ink)
                    Text("支持文本、图片等档案文件，单个不超过 20MB；上传后会在后台解析。")
                        .font(.system(size: 11)).foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                    // 2026-12-15：原先这里是「请先在 Android 或鸿蒙端上传」——
                    // 等于没实现。改为真正的 fileImporter + 20MB 校验 + 上传。
                    PrimaryButton(title: uploading ? "上传中…" : "选择文件上传",
                                  enabled: !uploading) {
                        // Android 要求「请先保存档案，再上传体检文件」。
                        // 注意：guard 不能写在 PrimaryButton 的参数列表里，
                        // 必须放在 action 闭包内（第 48 轮由 swift -parse 发现）。
                        if savedMemberId.isEmpty {
                            errorText = "请先保存档案，再上传体检文件"
                        } else {
                            importingCheckupFile = true
                        }
                    }
                    if let uploadNote {
                        Text(uploadNote)
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func addButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 13)).foregroundStyle(Tokens.purple)
                .frame(maxWidth: .infinity).padding(.vertical, 10)
                .background(Tokens.lavender)
                .clipShape(Capsule())
        }
    }

    // MARK: - 底部按钮

    private var navButtons: some View {
        HStack(spacing: 10) {
            if step > 0 {
                Button {
                    errorText = nil
                    // 保存后返回修改时必须重新保存，避免「完成」直接跳过新改的内容。
                    savedMemberId = ""
                    step -= 1
                } label: {
                    Text("上一步").font(.system(size: 14)).foregroundStyle(Tokens.purple)
                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                        .background(Tokens.lavender).clipShape(Capsule())
                }
            }
            // 2026-12-15：按钮文案对齐 Android「完成并保存」（原为「保存档案」）。
            // 保存成功后（savedMemberId 非空）按钮变「完成」，再点才关闭 ——
            // 这样用户能在第 4 步继续上传体检文件（Android 同流程）。
            let saved = !savedMemberId.isEmpty
            PrimaryButton(
                title: step == 3
                    ? (loading ? "正在保存…" : (saved ? "完成" : "完成并保存"))
                    : "下一步",
                enabled: !loading) {
                if step < 3 {
                    if validate(step) {
                        errorText = nil
                        step += 1
                    }
                } else if saved {
                    if firstCompletionPending {
                        showFocusWeights = true
                    } else {
                        dismiss()
                    }
                } else {
                    submit()
                }
            }
        }
    }

    // MARK: - 校验（与 Android validateStep 一一对应）

    // MARK: - 体检文件上传（对齐 Android `uploadDocument`）

    /// 上传体检文件：20MB 上限 + 后台解析。
    /// Android 的提示文案逐字对齐：「文件超过 20MB，请压缩后再上传」/
    /// 「无法读取所选文件」/「体检文件已上传，正在后台解析」/「上传失败，请稍后重试」。
    @MainActor
    private func uploadCheckupFile(_ url: URL) async {
        guard !savedMemberId.isEmpty else {
            uploadNote = "请先保存档案，再上传体检文件"
            return
        }
        uploading = true
        defer { uploading = false }

        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            uploadNote = "无法读取所选文件"
            return
        }
        // 20MB = 20 * 1024 * 1024
        let maxBytes = 20 * 1024 * 1024
        guard data.count <= maxBytes else {
            uploadNote = "文件超过 20MB，请压缩后再上传"
            return
        }
        do {
            _ = try await APIClient.uploadDocument(
                memberId: savedMemberId,
                fileData: data,
                fileName: url.lastPathComponent,
                docType: "exam",
                token: session.token,
                language: session.language)
            uploadNote = "体检文件已上传，正在后台解析"
        } catch {
            uploadNote = "上传失败，请稍后重试"
        }
    }

    /// 读取建档状态（对齐 Android `loadStatus`：`GET /api/v1/onboarding/status`）。
    @MainActor
    private func loadStatus() async {
        guard let data = try? await APIClient.payload(
            "/api/v1/onboarding/status",
            token: session.token, language: session.language) else {
            return
        }
        let dict = APIClient.dict(data)
        didLoadCompleted = dict.flag("completed")
        if let mid = dict.str("member_id"), !mid.isEmpty {
            savedMemberId = mid
        }
        if let fam = dict.str("family_name"), !fam.isEmpty, familyName.isEmpty {
            familyName = fam
        }
        // 2026-12-15（第 147 轮）：对齐 Android 的两个关键行为。
        await loadSavedBasicInfo()
        await loadFamilySeat()
    }

    /// 编辑档案时回填已保存的 basic_info（对齐 Android `loadSavedBasicInfo`）。
    ///
    /// **为什么必须做**：不回填时表单是空的，用户一提交就把已有档案覆盖成空值。
    @MainActor
    private func loadSavedBasicInfo() async {
        let mid = savedMemberId.isEmpty ? (session.memberId ?? "") : savedMemberId
        guard !mid.isEmpty else { return }
        guard let raw = try? await APIClient.payload(
            "/api/v1/records/members/\(mid)",
            token: session.token, language: session.language) else {
            return
        }
        let dossier = APIClient.dict(raw)
        let member = dossier.obj("member")
        let basic = dossier.obj("profile").obj("basic_info")

        if name.isEmpty, let v = member.str("name"), !v.isEmpty { name = v }
        if phone.isEmpty {
            let v = member.str("phone") ?? basic.str("phone") ?? ""
            if !v.isEmpty { phone = v }
        }
        if gender.isEmpty, let v = member.str("gender") ?? basic.str("gender"), !v.isEmpty {
            gender = v
        }
        if height.isEmpty, let v = basic.str("height"), !v.isEmpty { height = v }
        if weight.isEmpty, let v = basic.str("weight"), !v.isEmpty { weight = v }
        if city.isEmpty, let v = basic.str("city") ?? member.str("city"), !v.isEmpty { city = v }
        if let bd = member.str("birth_date") ?? basic.str("birth_date"), !bd.isEmpty {
            // 只有用户没改过默认值时才回填日期
            let fmt = DateFormatter()
            fmt.locale = Locale(identifier: "en_US_POSIX")
            fmt.dateFormat = "yyyy-MM-dd"
            if let d = fmt.date(from: String(bd.prefix(10))) {
                if birthDate.timeIntervalSince1970 == 631_152_000 {
                    birthDate = d
                }
            }
        }
    }

    /// 已有家庭时先取真实人数上限（对齐 Android `loadFamilySeatThenRender`）。
    ///
    /// **为什么必须做**：`familySize` 默认 3，已有大一点的会被提交成 3，把名额改小。
    @MainActor
    private func loadFamilySeat() async {
        guard let raw = try? await APIClient.payload(
            "/api/v1/records/families",
            token: session.token, language: session.language) else {
            return
        }
        let data = APIClient.dict(raw)
        let defaultId = data.str("default_family_id") ?? ""
        guard !defaultId.isEmpty else { return }
        var seat = 0
        for fam in data.listOfDicts("items") where (fam.str("id") ?? "") == defaultId {
            seat = fam.integer("seat_limit") ?? fam.integer("max_members") ?? 0
            if familyName.isEmpty, let fn = fam.str("name"), !fn.isEmpty {
                familyName = fn
            }
            break
        }
        if seat > 0 {
            familySize = String(seat)
        }
    }

    /// 档案状态卡片（对齐 Android `bannerHost` + `bannerSummary`）。
    ///
    /// Android 的两态：
    /// - 未完善：「完善档案，让康养问询更贴合你」/「分 4 步补齐个人、健康情况、病例与体检信息。」
    /// - 已完善：「档案已完善」/「家庭模式 · <家庭名>，可随时回来补充。」
    private var statusBanner: some View {
        let completed = !savedMemberId.isEmpty || didLoadCompleted
        return HeroCard {
            HStack(alignment: .top, spacing: 10) {
                IconCircle(systemName: completed ? "checkmark" : "sparkles",
                           tint: completed ? Tokens.green : Tokens.purple)
                VStack(alignment: .leading, spacing: 3) {
                    Text(completed ? "档案已完善" : "完善档案，让康养问询更贴合你")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                    Text(completed ? bannerSummary : "分 4 步补齐个人、健康情况、病例与体检信息。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
            }
        }
    }

    /// 已完善时的摘要（对齐 Android `bannerSummary`）：
    /// `家庭模式` / `个人模式` + 可选 ` · <家庭名>` + `，可随时回来补充。`
    private var bannerSummary: String {
        var text = mode == "family" ? "家庭模式" : "个人模式"
        if !familyName.isEmpty { text += " · " + familyName }
        return text + "，可随时回来补充。"
    }

    private func validate(_ index: Int) -> Bool {
        if index == 0 {
            guard !name.trimmingCharacters(in: .whitespaces).isEmpty else {
                errorText = "请填写姓名"; return false
            }
            if mode == "family" {
                let size = Int(familySize) ?? -1
                guard size >= 2 && size <= 20 else {
                    errorText = "家庭人数需在 2–20 人之间"; return false
                }
            }
            let phoneTrimmed = phone.trimmingCharacters(in: .whitespaces)
            if !phoneTrimmed.isEmpty && (phoneTrimmed.count < 6 || phoneTrimmed.count > 20) {
                errorText = "手机号格式不正确"; return false
            }
            if !height.isEmpty {
                guard let h = Double(height), h >= 30, h <= 250 else {
                    errorText = "身高请填写 30–250 之间的数字"; return false
                }
            }
            if !weight.isEmpty {
                guard let w = Double(weight), w >= 10, w <= 300 else {
                    errorText = "体重请填写 10–300 之间的数字"; return false
                }
            }
            return true
        }
        if index == 1 {
            for row in conditions where row.condition.trimmingCharacters(in: .whitespaces).isEmpty
                && (!row.year.isEmpty || !row.notes.isEmpty) {
                errorText = "请填写健康情况名称，或删除空行"; return false
            }
            return true
        }
        if index == 2 {
            for row in cases where row.title.trimmingCharacters(in: .whitespaces).isEmpty
                && (!row.date.isEmpty || !row.description.isEmpty || !row.outcome.isEmpty) {
                errorText = "请填写病例名称，或删除空行"; return false
            }
            return true
        }
        for row in checkups {
            let lacksCore = row.institution.isEmpty && row.summary.isEmpty
            let hasOther = !row.date.isEmpty || !row.abnormal.isEmpty
            if lacksCore && hasOther {
                errorText = "请填写体检机构或体检小结"; return false
            }
        }
        return true
    }

    // MARK: - 提交

    private func submit() {
        errorText = nil
        message = nil
        loading = true
        Task {
            defer { loading = false }
            var personal: [String: Any] = [
                "name": name.trimmingCharacters(in: .whitespaces),
                "birth_date": Self.dateString(birthDate)
            ]
            // 与 Android 同口径：性别非必填，未选就不提交该字段（不替用户预设）。
            if !gender.isEmpty { personal["gender"] = gender }
            if !phone.isEmpty { personal["phone"] = phone }
            if !height.isEmpty { personal["height_cm"] = height }
            if !weight.isEmpty { personal["weight_kg"] = weight }
            if !city.isEmpty { personal["city"] = city }

            var history: [[String: Any]] = []
            for row in conditions {
                let condition = row.condition.trimmingCharacters(in: .whitespaces)
                if condition.isEmpty { continue }
                var item: [String: Any] = ["condition": condition]
                if !row.year.isEmpty { item["year"] = row.year }
                if !row.status.isEmpty { item["status"] = row.status }
                if !row.notes.isEmpty { item["notes"] = row.notes }
                history.append(item)
            }

            var casePayload: [[String: Any]] = []
            for row in cases {
                let title = row.title.trimmingCharacters(in: .whitespaces)
                if title.isEmpty { continue }
                var item: [String: Any] = ["title": title]
                if !row.date.isEmpty { item["date"] = row.date }
                if !row.description.isEmpty { item["description"] = row.description }
                if !row.outcome.isEmpty { item["outcome"] = row.outcome }
                casePayload.append(item)
            }

            var checkupPayload: [[String: Any]] = []
            for row in checkups {
                if row.date.isEmpty && row.institution.isEmpty && row.summary.isEmpty { continue }
                var item: [String: Any] = [:]
                if !row.date.isEmpty { item["date"] = row.date }
                if !row.institution.isEmpty { item["institution"] = row.institution }
                if !row.summary.isEmpty { item["summary"] = row.summary }
                let parts = row.abnormal
                    .components(separatedBy: CharacterSet(charactersIn: "\n,，、;；"))
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
                item["items"] = parts
                checkupPayload.append(item)
            }

            var body: [String: Any] = [
                "creation_mode": mode,
                "personal": personal,
                "medical_history": history,
                "checkups": checkupPayload,
                "cases": casePayload
            ]
            if mode == "family" {
                body["family_name"] = familyName.isEmpty ? "我的家庭" : familyName
                body["family_size"] = Int(familySize) ?? 3
            }

            do {
                let data = APIClient.dict(try await APIClient.payload(
                    "/api/v1/onboarding/complete",
                    method: "POST",
                    body: body,
                    token: session.token,
                    language: session.language
                ))
                let firstCompletion = !didLoadCompleted
                await session.refreshMember()
                message = "健康档案已保存"
                firstCompletionPending = firstCompletion

                // 2026-12-15：不立即 dismiss —— Android 允许「先保存档案，再上传体检文件」。
                // 记录 memberId，让第 4 步的上传按钮可用；用户可继续上传或点「完成」离开。
                savedMemberId = data.str("member_id")
                    ?? data.obj("member").str("id")
                    ?? session.memberId
                    ?? ""
                if savedMemberId.isEmpty {
                    dismiss()
                }
            } catch {
                errorText = error.localizedDescription
            }
        }
    }

    private static func dateString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}

// MARK: - 行模型（对齐 Android HealthRow / CaseRow / CheckupRow）

private struct ConditionRow {
    var condition = ""
    var year = ""
    var status = "稳定"
    var notes = ""
}

private struct CaseRow {
    var date = ""
    var title = ""
    var description = ""
    var outcome = ""
}

private struct CheckupRow {
    var date = ""
    var institution = ""
    var summary = ""
    var abnormal = ""
}
