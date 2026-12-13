# 规则总表（2026-12-13 全会话梳理 · 单一事实来源）

> **本文是什么**：把 `D:\DSH\zhongyi` 下 **90 个历史会话**（37 个人工会话 + 53 个子代理会话，
> 共抽出 **1936 条真人发言**、其中 **356 条规则性表述**）、全部 `AGENTS.md`（8 份 / 34KB）、
> `docs/ISSUE_REGISTER.json`（194 条）、doc 领域 master 文档、以及**当前代码**做了一次交叉比对，
> 把重复的合并、把冲突的裁定到"最新且已落地"的那一版，形成**唯一一份现行规则表**。
>
> **怎么用**：新会话先读根 `AGENTS.md`（注入的那份是执行摘要），需要细节时查本文对应章节。
> 本文只写"现在必须怎么做 + 依据在哪"，事件过程留在各自的 `docs/*-2026-12-*.md`。
>
> **优先级（不变）**：用户最近一次明确指令 > `ISSUE_REGISTER.json` 已登记项 > 领域 master 文档 >
> 根 `AGENTS.md` > 子目录 `AGENTS.md` > 旧事件文档。**代码与文档冲突时以代码为准，并把文档改掉**。
>
> **本次审计边界**：只读代码 + 本地可跑测试/门禁。**未编译 APK/HAP、未烧录 ESP、未部署、未发布、
> 未调用生产写接口**。iOS 未编译（Windows 无 Xcode）。

---

## 0. 结论先行

| # | 结论 | 说明 |
|---|---|---|
| 1 | **规则本身不冲突的地方占多数** | 356 条规则性表述归并后为 **11 个域 / 62 条现行规则**；真正互相矛盾并被本轮裁定的有 **17 处**（§2） |
| 2 | **最严重的一类冲突是"同一判定写了多套"** | 「分析」判定 **6 套**、对话落库排除表 **2 套**、睡眠分类 **2 套**、电量判定 **3 处**、解绑清密码 **2 套**、邀请下载分流 **2 套**、型号能力判定 **2 套**（§2.1 / §3） |
| 3 | **第二条是"文档把已修的东西写成缺口"** | 至少 **13 处**（§4）。最误导的三条：播报开关越界、时间兜底只有一条链、ESP care_mode 空实现 |
| 4 | **第三条是"文档写反了，照做会出事"** | ESP `resources` 分区 **`0xB00000`（错） vs `0xF00000`（对）** ——照旧文档烧会覆盖 ota_1 应用（§2.2） |
| 5 | **本轮已修 3 处代码冲突 + 4 处文档失真** | 代码：RULES-001/002/003（§5）；文档：ESP 分区、care_mode、唤醒词表、垫句 3.0s→1.5s |
| 6 | **版本现状与文档不同步** | 代码与线上清单已到 **Android 1.5.478 / 511、HarmonyOS 1.2.63 / 1002063**，根 `AGENTS.md` 已同步；但 `docs/i18n-progress.md` 仍停在 1.5.475 / 1.2.62（§6） |
| 7 | **仍有 17 条 P0/P1 未闭环** | 见 §6.2，其中 iOS 穿戴同步、三端穿戴口径、通知点击落地为真缺口 |

---

## 1. 现行规则总表（62 条，按域归并后的最终版本）

> 标 **✅** = 代码已符合；**⚠️** = 代码与规则有偏差但已登记；**❌** = 未实现。

### 1.1 问询与回答（跨端，最高优先）

| # | 规则（最终版） | 判据 / 落点 |
|---|---|---|
| A1 | **含「分析/评估/解读」→ 深度链路**（知识库 + 个人库 + 档案/化验/体检 + 舌象/穿戴 + 大模型），6–7 秒、400–480 字六段；否定式（不分析/不用分析/无需分析/别分析/不要分析）除外 | `analysis_scope.is_care_analysis_query()` ✅ |
| A2 | **不含分析 ≠ 一律查询**。「分析」是**首选判据不是唯一判据**（用户 2026-12-07 02:19 原话）。「失眠怎么办」「我不舒服」「为什么会头痛」这类**不是查询类**，仍走深度链路 | 同上；`_DATA_OBJECTS` + `_ANALYSIS_INTENT` 双向守卫 ✅ |
| A3 | **纯数据查询**（血压/睡眠/步数/舌象记录/报告/档案/定位/转介/分享卡/首检记录/身份）一律确定性直答 ≤2s，不查库、不进 LLM、不播"先思考" | `_DATA_OBJECTS` ✅ |
| A4 | **部位/症状/指标词不得单独触发深度链路**：「昨晚睡眠情况怎么样」「我的肠胃健康情况」必须查数据秒回，并提示"想看详细可以说帮我分析一下肠胃" | `_is_metric_lookup()`、`_DATA_OBJECTS` ✅ |
| A5 | **统一判定入口只有一个**：`analysis_scope.is_care_analysis_query()`。新增入口必须转调，**不得自写第二套** | 本轮把 `xiaozhi_mcp._needs_deep_analysis()` 改为转调 ✅ |
| A6 | **内容完整优先于速度**：不得为压延迟截断；播不完由播放层分段续播 | `answer_style.py` 严禁截断 ✅ |
| A7 | **回答必须聚焦**：只答用户问的那一件事；可引用直接相关的个人数据作依据，**不得顺带展开无关指标/器官/通用养生清单**；无关但重要的风险用一句话"这项建议另问" | `answer_style.MASTER_ANSWER_SUFFIX` ✅ |
| A8 | **同会话上下文必须衔接**：同一主题会话第一次选过简短/详细后，后续追问沿用；不得出现"图2 不知道图1 说的是啥" | `dialog_choice` peek/clear/get_reply_mode ✅ |
| A9 | **简短/详细全局取消反问**：`CHOICE_PROMPT = ""`；明确说简短/概括/摘要 → short（2–3 句，仍含 1–2 条个人数据 + 1 条建议）；其余**默认 detailed** | `dialog_choice.resolve_reply_mode()` ✅ |
| A10 | **回答必须带当前时间与时段**；下午不得建议"今早去公园慢走"；上午已完成只能说"您今天早上已经…"；出口用 `sanitize_time_advice()` 兜底 | `care_time_context.py` ✅（覆盖 5 条主链路） |
| A11 | **睡眠口径唯一**：`sleep.latest_at` = 醒来时间（UTC 裸时间），换算本地后 05:00–10:59 昨夜 / 11:00–17:59 午睡 / 18:00 后小睡 / 其他最近睡眠；用 `sleep_insight.summarize()` 查 36h 明细；**不得多段相加**；仅整夜 <6h 才提睡眠不足；只有午睡必须说"昨晚整夜睡眠还没有完整记录"；问深睡/浅睡必须播分期 `stage_text` | `sleep_insight.py` ✅ |
| A12 | **术语不得混用**：康养知识库（内置 KB v2）/ 个人知识库（私有 RAG-Wiki）/ 个人健康档案记录 / 大模型（API 商） | 全局文案 ✅ |
| A13 | **回答结构**：先结论 → ≥2 条个人/报告/知识依据 → 今天可执行建议 → 复测/就医边界；数据缺失明确缺哪项，不编造，不诊断不处方不劝停药 | `MASTER_ANSWER_SUFFIX` ✅ |

### 1.2 语音（Android 最完整，其余同源）

