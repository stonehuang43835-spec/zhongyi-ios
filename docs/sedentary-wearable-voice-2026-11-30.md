# 基于穿戴设备行为的久坐监测 + 通知/语音提醒（2026-11-30）

> 用户要求：禁忌里写了"连续久坐超过 1 小时"，程序应基于穿戴设备自动监控；超过 1 小时发通知或语音提醒起身走动。"用这样的逻辑实现整个程序的价值"。
> 真机：华为 CET-AL00（黄磊账号），1.5.278/312 debug，仅 adb 安装未发布；APK SHA256 `56E4A3D1…2E9E006E`。
> 证据：`_scratch/real_device/evidence_20261130_sedentary/`（sedentary_shade_final.png、notification dump、sedentary_state.xml）。

## 1. 原实现的问题

| 问题 | 原实现 | 影响 |
|---|---|---|
| 阈值 | 90 分钟 | 用户明确要求超过 1 小时就提醒 |
| 活动来源 | 只监听手机 TYPE_STEP_COUNTER（且未请求 Android 10+ 的 ACTIVITY_RECOGNITION，实际常不可用） | 不戴手机/手机放桌上时无法判断；与"基于穿戴设备"不符 |
| App 打开 | `onAppOpened` 直接重置久坐计时 | 用户坐着打开 App 就被当成"活动"，永远不会提醒 |
| 提醒渠道 | 只有通知 | 用户要求通知或语音提醒，缺语音 |
| 后端 `should_remind=false` | 客户端直接放弃提醒 | 服务端旧阈值 90 分钟会否决客户端 60 分钟提醒 |

## 2. 现在的实现

### 2.1 穿戴设备为主通道
- `RingDeviceStore.saveDayTotals(...)` 在手环同步写入当日步数后调用 `SedentaryReminder.onWearableDaySteps(context, steps)`；
- 同一日期、步数比上次增加 → 视为"活动"，重置 `last_movement`；
- 跨天/换设备/计数回落只更新基线，不误判为活动；
- 手机 TYPE_STEP_COUNTER 作为兜底（已在 `neededGlobalPermissions` 增加 Android 10+ `ACTIVITY_RECOGNITION` 运行时权限）。

### 2.2 阈值与行为
- 连续 **≥60 分钟** 无活动 → 提醒（08:00–21:30 窗口内）；
- 提醒后 60 分钟内不重复；支持「已起身 / 去上报 / 稍后 30 分钟」；
- **打开 App 不再当作起身**（绑定手环时）；只有无手环的旧场景保留 App 打开兜底；
- 已绑定手环但长时间没有步数增量（例如没戴/没同步）时，不用 App 打开伪造活动。

### 2.3 通知 + 语音
- 高优先级「康养提醒」通知：
  - 标题：久坐提醒；
  - 正文："已连续坐 70 分钟，起来走 2 分钟吧。起身走动 2–3 分钟：倒杯水、伸伸腿，或做 3 组踝泵…"
  - 动作：已起身 / 去上报 / 稍后 30 分钟。
- 通知同时用本地 TTS 朗读同一段提醒（后台前台服务常驻，不要求 App 在前台）；「已起身/稍后」会停止语音。
- 客户端不再被后端 `should_remind=false` 静默；后端文案/个性化建议仍可覆盖。

### 2.4 后台持续监测
- `HealthMonitorService` 每 60 秒 tick：自动同步手环 → 更新 `last_movement` → `SedentaryReminder.check`；
- 服务由 MainActivity / 开机广播启动，App 退后台仍运行（前台服务常驻通知）。

### 2.5 后端（代码已改，未部署）
- `sedentary_reminder.INACTIVE_THRESHOLD_MIN` 90 → **60**；
- 其它个性化文案（高血压起身慢、糖尿病餐后走、关节坐位活动、≥65 岁防跌倒、高风险报告优先复查）沿用；
- 部后 Web/Harmony/服务端提醒同口径；当前客户端已按 60 分钟执行并忽略旧 `should_remind=false`。

## 3. 真机验证（2026-11-30 12:15–12:17）

- 用 debug-only intent `debug_sedentary_minutes=70` 模拟 70 分钟未活动；
- 通知栏出现（`dumpsys notification`）：
  - id=7201，channel `care_reminders`，importance=3（HIGH），actions=3；
  - title「久坐提醒」，text「已连续坐 70 分钟，起来走 2 分钟吧。起身走动 2–3 分钟…」；
- 系统 TTS 引擎（com.huawei.hiai）连接日志出现，语音朗读通道被触发；
- `sedentary_state.xml`：`last_movement` 为设定值、`last_notify` 已写入，重复提醒门控生效；
- crash buffer 空；APK 仅 adb 安装未发布。

截图：`_scratch/real_device/evidence_20261130_sedentary/sedentary_shade_final.png`。

## 4. 边界与后续

- 手环只有佩戴并在同步时才提供步数增量；没戴/没同步时无法知道是否在坐，可能根据手机计步兜底或漏判；
- 久坐判断基于"无步数增量"，不能区分"站着不动"和"坐着不动"，但两者都适合起身活动；
- 语音音量受手机媒体音量与系统 TTS 引擎影响；勿在需要静音的场合强行播放（后续可加"久坐语音提醒"开关）；
- 后端阈值/文案代码未部署（无 DEPLOY_PASS）；线上旧 `/reminders/today` 仍可能返回 threshold 90/should_remind=false，客户端已不依赖它；
- 当前测试是 debug 模拟 70 分钟；真实佩戴手环走动/久坐需要下一次真机自然验证；
- 版本仍 1.5.278/312 debug，仅本地安装，未发布。
