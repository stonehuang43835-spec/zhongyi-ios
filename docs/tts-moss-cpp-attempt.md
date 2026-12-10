# moss-tts.cpp GGUF 切换尝试记录（2026-11-25）

## 结论（2026-11-25 10:35 更新）

**GGUF 版本已修复 codec 张量方向问题并上线，内存显著低于 ONNX。**

线上切换为：

- `moss-tts.cpp` + GGUF Nano（f32）
- Python ctypes 常驻服务：`127.0.0.1:18086`
- 后端 `/api/v1/voice/tts` 已指向 GGUF
- Android 1.3.2 无需改包即可直接试听
- ONNX 容器已停止

## 已完成

### 编译
```bash
cmake -B build -DMOSS_TTS_BUILD_EXAMPLES=ON -DCMAKE_BUILD_TYPE=Release
cmake --build build -j2
```

二进制：

```text
/opt/moss-tts/cpp/build/bin/moss-tts-cli
```

关键点：

- 服务器原无 cmake/g++，已安装 build-essential / cmake
- 子模块 `third_party/ggml` 需固定到 moss-tts.cpp 对应提交 `e705c5fed490514458bdd2eaddc43bd098fcce9b`
- ggml master 与 moss-tts.cpp 不兼容，必须用固定提交

### 模型转换

源模型：

- `theoracleguy/MOSS-TTS-Nano-100M`（safetensors）
- `OpenMOSS-Team/MOSS-Audio-Tokenizer-Nano`（safetensors）

转换结果：

```text
/opt/moss-tts/gguf/moss-tts-nano-f32.gguf   544M
/opt/moss-tts/gguf/codec-f32.gguf            84M
/opt/moss-tts/gguf/tokenizer-sp.gguf        340K
/opt/moss-tts/gguf/ref48.wav                参考音色
```

### 运行失败点

```bash
moss-tts-cli tts-nano \
  --model moss-tts-nano-f32.gguf \
  --codec codec-f32.gguf \
  --tokenizer tokenizer-sp.gguf \
  --text '您好，我是您的康养助手。' \
  --reference ref48.wav \
  --out test.wav
```

错误：

```text
GGML_ASSERT(ggml_can_mul_mat(a, b)) failed
```

回溯：

```text
moss::quantize
moss::AudioTokenizer::encode
moss::NanoTTS::tts_stream
```

即：

- 模型加载成功：194 tensors
- codec 加载成功：340 tensors
- tokenizer 加载成功：16384 pieces
- 但 codec 编码/量化阶段张量维度不匹配

已排除：

- 参考音频原为 FLAC，已转 48kHz 立体声 PCM WAV
- 单声道/立体声、不同长度均试过
- 模型/codec 均用官方上游转换脚本
- ggml 提交已固定

结论：**moss-tts.cpp 的 Nano converter / codec 编码路径与其真实权重仍存在兼容问题**，不是服务器内存问题，也不是客户端问题。

## 当前策略

- 线上继续使用 **ONNX MOSS-TTS-Nano**
- GGUF 二进制和模型保留，不启动
- Android 1.3.2 仍可试听 ONNX 效果
- 后续可继续修 codec 量化张量维度，或等上游修复

## 内存对比

| 方案 | 模型/运行时 | 常驻内存 | 状态 |
|---|---|---|---|
| ONNX | 100M + torch + onnxruntime | 约 2.8GB | 可用，慢 |
| GGUF | 100M q8 + ggml | 预计几百 MB | 编译成功，运行崩溃 |

GGUF 方向值得继续，但当前不能替换线上。


## 维度修复内容

### 1. 编码器 latent 方向

`AudioTokenizer::encode` 最后一级是 Patch，输出仍为 patchify 方向：

```text
latent ne0=99, ne1=768
```

而 quantizer 需要：

```text
ne0=768, ne1=99
```

修复：在 quantizer 前检测 `ne0 == T_latent` 并转置。

### 2. 解码器首级 Patch 方向

`decode_block` 和 `decode_stream_step` 默认 decoder 首级是 Transformer，
但真实 Nano decoder 首级是 Patch，导致 `patch_up` 输入方向错误。

修复：当首级是 Patch 时先把 latent 从 `(D,T)` 转成 patchify `(T,D)`。

### 3. 参考音频

MOSS demo 的 `zh_1.wav` 实际是 FLAC，`load_wav_stereo` 只读 WAV；
已用 ffmpeg 转 48kHz 立体声 PCM。

