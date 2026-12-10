# 语音机器人：提醒语音开关 + ESP 问询「正在思考」闭环（2026-12-07）

> 用户 2026-12-07 要求：
> 1. 提醒到点语音播报（“XXX主人，到点了，该…了”，播 2 次）增加开关，可开/关；
> 2. ESP 语音问题要像移动端一样进入「问询」对话框：先写入问题 → 显示“正在思考…” →
>    按“本程序知识库（康养知识 + 个人健康档案/记录）→ 个人知识库 → API 大模型（优先小智模型）”回答 →
>    答案写入对话框并通过 ESP 语音播出。

## 1. 提醒语音播报开关

- 开关位置：Android「我的 → 语音机器人 → 提醒到点语音播报」；
- 默认 **开启**（保持既有行为）；
- 关闭后：**通知照常发**，到点**不再播报**（2 次语音均跳过）；
- 存储：`VoiceRobotStore.reminderVoiceEnabled()` / `setReminderVoiceEnabled()`，prefs 键 `reminder_voice_enabled`；
- 生效点：`ReminderAlarmReceiver` 在启动 `ReminderVoiceService` 前判断；服务内再次防御判断；
- 所有提醒来源（自定义/语音/复查/健康任务）都走 `ReminderAlarmReceiver`，因此一处开关全局生效；
- 新增文案 4 条 × 9 外语已补入 `ui_consent_i18n.json`。

## 2. ESP 问询“正在思考”闭环

### 2.1 流程（2026-12-07 修正：答案必须由对话框链路生成）

```text
ESP 语音问题
→ 安全/急症闸门（优先）
→ 记录/数据/提醒/饮食/报平安等确定性快路径（不进对话框）
→ 若是健康/康养问题：
   1) conversation_log_service.begin_turn()：立即写 user 消息 + assistant “正在思考…”占位
   2) dialog_voice_bridge.answer_through_dialog()：
      直接调用 App 对话框同一条链路
      ChatRequest(voice_system_prompt=V3) → ChatService.generate_clg_agenthat
      （安全 → 公共知识库 → 个人健康档案/记录 → 大模型；与 /chat/generate、/voice/turn 同源）
   3) conversation_log_service.finish_turn()：用对话框生成的答案替换占位
→ 先问“简短还是详细”，用户选择后：简短播前 2–3 句，详细完整播报
```

> 禁止：ESP 自己另调一套 LLM 先生成答案、再“续存”进对话框。

- 纯数据/天气/日期/舌象/提醒命中时：`discard_turn()` 删除本次占位，**不写入问询对话框**（符合既有落库规则）；
- 问答与占位写入 APP 同一个会话（续写 APP 最近会话），移动端进入问询页即可看到问题、思考中、最终回答；
- 回答仍由 ESP 语音播出，不依赖屏幕。

### 2.2 代码

| 功能 | 文件 |
| --- | --- |
| 占位写入/更新/丢弃 | `backend/app/src/service/conversation_log_service.py`（`begin_turn` / `finish_turn` / `discard_turn`） |
| ESP MCP/网关接入对话框 | `backend/app/src/service/dialog_voice_bridge.py`（`answer_through_dialog`）；`xiaozhi_mcp.py`、`xiaozhi_gateway.py` 调用它 |
| 提醒开关存储 | `hardware/android/.../VoiceRobotStore.java` |
| 开关 UI | `hardware/android/.../VoiceRobotActivity.java` |
| 到点播报门禁 | `ReminderAlarmReceiver.java` / `ReminderVoiceService.java` |

### 2.3 “优先使用小智自带模型”的边界（如实）

- 当前兜底大模型使用 `resolve_voice_model()`：即系统里为语音配置的模型（现网为 `deepseek-v4-flash`，
  通过 `OPENAI_BASE_URL`/`OPENAI_API_KEY` 调用），**不是**小智官方 agent 内部的模型；
- MCP 工具返回文本后由小智官方 agent 直接播报，**MCP 无法调用官方 agent 的内部模型**；
- 如果“小智自带模型”指官方 agent 的模型，需要在**小智 agent 侧**配置“工具无答案时转模型”或把官方模型换成
  我们这套模型；这需要小智平台的配置权限/文档确认，当前未做，不能写成已实现；
- 如果只是要求“兜底用语音系统配置的模型而不是写死模型”，当前已满足（`resolve_voice_model`）。

## 3. 验证（2026-12-07）

- 真机（R5CY92FPJMR，APK 本地安装）：
  - 「语音机器人」页出现「提醒到点语音播报」开关，默认开；
  - 关闭后 `shared_prefs/voice_robot.xml` 写入 `reminder_voice_enabled=false`；重新开启恢复 `true`；
- 容器验证（测试账号，已清理）：
  - `begin_turn` 后消息为 `[user 问题, assistant 正在思考…]`；
  - `finish_turn` 后占位被真实回答替换；
  - `discard_turn` 删除占位（纯数据场景不污染对话框）；
- 门禁：`ISSUE_REGISTRY_GATE PASS (115 checks)`；Android `assembleDebug` 通过；
- 未验证：ESP 真机语音端到端（无设备在线）；“小智官方模型兜底”未实现（见 2.3）。

## 4. 移动端说明

- Android 文字/语音问询共用 `chat_preanswer_service`；语音页本身有“思考中”提示；
- 本次新增的 `begin_turn` 占位目前接在 ESP MCP 链路；移动端语音若也要“先把问题写入对话框再思考”，
  需要在 `/voice/turn*` 入口复用同一对 `begin_turn/finish_turn`（后续可做，未在本轮改动）。
