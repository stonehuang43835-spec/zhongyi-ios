# 离线 TTS 方案核实与接入建议（2026-11-29）

> 目标：判断是否有比腾讯云 TTS 更好的开源离线方案，可内置到 Android/HarmonyOS，降低 TTS token 成本。

## 1. 已核实候选

### A. sherpa-onnx + VITS（Android 离线中文）
- 参考实现：[ybsoftware/AndroidTTS](https://github.com/ybsoftware/AndroidTTS)（GitHub，离线中文神经网络 TTS，sherpa-onnx + VITS）。
- 同类 Android 离线 TTS：[VoxSherpa TTS](https://github.com/techempower-org/VoxSherpa-TTS)（Sherpa-ONNX powered，离线、无云端）。
- 特点：
  - 完全本地推理，无按次调用费用，适合降低腾讯 TTS/语音 token 成本；
  - 神经声线自然度通常优于系统自带 TTS；
  - 需集成 sherpa-onnx JNI/AAR + 中文 VITS 模型，APK 体积会增加。
- 官方模型说明：[sherpa VITS 文档](https://github.com/k2-fsa/sherpa/blob/32ca9847f9fa3f0639c853725f06f66690482daf/docs/source/onnx/tts/pretrained_models/vits.rst)。

### B. 其他
- Piper/VITS ONNX 也有 Android 移植，但中文模型与安卓 JNI 成熟度、许可证需逐项确认。
- 直接使用 Android 系统 `TextToSpeech`：零成本、体积小，但自然度/情感弱于神经 TTS，不适合作为“更好”替代。

## 2. 结论

- **sherpa-onnx + 中文 VITS 是当前最可行的开源离线方案**，理论上质量优于系统 TTS，且无云端按次费用；
- 但完整内置需要：
  1. 确认具体中文模型与许可证（商用可再分发、体积、音色）；
  2. 集成 sherpa-onnx Android AAR/JNI；
  3. 打包模型（预计几十 MB）；
  4. 保留腾讯云 TTS 作为高音质/兜底引擎，按设置切换；
  5. 真机对比音质、首字延迟、内存/功耗。
- 本轮**未直接内置**：模型与许可证尚未确认，直接塞入 APK 有合规与包体风险；代码层保留 Android `LocalTts`/`ServerTts` 双通道，便于接入。
- 建议下一步：确认 1 个商用许可中文 VITS 模型后，在 Android 内以 `sherpa-onnx` 引擎接入，默认离线、云端兜底；HarmonyOS 后续用同一模型/引擎策略。

## 3. 当前代码现状（核实）
- Android 已有 `LocalTts`（系统 TTS）与 `ServerTts`（腾讯云 TTS）两条通道；
- 晨起问候、语音回复等使用云端 TTS；需要本地离线 TTS 时，可先接 `LocalTts`，再替换为 sherpa-onnx 引擎。
- 未发现项目内已有 sherpa-onnx/Piper 依赖或模型资产。

## 4. 已内置实现（2026-11-29，Android 1.5.221）

- 依赖：`com.xdcobra.sherpa:sherpa-onnx:1.12.24:java@aar`（Maven: `https://xdcobra.github.io/maven`）。
- 模型：`vits-zh-hf-fanchen-C`（187 说话人，16kHz），assets 路径 `sherpa-tts/`，首次使用复制到 `filesDir`。
- 代码：
  - `SherpaTts.java`：OfflineTts VITS 初始化 → generate PCM → AudioTrack 阻塞播放；提供 stop/shutdown。
  - `LocalTts.java` / `ServerTts.java`：均改为本地 VITS 优先，失败自动回退系统 TTS/腾讯云。
- 实测（Android 模拟器 x86_64）：
  - 19 字：音频 3.28-3.38s，合成 1.3-2.3s，播放成功；
  - 18 字 LocalTts 路径：音频 2.98s，合成 1.7s，播放成功。
- 体积：debug APK 约 175.6MB。
- 待办：真机 arm64 验证、音质主观评测、模型许可证/商用分发确认、HarmonyOS 同方案移植。