| # | 规则（最终版） | 判据 / 落点 |
|---|---|---|
| B1 | **意图优先级**：安全/急症 → 结束语 → 天气/日期/时间 → 明确记录 → 隐式记录 → 数据查询 → 餐食 → 提醒/行动 → 健康知识/大模型（ESP：官方 MCP → Qwen → 腾讯；手机：Qwen → 腾讯）→ 未知澄清 | `voice_elder` + `WakeWordService` ✅ |
| B2 | **数据查询走 `/api/v1/voice/command` 直答**，不播"先思考"、不转 Qwen、不回落 LLM；查不到只说"这次没有查到数据/暂无该记录" | ✅ |
| B3 | **记录**：明确"帮我记录…"直接确认"好的，已帮您记录并存档"；1.2s 未返回先播"稍等，我正在记录"；**保存失败必须说"这次没有记录成功，请再说一次"，不得谎称成功** | `voice_controller.py:4901-4907` ✅；ESP 侧本轮补齐 ✅ |
| B4 | **垫句**：只有健康知识/大模型允许一次"我先思考下，请稍等"；同一问询最多两次思考提示（第二次 5–6s 后"还在深入思考"）；不再每轮"我在听/我在" | ✅ |
| B5 | **确定性短答（≤40 字）不启动 barge-in**（避免无 AEC 设备截断自己），播完回聆听；长健康回答仍可打断 | ✅ |
| B6 | **播报开关只控被动播报**（问候/提醒/资讯；60 岁及以上默认开、以下默认关）。**问话回答、实时 PCM、Qwen Live、LiveKit 始终可播，不得被该开关静音** | `ServerTts.speakPassive` ✅；`ChatFragment.speakIfAllowed` 已不读开关 ✅ |
| B7 | **唤醒锁定**：语音"结束/退下"只结束本轮，**绝不 `setEnabled(false)`/`stopSelf` 关常驻唤醒**；关闭只允许通知栏/设置页明确操作 | `applyWakeLockPolicy()` v2（清 `user_stopped`）✅；`stopWakeByVoice()` 为无调用点死代码，**建议删除** ⚠️ |
| B8 | **唤醒近似词只维护一处**：`xiaozhi_gateway.WAKE_ALIASES`（14 个），`_is_wake_event`/闸门 ASR/`wake_only` 三处共用 | ✅（ESP-035） |
| B9 | **Qwen 试点开关 = false**（`WakeWordService.QWEN_VOICE_PILOT`）：Qwen 收不到唤醒前那句话、文本事件无效。数据/天气/日期/记录/结束语走确定性后端 + 腾讯 TTS（生产 `101002`、`speed=0.95`、`sentence` 分块） | ✅ |
| B10 | **ESP 等待垫句**：记录类 1.2s、其它 1.5s（原 3.0s，2026-12-13 改），播 `record_wait.ogg` 只说一次，`tts start` **或** `sentence_start` 到达即取消；填充语与 ≤2 汉字不垫句 | `application.cc:171` ✅ |
| B11 | 路由改动必须跑 `voice_routing_regression.py`（11）+ `release_gate_voice.py`；**真机声学验收不能由文本注入替代** | ✅ |

### 1.3 会话落库与每日汇总

| # | 规则（最终版） | 判据 / 落点 |
|---|---|---|
| C1 | **进对话历史**：知识库直答、大模型/Agent、医疗安全、用药咨询、健康兜底、体检/评分、部位/家庭分析 | ✅ |
| C2 | **不进历史**：`local_weather`、`local_time`、`voice_action`、`voice_reminder`、`voice_record`、`clarify`、`local_tongue`、`local_first_check`、`local_identity`、`local_care_artifact`、`local_profile`、`local_kb_hint`、`local_record`（共 13 项） | `_DIALOG_EXCLUDED_QUERY_TYPES` ✅ |
| C3 | **不得加回**：`health_daily`/`health_med`/`health_archive`/`health_tasks`/`data_local`/`local_data`/`voice_query` | ✅ |
| C4 | **全端口统一走 `should_record_dialog()`**，不得在 ESP/网关另写一份排除表 | 本轮修 RULES-002 ✅ |
| C5 | 显示/落库前剥离 `[[p=400]]` / `[p=400]` | ✅ |
| C6 | 每日 23:50 `daily_health_archive_task` 遍历 `status=active` 成员，**没上报也生成** `daily_summary`（`details.sections`）；边界只收目标日（本地自然日） | ✅ |
| C7 | `reminder/task_due`、穿戴原始同步、语音记录已在别处展示，**不得重复进 `condition_events`**；问询过滤 TTS 回音/闲聊且最多 6 条 | ✅ |
| C8 | **外出定位已移出每日记录**（以 `DAILY-001` 为准；`LOC-002` 的"location 段"已作废） | ✅ |

### 1.4 穿戴设备

| # | 规则（最终版） | 判据 / 落点 |
|---|---|---|
| D1 | **前端 5 分钟同步**：`RingAutoSync.FRESH_MS = MIN_INTERVAL_MS = 5min`；首页 pollTask 5min 强制 syncNow；`WearableLatest.TTL_MS=5min`；`WearableFreshness.FRESH=5min / STALE_ALERT=30min` | ✅ |
| D2 | **数据表 10 分钟落库**：`DataPrefetcher.DB_SAVE_MS=10min`，`maybePersistEvery10Min` 用 `force=true` 绕 60s 节流；`saveHomeSnapshot` 同窗口。`skipped…remaining` 是节流非丢失 | ✅ |
| D3 | **AI 栏目 2 小时 slot**：`AiSlotPrefetcher`（边界前 60s 预取 + 跨段 90s catch-up）+ `AiSlotCache.isCurrentSlot`；读到当前 slot 快照直接展示，**不得再用 10 分钟新鲜度重复触发 AI** | ✅ 除 `DailyGuidanceActivity.java:91` 仍用 10min 判据 ⚠️ |
| D4 | **电量五态唯一入口**：`WearableBattery.evaluate/describe` + 后端 `device_service.battery_status()`，五态 `fresh(≤5min)/aging(5–30)/stale(>30)/suspect/unknown`；**严禁**把 `getBatteryLevel()`（0–4 格）当百分比；`percent_mode=false` 或「≥60% 且 24h 没掉电且 24h 没同步」判 `suspect` | ✅ 除 `YuchengRingActivity:2029-2039` 手拼文案 ⚠️ |
| D5 | **统一刷新**：`WearableRefreshBus`（`ACTION_WEARABLE_DATA`）是首页与全部下钻页唯一信号，重取必须带 `refresh=true`；**禁止**新增"只 onResume 刷一次"或"只刷单指标"的页 | ⚠️ `DevicesActivity` 未接入 bus |
| D6 | **同步门控**：断连时"未到退避等退避，到期只受 5min 最小间隔约束"（不得用 `&&` 串起）；设备页可见只让路 90s；仅 ECG/探针才 `setBleExclusive(true)`；归属校验**网络失败不得清绑定** | ✅ |
| D7 | **取数口径**：`resolve_device_scope()`（同 MAC 合并）；累计型跨天播合计、单日播最新；按天用 `local_time.py` 本地自然日；days=N 从本地零点起算；截断须显式说明 | ✅ |
| D8 | **失联**：`code=-1` 且重连/充电即恢复 = 固件 BLE 不响应，非电量；恢复=前 2 次 8s 快重试 + `ChargingWakeReceiver` + "立即同步"清退避；告警须说「放上充电器 10–15 秒」 | ✅ |
| D9 | **能力位优先、不得屏蔽硬件**：型号 profile 仅兜底；**IZ18 的 ECG 恒支持**，「更多」固定显示「心电图 · 可测量」；只有固件明确 `UNSUPPORT` 才隐藏（IZ18 体温）；**禁止隐藏 ECG/血压/HRV/压力** | ✅（`caps.supports("ecg")`） |
| D10 | **设备归属禁止张冠李戴**：用户可见页面禁止写死型号，只用"可穿戴设备"或当前账号/成员 `GET /devices?status=active` 的 active 名；只有硬件探针页可指定 MAC | ⚠️ `RingSyncManager:505` 默认回落 `"IZ18"` |
| D11 | **C16 口径**：只累加 origin 的 step/cal/dis，**不读不报血压/HRV/压力/MET**；心率/血氧靠点测；`bound_at` 之前不报不展 | ✅ |
| D12 | **睡眠读取**：`readSleepDataSingleDay(..., SLEEP_DAYS {0,1,2})` 全读；选择顺序=日期新→醒来时间新→同时间更长；`allSleepTime<=0` 不上报；连接/密码成功后 `syncDeviceTime()` 校时 | ✅ |
| D13 | **密码安全**：首次绑定后必须设 4 位新密码（出厂 `0000` 是公开值），三端 validate 拒绝 0000；未设密码每 4h 提醒一次（`DEV-002/003`）；密码存 `device_meta.device_pwd`，不落文档 | ✅ |
| D14 | **解绑 vs 解绑并清除**：解绑只释放账号↔设备绑定；"解绑并清除"额外下发恢复出厂/清空设备端历史数据（清设备数据而非 APP 记录），后端删 `member_devices` 绑定并记审计；不可恢复须二次确认。**解绑后密码必须回 0000** | ⚠️ `DevicesActivity:888-940` 未调 `DevicePwdStore.clear`（与戒指页冲突） |
| D15 | **一台设备只能绑一个账号/一台手机**（不分系统）；已被他人绑定时提示"该设备已经绑定其他用户"，须先解绑 | ✅ |
| D16 | 设备校时：设备日期落后一天会把午睡记成昨天 → 连接成功后必须写手机时间再读 | ✅ |

