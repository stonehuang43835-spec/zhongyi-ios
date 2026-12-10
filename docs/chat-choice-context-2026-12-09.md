# 简短/详细选择后的上下文续接修复（2026-12-09）

## 现象

Android「康养问询」截图（2026-12-09 06:33）：

1. 用户描述症状：“这个现象持续快10年了……”；
2. 助手回复：“你是想要我汇总简短回复你，还是详细回复你……”；
3. 用户回复：“详细”；
4. 助手返回连接失败兜底：“连接服务时遇到一点问题。先抱抱你，可以稍后再试，或去「档案」里记录此刻的感受。”

不是“详细”两个字被当成新问题回答，而是**流式请求失败后落到客户端兜底**。

## 根因

`/api/v1/voice/turn/text-stream` 与 `/api/v1/voice/companion/stream` 的“简短/详细”选择：

- 第一轮 `remember_pending` 保存原始问题；
- 第二轮用 `take_pending` **立即 pop/删除** pending；
- 随后才生成回答。

如果生成/网络失败：

- 客户端 `ChatFragment` 自动重试一次，重发的仍是“详细”；
- 服务端 pending 已被消费，重试时没有原始问题，只能再次追问或答非所问；
- 若重试仍失败，客户端显示 `chat_connection_issue` 兜底，即截图中的文案。

因此“上下文衔接”在**失败重试路径**上确实断了；正常成功路径上下文是通过 pending + conversation_id 保留的。

## 修复

`backend/app/src/service/dialog_choice.py`：

- 新增 `peek_pending()`：读取但不消费；
- 新增 `clear_pending()`：显式清理；
- `take_pending()` 改为 peek + clear，兼容 ESP/小智旧调用。

`backend/app/src/controller/voice_controller.py`：

- `text-stream` 选择“简短/详细”时改用 `peek_pending`；
- 只有真正产出回答（direct / short / done / local_fallback）后才 `clear_pending`；
- 生成异常或流中断时**保留 pending**，客户端重试“详细”仍能拿到上一轮问题；
- pending 过期（5 分钟/Redis 丢失）时明确回“上一轮的问题已过期，请重新描述”，不再重复问“简短/详细”；
- `detect_choice` 增加“新问题保护”：含“分析/症状/情况/问题/我的”等语义的长句不再被误判成“详细/简短”选项；
- 症状/现象类问题在模型失败时的本地兜底改为“这次智能分析暂时没接上，不按通用模板下结论”，不再用“吃好三餐”冒充分析；
- 过滤 `steps < 100`、`sleep <=0/>24` 等异常指标（截图的“昨日步数 15 步”不会再出现）；
- 检查到用户/DB 模型配置可能只有 provider 名称、没有 key/base；这种“半配置”会让 LLM 直接失败。已在 `_direct_voice_prompt_and_llm` 增加校验：key/base 任一为空时回退到服务端 `OPENAI_API_KEY/OPENAI_BASE_URL`（或 `DEEPSEEK_*`），避免因半配置整条链路降级；
- `/companion/stream` 同样改为 peek/clear；生成空结果时提示“再点一次详细/简短”，不丢原问题。

## 最终根因（2026-12-09 07:17 生产确认）

1. **上下文丢失**：pending 被 `take_pending` 一次性消费，流失败重试只带“详细”。→ 已改 peek/clear。
2. **模型 401**：用户/DB 模型 provider 写的是 `deepseek`，但 base_url 是 `https://api.apiyi.com/v1` 聚合网关。`ChatDeepSeek` 会忽略自定义 base_url，拿 apiyi 的 key 去请求 DeepSeek 官方端点，返回 `401 api key ****3660 is invalid`。`_direct_voice_stream` 失败后 Agent 也失败，最终落 `_local_health_reply`。
   - 修复：provider=`deepseek` 且 base_url 不是 `deepseek.com` 时，强制按 `openai` 兼容协议走；fallback 也使用 `provider=openai`。
3. **兜底不专业**：`_local_health_reply` 无条件拼 `records/score/risk/advice`，且 steps 未过滤。→ 已改症状安全分诊 + 异常值过滤。

## 生产验证（已部署）

- 07:09 部署 `dialog_choice.py` + `voice_controller.py`；07:17 再部署 provider 修复。
- `text-stream`：
  - 首次 → 200 choice_prompt；
  - 回“详细” → 200，`query_type=voice_direct`，reply 358 字，明确引用“持续快 10 年、午睡时明显、最近晚上/白天也出现”，追问具体表现，无 `local_fallback`。
- 生产容器内直接调用 `_local_health_reply(..., 症状 query)` → 返回安全分诊文本，不再拼指标。
- 后端日志不再出现 401；仍存在独立的“无效的刷新令牌 / account_id ''”错误（其它接口，另项处理）。
- 当前详细回答约 8–15 秒，属模型延迟；不影响正确性。

## 修复后的验证

- `python -m py_compile dialog_choice.py voice_controller.py`：通过。
- pending 单测：连续两次 `peek` 均返回原问题，`take` 后清空。
- 生产 text-stream 详细请求：`voice_direct`，保留上下文，无 `local_fallback`。
- 生产容器内症状兜底：安全分诊文本，无指标堆砌。
- `ISSUE_REGISTRY_GATE PASS (138 checks)`；`CHAT-008/009` 已 fixed。
- Android `ChatFragment` 自动重试增加 **1.2 秒延迟**（502/容器重启常在 1 秒内恢复），仍只重试一次；构建 APK 92,531,646 B，SHA256 `F44F9E1F…1E72`。

