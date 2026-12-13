# 规则梳理与实现一致性审计（2026-12-12，只读，未改代码）

> 目的：多个会话并行改动后，工作区里的"规则"分散在 `AGENTS.md`（997 行 / 59.6KB，含未提交修改）、
> `zhongyi-agentic/AGENTS.md`、`docs/*.md`（368 篇）、`docs/ISSUE_REGISTER.{json,md}`、以及代码注释里。
> 本文把这些规则按主题归并，标出**重复/冲突取哪版**，再逐条对照代码，列出**遗漏**与**不是最新**的项。
>
> 性质：只读静态核查 + 本地可跑门禁。**未修改任何文件、未编译、未烧录、未发布、未调用生产写接口。**
> 置信度：后端/Android 条目逐行核对过；ESP 固件与 Harmony/iOS/Web 条目来自并行静态阅读（未编译验证）。

---

## 0. 结论先行

0. **最关键的发现：`AGENTS.md` 已超出注入预算，约 38% 的规则在新会话里根本看不到。**
   实测：文件 104,671 字节 / 997 行，注入上限 65,142 字节，**截断点在第 630 行**
   （`测试账号「誉倩」的 Harmony 会话备份…` 那条 bullet 的中间），即 **367 行 / 39,529 字节**不可见。
   也就是说，**以下规则对"新开的会话"不可见**：C16 手环数据准确性、C16 历史污染口径、规范 V2.0 体验基线、
   文本质量门禁、上传类型归档、检验趋势与复查计划、久坐监测与语音提醒、首页天气与穿衣、
   首页问候、慢病策略矩阵、会员权益、复查紧迫色、玉成 YC、首页 AI 今日行动稳定性、
   **长辈模式（6 段）**、**睡眠语义**、鸿蒙命令行构建、iOS 云编译、**四端一致性（P0）**。
   → 这比"规则写重复"严重得多：并行的会话各按看到的前半份施工，必然出现口径分叉与遗漏。
   **建议**：把 `AGENTS.md` 压到 30KB 以内只留"现行结论 + 优先级 + 指向文档的链接"，
   其余移入 `docs/`（详见 §6-A0）。

1. **规则文本本身有 11 处互相覆盖或与代码相反**，其中 2 条属"照文档施工会出事"：
   - ESP resources 分区地址（AGENTS 写 `0xB00000`，实际 `0xF00000`，`0xB00000` 是 `ota_1` 应用分区）；
   - ESP OTA 默认地址（最新文档写"官方优先"，唯一可烧录的 `_scratch/MetalioClaw4` 源码写"自有网关优先"，且把官方域名也判为要改写）。
2. **有 6 条已生效的新规则没写进 `AGENTS.md`**（只存在于 docs/登记册），新会话读 AGENTS 会按旧口径施工：
   全局取消"简短/详细"、默认详细、「分析」二字二分法、血压校准服务端化、离家提醒改为周期制、每日 23:50 汇总已含边界规则。
3. **有 9 条规则在代码里没实现或只实现一半**（详见 §4），其中 P0 级 5 条：
   症状兜底不可达、MCP 身份缺省兜底会串账号、记录失败仍播"已存档"、每日汇总结算用 UTC 日界、AI 栏目仍有重复触发。
4. **版本状态自相矛盾**：`build.gradle` 1.5.474/507、线上清单 1.5.469/502、`docs/i18n-progress.md` 最后 Round 停在 1.5.467/500、
   Harmony 本地 1.2.60 但线上 1.2.57。规则要求"每次发版 bump + 追加 Round"，已断更 7 个版本。
5. 可跑的市场门禁目前**全绿**：`CROSS_PORT_GATE PASS (22 checks)`、`ISSUE_REGISTRY_GATE PASS (138 checks)`、
   `test_consultation_quality.py 21/21 OK`、`test_bp_calibration_global.py 24/24 PASS`。

---

## 1. 规则体系与优先级（梳理后的现行结构）

