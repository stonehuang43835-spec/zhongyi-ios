# 唤醒误报/空闲重复/昨晚睡眠查询修复（1.5.444）

## 问题

1. 刚唤醒，程序马上说“这个我没听清，请再说一遍”；
2. 放置空闲，又连续两次说“这个我没听清”；
3. 查询“昨晚睡眠记录”回复查不到；
4. 语音记录正常，不能修坏；
5. 唤醒仍不灵敏。

## 根因

### 1. 唤醒后的空/噪声被当成命令

唤醒词被 `extractWakeRemainder` 去掉后，若 ASR 还识别出“这个/那个/嗯”等环境词，旧逻辑会进入 unknown 分支并播澄清。单独唤醒时理论上 remainder 为空，但实际 ASR 尾音可能带一个“这个”，于是出现“刚唤醒就没听清”。

### 2. 未知澄清没有次数限制

unknown 分支每次直接播“这个我没听清，请再说一遍”。会话 45 秒空闲期间，环境噪声多次转成短文本，就会重复播两次甚至更多。

### 3. 昨晚睡眠查询的窗口取不到数据

`_sleep_window_answer` 按本地 18:00–次日 12:00 转 UTC 查 `sleep`，但存储的 `start_at` 与窗口时区不完全一致，rows 为空，于是回复“没有监测到睡眠记录”。实际设备有 7.1 小时睡眠（12-04 22:15）。

### 4. 唤醒灵敏度

- “小安”跨切片可能被截断；
- 轻声/远场能量低；
- ASR 可能识别成“小爱/小艾”。

## 修复

### Android

- 唤醒后只对**有意义内容**回应；`这个/那个/嗯/啊/喂/听得到吗` 等 filler 直接忽略，不播澄清；
- unknown 澄清**一次会话最多一次**；短文本（<3 字）或已澄清过时静默返回，不重复；
- 唤醒增加“小爱/小艾”近似词；
- 切片重叠 1.0s → 1.2s；
- 能量门限 60 → 45；
- 记录链路完全未改。

### 后端

- `_sleep_window_answer` 窗口为空时回退到当前设备最近一次睡眠，明确说“昨晚最近一次睡眠 X（记录时间 …）”，不再谎报没有记录；
- 保留原有窗口查询优先，不改变正常有窗口数据的回答。

## 实测

```text
小安
→ session listening ready (wake ack: 我在)
→ 无“没听清”

小安，这个
→ session ignore filler/noise: 这个
→ 无播报

小安，查询昨晚睡眠记录
→ session query reply: 昨晚最近一次睡眠 7小时6分钟（记录时间 2026-12-04 22:15）。

小安，帮我记录早上6-7点在玩手机
→ session record reply saved=true: 好的，已帮您记录并存档。
```

健康问题：

```text
小安，早上肚子胀，放屁，帮我分析原因
→ health=true healthTopic=true
→ thinking prompt start
→ session health stream: 早上有点肚子胀还总放屁…
```

## 门禁

```text
VOICE_ROUTING PASS 9/9
steps / short_bp / last_night_sleep / sleep / wake_only
record_wake / record_activity_range / record_implicit_activity / health_symptom

VOICE_GATE PASS appVersion=1.5.444
```

## 发布

- Android **1.5.444 / 478**
- SHA256 `D1FE5D194EF7409A3115B540344B24520B7777EE408AA425F42190C09EDD5C1A`
- 下载：https://tend.ldityun.com/downloads/lingdong-kangyang-1.5.444.apk
- 后端已部署睡眠查询 fallback。

## 真机边界

唤醒灵敏度这次只做了参数/词表修复；当前没有连接华为真机，**不能宣称真人声学已通过**。如果 1.5.444 仍漏唤醒，需要抓真机日志：

```text
adb logcat | grep -E "wake chunk|wake word detected|wake heartbeat|wake loop exception"
```

没有这些日志，继续盲调参数只会造成“改 100 次”的循环。
