import SwiftUI
import UniformTypeIdentifiers

/// iOS 语音机器人：账号云端音色、试听、常用语离线包、后台唤醒词。
/// Windows 无 Xcode，未编译验证。
struct VoiceRobotView: View {
    @EnvironmentObject private var session: SessionStore
    @ObservedObject private var wake = WakeWordService.shared

    @State private var settings: [String: Any] = [:]
    @State private var loading = false
    @State private var saving = false
    @State private var previewing = false
    @State private var packBusy = false
    @State private var packDone = 0
    @State private var packTotal = 0
    @State private var importingSample = false
    @State private var sampleBusy = false
    @State private var sampleNote = ""
    @State private var message: String?
    @State private var errorText: String?

    private var presets: [[String: Any]] { settings.listOfDicts("presets") }
    private var currentId: String { settings.str("voice_id") ?? "" }
    private var offline: Bool { CloudVoice.shared.offlinePreferred }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "VOICE ROBOT", title: "语音机器人",
                               subtitle: "整个账号只用一个云端音色；常用语可离线缓存。")
                    currentVoiceCard
                    presetsCard
                    offlineCard
                    wakeWordCard
                    if let message { Banner(text: message, tone: Tokens.green) }
                    if let errorText { Banner(text: errorText) }
                    Text("云端音色不可用或断网时自动回退系统 TTS；离线包是常用语缓存，不是任意文本的离线合成模型。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("语音机器人")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $importingSample,
                      allowedContentTypes: [.audio],
                      allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first { Task { await uploadSample(url) } }
            case .failure(let error):
                sampleNote = "选择文件失败：\(error.localizedDescription)"
            }
        }
        .task { await load() }
    }

    private var currentVoiceCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(settings.str("voice_name") ?? "正在读取账号音色…")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                    if loading { LoadingBar() }
                }
                Text("\(settings.str("voice_gender") ?? "") · \(settings.str("voice_age") ?? "") · 腾讯云")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                HStack(spacing: 10) {
                    Button {
                        Task { await preview() }
                    } label: {
                        Text(previewing ? "试听中…" : "试听当前音色")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .background(Tokens.purple)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(previewing)
                    Button("停止") { CloudVoice.shared.stop() }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Tokens.purple)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(Tokens.purpleSoft)
                        .clipShape(Capsule())
                        .buttonStyle(.plain)
                }
                Button {
                    importingSample = true
                } label: {
                    Text(sampleBusy ? "上传中…" : "上传声音样本（≥5 秒）")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.purple)
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(Tokens.purpleSoft)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(sampleBusy)
                if !sampleNote.isEmpty {
                    Text(sampleNote)
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var presetsCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "选择音色")
                if presets.isEmpty && !loading {
                    Text("暂无可选音色").font(.system(size: 12)).foregroundStyle(Tokens.sub)
                }
                ForEach(Array(presets.enumerated()), id: \.offset) { _, item in
                    Button {
                        Task { await choose(item.str("id") ?? "") }
                    } label: {
                        HStack(alignment: .top, spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.str("name") ?? "音色")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Tokens.ink)
                                Text("\(item.str("gender") ?? "") · \(item.str("age") ?? "") · \(item.str("tone") ?? "")")
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.sub)
                            }
                            Spacer()
                            if item.str("id") == currentId {
                                Text("当前")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(Tokens.purple)
                                    .clipShape(Capsule())
                            }
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(item.str("id") == currentId ? Tokens.purpleSoft.opacity(0.6) : Tokens.card)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(saving)
                }
            }
        }
    }

    private var offlineCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "离线语音包（常用语）")
                Text("问候、测压/测血氧、久坐、急症提示等常用语；断网优先播放缓存，未命中回退系统离线音色。")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
                if packTotal > 0 {
                    ProgressView(value: Double(packDone), total: Double(packTotal))
                        .tint(Tokens.purple)
                    Text("\(packDone)/\(packTotal)")
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.sub)
                }
                HStack(spacing: 10) {
                    Button {
                        Task { await downloadPack() }
                    } label: {
                        Text(packBusy ? "下载中…" : "下载离线包")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                            .background(Tokens.purple)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(packBusy)
                    Button {
                        CloudVoice.shared.setOfflinePreferred(!offline)
                    } label: {
                        Text(offline ? "离线优先：开" : "离线优先：关")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(offline ? .white : Tokens.purple)
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                            .background(offline ? Tokens.green : Tokens.purpleSoft)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                if packDone > 0 {
                    Button {
                        let prompt = CloudVoice.packPrompts().first { CloudVoice.shared.hasCached($0) }
                        if let prompt {
                            _ = CloudVoice.shared.playCached(prompt)
                        } else {
                            errorText = "离线包还没有下载"
                        }
                    } label: {
                        Text("试听离线常用语")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Tokens.purple)
                            .frame(maxWidth: .infinity)
                            .frame(height: 34)
                            .background(Tokens.purpleSoft)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var wakeWordCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "后台语音唤醒")
                Toggle("锁屏/后台监听唤醒词", isOn: $wake.enabled)
                    .font(.system(size: 13))
                    .tint(Tokens.purple)
                TextField("唤醒词（默认小安）", text: $wake.phrase)
                    .font(.system(size: 13))
                    .padding(10)
                    .background(Tokens.card)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                Text(wake.statusText)
                    .font(.system(size: 11))
                    .foregroundStyle(wake.permissionGranted ? Tokens.green : Tokens.sub)
                HStack(spacing: 10) {
                    Button("请求麦克风/识别权限") { wake.requestPermissions() }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.purple)
                    Button("模拟唤醒") {
                        NotificationCenter.default.post(name: WakeWordService.triggeredNotification, object: nil)
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Tokens.purple)
                }
                Text("iOS 需要麦克风与语音识别权限；系统省电策略可能暂停后台监听，回到前台会自动恢复。")
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @MainActor
    private func load() async {
        loading = true
        errorText = nil
        defer { loading = false }
        do {
            settings = APIClient.dict(try await APIClient.payload(
                "/api/v1/voice/robot",
                token: session.token,
                language: session.language
            ))
            CloudVoice.shared.setVoiceId(settings.str("voice_id") ?? "101002")
            packTotal = CloudVoice.packPrompts().count
            packDone = CloudVoice.shared.cachedCount(CloudVoice.packPrompts())
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func choose(_ id: String) async {
        guard !id.isEmpty, id != currentId, !saving else { return }
        saving = true
        message = nil
        errorText = nil
        defer { saving = false }
        do {
            settings = APIClient.dict(try await APIClient.payload(
                "/api/v1/voice/robot",
                method: "PATCH",
                body: ["voice_id": id],
                token: session.token,
                language: session.language
            ))
            CloudVoice.shared.setVoiceId(settings.str("voice_id") ?? id)
            packDone = CloudVoice.shared.cachedCount(CloudVoice.packPrompts())
            message = "已切换音色"
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func preview() async {
        guard !previewing else { return }
        previewing = true
        message = nil
        errorText = nil
        defer { previewing = false }
        do {
            let data = try await APIClient.raw(
                "/api/v1/voice/robot/preview",
                method: "POST",
                body: ["text": "你好，我是小安。今天感觉怎么样？",
                       "voice_id": currentId],
                token: session.token,
                language: session.language
            )
            if !CloudVoice.shared.preview(data) {
                errorText = "试听播放失败"
            }
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func downloadPack() async {
        guard !packBusy else { return }
        packBusy = true
        packTotal = CloudVoice.packPrompts().count
        packDone = 0
        message = nil
        errorText = nil
        defer { packBusy = false }
        let done = await CloudVoice.shared.downloadPack(
            CloudVoice.packPrompts(),
            token: session.token ?? "",
            language: session.language
        ) { done, total in
            Task { @MainActor in
                packDone = done
                packTotal = total
            }
        }
        packDone = done
        message = "离线包已就绪：\(done)/\(packTotal) 条常用语"
    }

    @MainActor
    private func uploadSample(_ url: URL) async {
        guard !sampleBusy else { return }
        sampleBusy = true
        sampleNote = ""
        message = nil
        defer { sampleBusy = false }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            guard data.count >= 1024 else {
                sampleNote = "样本太短，请上传至少 5 秒的清晰录音"
                return
            }
            guard data.count <= 8 * 1024 * 1024 else {
                sampleNote = "样本超过 8MB，请压缩后再上传"
                return
            }
            let result = try await APIClient.uploadVoiceSample(
                sampleBase64: data.base64EncodedString(),
                fileName: url.lastPathComponent,
                token: session.token,
                language: session.language
            )
            let robot = result.obj("voice_robot")
            if !robot.isEmpty {
                settings = robot
                CloudVoice.shared.setVoiceId(settings.str("voice_id") ?? currentId)
            }
            sampleNote = result.str("note") ?? result.str("clone_status") ?? "样本已保存"
            message = "声音样本已上传"
        } catch {
            sampleNote = "上传失败：\(error.localizedDescription)"
        }
    }
}
