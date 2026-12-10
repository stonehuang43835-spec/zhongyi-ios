# 问询上下文、对话删除与指标详情优化（2026-12-08）

## 1. 附图 2：追问丢上下文（P0）

**现象**：上一轮助手在问“一周里几晚会因为痒躺超过半小时睡不着”，用户回“这个现象持续快10年了，以前中午午睡时明显……”，助手却答“今天中午还没有记录到午睡”。

**根因（两层）**：

1. **数据直答误命中**：`_looks_like_metric_query()` 只要求“指标词 + 最近/今天”等时间词，用户句子里有“午睡”“最近”，被判定成查午睡，直接返回 `_sleep_answer` 的午睡模板，绕过了大模型和上下文。
2. **会话历史没真正进模型**：
   - 原实现每次 `new_thread_id()`，Checkpointer 永远新线程；
   - 且仅依赖 Checkpointer 不可靠（多 worker/重启/部分节点不把助手回答写回 messages）。
   - 实测“固定 thread_id=conversation_id”会让 LangGraph 复用旧 state，第二轮直接返回上一轮“收到”，因此**没有采用固定 thread_id**。

**修复（最终方案：每轮新 thread + DB 历史注入）**：

| 文件 | 改动 |
|---|---|
| `backend/app/src/controller/voice_controller.py` | `_looks_like_metric_query()` 重写：必须有问句词（多少/多久/怎么样/…/吗）或“时间词 + ≤14 字短查询”；出现“持续/以前/时候/明显/出现/痒/疼/睡不着/不好/分析/为什么”等叙述/症状词直接判 false，交给带上下文的问答 |
| `backend/app/src/service/chat_servcie.py` | 新增 `_recent_dialog_context()`：从 `messages` 表按 conversation_id 取最近 6 轮；流式/非流式都把历史拼进当前用户消息（`【同一会话最近对话】…【当前用户问题】`），并作为独立 SystemMessage 注入；非流式补 `_persist_dialog_turn()` 落用户+助手消息（原非流式不落库，Web/iOS/鸿蒙下一轮 history 为空） |
| `backend/app/src/agent/tcm_service.py` | 新增 `dialog_history` 参数与 `_inject_dialog_history()`：作为独立 SystemMessage 放在主 system prompt 之后，不覆盖 V3 人格 |
| `hardware/android/.../ChatFragment.java` | 网络错误自动重试时不再无条件清空 `conversationId`；只有“会话不存在/404”才清，避免重试后新开会话丢上下文 |

**回归**：`_scratch/test_metric_query_heuristic.py` 11 例全部 PASS，覆盖“附图中的叙述”→False、
“今天中午我睡了多久/昨晚睡得好吗”→True、“睡眠情况如何帮忙分析一下”→False。

## 2. 附图 1：长按删除对话

- `VoiceRobotClient.deleteConversation()` → 后端 `POST /api/v1/conversations/delete`；
- `ChatFragment.historyRow()` 增加长按 → 确认框 → 删除 → 刷新列表；
- 删的是当前会话时回到新对话；9 门语言补「删除对话」「删除失败」词条。
- **后端同时修了两个导致删除失败的问题**：
  1. `_delete_conversation` 原实现只 `delete` 不 `commit` → 接口返回成功但列表仍在；
  2. 删会话前未清理引用 `conversations.id` 的子表（`conversation_member_links` 等）→ 外键 500；
     现改为**每条子表独立事务**删除，生产库缺少的学习表（如 `thread_learning_records`）跳过并回滚，
     不 abort 主事务。

**生产实测**：创建会话 → 列表可见 → 删除返回 200「删除会话成功」→ 再查列表该会话已消失。

## 3. 指标详情优化（Android 已完成第一批）

| 指标 | 改动 |
|---|---|
| 体温 | 不再只写“设备不支持”：有数据时给最新/平均/范围、偏高/偏低判断、复测与就医边界；IZ18 仍不展示体温 |
| 卡路里/距离 | 不再复用“步数”说明；分别补活动消耗/步幅估算说明与参考范围；步数保留 6000–8000 步目标 |
| 睡眠 | 上轮已补 REM；本次未改评分公式（避免影响既有口径） |

**仍缺（需下一批）**：

- 睡眠“昨晚整夜 / 今日午睡”分区（当前详情页把最新一条当“最新一晚”）；
- iOS：`MetricDetailView` 只有趋势/统计/AI 追问，缺 Android 同等级的逐项解读；
- HarmonyOS：首页卡片之外没有指标详情页，需要新增详情面板；
- 睡眠评分未纳入 REM；HRV 仅 1 条建议；经期/血氧夜间趋势等未做。

## 4. 验证与部署

- 后端 `py_compile` 通过；Android `assembleDebug` **BUILD SUCCESSFUL**（APK 2026-12-08 21:57:31，
  SHA256 `C9CC127C1661AF0BA7AD2732BDC6B9F7A5646E218DD6E4BE1B7D853F830ACD6B`）；
- APK 内 i18n 已含「删除对话」「删除失败」「快速眼动」；
- 后端已部署（2026-12-08 22:09/22:14/22:19/22:27，重建 backend；备份 `_backup_20261208-220557` 等）；
- **生产实测（admin 测试会话）**：
  - 流式：turn1 “记住数字 42” → “收到”；turn2 “刚才的数字是多少” → **42**；
  - 非流式：同样 **42**（流式/非流式都命中历史）；
  - 附图 2 原叙述句：不再返回“今天中午还没有记录到午睡”，改为追问具体表现/发生状态；
  - 删除会话：创建 → 列表可见 → 删除 200 → 列表消失（修复 commit/子表外键/缺表事务后）；
- Android 新 APK 未安装真机（`adb devices` 空），未发布；长按删除的 UI 尚未真机点按验证，但编译通过、后端删除接口已生产实测。

## 5. 复现

```powershell
# 后端回归（纯文本启发式）
python _scratch\test_metric_query_heuristic.py

# 部署后端（需 DEPLOY_PASS）
python _scratch\deploy_backend_fix.py --files controller/voice_controller.py service/chat_servcie.py agent/tcm_service.py
```
