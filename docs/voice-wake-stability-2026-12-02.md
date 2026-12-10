# 小安唤醒稳定性修复（2026-12-02，1.5.381/415）

## 现象

- 早上“恢复”后能唤醒一次，之后再也唤不醒；
- 进程/麦克风权限看起来正常，通知仍显示“小安正在聆听”。

## 根因（代码层面）

1. **实时会话暂停标志不会自动恢复**（主因）
   `WakeWordService` 用布尔 `realtimePaused` 标记“实时语音页占用麦克风”，只有收到
   `ACTION_REALTIME_END` 才复位。若实时页被系统回收、被划掉、崩溃或没走 `onDestroy`，
   标志永远为 true，`listenLoop` 每 500ms 空转，**服务看起来在、实际不再录音识别**。
2. **录音线程被抢麦后永久阻塞**
   `AudioRecord.read` 在别的应用占用麦克风时可能一直阻塞；`worker` 线程还活着，
   现有看门狗只判断“线程死没死”，不会重启录音器。
3. 后端静音切片已按空文本 200 返回（已复测），不是本次主因。

## 修复（已编译 1.5.381/415，待真机安装）

| 文件 | 改动 |
|---|---|
| `WakeWordService.java` | `realtimePaused` → `realtimeResumeAt` 时间戳：实时页开始暂停最多 **180 秒**，到期自动恢复聆听；`ACTION_REALTIME_END`/`ACTION_START` 立即清零 |
| 同上 | `lastChunkAt` + 看门狗：worker 活着但 **90 秒没有新音频块** → 释放并重建 `AudioRecord`（解阻塞） |
| 同上 | 每 30 秒 `wake heartbeat` 日志：paused / chunkAgeMs / workerAlive，便于真机快速定位 |
| 同上 | `startListening()` 与实时结束都刷新 `lastChunkAt`，避免刚恢复就被看门狗回收 |

## 真机验证步骤（需要 USB）

1. `adb install -r app-debug.apk`（仅本地安装，未发布）；
2. 打开 App → 我的 → 语音机器人，重新开启唤醒；
3. `adb logcat -s WakeWord` 应每 30 秒看到：
   `wake heartbeat: paused=false chunkAgeMs=<小值> workerAlive=true`
4. 说“你好小安”3 次，应每次都出现 `wake chunk: ... 你好小安` + `wake word detected`；
5. 打开实时语音页再退出，确认日志出现 `realtime pause expired, resume wake listening`（或 END 立即恢复）；
6. 跑 `_scratch/release_gate_voice.py`，要求 **VOICE_GATE PASS**。

## 若仍唤不醒（下一步排查顺序）

1. 看心跳日志是否还在：不在 → 服务被厂商杀，检查「应用启动管理」/电池优化白名单；
2. 心跳在但 `chunkAgeMs` 持续增长 → 抢麦/录音器问题，看 `AudioRecord not recording`；
3. 有 `wake chunk:` 但文本不含“小安” → 云端 ASR 识别问题（静音 200 已确认，需看实际文本）；
4. 有 `wake word detected` 但没反应 → 实时页/权限问题（`startActivity` 被拦截）。