### 1.5 健康评分与检查报告

| # | 规则（最终版） | 判据 / 落点 |
|---|---|---|
| E1 | **高风险封顶 59**「高风险优先处理」（近 730 天）；中风险每份 -4 最多 -12 且封顶 79；无关键数据 ≤55「数据不足」；当日 <12:00 且无报告 ≤79 且不得优秀/良好 | `score_guard.py` ✅ |
| E2 | 响应含 `risk_cap/risk_evidence/score_insufficient/data_adequacy/tone`；**不得按记录条数抬分**（`monitoring_score` 固定 60/20） | ✅ |
| E3 | **去重只认报告内容**（指纹/指标签名/摘要/前缀/相似度≥0.92），**绝不以日期分组**；同日多份不同报告各自建档；纯读层合并不删 DB；`is_ui_artifact` 隐藏 App 截图伪记录 | `checkup_quality_gate.py` ✅ |
| E4 | 日期入口 `_guess_checkup_date()`：强标签须在日期前；`上传`/`体检报告` 须伴 `HH:MM`/`MB` 才算上传时间；排除 已解析/截图/出生/有效期/打印/编号；采样日优先报告日 | ✅ |
| E5 | 写库前必调 `quality_check()`；`_create_checkup_with_items` 返 4 元组，`None`=被拦 | ✅ |
| E6 | **解读宁缺毋滥**：每项带 `evidence` 且名值同源；科学计数法整体识别（`<3.00E+01` 不得拆成「血红蛋白 3 E」）；ASCII 别名整词边界（`HB` 不命中 HBV-DNA）；元数据不当指标；单位/范围不合理→「待核对」；无法可靠解读只展示原文+就医提示 | ✅ |
| E7 | `doc_type ∈ {exam, report}` 才建 checkup，其余进健康文档；0 指标报告显示「未识别指标+重新解析+查看原文」 | ✅ |
| E8 | **复查周期**：ANA/RF/ESR 3 月、血脂/肿标 6 月、肝肾功能/血糖 3 月，逾期改"两周内尽快"。**紧迫色**：>7 天紫；计划日前 7 天~当天、超期 1–7 天橙；超期 >7 天红 | `CareTrendPlanner` ✅ |
| E9 | **检验提示节奏**：今日方案标题不得每天出现具体异常；仅复查日前一天 12:00 起出"明天计划复查"；每自然月首次打开出一次"本月检验趋势小结" | ✅ |

### 1.6 血压校准

| # | 规则（最终版） | 判据 / 落点 |
|---|---|---|
| F1 | 做过校准后，**任何端口、任何提问/分析**都必须用校准后值（ESP MCP/网关/手机/Web/Harmony/iOS/准则/AI 行动/综合评估/概览/首检/周报/分享卡/转诊包/用药咨询） | ✅ |
| F2 | **唯一事实来源 = 服务端 `member_bp_calibrations`**（`GET/PUT /records/members/{id}/bp-calibration`）；**不允许只在客户端叠加** | ✅ |
| F3 | 统一工具 `bp_calibration_store.py`（resolve/adjust_pair/calibrate_labeled_text/apply_to_types）；分析链路一律 `metrics_summary(..., calibrate_bp=True)`（**18 处 / 16 个文件，2026-12-14 AST 复核**；此前写 17 处 / 15 个文件，再早写 16 处，均偏低）；**原始接口必须 `calibrate_bp=False`**，否则手机二次叠加 | ✅ |
| F4 | 文本改写只改「血压 X/Y」带标签写法；日期 12/11、化验比值 5/6、报告里的临床血压**不得改写**；同一段**不得二次偏移** | ✅ |
| F5 | 四端都必须能**读回**服务端校准值（不只是 PUT）：换机/他端校准后本地不能继续用旧偏移 | ⚠️ Android/Harmony/iOS 只有 PUT，无 GET |

### 1.7 移动端 UI / 文本 / i18n

