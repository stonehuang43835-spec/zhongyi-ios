import SwiftUI

struct WomenHealthView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var items: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("女性健康")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(Tokens.ink)
                            Text("按年龄段给出筛查与自我监测建议；具体检查项目与频率以妇科医生意见为准。")
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if loading && items.isEmpty {
                        LoadingBar()
                    } else if items.isEmpty {
                        HeroCard { EmptyState(icon: "heart.text.square", title: "暂无推荐项目", message: "完善出生日期后可按年龄生成建议。") }
                    } else {
                        ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                            HeroCard {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(item.str("title") ?? item.str("name") ?? "筛查建议")
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundStyle(Tokens.ink)
                                    if let detail = item.str("description") ?? item.str("detail"), !detail.isEmpty {
                                        Text(detail)
                                            .font(.system(size: 13))
                                            .foregroundStyle(Tokens.sub)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    if let due = item.str("due") ?? item.str("frequency"), !due.isEmpty {
                                        Chip(text: due, tint: Tokens.purple)
                                    }
                                }
                            }
                        }
                    }
                    if let errorText { Banner(text: errorText) }
                    Text("以上为一般性筛查科普，不构成诊断或个体化医疗建议。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
            }
            .refreshable { await load() }
        }
        .navigationTitle("女性健康")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @MainActor
    private func load() async {
        guard let memberId = session.memberId else { return }
        loading = true
        defer { loading = false }
        do {
            let dossier = try await session.api.dossier(memberId: memberId)
            let member = dossier.obj("member")
            let age = member.integer("age") ?? dossier.integer("age") ?? 45
            let payload = try await APIClient.payload(
                "/api/v1/clinical/preventive/recommendations?age=\(age)&sex=female",
                token: session.token,
                language: session.language
            )
            let dict = APIClient.dict(payload)
            items = dict.listOfDicts("recommendations")
            if items.isEmpty { items = dict.listOfDicts("items") }
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}

struct ECGView: View {
    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                HeroCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("心电（ECG）测量")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(Tokens.ink)
                        Text("ECG 需要穿戴设备的电极与蓝牙通道：iOS 端蓝牙 SDK 尚未接入，因此当前不能测量。")
                            .font(.system(size: 14))
                            .foregroundStyle(Tokens.hermes)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                HeroCard {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionTitle(title: "接入后会提供")
                        bullet("单导联 30 秒测量与波形显示")
                        bullet("心率 / HRV（RMSSD、SDNN）结果")
                        bullet("历史记录与导出为 PDF")
                        bullet("异常提示：仅建议就医，不做诊断")
                    }
                }
                Spacer()
            }
            .padding(16)
        }
        .navigationTitle("心电测量")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle().fill(Tokens.purple).frame(width: 6, height: 6).padding(.top, 6)
            Text(text)
                .font(.system(size: 14))
                .foregroundStyle(Tokens.sub)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
