# ESP 语音“一直回答中/无下文”根因与修复（2026-12-11）

> 现象：用户对设备说「我昨晚的睡眠记录」，界面一直显示“回答中”，1 分钟无下文。
> 生产日志实测：`tools/call ... ms=27386`（27.4 秒），期间答案其实早已生成。

## 一、为什么“固件没问题、恢复备份也没用”

**因为问题在后端，不在固件。**

| 层 | 最后变动 | 说明 |
|---|---|---|
| Claw4 固件 | 2026-12-09（`53d1c11`） | 用户烧录的就是这一版，未变 |
| **后端语音链路** | **2026-12-09 ~ 12-11（未提交，从未进 git）** | 三天内重写 |

后端文件规模变化（git HEAD 是 12-04 的最后一次提交）：

| 文件 | 12-04（git） | 当时生产 | 增长 |
|---|---|---|---|
| `xiaozhi_mcp.py` | 194 行 | **1348 行** | +1154 |
| `xiaozhi_gateway.py` | 571 行 | **1228 行** | +657 |
| `chat_preanswer_service.py` | 不存在 | 322 行 | 全新 |
| `dialog_voice_bridge.py` | 不存在 | 205 行 | 全新 |

**结论：客户端是 12-09 的，服务端是 12-11 的。恢复固件备份不会影响后端任何行为。**

## 二、生产日志实证（2026-12-11 08:05）

```
08:05:31  care_mode=C q=我昨晚的睡眠记录          ← 设备提问
08:05:51  public kb timeout q=我昨晚的睡眠记录     ← 卡了 20 秒（且结果丢弃）
08:05:58  preanswer q=我昨晚的睡眠记录 type=data_local len=15  ← 答案第 7 秒就有了
08:05:58  tools/call ms=27386                    ← 27.4 秒才返回
```

答案 `昨晚整夜睡眠 7小时30分钟。` 在第 7 秒就已生成，却被前面**白等的知识库检索**挡住。

## 三、四个具体缺陷

### 缺陷 1：纯数据查询被误判为“健康知识问题”

`_looks_like_health_question()` 只匹配关键词，命中「睡眠」「血压」就返回 True：

```
我昨晚的睡眠记录    → True   ← 错，这是查数据
我今天的血压是多少  → True   ← 错
我今天走了多少步    → False  ← 对
```

于是「睡眠记录」去查了医学知识库。

### 缺陷 2：知识库检索同步阻塞，`wait_for` 拦不住

`knowledge_v2/store.py:272` 的 `search()` 是**同步函数**（同步 SQLite 扫 36 万文档）。
`asyncio.wait_for` **无法中断同步调用**，所以日志写“timeout 2.5s”，实际跑了 20 秒。

### 缺陷 3：查到的结果被丢弃

即使查成功，`public_kb_context` 只被 `logger.info` 打印过，**从未注入 prompt，也从未返回**。
付出 20 秒，收益为 0。

### 缺陷 4：没有整体超时兜底

`_answer()` 一旦卡住，MCP 不返回 → 官方 broker 无内容可转 TTS → 设备永远停在“回答中”。

### 缺陷 5（更深一层）：首个请求承担 KbStore 冷启动

实测 `_answer` 首次调用即使**完全不查知识库**也要 4.9–6 秒，因为 `preanswer` 内部
`_voice_kb_direct_answer → kb_v2_quick_answer → _kb_v2_pipeline → get_kb_v2_store()`
会打开 36 万文档索引并 `warmup()`。原启动预热只用了「我的血压是多少」（数据查询，
不走 KB），所以这条路径从未被预热。

## 四、修复内容（`zhongyi-agentic/backend/app/src/service/xiaozhi_mcp.py`）

| # | 修复 | 代码位置 |
|---|---|---|
| 1 | 新增 `_needs_public_kb()`：纯数据/记录查询**不查**知识库；只有“是什么/为什么/怎么调理”等才查 | 新函数 |
| 2 | 知识库检索用 `asyncio.to_thread(...)` 包住，让 `wait_for(2.5s)` 真正生效 | `_answer` |
| 3 | 启动预热增加一条**知识型**问句（`失眠是什么原因`），把 KB v2 索引与检索路径真正跑热 | `_warm_answer_stack` |
| 4 | 新增 `ANSWER_TIMEOUT`（默认 20s）：整轮回答硬超时，超时返回兜底话术，界面永不卡死 | `_handle_message` |

## 五、实测验证（生产容器内，修复版）

### 判定逻辑 9/9 正确

```
我昨晚的睡眠记录      kb=False  ✓      失眠是什么原因     kb=True  ✓
我昨晚的睡眠情况怎么样  kb=False  ✓      高血压怎么调理     kb=True  ✓
我今天走了多少步      kb=False  ✓      什么是肝郁脾虚     kb=True  ✓
我的血压            kb=False  ✓      最近睡眠不好怎么办   kb=True  ✓
我今天的血压是多少    kb=False  ✓
```

### 预热后首个请求 ≤ 1.2 秒（修复前 27–35 秒）

```
预热总耗时 5703 ms（启动阶段，不占用用户请求）
我昨晚的睡眠记录      985 ms → 昨晚整夜睡眠 7小时30分钟。
我今天的血压是多少     848 ms → 最近一次有效血压 116/84 mmHg
我今天走了多少步     1196 ms → 今天共走了 3844 步。
```

## 六、当前状态（重要）

- **代码修复已完成并验证，但尚未部署到生产。**
- 本地 `/zhongyi-agentic/backend/app/src/service/xiaozhi_mcp.py` 为修复版。
- 生产容器内文件已还原为原版本（`8e268dd7b4a0`），服务健康，未受影响。
- **部署方式**：`python _scratch/deploy_backend_fix.py --files service/xiaozhi_mcp.py`
  （需重建镜像，restart 不生效），且必须同时重建 `zhongyi-xiaozhi-mcp` 容器
  （MCP 常连接跑在独立容器里，代码在镜像内）。

## 七、回滚

生产备份在服务器 `/opt/zhongyi-agentic/backend/_backup_<时间戳>/`。
或把本地文件替换为生产版后重建：

```powershell
# 从生产容器取回原版
scp ubuntu@43.142.53.224:/tmp/mcp_orig_now.py zhongyi-agentic/backend/app/src/service/xiaozhi_mcp.py
```

## 八、边界（不许写成已验证）

- **未部署**，未在真实设备上验收“问睡眠记录秒回”。上面耗时均为容器内直调 `_answer` 的结果。
- 未改动 `xiaozhi_gateway.py`、`preanswer`、知识库实现（按用户要求“其他不要动”）。
- 缺陷 2 的根因（`KbStore.search` 同步）**未从底层修**，只是不再让纯数据查询触发它。
  知识型问句若 KB 仍未命中，仍会消耗 2.5s 上限。
