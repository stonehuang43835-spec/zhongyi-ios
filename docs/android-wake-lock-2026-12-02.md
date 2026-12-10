# Android 语音唤醒“喊不应”修复与唤醒锁定（1.5.385）

日期：2026-12-02 · Android **1.5.385 / 419** · 已发布在线更新
APK 90,036,252 字节，SHA256 `C30C6251…FFEE`

## 一、现场与根因

用户升级 1.5.384 后说“你好小安”仍无法唤醒；USB 插入但 `adb devices` 为空（Windows 只枚举到 Samsung Modem/USB，没有 ADB Interface，手机端 USB 调试未开启或未授权），因此无法抓真机 logcat，只能从代码路径定位。

代码审查发现两个能直接造成“怎么喊都不应”的问题：

1. **一句“结束”把唤醒永久关掉（主因）**
   - 唤醒监听循环里只要云端 ASR 文本命中 `VoiceStopPhrase`（“结束/退下/停止/不用了/安静…”），就调用
     `stopWakeByVoice()` → `setEnabled(false)`、`user_stopped=true`、`stopSelf()`。
   - 之后 `MainActivity.onResume` 的 `ensureStarted()` 看到 `user_stopped=true` 直接 return；开机/闹钟重启也被同一判断挡住。
   - 用户测试时只要说过“结束”，后续“你好小安”就永远不会再触发；App 里也没有明显提示，表现为“升级后还是唤不醒”。
2. **常驻唤醒 token 过期后不刷新**
   - `CloudVoice.transcribe()` 每次用 `SessionStore.token()` 的旧 token；401/403 只报错，不刷新。
   - 唤醒服务连续跑几小时/几天后 access_token 过期，ASR 全部失败，但服务仍在录音，用户感知就是“喊不应”。
3. 附带问题：`transcribe()` 等待 25s、HTTP 读超时 60s，ASR 慢时唤醒循环会被单次请求拖住，甚至超时后继续发下一片造成堆积。

## 二、修复

### 1. 唤醒锁定（语音“结束”不再关闭唤醒）

- 删除唤醒监听循环里的 `VoiceStopPhrase` 停止分支：语音“结束/退下”只由会话循环结束**本轮对话**，
  唤醒服务继续监听；关闭唤醒只允许通知栏“关闭”或设置页明确操作。
- `WakeWordService.applyWakeLockPolicy()`（策略版本 2）：
  - 升级后一次性清除旧版 `user_stopped` / 恢复 `enabled=true`，解决“已经被旧版语音停掉”的存量设备；
  - 之后用户明确关闭仍被尊重，不会被反复覆盖。
- `ensureStarted` / `resumeIfEnabled` / `BootReceiver` / `WakeRestartReceiver` 都先应用锁定策略，
  开机、回前台、15 分钟保活闹钟、`MY_PACKAGE_REPLACED` 都会重新拉起。
- 「我的 → 定义唤醒词」新增“唤醒守护”说明与“重新锁定唤醒”按钮，可手动恢复常驻。

### 2. token 自动刷新

- `CloudVoice.transcribe` 请求前检查 JWT `exp`（提前 2 分钟），过期先 `ApiClient.refreshAccessToken`；
- 遇到 401/403 刷新 token 后**重试一次**；仍失败才报错，唤醒循环继续，不停止服务；
- `ApiClient.refreshAccessToken` 改为包内可调用。

### 3. 超时与恢复

- `transcribe` 等待从 25s 降到 12s；ASR HTTP connect/read 从 15s/60s 降到 6s/10s；
- 单片失败不终止唤醒，watchdog 仍会回收阻塞的 AudioRecord。

## 三、发布与验证

- `assembleDebug` + `lintDebug` BUILD SUCCESSFUL；
- APK `lingdong-kangyang-1.5.385.apk` 已上传，线上清单 1.5.385/419，APK HEAD 200、SHA 与清单一致；
  HarmonyOS 保持 1.2.46/1002046；
- **未做真机运行验证**：`adb devices` 仍为空，语音门禁无法执行；按用户“先修正并上线”的要求手工发布，
  没有伪造 VOICE_GATE PASS。
- 仍需真机验收：升级 1.5.385 后打开 App/回前台，确认通知“小安在听”；说“你好小安”→ 进入实时语音；
  说“结束”→ 只结束本轮，再说“你好小安”仍能唤醒。

## 四、边界

- 唤醒仍依赖云端 ASR（无离线 KWS 模型）；断网/腾讯 ASR 故障时仍无法唤醒，这是当前架构限制。
- 厂商省电策略可能杀进程；已在通知/保活/开机/闹钟层兜底，但仍建议用户允许后台运行/忽略电池优化。
- 如真机仍失败，需开启 USB 调试后抓：
  `adb logcat -s WakeWord CloudVoice`，重点看 `wake listener started`、`wake chunk:`、`transcribe http=`。