| 层级 | 文件 | 定位 | 现状 |
|---|---|---|---|
| L1 全局 | `~/.dsh/AGENTS.md` | 机器/环境/已装能力/踩坑 | 与项目无冲突 |
| L2 工作区 | `AGENTS.md`（D:\DSH\zhongyi） | 项目总约定，**新会话自动注入** | 997 行、42 段；有 11 处待收敛（§2），且**缺少 §2 表里的 6 条新规则** |
| L3 子项目 | `zhongyi-agentic/AGENTS.md` | 后端 + Open Code Review 门禁 | 与 L2 无冲突；但"发布前必须跑 ocr review"在 L2 未体现 |
| L4 单一事实来源 | `docs/ISSUE_REGISTER.json/.md` | 反复出现问题 + 回归项 | 与代码有 3 处描述失真（§4.6） |
| L5 领域规则 | `docs/voice-communication-master-2026-12-05.md`、`docs/esp-device-rules-2026-12-09.md`、`docs/wearable-sync-rules-2026-12-04.md`、`docs/harmony-android-parity-2026-12-12.md` | 语音 / ESP / 穿戴 / 四端对齐 | master 与 esp-rules 各自领先 AGENTS 一代，但**esp-rules 与固件源码冲突** |
| L6 事件记录 | `docs/*-2026-12-1x.md`（约 60 篇） | 每次事故/改动的证据 | 同一主题常有 2–4 篇（如 voice-latency 两篇、checkup 六篇），需按日期取最新 |

**判定原则（建议固化）**：用户最近一次明确指令 > ISSUE_REGISTER 的 fixed 项 > 领域 master 文档 > AGENTS.md 对应段 > 旧事件文档。
`AGENTS.md` 只保留"仍然有效"的结论，事件细节留在 docs。

### 1.1 被截断、新会话看不到的 AGENTS 段落（第 629 行以后）

| 段落 | 严重度 | 为什么不能丢 |
|---|---|---|
| C16/手环数据准确性、历史污染口径、全指标口径审计 | 高 | 决定"哪些指标能读能报"，口径错就写脏数据 |
| 规范 V2.0 体验基线 | 中 | 首页/AI 卡文案与"方案卡六段"依据 |
| 用户可见文本质量门禁 | 高 | `DisplayText.clean` 等入口一旦漏掉就展示 JSON/null |
| 上传类型归档与待解读 | 高 | 决定 doc_type→栏目，错了会把体检/用药吞掉 |
| 检验趋势与复查计划、复查紧迫色 | 中 | 复查日期/颜色/任务生成的唯一口径 |
| 久坐监测与语音提醒（含 1.5.382 前强制刷新） | 中 | 60 分钟阈值 + 先同步再提醒的两段式 |
| 首页天气与穿衣卡（1.5.389） | 中 | 城市=定位（不是档案）、腾讯 TTS 参数 |
| 首页问候、慢病策略矩阵、会员权益 | 中 | 产品口径 |
| 首页 AI 今日行动稳定性 | 高 | "AI 爆款"不得消失/重复，回归方法写在里面 |
| 长辈模式 6 段 | 高 | 字号 1.2 / 底部导航不放大 / 功能不隐藏 |
| 睡眠语义 | 高 | `latest_at`=醒来时间、午睡≠昨夜（P0 反复出问题的那条） |
| 鸿蒙命令行构建、iOS 云编译闭环 | 中 | 没有它无法构建/取日志 |
| 四端一致性（2026-12-06 P0） | **最高** | 用户强制"任何可见更新必须同一轮四端"；门禁脚本也在里面 |

→ 这 13 组是"并行会话最容易各说各话"的部分，压缩 AGENTS 时必须**优先保留**（可精简措辞，但不能移出注入范围）。


---

## 2. 重复/冲突规则清单：取哪版