## 仍需观察

1. 详细回答约 8–15 秒，需评估是否加首字节心跳/更快的模型路由。
2. 日志中的“无效的刷新令牌 / account_id ''”是独立鉴权问题，需另项排查。
3. 502 在部署/重启窗口仍可能出现；客户端已延迟重试一次，但无法保证跨重启成功。
4. 截图账号是真实用户，生产验证用的是测试账号；回答内容已按同一链路验证。


## 2026-12-09 10:57 追加：同一会话模式记忆 + 上文衔接

### 新现象

黄磊账户 10:47-10:50：

1. 首问脸部/午睡发痒，助手详细回答；
2. 用户补充"这个现象10年前就有…"；
3. 助手又询问"简短还是详细"；
4. 用户点"详细"后，助手却说"您还没讲这个现象具体是什么感觉"，完全丢失上一轮症状和回答。

### 根因

- 回复模式只存在 pending 里，没有按 `conversation_id` 持久化，所以每次追问都重新询问；
- `/voice/turn/text-stream` 的直达模型链路 `_direct_voice_*` 只注入今日上下文，不读取同一会话最近消息；
- 详细回答生成时只看到当前补充句，看不到首问症状和上一轮回答。

### 修复

- `dialog_choice` 新增按 `account:member:conversation` 的 `get_reply_mode/set_reply_mode`（Redis 24h + 进程兜底）；同一会话选过简短/详细后不再询问，换会话才重新询问。
- `conversation_log_service.recent_dialog_context` 读取同一用户、同一会话最近 6 条消息，带"必须承接上文"说明，限制长度，防止上下文膨胀。
- `_direct_voice_reply/_direct_voice_stream/_direct_voice_prompt_and_llm` 增加 `conversation_id`，把近期对话拼入提示词。
- text-stream：提前解析 conversation_id；选择时写入模式；后续分析问询直接按已存模式生成。
- Web `/chat/generate` 直连分支传入 conversation_id；ESP `_answer` 也按最新会话读取/写入模式。

### 生产验证（QA 账号，同一 conversation）

- 首问"中午想睡觉脸部突然发痒…帮分析一下" → `choice_prompt`；
- 回"详细" → `voice_direct` 641 字，引用舌象/CRP/RF，回答脸部瘙痒；
- 同一会话追问"这个现象10年前就有，以前主要是中午午睡，现在晚上和白天也会出现" → **不再询问简短/详细**，直接 `voice_direct` 773 字；
- 回答明确承接："十年一直有、只是范围从午睡扩到夜间和白天…"，并继续引用舌象、CRP/RF、硝苯地平。

### 未验证

- ESP 容器内同一 asyncio 事件循环测试受脚本多 loop 影响，不能作为生产结论；
- Android 真实黄磊账户未重新发问验证；需更新后端后由用户复测；
- 客户端无需改 APK（后端已部署）。


### Web 同会话复测（2026-12-09 11:08）

- 首问“中午想睡脸部发痒…” → `voice_direct` 527 字，引用舌象/CRP/RF；
- 同 conversation 追问“这个现象10年前就有…” → **`voice_direct` 597 字，不再掉回 tcm-chat**；
- 回答承接“十年反复、现在范围还扩大”，并引用 11/20 CRP/RF、11/28 舌象、硝苯地平。


### 当前会话回填

黄磊当前会话 `6a8c6e66-77ca-4953-9816-56ceadd10ed1` 已在生产回填 `detailed` 模式；用户无需再点一次“详细”，直接继续追问即可。新会话仍会先询问一次。


### ESP 同会话复测（2026-12-09 11:16）

容器内单一 asyncio loop：

- 首问 → 简短/详细选择；
- 回“详细” → `dialog-bridge fast detail answer len=453`；
- 追问“这个现象10年前就有，现在晚上也会出现” → 日志 `stored mode=detailed follow-up`，**不再询问简短/详细**，453→520 字，承接十年病史与上一次症状。

说明 ESP 也已使用同一会话模式与分析上下文。


## 2026-12-09 11:30 纠正：第一次回填没有真正写入 Redis

用户 11:24 复测仍被询问“简短/详细”，说明上一轮回填不成立。

复核发现：回填命令在 `docker exec python -c` 的临时进程里执行 `set_reply_mode`，
该进程没有初始化 `redis_manager`；只写进了进程内 `_MODE`，Redis 键实际不存在。
因此用户重新打开/换 worker 后仍按“未选择”处理。

已直接写入 Redis 键并验证：

```text
dialog-mode:7d6a...:8830...:6a8c...
{"mode": "detailed", ...}
```

用与后端相同的 `redis_manager.init(REDIS_URL)` 调用 `get_reply_mode(...)`，
返回 `MODE detailed`。

同时新增 `/voice/turn/text-stream` 日志：
`[voice] text-stream cid=... requested_cid=... stored_mode=...`，
用于下次确认客户端实际 conversation_id。

**当前仍待用户在同一会话复测**；如果仍询问，日志会显示 cid 与回填键不一致，
需要按真实 cid 重新写入。
