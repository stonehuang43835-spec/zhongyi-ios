# 语音指令 → 功能路由 → 自动存档 → 语音确认 规范（全局唯一实现）

> 用户要求（2026-11-28）：唤醒“小安”后说的话必须自动衔接到对应功能。例如“帮我记录早餐吃了2个鸡蛋、2个馒头、一碗粥”：
> - 记录到具体年月日时分秒；
> - 属于当前用户；
> - 自动进入历史记录/健康档案；
> - 存档后自动语音提醒“已存档记录，请主人放心”；
> - 其他功能同理；所有客户端同一套能力与实现。

## 1. 核心原则
- **后端唯一负责意图解析/业务写入/存档/确认文案**；客户端只负责唤醒、录音、上传、显示和播放，禁止各端各自写一套意图规则。
- 语音记录 **自动保存**（用户明确要求），同时提供“撤销刚才那条/修改”入口；低置信（如没听清物品/药名）进入待确认，不假装成功。
- 时间双记录：`spoken_at`（语音开始/结束的真实时间，精确到秒）+ `occurred_at`（语义发生时间，能确定则到分/秒，不能确定则保留时段并标 `time_confidence=medium/low`）。
- 语音确认必须引用实际保存内容与时间，不能只说“已记录”；确认文案 10 语言；TTS 用云真人音色。
- 医疗安全：记录类只存档，不自动诊断/不推荐剂量；急症指令直接安全话术+120/家人。

## 2. 统一请求/响应（所有客户端）
### 请求 `POST /api/v1/voice/command`
```json
{
  "text": "帮我记录早餐吃了2个鸡蛋、2个馒头、一碗粥",
  "member_id": "当前成员ID",
  "language": "zh-CN",
  "spoken_at": "2026-11-28T07:12:35+08:00",
  "ended_at": "2026-11-28T07:12:41+08:00",
  "voice_utterance_id": "客户端可选去重ID"
}
```
### 响应
```json
{
  "intent": "record_diet",
  "member_id": "...",
  "spoken_at": "...",
  "occurred_at": "2026-11-28T07:12:35+08:00",
  "time_confidence": "high",
  "meal_period": "breakfast",
  "items": [
    {"name": "鸡蛋", "quantity": "2个"},
    {"name": "馒头", "quantity": "2个"},
    {"name": "粥", "quantity": "1碗"}
  ],
  "saved": true,
  "records": [
    {"type": "daily_report", "id": "...", "summary": "早餐：鸡蛋2个、馒头2个、粥1碗"},
    {"type": "health_event", "id": "...", "summary": "语音记录早餐"}
  ],
  "archive": {"archived": true, "location": "today_report+health_events", "history_visible": true},
  "reply_text": "好的，已帮你记录今天的早餐。",
  "confirmation_text": "已为您记录并存档：2026年11月28日 07点12分，早餐，2个鸡蛋、2个馒头、1碗粥。请主人放心。",
  "audio_base64": "可选：直接返回确认语音"
}
```
- 幂等：同账号+同 transcript+同 spoken_at（秒）重复提交返回同一记录，不重复入库。
- 撤销：`POST /voice/utterances/{id}/undo` 软删除/撤销对应 daily_report/health_event。

## 3. 意图 → 功能映射（至少覆盖）
| 语音说法示例 | intent | 写入目标 |
|---|---|---|
| 记录早餐吃了2个鸡蛋、2个馒头、一碗粥 | record_diet | 今日上报 meals + health_events；早餐时段 |
| 中午吃了黄瓜、辣椒炒肉 | record_diet | 今日上报午餐 + health_events |
| 昨晚睡了6小时/今天睡不好 | record_sleep_feeling | 今日上报睡眠感受 + health_events |
| 今天有点头晕/乏力/胸闷 | record_symptom | 今日上报 symptoms + health_events；高风险词提示就医 |
| 吃了降压药/硝苯地平1片 | record_medication | 今日上报 medication + health_events；不推荐剂量 |
| 散步30分钟/八段锦20分钟 | record_activity | 今日上报 activity + health_events |
| 心情不错/有点焦虑 | record_mood | 今日上报 mood + health_events |
| 血压120/80/血糖6.2/体重70公斤 | record_vitals | 健康事件/指标记录（需白名单校验） |
| 今日我的身体状态怎么样 | query_status | 读取当日报告/睡眠/指标/风险 → 回答 |
| 今天还有什么要做的/提醒我吃药 | query_plan | 今日待办/提醒 → 回答 |
| 打电话给女儿/叫家人 | family_call | 跳转家庭联系人/拨号（需授权） |
| 我不舒服/胸口疼 | emergency | 不写入普通记录，立即安全话术+120/家人 |

## 4. 时间解析规则
- 明确日期/时间（“今天/昨天/11月28日/中午12点/7点20分”）→ 解析到具体日期+时分秒；
- 只说餐次（“早餐/午饭/晚饭/加餐”）→ 当天对应餐次时段，`occurred_at` 用该时段+当前分钟；在确认文案中显示“早餐（记录于 07:12）”；
- 只说“刚才/刚刚” → 用 `spoken_at` 减 1–2 分钟（可配置）或直接用 `spoken_at`；
- 无法确定 → 用 `spoken_at`，`time_confidence=low`，确认文案说“按你刚才说话的时间记录”。
- 数据库字段：`spoken_at`、`ended_at`、`occurred_at`、`time_confidence`、`transcript`、`source=voice`、`voice_utterance_id`。

## 5. 自动存档与历史记录
1. 写 `daily_reports`（今日上报，来源 voice，记录发生时间/转写/原始语音 id）；
2. 写 `health_events`（type=diet/symptom/medication/activity/mood/vitals，occurred_at，confidence，source=voice）；
3. `voice_utterances` 记录 intent/时间/结果 id/状态；
4. 档案时间线/历史记录自动可见；家庭共护按现有权限展示；
5. 确认：先写库成功，再返回 `saved=true` + `confirmation_text` + 可选 TTS；客户端播报“已存档记录，请主人放心”；
6. 失败：返回友好错误 + “再说一次/改用文字”，不谎称已保存。

## 6. 客户端一致性
- Android/Harmony/Web/iOS 共用 `/voice/command` 与响应结构；
- 每端流程：唤醒或按住说 → 上传 ASR → 调 `/voice/command` → 显示解析后的时间/食物/症状卡片 → 播报确认 → 提供“撤销/修改”；
- 客户端不实现自己的食物/时间解析；只做展示/纠错/重试；
- 唤醒词平台差异（Android 离线 KWS，鸿蒙 POC/大按钮，Web 按住说），但后续处理完全一致；
- 所有确认文案 10/11 语言、专业康养术语，无原始字段/开发者错误。

## 7. 验收用例（必须真实跑）
1. “帮我记录早餐吃了2个鸡蛋、2个馒头、一碗粥” → 今日上报早餐、时间戳、历史记录、确认语音“已存档记录，请主人放心”；
2. “中午吃了黄瓜、辣椒炒肉” → 午餐条目；
3. “昨晚睡了6小时” → 睡眠感受；
4. “今天头晕/乏力” → 症状记录 + 安全提示；
5. “吃了硝苯地平1片” → 用药记录，不推荐剂量；
6. “散步30分钟” → 活动记录；
7. “今日我身体状态怎么样” → 引用当天数据回答；
8. 重复同一句 → 不重复保存；撤销 → 记录消失；
9. Android/Harmony/Web 三端同一输入，保存结果/历史/确认文案一致；
10. 10 语言确认文案无 CJK 泄漏（非中文），无原始错误。