| # | 规则（最终版） | 判据 / 落点 |
|---|---|---|
| G1 | 原生页面统一 `NativeUi`；背景 `care_bg`、卡片 `bg_card`、主色 `care_purple`；新页面注册 `exported=false` | ✅ |
| G2 | 后端对象字段（`blood_pressure_latest`/`types`/`wearable`）**不得直接 `optString`**，须 `optJSONObject` 后取 `value_text`/`value`；血压优先 `value_text` | ⚠️ TEXT-001 实测 **28 处**裸 optString（21 `setText` + 7 `append`，2026-12-14 grep 复核；旧文档写"约 20 处"偏低），另 8 行 TTS 朗读文本未清洗 |
| G3 | 所有展示位带更新时间：`WearableFreshness.updatedLabel(...)`；>30 分钟必须显示过期态 | ✅ |
| G4 | **文本质量门禁**：不得出现 `null/None/undefined/NaN/[object Object]`、原始 JSON、内部提示词、评分公式、Markdown；统一入口 `DisplayText.clean/paragraphs`；叙述不出现具体血压读数 | ⚠️ 部分页面 `NativeUi` 创建后 `setText(裸串)` 绕过 |
| G5 | **长辈模式**：字号 1.2、底部导航不放大、**功能不得隐藏**（健康数据/健康分/上报/待办/AI 行动/语音/档案/提醒/家庭/全部服务/三餐/紧急120）；长建议可收起但保留"今日方案"入口；`elderText` normal 不得传 0 | ✅（`UI-011` 已 accepted） |
| G6 | **建档流程三端完全一致**（REC-011）：固定 4 步 = 基本信息与家庭 / 健康情况 / 病例记录 / 体检记录（含文件上传 ≤20MB、`doc_type=exam`）；步骤名/字段/校验/文案/提交 JSON 逐字一致；**禁止**硬编码 `creation_mode`/`checkups`/`cases` 为空；Android `OnboardingActivity` 为基准 | ⚠️ Web 6 步、iOS 上传是空提示、Harmony `gender` 传中文 |
| G7 | **多语言**：Android 11 个 `values-*`；Harmony base+9；Web 10；后端 `voice_i18n.py` 10。用户可见中文走 `getString`/`UiTranslator.tr`；扫描 `scripts/i18n_coverage.py`；验收切 English 逐页 dump，P0 页面 CJK 为 0 | ⚠️ I18N-001/002 |
| G8 | **品牌与措辞**：品牌「灵动康养云」；用户端**不得出现**「问诊/诊疗/医疗/治疗/患者」等医学问诊措辞；不得单独用「仲景」作产品名 | ✅ `test_branding.py` 5420 文件 0 违规 |
| G9 | 加载/解析提示统一爱马仕橙 + 动态进度百分比；"正在思考"后 3 个点动态跳动 | ✅ |
| G10 | 页面必须**秒开**（先渲染本地/DB 最近一次快照，再后台刷新），**不得出现空白等待**；按返回键回到上一页而非首页 | ✅ |

### 1.8 跨域硬规则

| # | 规则（最终版） | 判据 / 落点 |
|---|---|---|
| H1 | **ESP ≡ APP 能力对齐**：APP 任何用户信息/数据/记录/分析，ESP 都要能实时查询并喂入分析。新增能力同轮：`preanswer` 分支 + `_live_daily_context()` 注入 + `test_esp_app_parity.py` MATRIX 加行（**当前 24 项零缺失**） | ✅ |
| H2 | **数据名词严禁进 `_ANALYSIS_MARKERS_STRICT`**（会让查询被判分析而返回空）；边界用 `_DATA_OBJECTS` + `_ANALYSIS_INTENT` | ✅ |
| H3 | **四端一致性**（2026-12-06 用户强制，P0）：任何用户可见更新同一轮完成 Android/HarmonyOS/iOS/Web；契约只写一份；每端留一条可复现证据进 `docs/OPTIMIZATION_PROGRESS.md` | ⚠️ 多处未达（§6.2） |
| H4 | **问题登记册唯一事实来源**：`docs/ISSUE_REGISTER.json` + `.md`；修复必须更新（ID/现象/根因/修复/回归/状态）并跑 `release_gate_known_issues.py` 见 PASS；同问题二次出现且登记册无回归项 = P0 事故 | ✅ |
| H5 | **部署一致性**：`DEPLOY_DONE` ≠ 代码一致；必跑 `release_gate_deploy_consistency.py`；**跨文件签名改动必须整组部署**（ESP-035 事故：只部署调用方 → TypeError → 被 except 吞 → 静默退化） | ✅ |
| H6 | **改 .py 必须重建镜像**（`restart` 无效）；`worker`/`beat` 独立镜像一起 build；`zhongyi-xiaozhi-mcp` **不在 compose**，用 `docker run` 重建 | ✅ |

### 1.9 ESP 固件

| # | 规则（最终版） | 判据 / 落点 |
|---|---|---|
| I1 | **OTA 主线默认官方** `https://api.tenclass.net/xiaozhi/ota/`，只有官方失败才显式降级到 `tend.ldityun.com`（日志 `switch to gateway`）；NVS 残留的自有网关要迁回官方；**不得 EraseAll 官方 mqtt 配置** | ✅ `application.cc:686-695` |
| I2 | **OTA 失败不得永久放弃**：前 3 次快重试 → 有 NVS 缓存就用它开机 → 无缓存每 30s 重试 | ⚠️ 实际只有 3s/6s 两跳，12s 从未等待（保守重试，可接受） |
| I3 | **分区以 `partitions/v1/32m_dual.csv` 为准**：`ota_0 0x200000(9M) / ota_1 0xB00000(4M) / resources 0xF00000(4M) / factory_test 0x1300000`。`write_flash` 必带 `--flash_size 32MB`；只改代码只写 `0x200000` | ✅ 代码/构建一致；**文档已修正** |
| I4 | 麦克风与 WakeNet 常开（关麦=喊不应）；空闲 60s 仅背光降到 30%；语音开始 `SetPowerSaveMode(false)`→`RestoreBrightness()` | ✅ |
| I5 | **开机**：`Application::Start()` 不得 `Schedule(OnVoiceActivityDetected())`；默认网络类型必须 `0`（WiFi）；`SetupUI()` 不得恢复 2 秒后加载出厂 `HomeScreen`；主界面保留 WiFi/电量图标与网络配置入口 | ✅ |
| I6 | **低内存保护**：`free < 45KB` **连续 10 秒**才 `esp_restart()`；**该处只打印预警，禁止调用任何 `lv_*`**（ESP-040：裸调 `lv_image_cache_drop` 导致唤醒即蓝屏）；电量计 `consecutive>=100` 拆句柄重 probe（10s 节流） | ✅ `metalio-claw-4.cc:790-791`；⚠️ `application.cc:709/1242` 仍有 60KB 即时 Reboot |
| I7 | **I2C 必须全局锁**：CX25601N/BQ27220/GT911 共用 I2C1，任何访问（含 `i2c_master_probe`）先取 `metalio_i2c_lock`；锁序「全局→本地」；多步序列用递归锁 | ⚠️ `metalio-claw-4.cc:438/516/546/572`、`i2c_device.cc` 未加锁 |
| I8 | **切 LVGL 必须 `esp_lv_adapter_lock`**（`LVAdapterDisplay::Lock()` 空实现，`DisplayLockGuard` 不互斥）；非 LVGL 任务（系统监控/WiFi 回调/esp_timer/xTask）**永远不得直接调 `lv_*`** | ⚠️ `lv_adapter_display.cc:270-272` Lock 仍空 |
| I9 | **验收**：必须真人对着设备说；先跑 `esp_voice_preflight.py`，再抓 COM4 日志核对 `wake → stt final → tts sentence_start → 首个二进制音频帧 → tts stop`；没有首个音频帧或用户没听到声 = 失败 | ✅ |
| I10 | 构建用 IDF 自带 python（`IDF_PATH=C:\idf5\esp-idf-v5.5.4`、`IDF_PYTHON_ENV_PATH=C:\Espressif\python_env\idf5.5_py3.12_env`）；先跑 `patch_esp_hosted_kconfig.py` | ⚠️ 3 个构建脚本都未调用 patch |

### 1.10 发布与门禁

