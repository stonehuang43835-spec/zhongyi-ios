# 首页康养准则 · 按时段（2 小时）动态建议设计（2026-11-28）

## 目标
首页「今日康养准则」不再一天只生成一次，而是**每 2 小时随时段切换**，结合用户档案（年龄/性别/慢病/用药/过敏/体质）、最新检查风险、近 3 日与今日可穿戴数据、今日情况上报，给出**本时段可立即执行**的专业康养建议。

## 12 个时段（本地时间）
| idx | 时间 | 标签（zh） | period |
|---|---|---|---|
| 0 | 00:00–02:00 | 夜间安睡 | night |
| 1 | 02:00–04:00 | 凌晨养护 | night |
| 2 | 04:00–06:00 | 清晨前 | dawn |
| 3 | 06:00–08:00 | 晨起 | morning |
| 4 | 08:00–10:00 | 上午 | morning |
| 5 | 10:00–12:00 | 午前 | forenoon |
| 6 | 12:00–14:00 | 午间 | noon |
| 7 | 14:00–16:00 | 下午 | afternoon |
| 8 | 16:00–18:00 | 傍晚 | evening |
| 9 | 18:00–20:00 | 晚间 | evening |
| 10 | 20:00–22:00 | 夜间放松 | night |
| 11 | 22:00–24:00 | 睡前 | night |

客户端展示本地化标签；后端按 `lang` 返回内容。

## API（扩展，向后兼容）
`GET /api/v1/daily-guidance/members/{member_id}?lang=zh-CN&refresh=false&slot=`
- `slot` 可选 0–11，仅测试/调试用；缺省取当前本地时间对应 slot。
- 响应在原字段基础上新增：
```
"slot": {"index":7,"start":"14:00","end":"16:00","label":"下午","period":"afternoon","local_hour":15},
"valid_from":"2026-11-28T14:00:00+08:00",
"valid_until":"2026-11-28T16:00:00+08:00",
"next_update_at":"2026-11-28T16:00:00+08:00",
"slot_advice":[{"title":"午后活动","body":"..."}, ...2-4条],
"personalization":["昨夜睡眠 7.6h","今日已上报：午餐清淡/散步30分钟","档案有高风险检查：优先复查"],
"headline","basis","exercise","meals","energy","avoid","taboo","watch","model","fallback","generated_at","disclaimer" (保留)
```
- 缓存 key：`account:member:date:slot:lang`，TTL 到 slot 结束；`refresh=true` 强制重生成。
- 兜底：AI 失败时按 12 时段 + 个人状况规则生成（10 语言时段标签/建议骨架），禁止诊断/用药指令。

## 客户端行为
- 首页卡片：时段标签 + headline + 2–3 条 slot_advice + 「最近更新 HH:mm」+ 查看完整准则。
- 缓存按 slot+date 保存 `valid_until`；onResume/onPageShow 检查，过期或新时段自动刷新（缓存优先渲染，不闪空）；可见时定时到下一时段边界自动拉取；失败保留最近建议并标注时间。
- 完整页：展示 headline/basis/exercise/meals/energy/avoid/taboo/watch/slot_advice/personalization 与下次更新时间。
- Web 在 Records 首页增加同款卡片，2 小时边界刷新。
