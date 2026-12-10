# 每日情况上报 + 个性化久坐提醒 · 产品与UI设计（2026-11-28）

## 1. 目标
- 依据用户综合身体情况（档案、年龄、性别、慢病/病史、用药、过敏、体质、最新检查风险、可穿戴数据）每日不间断给出个性提醒；检测到长时间不活动时提醒起身活动，并提示其他注意事项。
- 提供「今日上报」入口：手工或语音录入当天饮食、活动/康养运动、身体症状、心情等；数据进入每日健康数据（首页卡/健康状态/历史档案/时间线），便于后续个性化建议。

## 2. 入口与界面（三端一致的信息架构）
### 2.1 首页（Android/鸿蒙/Web Records 首页）
- 「今日上报」卡片置于健康数据卡下方：
  - 未上报：橙色描边卡片，标题「今日情况上报」，副标「吃了什么、活动了多少、身体有没有不舒服」+ 按钮「去上报」/「语音上报」。
  - 已上报：显示摘要 chips（如「3 餐 · 散步 30 分钟 · 无不适」）+ 「继续补充」。
- 「今日提醒」卡片（个性化）：
  - 久坐中：橙色/红色强调条「已连续坐 1 小时 40 分，起来走 2 分钟吧」+「已起身」「去上报」。
  - 其他提醒：按时间/风险显示 2–3 条（血压测量、控盐、喝水、用药核对、睡眠、复查），可展开全部。

### 2.2 上报页 `DailyReportActivity`（Android）/ `DailyReportPage`（鸿蒙）/ Records「今日上报」Tab（Web）
1) 顶部日期 + 「语音上报」按钮（麦克风图标，长按说话/点击开始，实时转文字填入备注，可编辑）。
2) 饮食：早餐/午餐/晚餐/加餐四个输入框；快捷标签「清淡/荤素搭配/外食/少油/没吃」。
3) 活动与康养运动：多选 tags（散步/快走/慢跑/太极/八段锦/广场舞/家务/骑行/拉伸/冥想/呼吸训练/泡脚）+ 时长（分钟）滑杆。
4) 身体感觉：多选（无不适/乏力/头晕/睡眠差/关节痛/腹胀/咳嗽/心慌/情绪低落/其他）+ 轻/中/重。
5) 心情与睡眠感受 + 备注（自由文本）。
6) 底部主按钮「保存今日上报」；已保存进入编辑态；保存成功 toast+返回；离线时保留草稿、联网重试。
7) 视觉：沿用现有 NativeUi/前端设计系统；爱马仕橙仅用于入口/进度/久坐强调；表单卡片分组、圆角、留白充足；一屏内可完成最小上报（只填饮食+活动+有无不适即可保存）。

### 2.3 通知
- 渠道「康养提醒」（Android，重要度 HIGH，可关闭）：久坐提醒（含「已起身/去上报/稍后」动作）、每日个性化提醒（可选 1 条/天）。
- 鸿蒙：App 内提醒卡 + 本地通知（前台/定时；无设备长驻后台受限，文档说明）。
- Web：记录页提醒卡（不推送）。

## 3. 数据模型与接口（后端）
### 3.1 表 `daily_reports`（新，SQLModel create_all 自动建表）
- id, account_id, member_id, report_date(date), meals(JSON), activities(JSON), wellness(JSON), symptoms(JSON), mood(str), sleep_feel(str), notes(text), source(manual|voice), created_at, updated_at
- 唯一键（member_id, report_date），同日 upsert。
- meals 形如 `{"breakfast":"燕麦鸡蛋","lunch":"...","dinner":"...","snacks":"..."}`
- activities `[{"name":"散步","duration_min":30}]`；wellness `["八段锦","冥想"]`；symptoms `[{"name":"乏力","severity":"轻"}]`
### 3.2 API（records 前缀）
- `POST /api/v1/records/members/{member_id}/daily-reports`（创建/更新今日或指定日期；body 见上；返回完整对象+saved）
- `GET /api/v1/records/members/{member_id}/daily-reports/today`
- `GET /api/v1/records/members/{member_id}/daily-reports?from=&to=&limit=`（倒序）
- 可选 `PUT /api/v1/records/members/{member_id}/daily-reports/{id}`
### 3.3 融入每日健康数据
- health-overview 增加 `daily_report`: `{today_done, today_summary, count_7d, last_at}`；`data_adequacy.reasons` 增加「有今日情况上报」；摘要/建议可引用上报内容（如“今日饮食偏油腻/活动达标”）。
- archive 增加 `counts.daily_reports`、`metrics.daily_report_count`；timeline 事件 `event_type="daily_report"`，title「今日康养上报」，summary 由饮食/活动/症状自动拼装；周/月报告计入。
### 3.4 个性提醒（扩展 `/api/v1/reminders/today`）
- 新增参数：`member_id`（可选）、`last_active_at`（ISO，客户端步数传感器最近活动时间）、`inactive_minutes`（可选）
- 响应增加：
```
"sedentary": {
  "should_remind": bool, "inactive_minutes": int, "last_active_at": "ISO",
  "title": "久坐提醒", "message": "个性化文案（含病史/年龄/风险）",
  "suggestion": "起身活动建议", "actions": ["moved","start_report","snooze"]
},
"daily_report_prompt": {"title":"今日情况上报","message":"..."},
"tips": [ ... 现有 items 摘要 ... ]
```
- 久坐判定：优先 `last_active_at`；未提供时用 steps 最新记录时间做低置信兜底；仅 08:00–21:30；阈值 ≥90 分钟；按病史/年龄个性化（高血压起身慢、糖尿病餐后走、关节问题坐位活动、≥65 岁防跌倒、高风险报告优先复查）。
- 文案多语言：新增 10 语言（zh-CN/en/th-TH/vi-VN/id-ID/ms-MY/fil-PH/km-KH/lo-LA/my-MM）的久坐/上报提示模板；现有 item 文案暂保持中文（动态数据，客户端原样展示），后续可扩展。

### 3.5 穿戴设备久坐监测 + 语音提醒（2026-11-30 增强）

- 阈值由 90 分钟改为 **60 分钟**（用户明确要求超过 1 小时提醒）；窗口仍 08:00–21:30。
- 活动来源：优先手环当日步数增量（`RingDeviceStore.saveDayTotals → SedentaryReminder.onWearableDaySteps`），
  手机 TYPE_STEP_COUNTER 兜底（Android 10+ 已请求 ACTIVITY_RECOGNITION）。
- 打开 App 不再重置久坐计时（绑定手环时）；只有无手环旧场景保留兜底。
- 通知同时使用本地 TTS 朗读；「已起身/稍后30分钟」停止语音；后端 `should_remind=false` 不再静默本地 60 分钟提醒。
- 后端 `sedentary_reminder.INACTIVE_THRESHOLD_MIN` 同步改 60（代码未部署）。
- 真机 debug 70 分钟验证：通知/动作/TTS 引擎连接均通过；证据 `_scratch/real_device/evidence_20261130_sedentary/`。