| # | 规则（最终版） | 判据 / 落点 |
|---|---|---|
| J1 | **发版门禁必跑**：`release_gate_known_issues.py`（PASS）→ `release_gate_update_prompt.py` → `release_gate_voice.py`（VOICE_GATE）→ `voice_routing_regression.py`（11/11）→ `release_gate_cross_port.py`；`publish_next.py --execute` 内置登记册 + 语音门禁，**失败必须中止，不得用 `--allow-*` 绕过** | ✅ |
| J2 | **发布顺序**：APK → native 别名 → HAP → 清单最后；`app-version.json` 的 `url` 必须是 `/downloads/<文件>.apk` 绝对路径 | ✅ |
| J3 | 每次发版必须 bump `versionCode/versionName`，并在 `docs/i18n-progress.md` 追加 `## Round N：…`（含版本号 + 截图路径） | ⚠️ 已断更 3 个版本 |
| J4 | **USB 真机调试期间：只允许 `adb install -r` 本地安装；禁止 `publish_next.py`、禁止上传 APK/HAP、禁止改线上 `app-version.json`**；每次构建后记录"仅本地安装，未发布"；等用户明确说"可以发布"再一次性发 | ✅ |
| J5 | 部署密码只用 `DEPLOY_PASS` 环境变量，不落盘、不写文档 | ✅ |
| J6 | 后端部署 `_scratch/deploy_backend_fix.py --files …`；前端 `_scratch/deploy_frontend.py`；只读冒烟 `prod_smoke.py`；只读 SQL `run_sql_readonly.py`（仅 SELECT/WITH） | ✅ |
| J7 | **发布前必须先跑 Open Code Review**（`ocr`）：每个 `reviewable_files` 必须 reviewed 或 skipped 并给原因；Critical/High 必须修复；证据存 `docs/reviews/` | ✅ `zhongyi-agentic/AGENTS.md` |
| J8 | 生产排查 TTS 503 先查 token 是否过期（不是生产 TTS 故障）；无有效登录态不能伪造 PASS | ✅ |
| J9 | **家庭分享按系统分流**：对方 <鸿蒙5.0 → APK，≥5.0 → HAP，鸿蒙 UA 无版本号 → APK（兜底），Android → APK；显式 `?plat=` 覆盖。判定唯一实现 `download-smart.js::harmonyMajor()` | ⚠️ `AppDownloadBanner.tsx:31` 另有一套只按 UA 关键词判 |

### 1.11 协作与产研纪律

| # | 规则（最终版） | 判据 / 落点 |
|---|---|---|
| K1 | **数据严谨性**：不删已填数据；删数据须用户明确指令；测试只用测试账号/测试家庭，验证后清理，禁止给真实账号造绑定数据 | ✅ |
| K2 | **未验证不得写成已修**：Windows 无 Xcode → iOS 只能语法校验，编译结论只能来自 CI；未烧录不得写"ESP 已修复"；未部署不得写"已上线" | ✅ |
| K3 | **报告要带证据**：结论 + `文件:行号` + 可复现命令；不许只给泛泛建议 | ✅ |
| K4 | **不要把"代码已写入本地"当"已上线"**：后端有 4 个镜像（backend/worker/beat/xiaozhi-mcp），验收必须含"每个相关容器内 grep 新符号" | ✅ |
| K5 | 数据库变更必须可回滚/幂等，不得删除系统设置、知识库、会员定价、其他用户数据 | ✅ |
| K6 | 不提交 API Key、token、密码、密钥文件 | ✅ |
| K7 | 大改/部署前先备份；**不要每次都备份**（用户明确"我让你备份才备份"） | ✅ |

---

## 2. 冲突裁定（17 处，按"最新逻辑覆盖"）

### 2.1 代码内多套实现（同一件事写了两处以上）

| # | 主题 | 位置 A | 位置 B | 差异与后果 | **裁定（取哪版）** |
|---|---|---|---|---|---|
| 1 | 「分析」判定 | `analysis_scope.py:37`（2026-12-12，含 `_DATA_OBJECTS`/`_ANALYSIS_INTENT` 全套守卫） | `xiaozhi_mcp._needs_deep_analysis:764`、`dialog_choice.is_analysis_question:331`、`xiaozhi_mcp._is_plain_data_query:1038`、`chat_controller._DATA_ANALYSIS_HINTS:70`、`voice_controller._looks_like_metric_query:155` | 「失眠怎么办」A 判分析、B 判查询 → ESP 播症状卡、APP 走 7 秒模型 | **取 A**；ESP 侧已改为转调 A（RULES-001）。其余 4 处待逐步收敛 |
| 2 | 对话落库排除表 | `chat_preanswer_service._DIALOG_EXCLUDED_QUERY_TYPES`（13 项） | `xiaozhi_mcp.py:1385-1387`（7 项） | B 含明令不得加回的 `local_data/data_local`，又缺身份/体质/转介/档案 5 项 → ESP 端一次性查询污染对话历史 | **取 A**；本轮已让 ESP 转调 `should_record_dialog()`（RULES-002） |
| 3 | 记录失败话术 | `voice_controller.py:4901-4907`（`saved=False` → "这次没有记录成功"） | `xiaozhi_mcp.py` 写死成功话术 + `_persist_voice_record` 无条件 `return True` | ESP 落库失败仍播"已帮您记录并存档" | **取 A**；ESP 侧已补齐（RULES-003） |
| 4 | 记录/查询正则 | `WakeWordService.java:1355-1363`（查询优先排除 + 显式/隐式记录分离 + 失败话术） | `ChatFragment.java:664-665`（内联 `hasRecord`/`hasQuery`，含"吗/什么/看看"） | 同一句话在语音链路和文字输入链路判定不同 | **取 A**（2026-12-05 路由锁）；B 为遗留，待收口 |
| 5 | 睡眠分类 | `sleep_insight.py:52-68`（5–11 点且 <3h 降级"短暂睡眠"、≥18 点"今日小睡"） | `SleepInsight.java:61-63`（仅 11–18 午睡 / 其余昨夜） | Android 少两个档位，「昨晚 18 点后小睡」会被写成"昨夜" | **取 A**（后端唯一口径）；Android 只做展示映射 |
| 6 | 电量判定 | `WearableBattery.evaluate/describe`（唯一入口） | `YuchengRingActivity.java:2029-2039` 手拼 FRESH/AGING/STALE/SUSPECT 文案 | 手拼分支漏 charging 与时间格式 | **取 A**；页面改为调 `describe()` |
| 7 | 型号能力判定 | `WearableProfiles.supports()`（能力位优先） | `HomeFragment.java:3958-3963`（`isBandDevice()` + 4 个 caps 做一级判定） | 首页仍以"是不是手环"布尔先判，与"能力位优先"冲突 | **取 A**（2026-12-12 能力位优先） |
| 8 | 解绑后清密码 | `YuchengRingActivity.java:1176-1182`（`cleared` 才清） | `DevicesActivity.java:888-940`（任何分支都不调 `DevicePwdStore.clear`） | 同一次解绑，两个页面结果不同；设备页解绑后密码仍是旧的 | **取 A 并补齐 B**（D14） |
| 9 | 时间兜底实现 | `care_time_context.sanitize_time_advice()` | `voice_controller._sanitize_time_text:107`、`chat_controller:19`、`xiaozhi_gateway:58` 三份**逐字重复** | 改一处漏两处 | **取统一函数**；三处改 import |
| 10 | 邀请下载分流 | `download-smart.js::harmonyMajor()`（按主版本 ≥5） | `AppDownloadBanner.tsx:31`（仅匹配 `HarmonyOS|OpenHarmony` 就给 HAP） | 鸿蒙 4.x 用户拿到装不上的 HAP | **取 A**（J9） |
| 11 | AI 刷新判据 | `AiSlotCache.isCurrentSlot()`（2h slot） | `DailyGuidanceActivity.java:91`（`AiSnapshotStore.MAX_AGE_MS`=10min） | 该页每 10 分钟重拉 AI，违反"2h slot 不得重复触发" | **取 A**（D3） |