| # | 主题 | 冲突内容 | 取最新（依据） | 需要动作 |
|---|---|---|---|---|
| C1 | 简短/详细 | AGENTS.md:43「ESP/手机语音先问简短还是详细」 vs `dialog_choice.py:16 CHOICE_PROMPT=""` + `voice_controller.py:3628 reply_mode="detailed"` + master §0/§0.1「默认详细」 | **默认 detailed，明确说简短才 short，不再反问** | 改 AGENTS.md:43 |
| C2 | 语音短版字数 | AGENTS.md:57「brief=True 约 100–140 字」 vs `consultation_assessment.py:1160+ render_brief_assessment` 无长度上限 | 规则未实现，**不能写成已实现** | 补实现或改文案 |
| C3 | ESP OTA 默认地址 | 未提交 diff 与 `docs/esp-official-mcp-mainline-2026-12-12.md:24-27`「默认官方，失败才降级」 vs `_scratch/MetalioClaw4/main/application.cc:666-684`「默认直接指向自有网关」，且 `:676-678` 把 `api.tenclass.net` 也判为 need_fix 改写 | **官方优先**（用户 2026-12-12 明确"永不放弃官方 MCP 主线"） | **改固件**；否则规则与源码相反 |
| C4 | 双份 OTA 源码 | `MetalioClaw4_official/main/application.cc:475-485` 同样是"网关优先 + 迁走官方" | 该副本已是历史参照，不再作为主线 | 归档说明，避免误烧 |
| C5 | resources 分区地址 | AGENTS.md:238「resources 已改到 0xB00000，地址+长度 < 0x1000000」 vs `partitions/v1/32m_dual.csv` 与 `build/flasher_args.json`：`ota_0 0x200000(9M) / ota_1 0xB00000(4M) / resources 0xF00000(4M) / factory_test 0x1300000` | **按分区表 0xF00000**；且 `0x1300000 > 0x1000000`，"<0x1000000"本身已不成立 | **改 AGENTS.md（危险：照旧写会覆盖 ota_1）** |
| C6 | 唤醒后"我在" | `docs/esp-device-rules:30`「必须立即播"我在"」 vs `application.cc:1087-1092` 只播 `OGG_POPUP` 提示音，人声"我在"移到 `xiaozhi_gateway.py:1309` | **当前=单语音模式：本地提示音 + 网关"我在"** | 改 esp-rules:30（或代码回退，需你定） |
| C7 | 唤醒近似词 | esp-rules:29「小按/小爱/晓安/肖安」 vs `xiaozhi_gateway.py:573` 仅 `小安/嗨小安/喂小安/钛灵` | 规则未实现 | 补词表或改文档 |
| C8 | AI 栏目刷新 | 头等规则「2 小时 slot，不得用 10 分钟新鲜度重复触发」 vs `HomeFragment.java:2488-2489` 注释仍写"10 分钟内只展示"，`DailyGuidanceActivity.java:78,91` 仍以 `AiSnapshotStore.MAX_AGE_MS=10min` 为刷新判据 | **2h slot 为主，10 分钟仅兜底** | 统一注释与判据 |
| C9 | AI 卡片重复触发 | 同上规则 vs `HomeFragment.java:3160-3173 insertCareGuidelinesCard` 每次重建都无条件 GET `/daily-guidance` | **不应重复触发** | 加 `isCurrentSlot` 门禁 |
| C10 | 血压校准来源 | AGENTS.md:570-572「唯一事实来源服务端，不允许只在客户端叠加」 vs Android 仍从原始 `/wearables/summary`（`device_controller.py:505` 未传 `calibrate_bp`）取值再本地 `applyToText`；`ChatFragment` 仍上传本地 `bp_calibration` 覆盖；Harmony/iOS 只本地存不上传；Web 0 命中 | 规则对，**四端未落地** | 分端补（§4.5） |
| C11 | 每日档案 location 段 | AGENTS.md 与 `ISSUE_REGISTER LOC-002(fixed)`「build_daily_archive 增加 location 段」 vs `daily_report_service.build_daily_archive` 无 location 段、`location_insight.format_location_lines` 全库无调用 vs 同册 `DAILY-001`「外出定位移出每日记录」 | **取 DAILY-001：已移出** | 改 LOC-002 状态/描述 |
| C12 | 离家提醒机制 | `LOC-003`「只在家内外迁移时写 family_alerts」 vs `location_controller.py:439-466` 已用 `location_cycle_alert`（100m/间隔/停留/到家周期，即 `LOC-010`）；`location_insight.location_alert`、`_has_leave_alert_today` 为死代码 | **取 LOC-010 周期制** | 改 LOC-003 |
| C13 | 每日边界 | AGENTS.md:160「只收目标日本地 00:00–24:00」 vs `daily_report_service.py:604-605` 用 naive UTC 日界 | 规则未实现 | 补实现（可复用 `location_insight.utc_day_bounds`） |
| C14 | 评分不加成 | AGENTS.md:444「不再用记录条数/活跃度加成抬分」 vs `records_service.py:1902 monitoring_score = 25 + 文档数×10 + 事件数×2`（权重 0.2）；archive 侧已符合 | health-overview 未实现 | 二选一：改代码或改文案 |
| C15 | 评分响应字段 | AGENTS.md:442「health-overview 与 archive 都新增 tone」 vs `archive_service.py:247-258` 无 `tone` | 规则未实现 | 补字段或改文案 |
| C16 | 语音意图顺序 | AGENTS.md:124 与 master §2「安全→结束语→天气/日期→数据→记录→提醒→知识库」 vs `chat_preanswer_service` 实际：安全→综合评估→分析让路→评分→用药→档案→提醒/待办→今日状态→舌象→餐食→定位→**下钻**→泛指标→普通数据→情绪→KB→私库→天气→时间（无"结束语"，无"记录"，天气/时间在最后，提醒在数据前） | **取代码实际顺序**（下钻已按 ESP-013 提前） | 重写 AGENTS.md:124 |
| C17 | 症状兜底 | AGENTS.md:73-75「症状跳过 preanswer/向量 KB，空答走 build_symptom_answer」 vs `xiaozhi_mcp.py:1093-1098 symptom_q` 是死变量；`:1282` 已 `return`，`:1284-1303` 兜底整段不可达 | 规则未实现 | 修 MCP |
| C18 | MCP 公共 KB | `ESP-009` 与 AGENTS「先公共知识库再个人档案」 vs `xiaozhi_mcp.py:1196-1214` 查到 `public_kb_context` 只打日志、从未注入 | 规则未实现（1.5s 白等） | 修 MCP 或删预查 |
| C19 | MCP 身份 | AGENTS.md:203「归属不唯一且无 deviceId 时拒绝猜」 vs `xiaozhi_mcp.py:325` 起手 `DEFAULT_ACCOUNT_ID` 兜底，owners==0 仍回答 | **必须拒答** | 修 MCP（P0 串账号风险） |
| C20 | 对话排除表 | `CHAT-006`「排除 local_tongue」 vs `chat_preanswer_service.py:54-59` 集合无 `local_tongue` | 规则未实现 | 加进集合（或改登记册） |
| C21 | 时间建议兜底 | AGENTS.md:51-53「模型输出用 sanitize_time_advice 兜底」 vs 仅 `voice_controller.py:3740/3810/3895`（text-stream）三处调用；`/turn`、`/companion/stream`、`/chat/generate`、gateway、MCP 只在 prompt 注入 | 规则只在一条链实现 | 补出口或改文案 |
| C22 | 四链路上下文 | AGENTS.md:20-23「/voice/turn*、/companion/stream、/chat/generate、Agent chat_servcie 四条链路都要注入今日真实上下文」 vs Agent 用的是 `daily_status_context.build_live_daily_context`（`chat_servcie.py:1216`），无时间/舌象/检查/KB | 规则未实现 | 统一到 `_live_daily_context` |
| C23 | 记录失败话术 | AGENTS.md:133「保存失败不得谎称成功」 vs `voice_controller.py:4188` 先写死 `"好的，已帮您记录并存档。"`，异常分支 `:4440-4444` 只置 `saved=False`，`reply_text` 不回写 | 规则未实现 | 修 controller |
| C24 | 播报开关范围 | AGENTS.md:121-123「只控制被动播报，问话回答始终可用」 vs `ChatFragment.java:836-839 speakIfAllowed` 用它拦问话/记录回复的 TTS（671/850/874/955） | 规则未实现 | 修 ChatFragment |
| C25 | Qwen 开关 | `ISSUE_REGISTER VOICE-002(fixed)`「已改为 QWEN_VOICE_PILOT=true」 vs `WakeWordService.java:661 = false`，且 `VOICE-003` 明确"暂不启用" | **取最新：false** | 改 VOICE-002 描述 |
| C26 | 结束语不停唤醒 | 规则「绝不允许 setEnabled(false)」 vs `WakeWordService.java:327-336 stopWakeByVoice()` 仍 `setEnabled(false)+stopSelf`（无调用点） | 规则对，删死代码 | 删函数 |
| C27 | ECG 入口 | AGENTS.md:79-82「不得用 ecgNativeAvailable 显隐」 vs 首页已改（`HomeFragment.java:4209`），`YuchengRingActivity.java:482-489/1245-1246` 仍在用 | 规则对，遗漏一处 | 修戒指页 |
| C28 | 长辈模式不隐藏 | AGENTS.md:861/874「功能不隐藏（GONE）」 vs `HomeFragment.java:548-549/2578-2582` 长辈模式把准则正文与 hero 双 GONE | 与"长辈模式去密度"冲突：**取"可收起但保留入口"** | 在 AGENTS 标注例外 |
| C29 | 今日上报日期 | AGENTS.md:143-144「按手机本地日期查询」 vs `HomeFragment.java:3508` 首页三餐复盘未带 `?date=`（`DailyReportActivity.java:458` 已带） | 规则对，遗漏一处 | 修 HomeFragment |
| C30 | 久坐去重 | AGENTS.md:720 把"提醒后 60min 不重复 / 稍后 30min"写在 `service/sedentary_reminder.py` 语境 vs 后端只有阈值/时段纯函数，状态机在 `SedentaryReminder.java:37-39,159-161` | 取实际归属 | 改 AGENTS 归属 |
| C31 | 同步间隔 | AGENTS.md:474「已连接时也应用 FRESH_MS（约 3 分钟一次）」 vs `RingAutoSync.java:61-63` 均为 5 分钟 | **5 分钟** | 改 AGENTS.md:474 |
| C32 | 鸿蒙 AI 预取 | AGENTS.md:104「鸿蒙全 AI 栏目 2h 预取未补齐」 vs Harmony 已有 2 个栏目边界预取（`Index.ets:9166-9197,9219-9231`），仍无本地表 | 部分补齐 | 改 AGENTS 措辞 |

