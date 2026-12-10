# MOSS-TTS-Nano CPU 部署与实测（2026-11-25）

## 结论

已在测试服部署 **MOSS-TTS-Nano ONNX CPU**，并跑通中文合成、MP3 转换和 HTTP 桥接。

但当前服务器 **2 核 / 3.6GB / 无 GPU** 资源不足：

- 2.6 秒短句实测约 **26.9 秒**
- 约 10 秒左右的长句实测约 **14–15 秒**
- 启动后占用约 **2.8GB**，会触发 cgroup OOM，只能靠 5GB 限制 + swap 运行
- 因此**暂不切为线上 `/voice/tts` 默认引擎**，避免拖慢现有服务

要实时使用，最低建议：

```text
4 核 CPU / 8GB 内存 / 无 GPU
```

或使用 `moss-tts.cpp`（C++/GGUF）降低运行时开销；当前先保留已验证的 ONNX 方案。

## 已部署组件

| 组件 | 说明 |
|---|---|
| `moss-tts-nano` 容器 | `programus/moss-tts-nano:onnx-20260418.2`，监听 `127.0.0.1:18084` |
| ONNX 模型缓存 | `/opt/moss-tts/models`，约 686MB |
| 低内存启动补丁 | `/opt/moss-tts/run_patched.py`，跳过 WeTextProcessing FST |
| MP3 桥接服务 | `/opt/moss-tts/bridge.py`，监听 `127.0.0.1:18085` |
| systemd 单元 | `moss-tts-bridge.service`，当前已停止 |
| 采样文件 | `docs/tts-samples/moss-demo-{1,2,4}.mp3` |

## 低内存补丁原因

官方镜像启动时会构建 WeTextProcessing 中文 FST；在 3.6GB 主机上会先于模型推理触发 OOM：

```text
Memory cgroup out of memory: Killed process ... (python)
```

`run_patched.py` 只关闭文本归一化，保留 ONNX 推理：

```python
tn.WeTextProcessingManager.start = _noop_start
tn.WeTextProcessingManager.ensure_ready = _ready_snapshot
tn.WeTextProcessingManager.normalize = _identity_normalize
```

## 接口

### 直连 MOSS

```http
POST http://127.0.0.1:18084/api/generate
Content-Type: multipart/form-data

text=您好，今天感觉怎么样？
demo_id=demo-2
enable_text_normalization=0
enable_normalize_tts_text=0
cpu_threads=2
```

返回 JSON：

```json
{
  "audio_base64": "...",
  "sample_rate": 48000,
  "run_status": "Done | mode=voice_clone ..."
}
```

### MP3 桥接（给后端/客户端用）

```http
POST http://127.0.0.1:18085/tts
Content-Type: application/json

{"text": "您好，今天感觉怎么样？", "voice": "demo-2"}
```

返回 `audio/mpeg`。

`voice` 支持 `demo-1` ~ `demo-6`：

- `demo-1`：通用中文
- `demo-2`：深夜温柔（默认）
- `demo-3`：台湾腔
- `demo-4`：京味
- `demo-5`：文化话题
- `demo-6`：女声

## 三端使用方式

不要在三端分别接原生 TTS。三端统一调用后端：

```text
iOS / Android / HarmonyOS
        ↓
POST /api/v1/voice/tts
        ↓
后端 TTS Provider
        ↓
MOSS-TTS-Nano MP3 桥接
        ↓
audio/mpeg
```

- iOS：`AVPlayer`
- Android：`Media3/ExoPlayer`
- HarmonyOS：`AVPlayer`

三端音色一致，不需要各自安装模型或 Token。

## 当前状态

```text
MOSS 容器：已停止（避免挤占线上内存）
MP3 桥接：已停止（systemd 单元保留）
qdrant / neo4j：已恢复
swap：新增 4GB /opt/moss-tts/swapfile
```

## 恢复命令

```bash
# 1. 启 MOSS 容器
docker start moss-tts-nano
curl http://127.0.0.1:18084/health

# 2. 启 MP3 桥接
sudo systemctl start moss-tts-bridge
curl http://127.0.0.1:18085/health

# 3. 测试
curl -X POST http://127.0.0.1:18085/tts \
  -H 'Content-Type: application/json' \
  -d '{"text":"您好，今天感觉怎么样？","voice":"demo-2"}' \
  -o test.mp3
```

## 下一步

1. 服务器升级到 **4 核 / 8GB**
2. 重新启动 MOSS + 桥接，压测并发和首包延迟
3. 在后端 `voice_service` 增加 `moss` provider（保留 OpenAI 回退）
4. 三端改为播放服务端 TTS，不再使用系统本地 TTS
5. 如仍嫌慢，再评估 `moss-tts.cpp` GGUF CPU 版本


## Android 1.3.2 接入

- APK：`hardware/android/app/build/outputs/apk/debug/app-debug.apk`
- versionCode 17 / versionName 1.3.2
- SHA256：`E7749529BD83DCDDA99A5F500F18C8FAD22537F0DF3C3AD3C908FB276FE8AC89`
- 在线更新：
  `https://tend.ldityun.com/downloads/app-version.json`
- 下载：
  `https://tend.ldityun.com/downloads/lingdong-kangyang-native.apk`
- 问询页和全屏语音页改用 `ServerTts`：
  - 逐句请求 `/api/v1/voice/tts`
  - 串行播放 MP3
  - 失败回退 Android 本地 TTS
- 后端 `voice_service` 增加 `moss` provider，默认调本机桥接；不可用时回退 OpenAI tts-1。

测试提示：当前 2 核测试服首条 TTS 约 30 秒，请等音频返回后再判断音色。