### 2.2 文档与代码相反（照文档施工会出事）

| # | 主题 | 文档写的 | 代码/构建实际 | **裁定** |
|---|---|---|---|---|
| 12 | ESP `resources` 分区 | `docs/metalio-care-ring-ui-2026-12-04.md` 写 **`0xB00000`** | `32m_dual.csv` + `flasher_args.json` = **`0xF00000`**；`0xB00000` 是 `ota_1` 应用分区 | **取 `0xF00000`**；文档本轮已加更正段 |
| 13 | ESP `care_mode` 上行 | `esp-device-rules` 写"仍是空实现，从未上行" | `application.cc:1438-1460` 真实现 + `protocol.cc:81-86` 帧正确 + 网关已消费 | **取代码**；文档本轮已改 |
| 14 | 唤醒近似词 | `esp-device-rules` 写"只认 4 个，小按/小爱/晓安/肖安 未覆盖" | `WAKE_ALIASES` 已 14 个，三处复用 | **取代码**；文档本轮已改 |
| 15 | ESP 垫句时长 | `esp-device-rules:104` 写其它类 **3.0 秒** | `application.cc:171` = **1.5 秒** | **取代码**；文档本轮已改 |
| 16 | 播报开关越界 | `RULES_AUDIT` C24 写"`ChatFragment.speakIfAllowed` 用同一开关拦问话" | 已不读 `VoicePlaybackStore`，只判空 | **取代码（已修）**；文档已在 `full-audit` 标注 |
| 17 | 血压校准处数 | 根 `AGENTS.md` 旧版写 **16 处** | 实测 **18 处 / 16 个文件**（2026-12-14 AST 复核；12-13 曾写 17 处 / 15 文件，仍偏低） | **取代码 18 处**；AGENTS 已改 |

### 2.3 用户指令之间的覆盖（后期覆盖前期，全部保留"最新"）

| 主题 | 早期指令 | **最新指令（生效）** |
|---|---|---|
| 简短/详细 | 每次问"要简短还是详细"（11-28 起） | **全局取消反问，默认 detailed**（12-10 02:52 + 12-11 04:05） |
| 「分析」判据 | 只把"分析"当唯一开关（12-11） | **「分析」是首选判据不是唯一判据**（12-07 02:19 + 12-11 15:31） |
| 唤醒后回应 | 本地必须播人声"我在" | **本地只播提示音，人声"我在"由网关给**（12-04 选定单语音模式） |
| 播报开关 | 所有语音播报都受开关控（12-04 02:13） | **只控被动播报，问话回答始终可播**（12-04 14:23 澄清） |
| 同步节奏 | 3 分钟 / 1 分钟等多版 | **前端 5min / 数据表 10min / AI 栏目 2h**（12-02 00:45 起，反复确认 10+ 次） |
| 每日记录定位 | 每日记录含 location 段（LOC-002） | **外出定位移出每日记录**（`DAILY-001`，12-06 06:44） |
| 离家提醒 | 只在离家/回家状态迁移时提醒（LOC-003） | **周期制 `location_cycle_alert`**（100m/间隔/停留/到家周期，LOC-010） |
| Qwen 语音 | 手机端 Qwen 优先（VOICE-002） | **`QWEN_VOICE_PILOT = false`**（VOICE-003，分析/康养规则优先） |
| ESP 语音主线 | 自有网关优先 | **官方 MCP 主线，永不放弃**；失败才降级 Qwen → 腾讯（12-09 05:35 + 12-12 00:16） |
| 发布方式 | 允许直接发线上 | **USB 调试期只 `adb install -r`**，等用户明确"可以发布"再一次性发（11-29 23:13） |
| 备份 | 每次改动都备份 | **我让你备份才备份**（12-05 14:17） |
| 研究路径 | 推倒重来 / 闭门迭代 | **A 打底、B 供血**：保留平台，导入 LingYi 结构化知识库 + SafetyEngine 十八反十九畏硬校验（11-19 08:56） |

---

## 3. 本次已修的代码（10 项）

| ID | 问题 | 修法 | 回归 |
|---|---|---|---|
| `RULES-001` | `_needs_deep_analysis()` 只判"分析"两字，与 `analysis_scope` 成两套 | 改为 `return is_care_analysis_query(text)`，删本地否定式与两字判定；`_needs_public_kb()` 随之同源 | `test_analysis_scope_data_objects.py` 29 项 PASS；`test_rules_audit_fixes.py` 17 项 OK |
| `RULES-002` | ESP 侧落库排除表 7 项，与 APP 13 项冲突 | 删除本地元组，改调 `chat_preanswer_service.should_record_dialog()` | `test_esp_app_parity.py` 51 项 PASS |
| `RULES-003` | 记录落库失败仍播"已存档" | `_persist_voice_record()` 失败 `return False` 并记 `record persist FAILED`；两处调用检查返回值，失败/异常统一返回 `_RECORD_FAILED_TEXT`＝「这次没有记录成功，请再说一次。」 | `test_rules_audit_fixes.py::RecordFailureHidesSuccessTest` PASS |
| `CHOICE-003` | `/companion/stream` 在"用户只说简短/详细但上一轮无待答问题"时仍 return 一段 `choice_expired`（「上一轮的问题已过期」），与 2026-12-11「不再反问、默认详细」相反；text-stream 早已改对，companion 漏改 | 删掉该提前 return：**有 pending 才走 `answer_through_dialog` 补答，没有 pending 就继续往下**（安全闸门 → 数据 → 知识库 → 详细 LLM）。同时移除已置空的 `_COMP_CHOICE_PROMPT` 导入与兜底字符串（永不应被播报） | `py_compile` 0；`_COMP_CHOICE_PROMPT` 0 处；`上一轮的问题已过期` 仅剩 text-stream 死分支（`_choice_expired` 恒 False）；真机路由回归待设备 |
| `RULES-004` | 设备页解绑后**任何分支都不清密码**，戒指页只在 `cleared` 时清 → 同一次解绑两个结果；旧密码残留会让下次绑定跳过强制设密 | `DevicesActivity.finishUnbind()` 在 `cleared` 分支补 `DevicePwdStore.clear` + `DevicePwdReminder.cancel`；其余分支保留旧密码，不谎称已重置 | Android 编译通过 |
| `RULES-005` | `DailyGuidanceActivity` 仍用 10 分钟判据触发 AI → 每进一次页面就重生成方案 | 改用 `AiSlotCache.isCurrentSlot` / DB 命中当前 slot 即展示；补回被误删的 `render(cached)` | Android 编译通过 |
| `RULES-006` | Web 解绑后只把行改 `revoked` 仍留在「我的设备」 | 改为 `await load()`，以服务端列表为准 | `tsc` DevicesPanel 0 error |
| `RULES-007` | `RingSyncManager.deriveDeviceModel()` 推断失败默认回落 `"IZ18"` → 张冠李戴 | 改为 **`return value;`（返回原始显示名）** —— 2026-12-14 复核：不是"返回空串"（空串只在 `veepooProfileId()`）。两者都能防张冠李戴，但实现以本条为准 | Android 编译通过 |
| `RULES-008` | 部署一致性门禁缺 `DEPLOY_PASS` 时 `return 0`（假通过） | 改为 `return 2`，语义改为「未能证明一致 = 不通过」 | 门禁语义修正 |
| `RULES-009` | `xiaozhi-mcp` 健康检查用 `pgrep`，镜像无该命令 → 服务正常却恒 unhealthy | 改读 `xiaozhi_mcp_status.json`，**至少一个接入点 ready 才算健康** | `MCP_REBUILD_OK`，`running healthy` |