---

## 3. AGENTS.md 自身的重复段落（建议合并，不改变语义）

| 主题 | 重复位置 | 建议 |
|---|---|---|
| 长辈模式 | 857 / 872 / 880 / 890 / 911 / 919 共 6 段，逐步覆盖 | 合并为 1 段「最终口径」，历史留在 docs |
| 睡眠语义 | 59-63、864-870、332-338 | 合并为「睡眠口径」1 段（含 latest_at=醒来时间、36h 明细、阶段明细） |
| 自动同步/新鲜度 | 340-349、358-359、469-478 | 合并；删除"C16 5 分钟 / FRESH_MS 3 分钟"旧值 |
| 发布门禁 | 480-494、496-500、510-528、530-533、991-997 | 拆成「门禁清单」+「USB 调试期规则」+「四端一致性」3 段，去掉重复的"清单最后上传" |
| 多语言 | 430-435、496-500、553-563、991-994 | 合并为 1 段，明确 Android 11 / Harmony 10 / Web 10 / 后端语音 10 |
| 检查报告 | 446-454、695-705、707-716 | 合并去重（去重/解读/上传归档/复查计划 4 小节） |
| 「未部署」残留 | 781、799、800、823、841、849、870、902、905、942、951 | 多数已部署或已被后续修复覆盖，需逐条核实后删除 |