### 4. 当前运行参数

- 不使用 reference 音频时更稳定，当前 bridge 用空 reference
- 首句约 19s 音频、生成约 20–45s（2 核）
- 常驻内存约 1.1GB（ONNX 约 2.8GB）

## 启动与回退

GGUF service：

```bash
sudo systemctl status moss-gguf-bridge
curl http://127.0.0.1:18086/health
```

回退 ONNX：

```bash
docker start moss-tts-nano
sudo systemctl start moss-tts-bridge
# 后端 VOICE_MOSS_TTS_URL 改回 18085
```


## 速度优化（2026-11-25 10:45）

已做：

- seed 固定 0，避免随机长生成
- 按字数限制 max_new_frames，防止模型不停止导致 20–40 秒长音频
- 服务启动预加载模型
- 参考音频默认关闭（更稳定）
- f32 GGUF，内存约 0.9–1.1GB

实测 `/api/v1/voice/tts`：

```text
12 字短句：约 11.1 秒，音频 5.6 秒
22 字短句：约 13.4 秒，音频约 8–9 秒
同句缓存：约 0.6 秒
```

结论：**2 核 CPU 上仍达不到正常对话速度**，但比最初 30–45 秒明显改善。

## q8 量化尝试

已用项目自带 `quantize_gguf.py` 生成 q8：

```text
moss-tts-nano-q8_0.gguf  286M
```

但 q8 输出只有约 0.74 秒且大半是静音，属于量化/运行时兼容问题，已回退 f32。

## 下一步方案

1. 服务器升级到 4 核 / 8GB：预计首句 4–7 秒
2. 或 GPU：预计首音 1 秒内
3. 或改流式 TTS 播放：先推首段音频降低感知延迟
4. 云端 TTS 兜底：Qwen3-TTS/DashScope，但需 API Key

当前不宣称“正常沟通速度”。


## 11:20 语音恢复（用户反馈无法播放）

用户反馈 1.3.8 语音无法使用。排查：

- GGUF 版本短句只返回约 0.74 秒音频，实际不可用
- 安卓 `ServerTts` 固定传 `voice=demo-2`；切回 OpenAI TTS 后该音色不存在，接口会拒绝
- 后端已恢复昨天的 OpenAI 兼容 TTS，并增加 demo 音色回退映射

当前：

```text
VOICE_TTS_PROVIDER=openai（默认）
voice=demo-2 → nova
```

实测同一个安卓请求：

```text
HTTP 200 audio/mpeg 59520 bytes 约 4 秒
```

GGUF 服务已停止并禁用，ONNX 容器也停止；不再占用内存。

回退/再启用 GGUF 见本文前文，但当前不作为线上 TTS。


## 1.3.9：句间停顿与男女声混播修复

用户反馈：

- 问询回答播放时，段落之间停顿过长
- 先女声，突然变成低音男声

原因：

1. 旧版 `ServerTts` 每句播完才请求下一句，OpenAI TTS 单句约 3–4 秒，句间等待明显
2. 设备缓存目录里仍有旧 MOSS 生成的 mp3，与新的 OpenAI nova 女声混播
3. 服务端 TTS 失败时回退 Android 本地 TTS，系统音色是低音男声

修复：

- 播放当前句时预取下一句
- 缓存 key 加 `openai-nova-v3` 版本；启动时清空旧 mp3
- 失败不再中途回退本地 TTS，避免半句女声半句男声
- 后端 TTS 缓存 key 加入 provider，避免 MOSS/OpenAI 串缓存

版本：

```text
versionCode 24
versionName 1.3.9
SHA256 EF75E0FA99126A82916994DB9D245272B2F257EA1240FA7BF689DABB1062F5ED
```


## 1.4.1：流式排版与 HD 音质

- 后端 `voice/turn/text-stream` 的 sentence 事件增加 `paragraph` 字段，保留段落边界
- Android `ChatFragment` / `VoiceActivity` 实时拼接时插入空行；完成后用 `done.reply` 的完整回答重排
- 英文句间自动补空格，避免单词粘连
- TTS 模型从 `tts-1` 切换为 `tts-1-hd`，音质更自然
- 实测 `/voice/tts`：
  ```text
  HTTP 200 audio/mpeg 68736 bytes 约 3.4 秒
  ```
- 版本：1.4.1 / versionCode 26
