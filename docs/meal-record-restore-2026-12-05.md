# 早餐记录误删恢复与 meal query 修复（2026-12-05）

## 问题

用户反馈“我说了早上吃什么，查不到了”。

## 真相

`voice_utterances` 里确实有 2026-12-05 07:50:44 的原始记录：

```text
帮我记录两个馒头，一个鸡蛋，一碗粥。
intent=record_diet status=processed
```

但 2026-12-05 的 `daily_reports.meals` 被我之前在“清理测试饮食”时清空，导致早餐数据丢失。这是数据操作错误，不是用户没说。

已从原始语音记录恢复：

```json
{"breakfast":"两个馒头、一个鸡蛋、一碗粥"}
```

并重建 2026-12-05 每日汇总；备注恢复为：

```text
[语音] 帮我记录两个馒头、一个鸡蛋、一碗粥。
```

## 查询为什么也答不出

即使记录恢复，旧 `parse_intent` 只识别：

```text
我早上吃了什么
今天早上吃了什么
```

不识别：

```text
我早上吃什么了？
早餐吃了什么？
```

- “我早上吃什么了”落成 `unknown`；
- “早餐吃了什么”落成 `query_data`，没有走 meal query。

已把 `吃什么了/吃什么/早餐吃了什么/早餐吃什么` 等加入 `query_meal`，同时保留不碰用药问询的排除。

## 验证

生产：

```text
小安，我早上吃什么了？
→ intent=query_meal
→ 今天的早餐是：两个馒头、一个鸡蛋、一碗粥。

小安，今天早上吃了什么？
→ query_meal，同样回答早餐内容。

小安，早餐吃了什么？
→ query_meal，同样回答早餐内容。
```

App：

```text
session routing flags data=false meal=true record=false
session query reply: 今天的早餐是：两个馒头、一个鸡蛋、一碗粥…
```

回归：

```text
VOICE_ROUTING PASS 11/11
```

包含 meal_query、短查询、昨晚睡眠、唤醒、记录、健康症状、开放健康问题。

## 规则

- 真实账号 `daily_reports`/`voice_utterances`/`health_events` 禁止为了“清理测试数据”删除或覆盖；
- 测试必须使用测试账号，或明确标记的测试记录；
- 用户记录丢失时先从 `voice_utterances.transcript` + `daily_reports` 恢复，不要重新问用户；
- 记录恢复后必须重建对应日期汇总，并核对 API `meals`、`notes`、每日汇总。
