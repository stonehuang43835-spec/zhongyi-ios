# 折线日期 + 提醒时间卡 + 首检语音播报（2026-12-11）

## 1) 折线图上方加日期

`BaselineSparkView`：

- 新增 `setDates(String[])` / `setDateColor(int)`；
- 在折线**上方**留 14dp 一行画日期，取首/中/尾三个点（n<7 只画首尾），
  标签格式 `MM/dd`（如 `11/27`、`12/04`、`12/11`）；
- 日期颜色默认中性灰 `#8A8AA3`，接入时用 `care_muted`，**不再沿用预警线橙色**，
  避免把日期误读成告警；
- 图高从 96dp 提到 110dp，容纳日期行。

`HomeFragment.renderBaselineBody()` 从后端 `series[*].date` 收集日期并传入。

真机截图确认：`11/27`、`12/04`、`12/11` 显示在折线上方，灰色。

## 2) 红框「家人与设备」换成「提醒时间」

`insertFamilyDeviceCard()` 整体重写为「提醒时间」卡：

- 头部：提醒时间 + 「到点语音播报」；
- 提示：`说一句「每天八点提醒我吃降压药」，或点下面手工添加。`
- 列表：每条显示 `HH:mm` + 内容 + 周期/状态 + 删除（二次确认）；
- 按钮：`语音说一句` / `手工添加`。

新增两个类：

| 类 | 职责 |
|---|---|
| `CustomReminderStore` | 本地存储（prefs `custom_reminders`），字段 id/title/time/repeat/date/enabled/voice；时间归一化（`8点30` → `08:30`）、周期归一化（每天/工作日/周末/仅一次） |
| `CustomReminderScheduler` | AlarmManager 排程；按 repeat 算下一次（一次/每天/工作日/周末）；到点后自动排下一次，`once` 自动停用；`rescheduleAll` 在 App 回前台时重建 |

`ReminderAlarmReceiver` 在 `ACTION_FIRE` 后对自定义提醒回调
`CustomReminderScheduler.onFired()`，与已有系统提醒共用同一套通知 + 语音播报链路。

`MainActivity.onResume()` 增加 `CustomReminderScheduler.rescheduleAll(this)`，
杀后台/重启后提醒仍在。

### 语音添加

`startVoiceReminderCapture()`：系统 `SpeechRecognizer`（zh-CN）听一句 →
`applySpokenReminder()` 解析：

- 周期：每天/每日/工作日/周末/一次；
- 时间：`8点`、`八点半`、`下午3点`、`20:30`（中文数字 + 下午偏移）；
- 内容：剥离周期/时间/「提醒我/帮我记着/设置」等词，剩下的就是提醒内容。

解析结果先弹确认框（时间/内容/重复），确认后才保存。

真机验证：写入 `cr_test1 08:30 吃降压药 每天` 后，
logcat `CustomReminder: scheduled id=cr_test1 repeat=daily at=12-12 08:30`，
卡片显示 `08:30 / 吃降压药 / 每天 · 已开启 / 删除`。

## 3) 首检完成后语音播报

`FirstCheckAnalysisService.finish()` 增加 `speakResult()`：

- 不再弹「已完成」通知（保持上一轮的要求）；
- 改为调 `ReminderVoiceService.start(...)` 播报：
  - 成功：「黄叔叔，今日首检已完成，打开今日首检就能看到结果。」
  - 失败：「…今日首检没有完成，稍后再试一次。」
- 走同一个语音开关 `VoiceRobotStore.reminderVoiceEnabled`，关闭则不播。

## 验证

```text
真机：折线日期 11/27 12/04 12/11（灰色）
真机：提醒时间卡（08:30 吃降压药 每天·已开启 删除 / 语音说一句 / 手工添加）
logcat：CustomReminder: scheduled id=cr_test1 repeat=daily at=12-12 08:30
```

APK：

```text
A9BC84105AE8DB3F92A4D9B4573B1EBE3851642613CEE0ADB16DA312337CC59C
```

已 adb install。**仅本地安装，未发布。**

## 说明

- 闹钟用 `setExactAndAllowWhileIdle`（Android 12+ 若未授予精确闹钟权限则退化为
  `setAndAllowWhileIdle`，可能延迟几分钟）；
- 「仅一次」提醒触发后会自动停用，不再重复；
- 语音播报需要系统中文 TTS，无中文引擎时只留通知。
