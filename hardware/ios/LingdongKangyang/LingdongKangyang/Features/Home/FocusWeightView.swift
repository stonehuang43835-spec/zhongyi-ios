import SwiftUI

/// 2026-12-16 用户需求：建档后按健康档案提炼前 6 项，由用户设置 1–5 的关注权重。
/// 权重保存后进入问询上下文，并用于异常提醒的家庭通知。
/// Windows 无 Xcode：本页只做代码级实现，需 CI/真机验证。
struct FocusWeightView: View {
    let memberId: String
    var onSaved: (() -> Void)? = nil

    @EnvironmentObject private var session: SessionStore
    @State private var items: [[String: Any]] = []
    @State private var loading = false
    @State private var saving = false
    @State private var errorText: String?
    @State private var savedText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("CARE FOCUS")
                        .font(.system(size: 9, weight: .bold))
                        .tracking(1.4)
                        .foregroundStyle(Tokens.purple)
                    Text("设置关注权重")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(Tokens.ink)
                    Text("根据您的健康档案提炼出最需要关注的 6 项。权重 1–5，数字越大越优先；以后可随时在「我的 → 关注权重」调整。")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)

                    if loading && items.isEmpty {
                        Text("正在读取您的关注指标…")
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.sub)
                    }
                    if let errorText {
                        Banner(text: errorText, tone: Tokens.hermes)
                    }
                    if let savedText {
                        Banner(text: savedText, tone: Tokens.green)
                    }
                    if !items.isEmpty {
                        ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                            focusRow(index: index, item: item)
                        }
                        Button {
                            Task { await save() }
                        } label: {
                            Text(saving ? "保存中…" : "保存关注权重")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 46)
                                .background(Tokens.purple)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(saving)
                    }
                    if !loading && items.isEmpty && errorText == nil {
                        Text("暂时没有可提炼的指标，请先补充健康档案或上传体检资料。")
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.sub)
                    }
                }
                .padding(16)
            }
        }
        .navigationTitle("关注权重")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func focusRow(index: Int, item: [String: Any]) -> some View {
        let weight = (item["weight"] as? Int) ?? Int((item["weight"] as? Double) ?? 3)
        let level = (item["level"] as? String) ?? "low"
        let levelText = level == "high" ? "高关注" : (level == "medium" ? "中关注" : "低关注")
        let levelColor = level == "high" ? Tokens.hermes : (level == "medium" ? Tokens.hermes : Tokens.green)
        let name = (item["name"] as? String) ?? "关注指标"
        let reasons = (item["reasons"] as? [String]) ?? []
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Tokens.ink)
                Text(levelText)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(levelColor)
                    .clipShape(Capsule())
                Spacer()
            }
            if !reasons.isEmpty {
                Text("依据：" + reasons.prefix(2).joined(separator: "；"))
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 12) {
                Button("降低") { change(index: index, delta: -1) }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Tokens.purpleDeep)
                    .disabled(weight <= 1)
                Spacer()
                Text("权重 \(weight) / 5")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Tokens.purpleDeep)
                Spacer()
                Button("提高") { change(index: index, delta: 1) }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Tokens.purpleDeep)
                    .disabled(weight >= 5)
            }
        }
        .padding(14)
        .background(Tokens.card)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Tokens.border, lineWidth: 1))
    }

    private func change(index: Int, delta: Int) {
        guard items.indices.contains(index) else { return }
        let current = (items[index]["weight"] as? Int) ?? Int((items[index]["weight"] as? Double) ?? 3)
        let next = max(1, min(5, current + delta))
        items[index]["weight"] = next
        savedText = nil
    }

    private func load() async {
        guard !memberId.isEmpty else {
            errorText = "还没有成员档案，请先完成建档。"
            return
        }
        loading = true
        errorText = nil
        defer { loading = false }
        do {
            let api = CareAPI(token: session.token ?? "", language: session.language)
            let data = try await api.focusWeights(memberId: memberId)
            items = (data["items"] as? [[String: Any]]) ?? []
        } catch {
            errorText = "关注指标读取失败：" + error.localizedDescription
        }
    }

    private func save() async {
        guard !memberId.isEmpty, !saving else { return }
        saving = true
        errorText = nil
        savedText = nil
        defer { saving = false }
        do {
            let payload = items.compactMap { item -> [String: Any]? in
                guard let key = item["key"] as? String, !key.isEmpty else { return nil }
                let weight = (item["weight"] as? Int) ?? Int((item["weight"] as? Double) ?? 3)
                return ["key": key, "weight": weight]
            }
            let api = CareAPI(token: session.token ?? "", language: session.language)
            let data = try await api.saveFocusWeights(memberId: memberId, items: payload)
            items = (data["items"] as? [[String: Any]]) ?? items
            savedText = "关注权重已保存，后续问询和异常提醒会优先关注这些指标。"
            onSaved?()
        } catch {
            errorText = "保存失败：" + error.localizedDescription
        }
    }
}
