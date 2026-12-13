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
                Picker("工具", selection: $tab) {
                    Text("分诊").tag(0)
                    Text("用药").tag(1)
                    Text("情绪量表").tag(2)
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