### 3.1 第二套「分析/查询」判定已全部转调（`RULES-001` 收尾）

| 位置 | 原实现 | 现在 |
|---|---|---|
| `service/dialog_choice.is_analysis_question()` | 只判「分析」两字 | 转调 `analysis_scope.is_care_analysis_query()` |
| `service/xiaozhi_mcp._is_plain_data_query()` | `_ESP_ANALYSIS_HINTS` 含「怎么/如何」，靠字符串中和打补丁 | 转调 `analysis_scope`；删除死常量 `_ESP_ANALYSIS_HINTS` |
| `controller/chat_controller._is_plain_data_query()` | `_DATA_ANALYSIS_HINTS` 含「怎么/如何」 | 转调 `analysis_scope`；删除该常量 |
| `controller/voice_controller._looks_like_metric_query()` | 本地 `question_words` 拍板 | 保留 2026-12-08 的叙述句保护（`narrative`/`advice`），分析判定转调 `analysis_scope` |

> 关键点：`chat_controller` 与 `xiaozhi_mcp` 的提示词表都含「怎么」「如何」，而它们是**查询口吻**的一部分
> （「睡眠情况怎么样」「心率如何」）。这正是「查询类要 3–5 秒」的根因之一——查询句被判成分析。

### 3.2 部署与生产验证（已完成，非"未部署"）

```
DEPLOY_CONSISTENCY PASS：10 个文件在宿主机与 3 个容器内完全一致
DEPLOY_CONSISTENCY_GATE PASS
容器：zhongyi-backend / zhongyi-worker / zhongyi-xiaozhi-mcp 全部 healthy
/health 200   /api/v1/knowledge/health 200   tend.ldityun.com 清单 200
MCP 接入点：{'2779051': 'ready', '2813568': 'ready'}
backend 新符号计数：should_record_dialog=3  _RECORD_FAILED_TEXT=5
```

> 部署教训（`RULES-009`）：`zhongyi-xiaozhi-mcp` **不在 compose**，重建 backend 不会更新它；
> 且它的健康检查历史上探错过两次（先探 `localhost:8000` 端口、后探不存在的 `pgrep`），
> 两次都造成「服务正常、容器 unhealthy」。现在按接入点 `state=ready` 判定。

---

## 4. 文档失真清单（13 处，已判明"代码其实已修，别再当缺口"）

| # | 文档说的缺口 | 代码现状 | 结论 |
|---|---|---|---|
| 1 | 播报开关越界拦问话（C24） | `ChatFragment.java:844-847` 已不读 `VoicePlaybackStore` | 已修 |
| 2 | `stopWakeByVoice` 含 `setEnabled(false)`（C26） | 全库无该函数调用点（死代码） | 已修（建议删死代码） |
| 3 | AI 栏目用 10 分钟判据（C8） | `HomeFragment.java:3193-3197` 已用 `isCurrentSlot` | 已修（`DailyGuidanceActivity:91` 仍残留） |
| 4 | AI 卡片每次重建都请求（C9） | 同上，已有 `isCurrentSlot` 门禁 | 已修 |
| 5 | 排除表缺 `local_tongue`（C20） | 已 13 项 | 已修 |
| 6 | 每日汇总用 UTC 日界（P0-5） | `daily_report_service.py:92-111` 有 `local_day_bounds` | 已修 |
| 7 | MCP 用默认账号兜底（C19） | `xiaozhi_mcp.py:379-388,440-451` 无证据即拒答 | 已修 |
| 8 | 症状兜底不可达（C17） | `xiaozhi_mcp.py:1252` 先算 `symptom_q`；`:1454-1465` plain 分支先播症状卡 | 已修 |
| 9 | `care_mode` 从未上行（P0-7） | `application.cc:1438-1460` 真实现 | 已修 |
| 10 | 19dBm 未生效（P0-8） | `wifi_board.cc:83-93` + `wifi_station.cc:123-125` | 已修 |
| 11 | 评分按记录条数抬分（C14） | `records_service.py:1906` 固定 60/20 | 已修 |
| 12 | archive 缺 tone（C15） | `archive_service.py:272` 已补 | 已修 |
| 13 | 每日档案 location 段（C11） | 无 location 段——**符合 DAILY-001** | 取 DAILY-001 |

---

## 5. 仍然成立的真缺口（17 条 P0/P1，按端）

| ID | 级别 | 缺口 | 端 |
|---|---|---|---|
| `PARITY-001` | P0 | 三端穿戴指标详情/会话口径不一致（iOS summary 字段/时间、Harmony 睡眠 start_at/单位） | 3 端 |
| `NOTIFY-001` | P0 | 通知点击后未打开对应内容界面（回首页/空页） | Android |
| `WEAR-001` | P0 | 穿戴断连后自动同步被数据新鲜度跳过，需手动进设备页才连接 | Android |
| `WEAR-009` | P0 | iOS 穿戴自动同步：设备"已连接"时直接 return，5 分钟刷新不成立 | iOS |
| `LOC-007` | P0 | 老人离开家没有主动提醒（当天首条记录已在外面时） | 后端 |
| `ESP-008` | P0 | ESP 查询类 3–5 秒：每次唤醒都重建 WSS 通道 | ESP |
| `SLEEP-003` | P1 | 华为手表与 IZ18 深睡/浅睡/REM 分期差异，HC 分期未导入 | 后端 |
| `WEAR-010` | P1 | iOS 电量时间戳从未写入，首页恒显示"旧值 X%" | iOS |
| `ESP-010` | P1 | P4 的 33 条首音/唤醒优化只存在于 `kang-latest-ui` | ESP |
| `PAGE-002` | P1 | 鸿蒙缺「家人实时位置请求」入口（接口已就绪未调用） | Harmony |
| `PAGE-003` | P1 | 鸿蒙「沟通记录」不能分享 | Harmony |
| `PAGE-004` | P1 | 个人知识库缺上传/删除/分享 | Harmony/iOS |
| `PAGE-005` | P1 | iOS 缺「就医转介单」与「沟通记录」页 | iOS |
| `PAGE-006` | P1 | iOS 家人留言只能读不能发 | iOS |
| `PAGE-007` | P1 | 鸿蒙问询历史无删除；心电图页缺重测/分享/重新生成解读 | Harmony |
| `I18N-002` | P1 | 鸿蒙建档/权限页 26 条硬编码中文 + 18 条中文 placeholder；iOS 353 处裸中文 | Harmony/iOS |
| `BP-002` | P1 | 三端血压校准只 PUT 不 GET（F5） | 4 端 |

