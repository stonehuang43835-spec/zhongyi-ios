import SwiftUI

struct ClinicalToolsView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var tab = 0
    @State private var loading = false
    @State private var errorText: String?

    // 分诊
    @State private var triageText = ""
    @State private var triageResult: [String: Any] = [:]

    // 用药
    @State private var drugs = ""
    @State private var medicationResult: [String: Any] = [:]

    // 量表
    @State private var answers: [Int] = Array(repeating: 0, count: 7)
    @State private var questionnaireResult: [String: Any] = [:]
    // 2026-12-13 iOS 一致性：补齐 Android `ClinicalToolsActivity` 的 PHQ-9（抑郁自评）
    @State private var phqAnswers: [Int] = Array(repeating: 0, count: 9)
    @State private var phqResult: [String: Any] = [:]

    // 预防保健（2026-12-15，对齐 Android `preventiveCard`）
    @State private var preventiveAge = ""
    @State private var preventiveSex = ""
    @State private var preventiveRisks: Set<String> = []
    @State private var preventiveResult: [String: Any] = [:]
    @State private var preventiveLoading = false
    @State private var preventiveLoaded = false

    // 结构化问询（2026-12-15，对齐 Android `inquiryCard`）
    @State private var inquiryExpanded = false
    @State private var inquiryChief = ""
    @State private var inquiryRecent = ""
    @State private var inquiryPast = ""
    @State private var inquiryAllergy = ""
    @State private var inquiryMeds = ""
    // 2026-12-15（第 145 轮）：对齐 Android 问询表单的「年龄」「性别」
    // （第 150 轮补：上轮脚本中途退出导致这两行没落盘，CI 报 138 个 cannot find）
    @State private var inquiryAge = ""
    @State private var inquirySex = ""
    @State private var inquiryResult: [String: Any] = [:]
    @State private var inquiryLoading = false

    private let gad7 = [
        "感到紧张、焦虑或急切",
        "无法停止或控制担忧",
        "对各种各样的事情担忧过多",
        "很难放松下来",
        "由于不安而无法静坐",
        "变得容易烦恼或急躁",
        "感到似乎将有可怕的事情发生而害怕"
    ]

    /// PHQ-9 九题（对齐后端 `score_phq9` 的输入顺序）。
    private let phq9 = [
        "做事时提不起劲或没有兴趣",
        "感到心情低落、沮丧或绝望",
        "入睡困难、睡不安稳或睡眠过多",
        "感觉疲倦或没有活力",
        "食欲不振或吃太多",
        "觉得自己很糟，或觉得自己很失败，或让自己/家人失望",
        "对事物专注有困难，例如阅读或看电视时",
        "动作或说话速度缓慢到别人已经察觉，或正好相反——烦躁或坐立不安、动来动去",
        "有不如死掉或用某种方式伤害自己的念头"
    ]

    private let scale = ["没有", "有几天", "一半以上天数", "几乎每天"]

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            VStack(spacing: 0) {
                PageHeader(eyebrow: "CLINICAL TOOLS", title: "临床工具",
                           subtitle: "分诊、用药核对与情绪量表；结果只作就医前参考，不构成诊断。")
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                // 2026-12-15：补齐 Android `ClinicalToolsActivity` 的四大工具。
                // Android 有「心理自评 / 预防保健 / 结构化问询」三块 + 说明，
                // iOS 原来只有分诊 + 用药 + 量表，**缺预防保健与结构化问询**。
                Picker("工具", selection: $tab) {
                    Text("分诊").tag(0)
                    Text("用药").tag(1)
                    Text("情绪量表").tag(2)
                    Text("预防保健").tag(3)
                    Text("结构化问询").tag(4)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.top, 8)

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        switch tab {
                        case 0: triageSection
                        case 1: medicationSection
                        case 2:
                            questionnaireSection
                            // 2026-12-13：PHQ-9 与 GAD-7 同屏，对齐 Android 两份量表并列
                            phq9Section
                        case 3: preventiveSection
                        case 4: inquirySection
                        default: questionnaireSection
                        }
                        if let errorText { Banner(text: errorText) }
                        Text("以上结果仅为就医前的参考分流，不构成诊断；出现胸痛、呼吸困难、意识不清请立即拨打 120。")
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                    }
                    .padding(16)
                }
            }
        }
        .navigationTitle("临床工具")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - 预防保健（对齐 Android `preventiveCard`）
    // Android：按年龄 + 性别 + 风险因素，调
    //   GET /api/v1/clinical/preventive/recommendations?age=<n>
    // 返回疫苗 / 筛查 / 体检 / 生活方式四类建议。

    private var preventiveSection: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "预防保健")
                Text("按年龄与风险因素生成疫苗、筛查、体检与生活方式建议。")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)

                Text("年龄").font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Tokens.ink)
                TextField("例如 35", text: $preventiveAge)
                    .keyboardType(.numberPad)
                    .padding(10)
                    .background(Tokens.background)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                Text("性别").font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Tokens.ink)
                HStack(spacing: 6) {
                    ForEach([("男", "male"), ("女", "female"), ("其他", "other")], id: \.1) { label, value in
                        chipButton(label, selected: preventiveSex == value) {
                            preventiveSex = value
                        }
                    }
                }

                Text("风险因素（可多选）").font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Tokens.ink)
                HStack(spacing: 6) {
                    ForEach([("吸烟", "smoking"), ("高血压", "hypertension")], id: \.1) { label, key in
                        chipButton(label, selected: preventiveRisks.contains(key)) {
                            toggleRisk(key)
                        }
                    }
                }
                HStack(spacing: 6) {
                    ForEach([("糖尿病", "diabetes"), ("肥胖", "obesity")], id: \.1) { label, key in
                        chipButton(label, selected: preventiveRisks.contains(key)) {
                            toggleRisk(key)
                        }
                    }
                }

                PrimaryButton(title: preventiveLoading ? "加载中…" : "获取建议",
                              enabled: !preventiveLoading) {
                    Task { await loadPreventive() }
                }

                if !preventiveResult.isEmpty {
                    preventiveResultView
                } else if !preventiveLoaded {
                    Text("默认按 35 岁通用情况展示，填写年龄后重新获取会更贴合。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder
    private var preventiveResultView: some View {
        let groups: [(String, String)] = [
            ("疫苗", "vaccines"), ("筛查", "screenings"),
            ("体检", "checkups"), ("生活方式", "lifestyle"),
        ]
        ForEach(groups, id: \.1) { title, key in
            let items = preventiveResult.listOfDicts(key)
            if !items.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Tokens.purpleDeep)
                    ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("· " + (item.str("title") ?? item.str("name") ?? ""))
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.ink)
                            if let when = item.str("when"), !when.isEmpty {
                                Text("建议时间：" + when)
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.sub)
                            }
                            if let note = item.str("note"), !note.isEmpty {
                                Text("说明：" + note)
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.sub)
                            }
                            if let src = item.str("source"), !src.isEmpty {
                                Text("来源：" + src)
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.muted)
                            }
                        }
                    }
                }
            }
        }
        // 综合建议 / 随访（Android `renderPreventive` 的 summary + next）
        if let summary = preventiveResult.str("summary"), !summary.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                Text("综合建议").font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tokens.purpleDeep)
                Text(summary).font(.system(size: 11)).foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        if let next = preventiveResult.str("next"), !next.isEmpty {
            Text("下次：" + next)
                .font(.system(size: 11))
                .foregroundStyle(Tokens.sub)
                .fixedSize(horizontal: false, vertical: true)
        }
        if preventiveResult.listOfDicts("vaccines").isEmpty
            && preventiveResult.listOfDicts("screenings").isEmpty
            && (preventiveResult.str("summary") ?? "").isEmpty {
            Text("暂时没有可展示的建议，换个年龄或风险因素再试试。")
                .font(.system(size: 11))
                .foregroundStyle(Tokens.sub)
        }
    }

    // MARK: - 结构化问询（对齐 Android `inquiryCard` + `renderInquiryResult`）
    // Android：原生表单 → POST /api/v1/clinical/consultations
    // 结果按 SOAP 四段展示：S 主观资料 / O 客观资料 / A 评估 / P 计划 + 随访建议。

    private var inquirySection: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "结构化问询")
                Text("填写一份简单的原生表单，生成可回看的健康咨询记录。")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)

                if inquiryExpanded {
                    inquiryForm
                } else {
                    PrimaryButton(title: "打开表单") { inquiryExpanded = true }
                }

                if !inquiryResult.isEmpty { inquiryResultView }
            }
        }
    }

    @ViewBuilder
    private var inquiryForm: some View {
        inquiryField("目前最不舒服的地方", "例如：最近总是睡不踏实、白天没精神", $inquiryChief)
        inquiryField("近期情况", "什么时候开始、有没有诱因、和什么有关", $inquiryRecent)
        inquiryField("既往情况", "以往类似情况、长期关注的问题（选填）", $inquiryPast)
        inquiryField("过敏情况", "例如：青霉素（选填，没有可留空）", $inquiryAllergy)
        inquiryField("正在使用", "例如：维生素 D（选填）", $inquiryMeds)
        // 2026-12-15（第 145 轮）：Android 问询表单有「年龄」「性别」，iOS 改前缺
        inquiryField("年龄", "选填，填数字", $inquiryAge)
        VStack(alignment: .leading, spacing: 4) {
            Text("性别")
                .font(.system(size: 11))
                .foregroundStyle(Tokens.sub)
            HStack(spacing: 6) {
                ForEach([("male", "男"), ("female", "女"), ("other", "其他")], id: \.0) { pair in
                    Button {
                        inquirySex = pair.0
                    } label: {
                        Chip(text: pair.1,
                             tint: inquirySex == pair.0 ? Tokens.purple : Tokens.sub)
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
            }
        }

        PrimaryButton(title: inquiryLoading ? "生成中…" : "生成记录",
                      enabled: !inquiryLoading) {
            Task { await submitInquiry() }
        }
        Button {
            inquiryExpanded = false
        } label: {
            Text("收起表单")
                .font(.system(size: 12))
                .foregroundStyle(Tokens.purple)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func inquiryField(_ title: String, _ placeholder: String,
                              _ binding: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 12, weight: .medium))
                .foregroundStyle(Tokens.ink)
            TextField(placeholder, text: binding, axis: .vertical)
                .lineLimit(1...3)
                .padding(10)
                .background(Tokens.background)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    @ViewBuilder
    private var inquiryResultView: some View {
        // 2026-12-15（第 109 轮）：SOAP 在**嵌套 soap 对象**里（后端 + Android 一致），
        // 原来在顶层读 → 四段永远是 nil。
        let soapDict: [String: Any] = {
            if let d = inquiryResult["soap"] as? [String: Any] { return d }
            return inquiryResult   // 兼容老接口把 SOAP 放顶层的情况
        }()
        VStack(alignment: .leading, spacing: 6) {
            Text("健康咨询记录")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Tokens.ink)
            let soaps: [(String, String)] = [
                ("S 主观资料", "subjective"), ("O 客观资料", "objective"),
                ("A 评估", "assessment"), ("P 计划", "plan"),
            ]
            ForEach(soaps, id: \.1) { title, key in
                if let text = soapDict.str(key), !text.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Tokens.purpleDeep)
                        Text(text).font(.system(size: 11)).foregroundStyle(Tokens.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            // 随访建议：follow_up 是对象，含 items[] 与 safety_net[]
            if let follow = inquiryResult["follow_up"] as? [String: Any] {
                let items = follow.listOfDicts("items")
                let safety = follow.listOfDicts("safety_net")
                let lines = (items + safety).compactMap {
                    $0.str("text") ?? $0.str("title") ?? $0.str("content") ?? $0.str("label")
                }.filter { !$0.isEmpty }
                if !lines.isEmpty {
                    Text(ClinicalCopy.followUp)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Tokens.purpleDeep)
                        .padding(.top, 4)
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                        Text("· " + line)
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            // 危机提示（安全关键，Android 三个字段任一为真就显示）
            if inquiryResult.flag("crisis")
                || inquiryResult.flag("crisis_recommended")
                || inquiryResult.flag("self_harm_risk") {
                Text(ClinicalCopy.crisisWarning)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Tokens.hermes)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Tokens.hermes.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .padding(.top, 8)
            }
        }
    }

    /// 通用 chip 按钮（Android `chip()` / `styleChip()` 的 SwiftUI 等价物）。
    private func chipButton(_ title: String, selected: Bool,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: selected ? .semibold : .regular))
                .foregroundStyle(selected ? .white : Tokens.purple)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(selected ? Tokens.purple : Tokens.lavender)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func toggleRisk(_ key: String) {
        if preventiveRisks.contains(key) {
            preventiveRisks.remove(key)
        } else {
            preventiveRisks.insert(key)
        }
    }

    // MARK: - 预防保健 / 结构化问询的数据加载（2026-12-15 新增）

    /// 获取预防保健建议（对齐 Android `requestPreventive`）。
    /// Android 的校验：请先填写年龄 / 年龄请输入数字 / 年龄需在 0-120 之间。
    @MainActor
    private func loadPreventive() async {
        let trimmed = preventiveAge.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            errorText = "请先填写年龄"
            return
        }
        guard let age = Int(trimmed) else {
            errorText = "年龄请输入数字"
            return
        }
        guard age >= 0 && age <= 120 else {
            errorText = "年龄需在 0-120 之间"
            return
        }
        errorText = nil
        preventiveLoading = true
        defer {
            preventiveLoading = false
            preventiveLoaded = true
        }
        var path = "/api/v1/clinical/preventive/recommendations?age=\(age)"
        if !preventiveSex.isEmpty { path += "&sex=\(preventiveSex)" }
        // 风险因素按 Android 的键名传（smoking / hypertension / diabetes / obesity）
        if !preventiveRisks.isEmpty {
            path += "&risks=" + preventiveRisks.sorted().joined(separator: ",")
        }
        do {
            preventiveResult = APIClient.dict(try await APIClient.payload(
                path, token: session.token, language: session.language))
        } catch {
            errorText = error.localizedDescription
        }
    }

    /// 提交结构化问询（对齐 Android `submitInquiry` → POST /api/v1/clinical/consultations）。
    @MainActor
    private func submitInquiry() async {
        let chief = inquiryChief.trimmingCharacters(in: .whitespaces)
        guard !chief.isEmpty else {
            errorText = "请先填写目前最不舒服的地方"
            return
        }
        errorText = nil
        inquiryLoading = true
        defer { inquiryLoading = false }
        // 2026-12-15（第 108 轮）：后端把 intake 定义为**顶层字段**
        // （controller: `intake: ConsultationIntake = Field(...)`）。
        // 原实现发扁平字段且用了 recent/past 这种后端不认的名字，
        // 导致后端收到空 intake、SOAP 记录基于空主诉生成。
        var intake: [String: Any] = ["chief_complaint": chief]
        if !inquiryRecent.isEmpty { intake["present_history"] = inquiryRecent }
        if !inquiryPast.isEmpty { intake["past_history"] = inquiryPast }
        if !inquiryAllergy.isEmpty { intake["allergies"] = inquiryAllergy }
        if !inquiryMeds.isEmpty { intake["medications"] = inquiryMeds }
        // 2026-12-15（第 145 轮）：对齐 Android —— 年龄非法时不提交该字段
        let ageText = inquiryAge.trimmingCharacters(in: .whitespaces)
        if let ageValue = Int(ageText) { intake["age"] = ageValue }
        if !inquirySex.isEmpty { intake["sex"] = inquirySex }
        var body: [String: Any] = ["intake": intake]
        if let mid = session.memberId, !mid.isEmpty { body["member_id"] = mid }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/clinical/consultations",
                method: "POST", body: body,
                token: session.token, language: session.language))
            inquiryResult = data
            if data.isEmpty {
                errorText = "没有返回记录内容，请重新提交"
            } else {
                inquiryExpanded = false
            }
        } catch {
            errorText = error.localizedDescription
        }
    }

    private var triageSection: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "症状分诊")
                TextEditor(text: $triageText)
                    .frame(height: 96)
                    .padding(8)
                    .background(Tokens.background)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                PrimaryButton(title: loading ? "分析中…" : "分析", enabled: !loading && !triageText.isEmpty) {
                    Task { await runTriage() }
                }
                ForEach(resultRows(triageResult), id: \.0) { row in
                    HStack(alignment: .top) {
                        Text(row.0).font(.system(size: 13)).foregroundStyle(Tokens.sub).frame(width: 70, alignment: .leading)
                        Text(row.1).font(.system(size: 14)).foregroundStyle(Tokens.ink).fixedSize(horizontal: false, vertical: true)
                        Spacer()
                    }
                }
            }
        }
    }

    private var medicationSection: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "用药安全")
                Text("输入正在服用的药物，用逗号或顿号分隔。")
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
                TextField("例如：氨氯地平、阿托伐他汀", text: $drugs, axis: .vertical)
                    .lineLimit(1...3)
                    .padding(12)
                    .background(Tokens.background)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                PrimaryButton(title: loading ? "检查中…" : "检查相互作用", enabled: !loading && !drugs.isEmpty) {
                    Task { await runMedication() }
                }
                ForEach(resultRows(medicationResult), id: \.0) { row in
                    HStack(alignment: .top) {
                        Text(row.0).font(.system(size: 13)).foregroundStyle(Tokens.sub).frame(width: 70, alignment: .leading)
                        Text(row.1).font(.system(size: 14)).foregroundStyle(Tokens.ink).fixedSize(horizontal: false, vertical: true)
                        Spacer()
                    }
                }
            }
        }
    }

    private var questionnaireSection: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "GAD-7 焦虑自评（近两周）")
                ForEach(Array(gad7.enumerated()), id: \.offset) { index, question in
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(index + 1). \(question)")
                            .font(.system(size: 14))
                            .foregroundStyle(Tokens.ink)
                        Picker("选项", selection: Binding(
                            get: { answers[index] },
                            set: { answers[index] = $0 }
                        )) {
                            ForEach(Array(scale.enumerated()), id: \.offset) { value, label in
                                Text(label).tag(value)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                }
                PrimaryButton(title: loading ? "计算中…" : "提交评估", enabled: !loading) {
                    Task { await runQuestionnaire() }
                }
                ForEach(resultRows(questionnaireResult), id: \.0) { row in
                    HStack(alignment: .top) {
                        Text(row.0).font(.system(size: 13)).foregroundStyle(Tokens.sub).frame(width: 70, alignment: .leading)
                        Text(row.1).font(.system(size: 14)).foregroundStyle(Tokens.ink).fixedSize(horizontal: false, vertical: true)
                        Spacer()
                    }
                }
            }
        }
    }

    /// PHQ-9 抑郁自评（对齐 Android `ClinicalToolsActivity` 的「开始 PHQ-9」）。
    private var phq9Section: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "PHQ-9 抑郁自评（近两周）")
                ForEach(Array(phq9.enumerated()), id: \.offset) { index, question in
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(index + 1). \(question)")
                            .font(.system(size: 14))
                            .foregroundStyle(Tokens.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Picker("选项", selection: Binding(
                            get: { phqAnswers[index] },
                            set: { phqAnswers[index] = $0 }
                        )) {
                            ForEach(Array(scale.enumerated()), id: \.offset) { value, label in
                                Text(label).tag(value)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                }
                PrimaryButton(title: loading ? "计算中…" : "提交 PHQ-9", enabled: !loading) {
                    Task { await runPhq9() }
                }
                ForEach(resultRows(phqResult), id: \.0) { row in
                    HStack(alignment: .top) {
                        Text(row.0).font(.system(size: 13)).foregroundStyle(Tokens.sub).frame(width: 70, alignment: .leading)
                        Text(row.1).font(.system(size: 14)).foregroundStyle(Tokens.ink).fixedSize(horizontal: false, vertical: true)
                        Spacer()
                    }
                }
            }
        }
    }

    private func resultRows(_ dict: [String: Any]) -> [(String, String)] {
        var rows: [(String, String)] = []
        let labels: [(String, String)] = [
            ("level", "级别"), ("risk_level", "风险"), ("triage_level", "分诊"),
            ("summary", "结论"), ("advice", "建议"), ("recommendation", "建议"),
            ("score", "得分"), ("interpretation", "解读"), ("warning", "警示"),
            ("interactions", "相互作用"), ("notes", "说明")
        ]
        for (key, label) in labels {
            if let text = dict.str(key), !text.isEmpty { rows.append((label, text)) }
        }
        if rows.isEmpty, let message = dict.str("message") { rows.append(("结果", message)) }
        return rows
    }

    @MainActor
    private func runTriage() async {
        loading = true
        defer { loading = false }
        do {
            triageResult = APIClient.dict(try await APIClient.payload(
                "/api/v1/clinical/triage",
                method: "POST",
                body: ["text": triageText, "member_id": session.memberId ?? ""],
                token: session.token,
                language: session.language
            ))
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func runMedication() async {
        loading = true
        defer { loading = false }
        let list = drugs.split(whereSeparator: { ",，、;； ".contains($0) }).map(String.init).filter { !$0.isEmpty }
        do {
            medicationResult = APIClient.dict(try await APIClient.payload(
                "/api/v1/clinical/medication/check",
                method: "POST",
                body: ["drugs": list, "member_id": session.memberId ?? ""],
                token: session.token,
                language: session.language
            ))
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func runQuestionnaire() async {
        loading = true
        defer { loading = false }
        do {
            questionnaireResult = APIClient.dict(try await APIClient.payload(
                "/api/v1/clinical/mental/gad7",
                method: "POST",
                body: ["answers": answers, "member_id": session.memberId ?? ""],
                token: session.token,
                language: session.language
            ))
        } catch {
            errorText = error.localizedDescription
        }
    }

    /// PHQ-9 计分（后端 `POST /api/v1/clinical/mental/phq9`，第 9 题高分返回自伤风险危机提示）。
    @MainActor
    private func runPhq9() async {
        loading = true
        defer { loading = false }
        do {
            phqResult = APIClient.dict(try await APIClient.payload(
                "/api/v1/clinical/mental/phq9",
                method: "POST",
                body: ["answers": phqAnswers, "member_id": session.memberId ?? ""],
                token: session.token,
                language: session.language
            ))
        } catch {
            errorText = error.localizedDescription
        }
    }
}

// MARK: - 临床工具文案（对齐 Android `ClinicalToolsActivity`）

enum ClinicalCopy {
    static let followUp = "随访建议"
    /// Android 原文（危机提示，安全关键）。
    static let crisisWarning =
        "如出现伤害自己的想法，请先确保自身安全，联系身边信任的人，并拨打心理援助热线 12356 或 120。"
    static let fillingRestart = "重新填写"
    static let recordSavedNoDetail = "记录已保存，详情暂时没有返回内容。"
}
