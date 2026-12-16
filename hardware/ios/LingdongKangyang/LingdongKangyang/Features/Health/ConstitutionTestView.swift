import SwiftUI

/// 27 题快速体质倾向测评：对齐 Android `ConstitutionTestActivity`（9 种体质 × 3 题，1–5 分）。
/// 量表结果仅作倾向参考，不构成诊断；保存到本机，供体质分析页读取。
struct ConstitutionTestView: View {
    /// 2026-12-15（第 163 轮）：量表结果需同步到云端档案，故需 session
    @EnvironmentObject private var session: SessionStore
    private static let questions: [String] = [
        "我精力充沛，白天不容易疲惫。",
        "我睡眠质量好，醒来后精神恢复。",
        "我适应环境变化的能力较强，换季或出差不易不适。",
        "我容易疲乏，稍微活动就觉得累。",
        "我说话声音偏低，懒得说话或容易气短。",
        "我容易出汗（稍动就出汗）或容易感冒。",
        "我手脚发凉，比别人怕冷。",
        "我喜欢热饮热食，吃凉的东西容易不舒服。",
        "我的大便偏稀，受凉后容易腹泻。",
        "我手脚心发热，或午后、夜间觉得燥热。",
        "我口干咽燥，喝水也不解渴。",
        "我容易盗汗（夜间出汗）或面部潮热。",
        "我感觉身体沉重、胸闷或容易困倦。",
        "我腹部肥满松软，体重容易增加。",
        "我口中黏腻或舌苔厚腻。",
        "我面部油腻、容易长痘，或口苦口臭。",
        "我大便黏滞不爽或小便偏黄。",
        "我容易烦躁，皮肤易生疮疡或湿疹。",
        "我面色偏暗，或容易出现瘀斑。",
        "我身体有固定位置的刺痛。",
        "我口唇偏暗，或舌下静脉明显。",
        "我容易情绪低落、闷闷不乐。",
        "我容易紧张焦虑，或胸胁胀满。",
        "我爱叹气，情绪不好时胃口或睡眠受影响。",
        "我容易过敏（打喷嚏、流清涕、皮肤痒）。",
        "我的皮肤容易起疹，或划痕后发红。",
        "我对某些食物或药物容易过敏。",
    ]
    private static let options = ["没有", "很少", "有时", "经常", "总是"]
    private static let types = ["平和", "气虚", "阳虚", "阴虚", "痰湿", "湿热", "血瘀", "气郁", "特禀"]

    @Environment(\.dismiss) private var dismiss
    @State private var answers = Array(repeating: 0, count: 27)
    @State private var result: ScoreResult?
    @State private var submitted = false
    /// 2026-12-15（第 163 轮）：云端同步状态（对齐 Android 「云端档案：…」）
    @State private var cloudStatus = ""