---

## 4. 实现差距（遗漏 / 非最新）

### 4.1 P0（建议优先修）

| # | 项 | 证据 | 影响 |
|---|---|---|---|
| P0-1 | MCP 身份缺省兜底会串账号 | `xiaozhi_mcp.py:325` + `:404-406` | 未绑定/设备无 deviceId 时按默认真实账号回答（其他用户数据串号） |
| P0-2 | 症状兜底不可达 | `xiaozhi_mcp.py:1093-1098`（死变量）、`:1282` 已 return、`:1284-1303` 死代码 | 症状问句得不到 `build_symptom_answer` 兜底，"没查到"风险回归 |
| P0-3 | 公共 KB 预查丢弃 | `xiaozhi_mcp.py:1196-1214` | 每轮分析白等最多 1.5s，且 KB 内容未进 prompt（违反"先知识库"） |
| P0-4 | 记录失败仍播已存档 | `voice_controller.py:4188` vs `:4440-4444` | 存储失败却说"已帮您记录并存档" |
| P0-5 | 每日汇总结算用 UTC 日界 | `daily_report_service.py:604-605` | 本地 00:00–08:00 数据串天，与"本地 00:00–24:00"规则相反 |
| P0-6 | ESP OTA 源码与最新规则相反 | `MetalioClaw4/main/application.cc:666-684`、`:783` DNS 探测仍指网关 | 一旦烧录即回到"绕开官方 MCP"状态；且探测域名与目标域名不一致 |
| P0-7 | `care_mode` 从未上行 | `MetalioClaw4/main/application.h:66 SendCareModeToServer() {}` 空实现 | A/B/C 模式只改本地 UI，后端收不到（后端已具备接收） |
| P0-8 | 19dBm 未生效 | `config.h:81 BOARD_WIFI_MAX_TX_POWER 76` 无引用；`wifi_station.cc:34-37` 只读 NVS | 文档承诺的信号增强未生效 |

