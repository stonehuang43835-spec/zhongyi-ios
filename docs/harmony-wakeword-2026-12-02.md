# HarmonyOS 后台语音唤醒补齐（1.2.46）

日期：2026-12-02 · HarmonyOS **1.2.46 / 1002046** · 已发布在线更新（HAP 12,325,147 字节，SHA256 `D926BA81…2791`）

## 一、补齐前缺什么

鸿蒙此前只有：
- 语音问询/实时语音（前台 `RealtimeVoice`，PCM 上行 + mp3 下行）；
- Core Speech Kit 单次语音识别（`Speech.ets`）与 TTS（`Tts.ets`）；
- 「定义唤醒词」设置页——但**只保存文字，没有后台监听**，锁屏/后台说“你好小安”不会唤起 App。

## 二、本次实现

### 1. `WakeWordService.ets`

- 使用 Core Speech Kit 长时识别（`recognizerMode: long`、`online: 1`）持续监听；
- 识别文本归一化后包含用户自定义唤醒词（默认“你好小安”）→ 触发唤醒；
- 触发后：
  1. 暂停自身监听/释放识别引擎，避免与实时语音抢麦克风；
  2. `PendingNav.page = 'realtimeVoice'` 并通知已在前台的页面；
  3. `UIAbilityContext.startAbility` 拉起 `EntryAbility`（参数 `dshPage=realtimeVoice`、`wake=1`），Index 直接调用 `startRealtimeVoice()`；
- `pause()` / `resume()`：实时语音/按住说话期间让出麦克风，结束后恢复；
- 识别结束/出错自动重启（0.7s / 1.6s 退避），8 秒唤醒冷却防重复；
- 通过 `backgroundTaskManager.startBackgroundRunning(context, AUDIO_RECORDING, wantAgent)` 申请持续任务，锁屏/后台保活。

### 2. Ability / Index 接入

- `module.json5`：`backgroundModes` 增加 `audioRecording`；`MICROPHONE` 的 `usedScene.when` 改为 `always`。
- `EntryAbility`：启动时与蓝牙权限一起请求麦克风；读取 `wake_phrases` 的 `enabled`（默认开）与唤醒词，调用 `WakeWordService.start`；`onDestroy` 停止。
- `Index`：
  - 「定义唤醒词」页新增 **后台语音唤醒** 开关（持久化 `wake_phrases.enabled`）；
  - 打开开关时请求麦克风权限并启动；关闭立即停止；
  - 唤醒拉起后 `consumePendingNav` 的 `realtimeVoice` 分支直接开始实时语音；
  - `startRealtimeVoice` 先 `WakeWordService.pause()`，`stopRealtimeVoice` 后 `resume()`。
- 版本：`AppScope/app.json5` → 1.2.46 / 1002046。

## 三、构建与发布

- DevEco 命令行 `assembleHap` BUILD SUCCESSFUL（仅原有 deprecated 警告）；
- 产物 `entry-default-signed.hap` 12,325,147 字节；已上传 `lingdong-kangyang-harmonyos-1.2.46.hap`；
- 线上清单 `harmonyVersion=1.2.46 / 1002046`，公网 HAP HEAD 200，SHA256 与清单一致；
- Android 保持 1.5.384/418 不变。

## 四、限制（必须如实说明）

1. **没有鸿蒙真机**：`hdc list targets` 为空，后台唤醒链路只做了编译验证，**运行时未验证**；需要在鸿蒙真机安装 1.2.46，验收：
   - 锁屏/后台说“你好小安”是否拉起实时语音；
   - 实时语音期间唤醒是否暂停、退出后是否恢复；
   - 后台持续任务通知/耗电/网络识别是否可接受。
2. Core Speech Kit 的 `online: 1` 依赖网络；离线/弱网唤醒可能失败（当前没有本地离线唤醒模型）。
3. 系统可能回收持续任务；被回收后唤醒停止，需重新打开 App。
4. 唤醒词/开关文案目前仍是中文硬编码（与鸿蒙现有页面一致），未补 10 语言资源。
5. 鸿蒙端仍未补齐：首页天气穿衣卡、问询内嵌心率折线图、全 AI 栏目 2 小时预取、10 分钟数据表落库（当前 `RingAutoSync` 已 5 分钟同步，但无 Android 的 LocalDataDb 数据表）。

## 五、真机验收命令

```powershell
hdc list targets
hdc install -r hardware\harmonyos\lingdong-kangyang-harmonyos-1.2.46.hap
hdc shell hilog | findstr WakeWord
```
