# ESP 唤醒后无声音并自动待命（2026-12-09）

## 现象

用户报告：对 Metalio/ESP32-P4（COM4）说唤醒词后，设备有唤醒提示，但**没有 TTS 声音**，随后自动回到待命状态；同类场景已接近 **10 次**。

## 影响

- 用户以为设备已唤醒，实际没有可听的回应，体验等同失败；
- 因为没有声音，无法判断是 ASR、TTS、WebSocket 还是设备播放链路；
- 如果只看到唤醒提示就记“通过”，会把未验证写成已验证。

## 已知证据

- 生产 `/api/v1/voice/tts` 预检返回 **200，音频 5472 bytes**（测试 token），说明 TTS 服务本身可用；
- 关闭抓包后重跑 `esp_voice_preflight.py` 得到 **`PREFLIGHT_SERVICE_PASS`**（COM4 可打开 + TTS 200/5472 bytes）；
- COM4 抓包 `_scratch/care_segments/esp_human_probe2.log`（366236 bytes）反复出现：
  ```text
  E esp-tls-mbedtls: read error :-0x004C
  E EspSsl: SSL receive failed: -76
  I Application: STATE: idle
  I AudioService: Enabling wake word detection (initialized=0)
  ```
  之后唤醒词重新初始化；**窗口内没有 wake→stt→tts 帧**，因此根因暂记 `monitoring`。
- 怀疑方向：空闲 WSS 被中间层断开，设备重连期间被唤醒 → 没有 TTS，随后回待命；需要网关/设备保活与“无连接时先提示”兜底，不能直接下结论。

## 下次测试前必须做

1. 关闭占用 COM4 的抓包/监视器，跑：
   ```powershell
   python _scratch\care_segments\esp_voice_preflight.py
   ```
   看到 `PREFLIGHT_SERVICE_PASS` 才进行真人测试；TTS 失败/音频过小禁止继续。
   **注意：`PREFLIGHT_SERVICE_PASS` 只证明 COM4 可开 + TTS 服务可用，不证明设备 WebSocket/播放正常；设备 WS 与音频仍必须看抓包。**
2. 另开一个抓包：
   ```powershell
   python _scratch\claw4_capture.py COM4 120 _scratch\care_segments\esp_human_probe.log
   ```
3. 由真人对着设备说一次：**“小安，我今天身体怎么样？”**
4. 抓包结束后检查以下链路，缺任一环都不算通过：
   - `wake` / 唤醒事件；
   - `stt final`（识别出文本）；
   - `tts sentence_start`；
   - **首个二进制音频帧**；
   - `tts stop`；
   - 设备是否保持聆听，而不是直接待命。
5. 同时看后端日志：`[xiaozhi]`、TTS 503/异常、WebSocket 关闭原因；记录时间戳和设备 id。

## 修复方向（待实施）

- **已实施（2026-12-09）**：`Application` 删除开机自动 `OnVoiceActivityDetected()`，避免一开机就关掉本地 WakeNet、开一个没有“小安”的 listening 会话；只保留 `SetVoiceUiDesired(true)`，由 WakeNet 或首次 VAD 触发。
- `xiaozhi_gateway.speak_short()`：TTS 异常/首包超时要有兜底短句，`finally` 必须发 `tts stop`，不得静默回待命；
- `speak_text()`：增加 `tts_request` / `tts_first_byte` / `tts_done` / `tts_error` 日志；
- 设备端：收到 `tts stop` 后保持 listening 至少一个超时窗口，不能立刻 idle；
- 回归：模拟 TTS 503/空音频，断言设备收到兜底句并保持聆听。

## 2026-12-09 追加验证

- `esp_wake_noauto.log`：开机 WakeNet 保持 `wn9_nihaoxiaoan_tts2` 启用；TTS 触发后 `STATE: listening → speaking`，`AudioCodec: Set output enable to true`。
- 后端日志：`realtime wake device=80:f1:b2:d2:ec:a7`、`realtime first audio ... wake_to_audio_ms=781`。
- 说明会话/首包已通，但**设备扬声器实际听感仍要人工确认**，不能据此写成 ESP-003 已 fixed。


## 记录位置

- `docs/ISSUE_REGISTER.json`：`ESP-003`，状态 `monitoring`；
- `docs/ISSUE_REGISTER.md`：表格行 + 复现清单；
- 本文件：完整排查步骤。