### 4.2 规则未落实（非 P0）

- `sanitize_time_advice` 只在 text-stream 三处（C21）。
- Agent 链路上下文轻量（C22）。
- 播报开关越界拦问话（C24）。
- 首页 AI 卡片重复触发（C9）、10 分钟判据残留（C8）。
- 血压校准四端不一致：Web 无入口、Harmony/iOS 只本地存（C10）：
  - Harmony `services/BpCalibration.ets:52-73` 仅 `store.put`；iOS `BpCalibration.swift:15-27` 仅 `UserDefaults`；
  - Web `frontend/src` 搜 `bp-calibration|bp_calibration|校准` **0 命中**。
- 评分加成与 tone 字段（C14/C15）。
- 鸿蒙通知路由缺 `sos`（`Index.ets:8450-8456`）。
- 鸿蒙/iOS 无本地数据表（10 分钟落库）、iOS 无 2h 预取（C32）。

### 4.3 已符合（抽检通过，无需动）

- 穿戴 5 分钟：`RingAutoSync.java:61,63`；`WearableLatest.java:26 TTL=5min`；`WearableFreshness.java:32/35/46/51`。
- 10 分钟落库：`DataPrefetcher.java:22/43/61`（force 真绕 60s）+ `HomeFragment.java:2439,2778` 双层窗口。
- 睡眠：`RingReader.java:239 SLEEP_DAYS{0,1,2}`、`:526-537` 选择顺序、`:469` `allSleepTime<=0` 不上报；`SleepInsight` 分类与阶段字段（ESP-012）。
- 评分高风险封顶/中风险扣分/数据不足/午前封顶：`score_guard.py:209-223,311-317,360-383`。
- 检查报告去重与解读：`checkup_dedupe.py:93-114,303-326,532-537`；`metric_extraction.py:115-130`；`checkup_analysis_service.py:131-176`。
- 每日 23:50：`worker/tasks.py:425-431`、`:369-373`。
- 下钻引擎：`metric_drilldown.py` 11 指标 × 8 范围 × 6 聚合；preanswer 里已提前（`:409` vs `:434`）。
- 血压校准后端：`device_service.py:1786` 默认 False、`:1918` 叠加，**16 处** `calibrate_bp=True`；`metric_analysis_context.py:114-146` 按对渲染 + `:173-185` 只补说明不二次偏移。
- 性能：`dialog_voice_bridge.py:53 CONTEXT_BUDGET_SECONDS=6.0`、`:323` 两模式统一直连、`:105-108` 不再首句早退、`:355 max_tokens=700`、`answer_style.py:41` 严禁截断。
- ESP 垫句：`application.cc:131-167`（1200/3000ms + IsFillerUtterance + `tts start` 取消）。
- ESP 开机主界面：`lv_adapter_display.cc:165-194` 直接 CareRing；`metalio-claw-4.cc:652` 默认 WiFi(0)。
- Harmony/iOS/Web 问询统一走后端：`Api.ets:3404`、`ChatService.swift:21`、`chat.ts:19`。
- i18n：Harmony 10 份 string.json 各 1902 key 完全一致；Web 10 语言 954 key，missing 0。
- Android 文本清洗：`NativeUi.java:86,112,126,139,187,243`、`ChatAdapter.java:210`。