    private struct ScoreResult {
        let scores: [Int]
        let primary: Int
        let secondary: [Int]
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "CONSTITUTION CHECK", title: "测体质",
                               subtitle: "27 题快速体质倾向测评；按最近两周的真实感受选择。")
                    if submitted, let result {
                        resultCard(result)
                    } else {
                        ForEach(Array(Self.questions.enumerated()), id: \.offset) { index, question in
                            questionCard(index: index, question: question)
                        }
                        HeroCard {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("已答 \(answeredCount)/27")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.sub)
                                Button {
                                    submit()
                                } label: {
                                    Text("查看结果")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(.white)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 46)
                                        .background(answeredCount == 27 ? Tokens.purple : Tokens.muted)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                                .disabled(answeredCount < 27)
                                Text("本量表为快速倾向测评，非国家标准量表，不构成诊断。")
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.sub)
                            }
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 40)
            }
        }
        .navigationTitle("测体质")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var answeredCount: Int { answers.filter { $0 > 0 }.count }

    private func questionCard(index: Int, question: String) -> some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("\(index + 1). \(question)")
                    .font(.system(size: 13))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    ForEach(Array(Self.options.enumerated()), id: \.offset) { optionIndex, label in
                        Button {
                            answers[index] = optionIndex + 1
                        } label: {
                            Text(label)
                                .font(.system(size: 11))
                                .foregroundStyle(answers[index] == optionIndex + 1 ? .white : Tokens.purpleDeep)
                                .frame(maxWidth: .infinity)
                                .frame(height: 32)
                                .background(answers[index] == optionIndex + 1 ? Tokens.purple : Tokens.lavender)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func resultCard(_ result: ScoreResult) -> some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "测评结果")
                Text("主要倾向：\(Self.types[result.primary])（\(result.scores[result.primary]) 分）")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Tokens.purpleDeep)
                ForEach(result.secondary, id: \.self) { index in
                    Text("兼夹：\(Self.types[index])（\(result.scores[index]) 分）")
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.ink)
                }
                Text("已保存。最终倾向会与穿戴数据和健康档案联合计算，在「体质分析」中展示。本量表为快速倾向测评，非国家标准量表，不构成诊断。")
                if !cloudStatus.isEmpty {
                    Text(cloudStatus)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(cloudStatus == "已同步" ? Tokens.green : Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Button {
                        submitted = false
                        answers = Array(repeating: 0, count: 27)
                        self.result = nil
                    } label: {
                        Text("重新填写")
                            .font(.system(size: 13))
                            .foregroundStyle(Tokens.purpleDeep)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Tokens.lavender)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    Button {
                        dismiss()
                    } label: {
                        Text("查看分析")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Tokens.purple)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func submit() {
        guard answeredCount == 27 else { return }
        var sums = Array(repeating: 0, count: 9)
        for (index, answer) in answers.enumerated() {
            sums[index / 3] += answer
        }
        let scores = sums.map { Int(((Double($0) - 3) * 100 / 12).rounded()) }
        var primary = 0
        for index in 1..<scores.count where scores[index] > scores[primary] { primary = index }
        var secondary = (0..<scores.count).filter { $0 != primary && scores[$0] >= 55 }
        secondary.sort { scores[$0] > scores[$1] }
        if secondary.count > 2 { secondary = Array(secondary.prefix(2)) }
        let value = ScoreResult(scores: scores, primary: primary, secondary: secondary)
        UserDefaults.standard.set(scores, forKey: "constitution_scores")
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "constitution_scored_at")
        withAnimation { result = value; submitted = true }
        // 2026-12-15（第 163 轮）：对齐 Android —— 同时写进云端档案的 constitution
        cloudStatus = "云端档案：同步中…"
        Task { await syncToCloud(scores: scores, primary: primary,
                                   secondary: secondary) }
    }

    // MARK: - 云端档案同步（对齐 Android `syncConstitutionToCloud`）

    /// 把量表结果合并进后端档案的 `constitution` 文本。
    ///
    /// **保留原有体质分析，只替换上一次量表段** —— 与 Android 的 `mergeConstitution` 同口径。
    @MainActor
    private func syncToCloud(scores: [Int], primary: Int, secondary: [Int]) async {
        guard let token = session.token, let memberId = session.memberId,
              !memberId.isEmpty else {
            cloudStatus = "未登录，未同步"
            return
        }
        // ① 读已有 constitution
        var current = ""
        if let raw = try? await APIClient.payload(
            "/api/v1/records/members/\(memberId)",
            token: token, language: session.language) {
            current = APIClient.dict(raw).obj("profile").str("constitution") ?? ""
        }
        // ② 合并
        let merged = Self.mergeConstitution(current: current, scores: scores,
                                            primary: primary, secondary: secondary)
        // ③ PATCH profile
        do {
            _ = try await APIClient.payload(
                "/api/v1/records/members/\(memberId)/profile",
                method: "PATCH",
                body: ["constitution": merged],
                token: token, language: session.language)
            cloudStatus = "已同步"
        } catch {
            cloudStatus = "同步失败（本地已保存）"
        }
    }

    /// 删除旧量表段并追加新行。
    static func mergeConstitution(current: String, scores: [Int],
                                  primary: Int, secondary: [Int]) -> String {
        let marker = "【27题体质量表】"
        let kept = current
            .split(whereSeparator: { $0 == "\n" })
            .map(String.init)
            .filter { !$0.hasPrefix(marker) }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        var line = marker + f.string(from: Date()) + " 主要："
            + types[primary] + " " + String(scores[primary]) + " 分"
        if !secondary.isEmpty {
            line += "；兼："
            line += secondary.map { types[$0] + " " + String(scores[$0]) + " 分" }
                .joined(separator: "、")
        }
        return (kept + [line]).joined(separator: "\n")
    }

}