另：`REC-030`（IZ18 深度休眠完全不广播 BLE，属硬件层限制，已 mitigated）、`UI-011`（长辈模式收起长建议，已 accepted）不列为缺口。

---

## 6. 版本与门禁现状

### 6.1 版本（2026-12-13 17:00 核查）

| 来源 | Android | HarmonyOS | iOS |
|---|---|---|---|
| `hardware/android/app/build.gradle:28-29` | **1.5.478 / 511** | — | — |
| `zhongyi-agentic/updates/app-version.json` | **1.5.478 / 511** | **1.2.63 / 1002063** | `iosVersion` 空 |
| `hardware/harmonyos/.../AppScope/app.json5` | — | **1.2.63 / 1002063** | — |
| 根 `AGENTS.md`（本轮已改） | 1.5.478 / 511 | 1.2.63 / 1002063 | 1.0 (34) 仅 TestFlight |
| `docs/i18n-progress.md` 最后 Round | **1.5.475** ⚠️ | **1.2.62** ⚠️ | — |

> 结论：代码与线上清单一致（1.5.478 / 1.2.63）；**`i18n-progress.md` 的 Round 日志断更 3 个 Android 版本**，
> 按 J3 应补；iOS 只在 TestFlight，线上 `iosVersion` 仍为空，不得写成"iOS 已上线"。

### 6.2 门禁可跑性与依赖

| 脚本 | 校验内容 | 前置条件 | 是否被发布自动调用 |
|---|---|---|---|
| `release_gate_known_issues.py` | 登记册结构 + 190 余处源码片段断言 + 午睡归类实跑 + i18n 计数 | 仅本地仓库 + python | **是**（`publish_next.py` 强制） |
| `release_gate_voice.py` | 真机唤醒/权限/生产 TTS/ASR 回识/静音空文本 | 真机 ADB + 已登录 token | 间接（校验 `voice_gate_pass.json`：passed + 同版本 + 2h 内） |
| `voice_routing_regression.py` | 11 条注入断言 | 真机/模拟器 + 已登录 App | 被语音门禁以 `--data-only`（10 条）调用 |
| `release_gate_cross_port.py` | 四端文件存在与关键片段 | 无 | **否**（手工） |
| `release_gate_update_prompt.py` | 升级提示只弹一次且可关 | `emulator-5554` + APK | **否** |
| `release_gate_deploy_consistency.py` | 本地↔宿主↔backend/worker/xiaozhi-mcp 四处 MD5 | `DEPLOY_PASS` + SSH | **否**；缺 `DEPLOY_PASS` 现已 **`return 2`**（原为 `return 0` 假通过，`RULES-008` 已修） |

> ⚠️ 当前 `_scratch/voice_gate_pass.json` **缺失**，此刻 `publish_next.py --execute` 会被语音门禁拒绝。

---

## 7. 建议的后续动作（按性价比排序）

> 已完成（本轮）：3 项后端规则收敛 + 四套判定转调 + 6 项端侧/门禁修复 + 三容器部署 + 生产验证。
> 下面只剩仍未做的。

1. **补齐四端血压校准 GET**（`BP-002`/F5）：Android/Harmony/iOS 启动时读服务端基线，
   消除「换机后仍用旧偏移」。这是跨域硬规则里唯一还没落地的读路径。
2. **清死代码**：`WakeWordService.stopWakeByVoice()`（含 `setEnabled(false)`、无调用点）、
   `location_insight.location_alert`/`_has_leave_alert_today`、`sleep_timer.cc` 的 `lv_refr_now`。
3. **补 Round 日志**（1.5.476 / 1.5.477 / 1.5.478）与 iOS TestFlight 记录（J3）。
4. **ESP 固件**：`i2c` 补锁（`metalio-claw-4.cc:438/516/546/572`）、
   `LVAdapterDisplay::Lock` 转调 `esp_lv_adapter_lock`、统一 60KB 即时 Reboot 与 45KB×10s 的冲突（I6）、
   构建脚本补 `patch_esp_hosted_kconfig.py`。**需用户许可才能烧录。**
5. **`i18n-coverage` 仍缺 105 条**（Android 可见中文）+ Harmony/iOS 硬编码（`I18N-002`）。
6. **知识库五版块改造**（用户 2026-12-13 新规划）：现有 361k 文档中 98.8% 是跨人群基础层，
   仅约 206 条可按 category 切分 → 需新增 `audience` 维度，方案见
   `docs/kb-five-sections-plan-2026-12-13.md`。

---

## 附录 A：本次梳理的方法与覆盖率

- **会话语料**：`~/.dsh/sessions/--D-DSH-zhongyi--`（90 个会话，解压后 1.5GB 原始 JSONL）。
  只取 `user/message` 且 `source.kind == "user"` 的**真人发言**（剔除系统注入、system-reminder、子代理 prompt），
  得 **1936 条**；再按规则关键词 + 长度过滤，得 **356 条规则性表述**（按时间排序逐条读过）。
- **规则载体**：8 份 `AGENTS.md`（34KB）、`docs/*rules*` 7 篇、`docs/*master*` 2 篇、
  `docs/ISSUE_REGISTER.json`（194 条）、`docs/RULES_AUDIT_2026-12-12.md`（C1–C32）、
  `docs/full-audit-2026-12-13.md`、`docs/OPTIMIZATION_PROGRESS.md`、`docs/i18n-progress.md`（472KB）。
- **代码审计**：4 个并行只读审计（后端问询 / 穿戴与 Android / 四端与发布门禁 / ESP 与知识库），
  全部给出 `文件:行号` 级证据；本轮改动逐条 `py_compile` + 跑对应测试脚本 + 登记册门禁。
- **未做**：编译 APK/HAP、烧录 ESP、部署、发布、调用生产写接口、iOS 编译。

## 附录 B：本轮的产物

| 产物 | 路径 |
|---|---|
| 本规则总表（新增） | `docs/rules-unified-2026-12-13.md` |
| 根 `AGENTS.md`（按本表重写，去重 + 修 17 处冲突） | `AGENTS.md` |
| 问题登记册（新增 RULES-001～009） | `docs/ISSUE_REGISTER.json`、`docs/ISSUE_REGISTER.md` |
| 代码修复（9 处） | `zhongyi-agentic/backend/app/src/{service/xiaozhi_mcp,service/dialog_choice,controller/voice_controller,controller/chat_controller}.py`、`hardware/android/.../{DevicesActivity,DailyGuidanceActivity,RingSyncManager}.java`、`zhongyi-agentic/frontend/src/views/Records/components/DevicesPanel.tsx`、`_scratch/release_gate_deploy_consistency.py`、`_scratch/rebuild_xiaozhi_mcp_20261213.py` |
| 文档修正（4 处） | `docs/metalio-care-ring-ui-2026-12-04.md`、`docs/esp-device-rules-2026-12-09.md` |
| 知识库五版块方案 | `docs/kb-five-sections-plan-2026-12-13.md` |
| 语料抽取脚本（可复用） | `_scratch/rules_harvest/{extract_human,filter_human,add_register_entries,sync_register_md,smoke_prod,verify_deploy}.py|js` |
