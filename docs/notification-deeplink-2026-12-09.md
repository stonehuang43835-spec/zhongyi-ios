# 通知文案与点击跳转收口（2026-12-09）

## 现象

用户截图：Android 通知「今日康养提醒」正文直接显示：

```text
{"id":"morning_bp","time":"07:30","kind":"measure_bp","title":"晨起血压与用药提...
```

同时，点击通知只打开报告/首页，不能落到对应内容。

## 根因

1. `/api/v1/reminders/today` 的 `tips` 已从**字符串数组**升级为**对象数组**：
   `{"id","time","kind","title","priority"}`；
2. `SedentaryReminder.maybeDailyTip()` 仍调用 `tips.optString(i, "")`，对象被 `toString()` 后整段塞进通知；
3. `notifyDailyTip()` 固定打开 `DailyReportActivity`，没有按 `kind` 路由；
4. 其他通知（异常/家庭预警/审核/首检/提醒语音）没有统一 JSON 清洗，存在同类风险。

## 修复

### Android

- 新增 `NotificationText`：
  - 检测 `{`/`[`；
  - 能解析就取 `title/message/content/text/body`；
  - 解析失败返回兜底，绝不回显原始 JSON；
  - 统一换行/空白压缩/最大 240 字。
- `SedentaryReminder`：
  - `tips.opt(i)` 按 `JSONObject` 解析；
  - 生成「07:30 晨起血压与用药提醒」「08:00 早餐提醒」；
  - 无有效文案则不投递；
  - `measure_bp/blood/血压` → `metric:blood_pressure`；
  - 心率/血氧/睡眠/步数 → 对应指标详情；
  - 饮食/用药/自定义 → 提醒/今日方案；
  - 久坐通知 → `DailyGuidanceActivity`。
- 所有内容通知统一接 `setContentIntent`：
  - 异常 → `AnomalyAlertActivity`；
  - 家庭预警 → `NotificationRouter.forAlert()`；
  - 家庭审核 → 审核页；
  - 首检 → `FirstCheckActivity`；
  - 提醒/语音提醒 → `MainActivity` 提醒 tab；
  - 更新失败 → `MainActivity`；
- 其他通知正文统一走 `NotificationText.clean`：`AnomalyNotifier`、`FamilyAlertNotifier`、`FamilyJoinNotifier`、`FirstCheckAnalysisService`、`ReminderAlarmReceiver`、`ReminderVoiceService`。

### HarmonyOS

- `Notify.publishAlert/publishFamilyAlert/publishReminder` 增加 JSON 清洗；
- `publishReminder` 增加 `page` 参数；
- `Index.fireReminder` 按 kind/title 映射：
  - 血压/心率/血氧/睡眠/步数 → `healthStatus`；
  - 饮食/用药/自定义 → `dailyCare`；
- 按钮仍走 `reminderAction`，点击正文走对应 `dshPage`。

### iOS

- 新增 `AppDelegate` + `UNUserNotificationCenterDelegate`；
- WakeWord「小安在叫你」通知带 `userInfo["dshPage"]="realtimeVoice"`；
- 点击后 `NotificationCenter` 通知 `MainTabView` 打开 `VoiceSheet`；
- 正文静态、不含 JSON；
- **Windows 无 Xcode，未编译/真机验证**；tree-sitter 语法 0 ERROR。

### Web

- 未发现浏览器 `Notification` 投递；无同类风险。

## 构建与证据

- Android `assembleDebug` **BUILD SUCCESSFUL**，APK 92,139,917 B，SHA256 `285B906C…D4D6`。
- HarmonyOS `assembleHap` **BUILD SUCCESSFUL**，HAP 13,228,441 B，SHA256 `1D45EF78…AFEA`。
- 静态审计：所有 `NotificationCompat.Builder` 内容通知都有 `setContentIntent`（仅纯状态通知 `WakeWordService` 无需跳转）。
- **已做一次运行时清洗验证**：通过 `am broadcast` 向 `ReminderAlarmReceiver` 注入原始 JSON 标题/正文，通知实际显示「康养提醒 / 点开查看今天的康养提醒」，未出现 `{"id":...}`。未触发真实 `/reminders/today` tips 通知；通知点击目标只做代码审计，未真机点击验收。

## 真机复测（R5CY92FPJMR，2026-12-09 10:03）

- 安装 APK `285B906C…D4D6`（App 1.5.463 / versionCode 496）；
- 删除本地 `daily_tip_date` 后打开 App，真实后端 `/reminders/today` 触发；
- `dumpsys notification` 中 id=7202：
  - `android.title = 今日康养提醒`
  - `android.text = · 07:30 晨起血压与用药提醒；· 08:00 早餐提醒`
- **未出现 `{"id":...}`**；
- `contentIntent` 存在；未完成通知栏点击目标页验收。

## 点击目标运行时核验

真机 `dumpsys activity intents` 中对应记录：

```text
PendingIntentRecord{106825b ... startActivity}
  requestCode=7311
  requestIntent=... cmp=com.lingdong.kangyang.voice/.MetricDetailActivity (has extras)
```

`requestCode=7311` 正是 `notifyDailyTip` 的 PendingIntent，目标为 `MetricDetailActivity`；说明点击目标已绑定到指标详情页。未做手指点击截图。

## 通知栏点击复测

- 在模拟器展开通知栏，实际节点为「康养提醒 / 点开查看今天的康养提醒」；
- 点击后进入 `LoginActivity`，因为模拟器 App 数据已清除、未登录；无法据此验证登录态下的目标 tab/指标页；
- 代码中 `ReminderAlarmReceiver` 的 `contentIntent` 为 `NotificationRouter.TARGET_REMINDERS`，登录后应落到提醒 tab；每日 tips 的血压目标为 `metric:blood_pressure`。

## 静态审计

`_scratch/check_notifications.py` 检查：

- Android 所有 `NotificationCompat.Builder` 内容通知都有 `setContentIntent`；
- 通知正文没有 `optString/toString` 直出；
- `SedentaryReminder` 不再使用 `tips.optString`；
- Harmony `Notify` 有 JSON cleaner、`Index` 有 `reminderPage` 路由。

结果：`NOTIFICATION_AUDIT PASS (0 issues)`。

## 残余

1. Android 真机需触发一次 `/reminders/today` 通知，确认正文无 JSON、点击进对应指标/方案页。
2. Harmony 真机通知点击需 hdc 验收。
3. iOS 已补 delegate + `userInfo` 路由，但未编译/真机验证。
4. 其他端历史通知缓存：已发出的旧通知需用户清除或等过期，新通知才生效。