### 4.4 Android 零散缺口

| 项 | 证据 |
|---|---|
| `stopWakeByVoice()` 死代码含 `setEnabled(false)` | `WakeWordService.java:327-336` |
| 戒指页仍用 `ecgNativeAvailable` 显隐 ECG | `YuchengRingActivity.java:482-489,1245-1246` |
| 首页三餐复盘未按本地日期 | `HomeFragment.java:3508` |
| careOnly 页每次重建都请求 AI 准则 | `HomeFragment.java:3160-3173` |
| 长辈模式 GONE 准则正文 | `HomeFragment.java:548-549,2578-2582` |
| 裸 `optString` 未清洗 | `HomeFragment.java:2590-2591`、`HealthStatusActivity.java:334-335` |
| AlertDialog 硬编码中文 | `DailyReportActivity.java:657-661` |
| `SleepInsight` 昨日 18:00 后不算"小睡" | `SleepInsight.java:65-68` |
| 两套记录正则（WakeWordService vs ChatFragment） | `WakeWordService.java:1341,1348-1350` vs `ChatFragment.java:664-665` |

### 4.5 血压校准分端口径（当前实际状态）

| 端 | 入口 | 上传服务端 | 消费方式 |
|---|---|---|---|
| Android | ✅ | ✅ `BpCalibrationStore.java:57` + `MainActivity.java:359-363` | 原始 summary + 本地叠加（`applyToText`） |
| HarmonyOS | ✅ | ❌ 只本地 `preferences` | 本地叠加 |
| iOS | ✅ | ❌ 只 `UserDefaults` | 本地叠加 |
| Web | ❌ 全无 | — | 只能吃服务端值（分析链路已校准，原始接口未校准） |
| ESP/MCP/语音 | — | — | ✅ 服务端校准（`_query_health_data` 统一改写 `:2337-2351`） |

> 风险：`device_controller.py:505` 保持 `calibrate_bp=False`（正确），但 Android 展示叠加后若再改服务端默认值会二次叠加；
> 且 ESP 与手机在"原始接口"路径下数值天然不同（103/72 vs 138/90），这正是 BP-001 事故的形态。

### 4.6 登记册描述失真（需改文案，非代码）

| ID | 登记册写 | 代码现状 |
|---|---|---|
| ESP-009 | "get_full_record 与私库串行；max_tokens=520 非流式" | 已改并行 + 6s 预算 + astream + 700；真实残留只剩"KB 预查丢弃" |
| VOICE-002 | "已改 QWEN_VOICE_PILOT=true" | 实际 `false`（VOICE-003 决定暂不启用） |
| CHAT-016 | "全局仍出现简短/详细选择"（in_progress） | 已固定 detailed（`CHOICE_PROMPT=""` 等），可考虑置 fixed |
| CHAT-010 | 同会话重复询问（in_progress） | `peek/clear/set_reply_mode` + `recent_dialog_context(6)` 已落地，后端部分已改 |
| WEAR-003 | 问询未用校准血压（in_progress） | 后端已全局收敛，仅客户端入口未齐 |
| LOC-002 | "每日档案增加 location 段"（fixed） | 代码无 location 段，DAILY-001 已移出 |
| LOC-003 | "只在离家/回家状态迁移写 alerts" | 已改为周期制（LOC-010） |

### 4.7 版本与发布状态（不一致）

| 来源 | Android | Harmony |
|---|---|---|
| `hardware/android/app/build.gradle` | 1.5.474 / 507 | — |
| 线上清单 `zhongyi-agentic/updates/app-version.json` | 1.5.469 / 502 | 1.2.57 / 1002057 |
| `hardware/harmonyos/.../AppScope/app.json5` | — | 1.2.60 / 1002060 |
| `docs/i18n-progress.md` 最后 Round | 492 → 1.5.467 / 500 | — |
| `docs/voice-latency-fix-2026-12-12.md` | 1.5.472 / 505（另一处写 1.5.474/507 已装真机） | 1.2.59 |

