# ESP 首检 / 身份「查不到」根因锁定（2026-12-12 最终版）

> 用户反馈：「小安仍然不知道我的年龄，包括今日首检仍然不知道，**但它知道舌检、其他记录**，
> 麻烦你真正锁定你修改了什么导致」
>
> 「你必须把用户任何记录都能通过小智 MCP 查询，并且使用这些记录、个人健康、档案、化验单等，
> 完成问询分析类问题」
>
> 登记册：`ESP-029`（首检劫持）、`ESP-028`（MCP 容器旧代码 + 身份问法）

---

## 0. 「舌检能查、首检查不到」这句话本身就是线索

两者都走 `preanswer`，为什么一个行一个不行？

打点对比（同一时刻、同一容器）：

| 问句 | `preanswer` 结果 | `_answer` 实际返回 |
|---|---|---|
| 今天的首检情况怎么样？ | **121 字**真实记录 ✅ | **15 字**「首检提醒没有发出，请稍后再试。」❌ |
| 今天的首检有记录吗？ | **121 字** ✅ | **15 字**同上 ❌ |
| 最新的首检记录是哪一天的？ | **121 字** ✅ | **15 字**同上 ❌ |
| 我的舌象怎么样 | 正常 | 正常 ✅ |

**`preanswer` 一直是对的，是 `_answer` 在它之前就把首检问题截走了。**

---

## 1. 真正的根因：`if "首检" in text:` 无条件劫持

`xiaozhi_mcp._answer` 里原本是：

```python
# 今日首检：ESP 语音触发，手机上打开拍照流程（照片必须在手机上拍）。
if "首检" in text:                                  # ← 只要含「首检」二字
    try:
        ok = await _request_first_check(account_id, member_id)   # 无条件触发拍照
        reply = ("好的，今日首检已经发到您手机上了。…") if ok \
                else "首检提醒没有发出，请稍后再试。"
        _remember_assistant(account_id, reply)
        return reply                                 # ← 立即 return，preanswer 永远走不到
```

**任何含「首检」二字的问题**——不管是"今天首检怎么样""首检有记录吗""最新首检是哪天"——
都被当成**"现在要去做首检"**，去触发手机拍照流程，然后立刻返回。

副作用也印证了这一点：日志里反复刷

```
DETAIL: Key (family_id, alert_type, source_id)=(…, first_check, first_check:8830…)
        already exists.
```

每一次误触发都试图插入一条"今日首检"告警，撞唯一约束失败——**这就是劫持的指纹**。

### 为什么舌检没事

舌检走的是 `preanswer` 的 `local_tongue`，`_answer` 里**没有** `if "舌象" in text` 这种劫持，
所以能正常读到记录。

---

## 2. 修复

```python
if "首检" in text:
    _is_action = False
    try:
        from app.src.service.chat_preanswer_service import (
            _FIRST_CHECK_ACTION_PATTERNS as _FC_ACTION,
        )
        _is_action = bool(_FC_ACTION.search(text))
    except Exception as exc:
        logger.warning("[xiaozhi-mcp] first-check action detect failed: %s", exc)
        # 检测失败时保守：只有明确「做/拍」才当动作，避免又吞掉查询
        _is_action = any(w in text for w in ("帮我做", "开始做", "现在做", "拍一张", "做一次"))

    if _is_action:
        ok = await _request_first_check(account_id, member_id)
        reply = "好的，今日首检已经发到您手机上了。…" if ok else "首检提醒没有发出，请稍后再试。"
        _remember_assistant(account_id, reply)
        return reply
    else:
        logger.info("[xiaozhi-mcp] first-check query (not action), pass to preanswer q=%s", text[:30])
```

配套把动作模式从「做首检」收紧为**祈使句**（否则"今天做首检了**吗**"仍会被误判）：

```python
_FIRST_CHECK_ACTION_PATTERNS = re.compile(
    r"(做一次首检|做下首检|做个首检|开始首检|帮我做首检|帮我拍|来一次首检|"
    r"拍一张|重新做首检|要拍首检|现在做首检)")
```

### 修复后实测

```
Q: 今天的首检情况怎么样？
  preanswer type=local_first_check  len=121  【最近一次首检（今日尚未做）（2026-12-11）】…
  _answer    29ms len=121  【最近一次首检（今日尚未做）（2026-12-11）】…   ← 修复前是 15 字「提醒没发出」

Q: 今天的首检有记录吗？      → _answer 9ms  len=121 ✅
Q: 最新的首检记录是哪一天的？ → _answer 9ms  len=121 ✅
Q: 查一下12月11日今日首检记录 → _answer 9ms  len=121 ✅
```

动作句仍正常触发：「帮我做首检」「现在做首检」「重新做首检」。

---

## 3. 同类缺陷全扫

`_answer` 内所有「关键词 in text」判定只有这一处，已加动作判定。
扫描脚本：`_scratch/scan_hijack_patterns.py`。

**规则**：`_answer` 里禁止再写「短词 in text → 立即 return」式劫持；
必须是"明确意图（祈使/疑问）"才分流，否则交给 `preanswer`。

---

## 4. 关于「年龄」

同一轮打点：

```
Q: 我今年多大了     → _answer 262ms  「您今年 51 岁。」✅
Q: 我今年年龄多大    → _answer 232ms  「您今年 51 岁。」✅
Q: 我的年龄        → _answer 213ms  「您今年 51 岁。」✅
```

**容器内已正常。** 你之前听到"不知道"有两种可能：

1. 那时 MCP 容器还是 04:03 的旧代码副本（`ESP-028`，容器内根本没有 `identity_answer.py`）；
2. 设备/网关侧缓存了上一轮回答（`_RECENT_ASSISTANT` 与官方 broker 会话）。

如仍复现，请让我抓 `docker logs -f zhongyi-xiaozhi-mcp` 看实际收到的 `q=` 原文——
只要 `q=` 里出现年龄问法而没有 `type=local_identity`，就能立刻定位。

---

## 5. 为什么"小智 MCP 能查任何记录 + 喂入分析"这条要求还没完全兑现

你提的要求是两件事：

| 要求 | 现状 |
|---|---|
| ① 任何记录都能通过 MCP **查询** | 150 问穷举已全通过（身份/首检/档案/舌象/体检/体质/穿戴/提醒/定位/转介包/分享卡/周报/今日方案/家庭…） |
| ② 用这些记录 + 档案 + 化验单**喂入分析** | `_live_daily_context()` 已注入 10 项；`dialog_voice_bridge` 分析链路带档案，但**化验单全文、舌象明细、康养准则**在部分分析分支仍可能缺失 |

第②点是需要继续核实的——**查询能查到 ≠ 分析时用上了**。
下一步应针对"分析类问句"逐项验证上下文注入是否完整，而不是只验证查询。

---

## 6. 已固化的流程规则

1. **`zhongyi-xiaozhi-mcp` 是独立容器**，改 `service/*.py` 必须同时更新
   **backend / worker / zhongyi-xiaozhi-mcp** 三处；用 `_scratch/rebuild_mcp_container.py` 重建；
2. **验证 ESP 修复必须在 mcp 容器内跑探测**（`prod_py.py <script> zhongyi-xiaozhi-mcp`），
   只在 backend 验证会得出错误结论；
3. **`_answer` 禁止「短词 in text → 立即 return」式劫持**；动作/查询必须分流；
4. 新增记录类型时，同时验证 ① `preanswer` 能查 ② `_live_daily_context` 注入 ③ 分析链路能用。
