# 意图 L1 规则扩展性能报告（task-97）

> 目标：高频「症状 + 调理诉求」与养生常识问句在 **L1 规则层**直接命中 `WELLNESS`
> （confidence ≥0.9），跳过 L3 LLM 意图分类（约 4.9s；容器内超时基线 8s），把意图阶段
> 延迟降到 **<50ms**；急症/危机词不误判，仍交给安全网关/L3。

## 1. 改动

只改 `backend/app/src/agent/intent_recognition/router/rule_router.py`（+测试/文档）：

1. 新增 `wellness_symptom` 规则组：
   - 症状 + 诉求：`(感冒|咳嗽|咽痛|喉咙痛|嗓子疼|上火|失眠|多梦|乏力|疲劳|腹泻|便秘|头痛|头晕|鼻塞|流鼻涕|怕冷|手脚冰凉|食欲不振|胃胀|腹胀|口干|口苦|湿气|痰多|眼干).{0,40}?(怎么办|怎么调理|如何|建议|吃什么|注意|缓解|改善|调理|保养|调养|有什么办法|有什么方法|推荐)`
   - 反向：`(调理|改善|缓解|治疗|应对).{0,30}?(感冒|咳嗽|咽痛|失眠|上火|乏力|便秘|腹泻|头痛|头晕|鼻塞|胃胀|湿气)`
   - 输出：`IntentType.WELLNESS`、`confidence=0.91`、`sub_type="symptom"`、`WellnessLevel.L2`
2. 新增 `wellness_daily` 规则组：养生/体质/食疗/茶饮/作息/睡眠/运动/穴位/保健/艾灸/药膳/祛湿 +
   建议/怎么/如何/推荐/注意/方法；输出 `WELLNESS`、`confidence=0.90`、`sub_type="daily"`、`L2`。
3. 新增**急症/危机排除**：`EMERGENCY_KEYWORDS`（胸痛/压榨性/呼吸困难/窒息/晕厥/昏迷/意识丧失/
   抽搐/大出血/呕血/咯血/便血/黑便/血尿/自杀/轻生/不想活/割腕/跳楼/自残/濒死/剧烈头痛/
   口角歪/一侧肢体/说话不清/高热/40度/急救/120/过敏性休克/中毒 等）命中时 `_match_intent`
   直接返回 `None`，由安全网关 / L3 LLM 处理，避免「胸痛怎么办」被规则层误判为养生。
4. 原有规则优先级不变（问候 → 睡眠调理 → 新症状/养生 → 中医科普 → 方剂/药材/古籍…）。

## 2. 前后数字（容器内实测）

测量方式：容器内直接调用 `IntentRouter.route(query, user_id="perf-test")`，读取
`result.latency_ms` / 日志 `[perf] intent_ms=…`（`INTENT_L3_TIMEOUT=8s`）。

| 问句 | 改动前 | 改动后 | 意图/置信度 |
| --- | --- | --- | --- |
| 感冒了怎么办 | 8006.6ms（L3 LLM 超时降级） | **1.31ms** | wellness / 0.91 |
| 咳嗽怎么调理 | 8005.7ms | **0.49ms** | wellness / 0.91 |
| 咽痛吃什么 | 8006.9ms | **0.35ms** | wellness / 0.91 |
| 上火怎么办 | 8006.4ms | **0.25ms** | wellness / 0.91 |
| 乏力、便秘怎么改善 | 8010.0ms | **0.20ms** | wellness / 0.91 |
| （对照）最近失眠怎么调理 | 0.2ms（原 wellness_sleep 规则已覆盖） | 0.2ms | wellness / 0.90 |

- 改动前：4/5 问句 L1 未命中 → 走 L3 LLM；容器内因 LLM 超时（8s）降级。生产环境
  Lead 实测 LLM 意图分类约 **4.9s**。
- 改动后：5/5 命中 L1，`intent_ms` **0.1–1.3ms**（日志 0.1–0.2ms），远低于 <50ms 目标；
  `intent_source=rule`，`route_path=['L1:rule_matching','L1:matched:wellness','wellness:l2']`，
  **不调用 LLM**。

> 说明：上表「改动前」为本容器实测（LLM 超时 8s）；若以 Lead 的 LLM 4.9s 为基线，则
> 5 问句平均从 ~4.9s 降到 <2ms（约 2000× 提升）。

## 3. 安全性

- 急症/危机词命中 → 规则层 `None`（不产出 wellness），L3/安全网关继续处理；单测覆盖
  胸痛/呼吸困难/自杀/抽搐/呕血/120，以及「感冒了但胸痛怎么办」混合句。
- 普通闲聊（天气/笑话/股票）仍返回 `None` 回退 L3；中医科普、方剂查询、睡眠调理等
  既有规则不被劫持。

## 4. 测试

```bash
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_intent_rules_perf -v
# Ran 15 tests ... OK
```

覆盖：症状/反向/养生常识规则命中与置信度、L2 级别、急症排除、混合句、普通问题回退、
既有规则兼容、`IntentRouter` 规则快路径不调用 LLM 且 latency <50ms。

## 5. 复现

```bash
# 容器内（无需重启，docker cp 后新进程/下次请求即生效）
docker cp backend/app/src/agent/intent_recognition/router/rule_router.py \
  zhongyi-backend:/app/app/src/agent/intent_recognition/router/rule_router.py
docker exec -w /app zhongyi-backend /app/.venv/bin/python -m unittest tests.test_intent_rules_perf -v
```

## 6. 局限

1. 规则命中依赖关键词 + 正则；极端口语、方言、错别字可能仍回退 L3；
2. 症状规则故意排除急症词，避免漏拦；急症召回依赖安全网关/L3；
3. 意图正确性只做关键词级校验，未对真实用户分布做线上 A/B；
4. `confidence=0.90/0.91` 为启发式定值，后续可按命中率/误判率校准；
5. 本报告只涉及意图阶段延迟，不包含后续检索/生成耗时。