→ 结论：1.5.470–1.5.474 之间至少 5 个版本**已构建、部分已装真机、未发布**，且 Round 日志断更。
按 AGENTS「每次发版必须 bump + 追加 Round」这一条本身没被执行。

---

## 5. 本地已执行的门禁/测试（只读，均为本次运行）

```text
python _scratch/release_gate_cross_port.py   -> CROSS_PORT_GATE PASS (22 checks)
python _scratch/release_gate_known_issues.py -> ISSUE_REGISTRY_GATE PASS (138 checks)
python _scratch/backend_fix/test_consultation_quality.py -> Ran 21 tests OK
python zhongyi-agentic/backend/tests/test_bp_calibration_global.py -> 24 passed, 0 failed
```

未执行（需设备/登录态/凭据，符合规则不应伪造）：
`release_gate_voice.py`（VOICE_GATE，需真机 token）、`release_gate_update_prompt.py`（需真机）、
`voice_routing_regression.py`（需生产登录态）、`publish_next.py --execute`（禁止在 USB 调试期执行）。

---

## 6. 建议的更新动作（**等你确认后再动**）

**A. 只改文档/规则（低风险，建议先做）**
0. **压缩 `AGENTS.md` 到 30KB 以内（最高优先）**：当前 59.6KB / 997 行，注入时被截断到 65KB，
   第 629 行之后（含四端一致性 P0、长辈模式、睡眠语义、鸿蒙/iOS 构建）新会话看不到。
   做法：保留 §1 的 L2 骨架 + §2 的"取哪版"结论 + L5 文档索引；把事件细节、历史口径、
   踩坑记录迁到 `docs/rules/*.md` 并按主题分文件；每段不超过 15 行。
1. AGENTS.md：按 §2 表 C1/C5/C16/C25/C31/C32 改写；删除 §3 的重复段落；清理 §4.6 的"未部署"残留。
2. AGENTS.md 补充 6 条新规则（当前只散落在 docs/登记册）：全局取消简短/详细 + 默认详细、「分析」二分法、
   血压校准服务端唯一来源、离家提醒周期制、每日 23:50 本地日界、四小时设备密码提醒（DEV-003）。
3. ISSUE_REGISTER：修正 ESP-009 / VOICE-002 / CHAT-016 / CHAT-010 / WEAR-003 / LOC-002 / LOC-003 的描述与状态。
4. `docs/esp-device-rules-2026-12-09.md`：修正"我在"、近似词；补"分区表以 csv 为准（0xF00000）"。

**B. 改代码（需你逐条批准，按 P0 排序）**
1. `xiaozhi_mcp`：身份拒绝兜底（P0-1）、症状兜底可达（P0-2）、KB 预查只查一次并真正注入（P0-3）。
2. `voice_controller`：记录失败不回写成功话术（P0-4）。
3. `daily_report_service`：日界改本地时区（P0-5）。
4. 固件：OTA URL 默认改回官方（P0-6）、`care_mode` 上行（P0-7）、发射功率写入（P0-8）。
5. Android 零散 6 项（§4.4）+ 播报开关范围（C24）+ 校准改为"只读服务端"（C10）。
6. Harmony/iOS：校准上传服务端；Web 补校准入口；Harmony 通知补 `sos`。

**C. 流程**
1. 发布前补跑 Round 日志与版本对齐（§4.7），明确"已装真机未发布"的版本清单。
2. 把"规则文档与代码一致性"纳入发布门禁（例如校验 esp 分区地址、OTA 默认值、CHOICE_PROMPT 为空）。

---

## 7. 本文的核查边界（避免误读为"已验证"）

- 本次是**静态阅读 + 本地单测**，没有编译 APK/HAP、没有烧录固件、没有真机操作、没有调用生产写接口。
- ESP 条目基于 `_scratch/MetalioClaw4`（分支 `p4-restore-53d1c11`）与 `MetalioClaw4_official`（`kang-official`）源码对比，
  未确认当前 COM4 上烧的是哪一个镜像。
- Harmony/iOS 条目为源码级判断；iOS 在 Windows 无法编译，Harmony 未连真机（`hdc list targets` 为空）。
- 生产环境的实际行为（MCP 在线、校准偏移、定时任务）以登记册与既有文档的证据为准，本轮未复测。
