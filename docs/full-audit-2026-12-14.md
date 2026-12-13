# 全端口规则落实审计（2026-12-14）

> 触发：用户 2026-12-13 23:02 指定、2026-12-14 03:00 执行的计划任务。
> 性质：**只读审计 + 代码级修复**。备份基线 `_backup/full-20261214-0328/`（930.7 MB）。
> 方法：3 个并行只读子代理（后端 / Android / 三端+ESP），全部以**当前代码**为准，
> 文档说"已修"一律不信，回到 `file:line`。所有数字为本次 grep/AST/实跑所得。

---

## 0. 结论先行

| 项 | 结果 |
|---|---|
| 页面清单（本次实测） | Android **81** Activity / Harmony **105** view / iOS **93** View / Web **32** 页 |
| 上轮文档认定"17 条真缺口" | **其中 5 条已过期**（代码已修）、**12 条 parity 误报**被本次证伪 |
| 本次新发现的真 bug | **11 处**（含 2 处 P0 数值错：血压二次偏移、睡眠相加再除 60） |
| 本次已修 | **10 处代码 + 1 处测试**（后端 6 / Android 4 / Harmony 1 / iOS 2） |
| 门禁 | ISSUE_REGISTRY_GATE PASS(138)、CROSS_PORT_GATE PASS(22)、问询 21/21、检查质检 15/15、KB 79/79 |
| 未修（登记待办） | Web 建档 6→4 步、Web 个人知识库整页、iOS i18n 789 处、Harmony 播报开关 |

---

## 1. 本次实测的页面基线

```
android 81  harmony views 105  ios views 93  web 32
```
（`python _scratch/audit_inventory.py` → `_scratch/_audit_inventory.json`）

---

## 2. 已修（file:line + 根因）

### 2.1 后端

| # | 问题 | 根因 | 修复 | 验证 |
|---|---|---|---|---|
| 1 | **血压二次偏移（P0 数值错）** | `voice_controller._query_health_data_raw` 内已 `adjust_pair` 加一次偏移（原 `:2783-2785`），外层 `_query_health_data` 返回前又调 `_apply_bp_calibration_text` 加第二次。偏移 +12/+6 的用户，设备 126/84 被播成 **150/96（校准后）** | 让 raw 分支**只输出设备裸值**，校准统一在外层出口做一次（唯一位置）。`voice_controller.py` 血压分支已去掉两处 `adjust_pair` | 无现成单测覆盖此路径（`test_bp_calibration_global.py` 第 4 节因缺 fastapi 无法跑）；已 `py_compile` 通过 + 逐行核对加锁位置只剩外层一次 |
| 2 | **companion 语音念出 `[[p=400]]`** | `_spoken_text()`（真正被 `/companion/stream` 逐句出口调用）里**没有** pause 剥离；带剥离的那段被误粘到 `_spoken_sleep_stages` 尾部成了**不可达死代码** | 把 `\[{1,2}\s*p\s*=\s*\d{1,5}\s*\]{1,2}` 剥离 + 重复标点收敛并入 `_spoken_text()`；删除死代码块 | 正则实测：`'你好。[[p=400]]今天血压正常。'` → `'你好。今天血压正常。'` |
| 3 | **网关落库判定是第 4 套口径** | `xiaozhi_gateway.py:1153` 用 `any(key in query_type for ("kb","knowledge","llm","health"))` 自判，从不调 `should_record_dialog()` | 新增 `_should_record_dialog()` 转调 `chat_preanswer_service.should_record_dialog()`，异常时保守返回 True（宁可多记不漏记） | 实测：`local_data→True`（应记）、`local_kb_hint→False`（不记）、`local_kb→True`、`safety_local→True` |
| 4 | **睡眠相加再 `/60`（P0 数值错）** | `devices/integration.py:376-386` 把同一天多段睡眠 `+=` 相加，再 `/60` 当小时。但库里 sleep 已按**小时**存（`device_service` 分钟→小时、`DEFAULT_UNITS["sleep"]="h"`）→ 7.2h 被报成 0.1h，且午睡与整夜被合计 | 改走 `sleep_insight.summarize()`，`night_hours` 与 `nap_hours` **分开**输出，不相加 | 实测（按 UTC 裸时间构造）：`night_hours=7.2 nap_hours=0.4 kind=both`，PASS |
| 5 | **建库去重跨日期失效** | `records_service._load_checkup_compare_rows` 用 `.where(checkup_date == ...)` 取比对行 → 同一份报告换日期永远查不到旧记录，E3「绝不以日期分组」在生产永不生效 | 取数改为「该成员最近 60 条**不限日期**」，同日期只用于排序优先。真正判定仍靠内容指纹 | `py_compile` OK；`test_checkup_quality_gate.py` 15/15 |
| 6 | **展示层去重按日期分组** | `checkup_dedupe._group_key` = `(日期, 机构, 类型)`，相似度聚类被限制在同日期内 | 改为 `(机构, 类型)` 候选池，日期降级为排序/展示（新增 `_day_text`） | `test_checkup_quality_gate.py` 15/15（含「同报告不同日期」用例） |

### 2.2 Android

| # | 问题 | 根因 | 修复 | 验证 |
|---|---|---|---|---|
| 7 | **电量话术两套** | `YuchengRingActivity.localYuchengSummary():2117-2131` 手拼五态：AGING 漏「较旧」后缀、SUSPECT 与 UNKNOWN 混成一句、充电态只在 FRESH 体现 | 改调 `WearableBattery.describe()`（与首页/档案页同源）；已连接标题补充电态 | `compileDebugJavaWithJavac` BUILD SUCCESSFUL |
| 8 | **BP-002 Android 只 PUT 无 GET** | `BpCalibrationStore` 只有 `syncToServer()`；`MainActivity.onResume` 只在 `hasCalibration()` 时 PUT → 换机/重装/他端校准后本机永远用旧偏移 | 新增 `syncFromServer(Runnable)`：GET 服务端；有非零偏移则覆盖本地（保留 history）；服务端无校准而本地有则**只补推不删本地**；兼容 `{code,data}` 包装。`onResume` 改为「先 GET」 | 编译通过；后端 GET 存在（`records_controller.py:916`） |
| 9 | **ECG 被 `!band` 挡住** | `HomeFragment.renderExtraMetrics:4327` 条件 `!band && supports("ecg")` → 手环即使能力位支持也被隐藏，违反 D9「硬件能力禁止屏蔽」 | 去掉 `!band`，只看 `supports("ecg")` | 编译通过 |
| 10 | **更多指标按「是不是手环」过滤** | `HomeFragment:4317` `if (band && !supports(type)) continue` —— 方向与「能力位优先、profile 只兜底」相反（K6 属 band 且支持 BP/HRV/体温） | 改为 `if (!supports(type)) continue` | 编译通过 |
| 11 | **toast 未过文本清洗** | `NativeUi.toast` 只过 `UiTranslator`，后端错误串里的 `null`/原始 JSON 会原样弹给用户 | 改为 `DisplayText.clean(UiTranslator.tr(...))` | 编译通过 |
| 12 | **死代码 `stopWakeByVoice()`** | 内含 `setEnabled(false)` + `stopSelf`，字面违反 B7（语音"结束"绝不关常驻唤醒）；全库 0 调用点 | 删除该方法，留注释说明合法关闭入口 | 编译通过 |

### 2.3 HarmonyOS / iOS

| # | 端 | 问题 | 根因 | 修复 |
|---|---|---|---|---|
| 13 | Harmony | **建档 gender 提交中文** | `Index.ets:12661` 按钮 `onbGender = label`（'男'/'女'/'不便说明'）直接进提交 JSON，与 Android 的 `male/female/other` 口径不一致 | 按钮显示中文、内部值存 code；`ForEach([['男','male'],...])`。与 `OnboardingActivity.java:521-529` 同源 |
| 14 | iOS | **`wearable_battery_at` 从未写入** | `VeepooWearableService.swift:256` 只写 `wearable_battery_pct`；`HomeTabView:770` 读 `wearable_battery_at` 算新鲜度 → `age=∞` → 首页**永远**显示「旧值 X%」 | 写 pct 时同时写 `Date().timeIntervalSince1970`（与 Android `atMillis` 同口径，秒级） |
| 15 | iOS | **已连接就 return，5 分钟刷新名存实亡** | `WearableAutoSync.tick():55` `guard !service.isConnected ... else { return }` → 设备保持连接期间永不重读快照 | 拆成两支：已连接 → 直接 `readSnapshot()` + upload；未连接 → 扫描重连 |

---

## 3. 剔除的误报（12 条，本次重要产出）

> `docs/parity-per-page-2026-12-12.md` 的 38 条"真缺口"里，以下条目**已被代码补齐**，
> 或属平台机制/措辞差异，不应继续当缺口统计。逐条给了反证。

| parity 条目 / §5 ID | 文档说 | 代码事实 | 判定 |
|---|---|---|---|
| PAGE-002 鸿蒙家人实时位置 | 接口未调用 | `Api.ets:2515/2532` + `Index.ets:20531 liveLocationView`，`:20753` 页头入口，`:21394` 菜单路由，`:20645-20699` 发起+轮询 | 误报（已修） |
| PAGE-006 iOS 家人留言只能读 | 有 UI 无提交 | `FamilyCareView.swift:69-78` 输入框 + 发送；`:230-257` POST `/api/v1/care/messages` | 误报（已修） |
| PAGE-008 iOS 更多指标缺 11 项 | 与 Android 不对齐 | `ExtraMetricCatalog.swift:17-21` = 11 项，与 Android `HomeFragment:4432-4447` **逐字同序** | 误报（已修） |
| PAGE-001 iOS 三处死页 | 全仓 0 引用 | `EcgMeasureView→DevicesView:115`、`MyCareView→ServiceHubView:11`、`ConstitutionTestView→HomeTabView:552` | 误报（已修） |
| Harmony 问询历史无删除 | 缺删除 | `Index.ets:5809/5829/11285`（二次确认 + deleteConversation）；且 **Android `VoiceHistoryActivity:67` 本身也只有 GET** | 误报 |
| Harmony 缺数据导出/删除 | 缺 | `Index.ets:18261-18600` 有「导出已脱敏数据」「删除我的数据」 | 误报 |
| Harmony 缺套餐额度 | 缺 | `Index.ets:19366` 含 TOKEN 余额/累计购买/年度额度 | 误报（措辞不同） |
| Harmony 缺血压校准卡 | 缺 | `Index.ets:23104+` `applyBpCalibration:23242` / `clearBpCalibration:23246` | 误报（措辞不同） |
| Harmony 缺目标保存 | 缺 | `Index.ets:13395` 含添加/保存进度/刷新/周报 | 误报（措辞不同） |
| Harmony 缺离线语音包 | 缺 | `Index.ets:20826` 含离线包/下载/离线优先开关 | 误报（位置不同） |
| Harmony 缺权限页 | 无页 | `Index.ets:12225 permissionSetupView()` | 误报（平台权限模型不同） |
| Harmony 缺安装提示 | 缺 | `Index.ets:21528 installHelpView` 是安装说明页（Harmony 无「安装未知来源」授权） | 误报（平台差异） |
| D3 AI 用 10 分钟判据 | `DailyGuidanceActivity:91` 仍残留 | `DailyGuidanceActivity:95-97` 已用 `isCurrentSlot`；`AiSnapshotStore.MAX_AGE_MS` **0 调用点** | 误报（RULES-005 属实） |
| D14 解绑不清密码 | `DevicesActivity:888-940` | `DevicesActivity:950-957` 已在 `cleared` 分支 `DevicePwdStore.clear` + `DevicePwdReminder.cancel` | 误报（RULES-004 属实） |
| WEAR-001 断连被新鲜度挡 | P0 未闭环 | `RingAutoSync:297-300` 新鲜度条件含 `connected`，断连必进重连分支 | 误报（已修） |
| NOTIFY-001 通知点击不落页 | P0 未闭环 | `NotificationRouter:75-126` + `MainActivity:122-140`，11 个 Builder 中 10 个带 `setContentIntent` | 误报（Android 已修） |
| BP-002「三端只 PUT」 | 全缺 GET | **Web 早已有 GET**（`records.ts:687 getBpCalibration`、`DevicesPanel:247`）；后端 GET 也存在。真正缺的只有 Android/Harmony/iOS | 部分成立（范围要收窄） |

---

## 4. 仍然成立、本轮**未修**的真缺口（按优先级）

| ID | 级别 | 缺口 | 端 | 实证 | 建议 |
|---|---|---|---|---|---|
| PAGE-003 | P1 | 沟通记录不能分享 | Harmony | `Index.ets:16124-16160` 只有列表，无 `systemShare`（该文件已 import 但本页未用）；Android `CommunicationRecordsActivity:90-108` 有 | 照同文件 `:3636` 邀请分享写法加 15 行 |
| PAGE-004 | P1 | 个人知识库缺上传/删除/分享 | Harmony、iOS；**Web 整页不存在** | Harmony `Index.ets:16049-16192` 仅问答/加笔记；iOS `PrivateKbView.swift` 全文 148 行 grep `upload/delete/ShareLink` = **0**，且 `:87` 文案自认「可在 Android 端上传」；Web `frontend/src` 无用户私库页（仅 admin 三页） | 后端接口齐全（`private_knowledge_controller.py:20`），三端各补 UI |
| WEAR-009 | P0 | （已修，见 2.3-15） | iOS | — | — |
| PAGE-007 | P1 | 心电图页不能分享报告 | Harmony | `Index.ets:22984-23063` 无截图/分享；Android `EcgMeasureActivity:467/557-573` 有 | `componentSnapshot` + `systemShare` |
| G6 | P0 | 建档 **Web 6 步**（应 4 步） | Web | `OnboardingPage.tsx:82-89` = basic/health/cases/checkups/**device**/**review**；Android/Harmony/iOS 均 4 步 | 把 device/review 降为可跳过附录 |
| G6 | P1 | iOS 建档「选择文件」是占位 | iOS | `OnboardingView.swift:222-226` 只弹「请先在 Android 或鸿蒙端上传」；Harmony 已真实现（`Index.ets:2292-2333` 含 20MB + `'exam'`） | 接 `fileImporter` → `POST /documents` |
| I18N-002 | P1 | 鸿蒙硬编码中文 **35 条 + 18 placeholder**（文档写 26，漏算权限页 8 条） | Harmony | 建档区 `Text('中文')` 18 + `Button` 6 + `accessibilityText` 3 = 27；权限页 8 | 抽 `$r('app.string.*')` |
| I18N-002 | P1 | iOS 裸露中文 **≥789 处字面量 / 1773 条去重**（文档写 353，只算了 `Text("中文")` 一类） | iOS | `Text` 356 + `Button` 43 + `navigationTitle` 64 + 属性字面量 326；`Localizable.xcstrings` 已有 1976×10 语言 → 翻译了没用 | 迁移到 `String(localized:)` |
| — | P2 | **Harmony 整端缺「语音播报」开关** | Harmony | `Index.ets` grep `播报/ttsEnabled/voiceOn` = **0**；Android `ProfileFragment` 有 | P0 规则要求所有语音页右上角 |
| A10 | P2 | 时间兜底仍是 4 份重复实现 | 后端 | `voice_controller:107` / `chat_controller:19` / `xiaozhi_gateway:58` 三段去注释后 **sha1 相同** `9cac1c88385e`，加 `xiaozhi_mcp:1025` 内联 | 在 `care_time_context` 加 `sanitize_outgoing()`，4 处改 import |
| C4 | P2 | 网关记录失败话术仍谎报 | 后端 | `voice_record_service.py:97-98` 失败说「这条刚才好像记过了」 | 拆 `RECORD_FAILED_TEXT` 常量，与 `xiaozhi_mcp:989` 同源 |
| LOC-007 | P0 | 当天首条已在外面 → 只报「仍在外面」 | 后端 | `location_controller.py:411` 的 `prev_distance` 未按自然日过滤；实测 `prev` 在外面时返回 `moving/info` 而非 `left_home/high` | `location_insight.py:233-236` 已有分支，补「prev 为 None 或非今日」条件 |
| SLEEP-003 | P1 | 华为 HC 分期未入库 | 后端 | `devices/health_connect.py:24-41` 把 `SleepStage` 直接映射成 `sleep` 总时长，分期丢弃 | 需新增分期表 |
| H1 | P2 | parity 测试「公共知识库」子串假通过 | 测试 | `test_esp_app_parity.py:113` needle `"knowledge_service"` 实际命中 `private_knowledge_service` 导入行；`_live_daily_context` 里公共 KB 已被注释 | 换 needle 为 `kb_v2`/`public_kb` |

---

## 5. 文档失真清单（本轮发现，需改文档而非改代码）

| # | 文档说法 | 代码实际 |
|---|---|---|
| 1 | `AGENTS.md` / rules-unified F3「`calibrate_bp=True` 17 处 / 15 文件」 | AST 实测 **18 处 / 16 文件**（多出 `profile_qa:297` 等） |
| 2 | §1.7 G2「约 20 处裸 optString」 | 实测 **28 处**（21 `setText` + 7 `append`），另 8 行 TTS 朗读文本未清洗 |
| 3 | §1.4 D10「`deriveDeviceModel()` 返回空串」 | 实际 `return value;`（返回原始显示名）。空串只在 `veepooProfileId()`。**两者都能防张冠李戴，但文档写错了实现** |
| 4 | `analysis_scope._ANALYSIS_MARKERS` | 是**死元组**（无人引用），里面仍含「怎么样/如何/舌象/体质」，是 H2 的反例 |
| 5 | §1.8 H1「当前 24 项零缺失」 | MATRIX 确实 24 项，但「公共知识库」一项是子串误命中 |

---

## 6. 实测跑过的门禁与回归

```
python _scratch/release_gate_known_issues.py      → ISSUE_REGISTRY_GATE PASS (138 checks)
python _scratch/release_gate_cross_port.py        → CROSS_PORT_GATE PASS (22 checks)
python scripts/i18n_coverage.py                   → 可见中文 1694 / 已覆盖 1504 / 缺 190 / layout 硬编码 0
python _scratch/backend_fix/test_consultation_quality.py → Ran 21 tests OK
python zhongyi-agentic/backend/tests/test_kb_audience.py   → 79 passed, 0 failed
python zhongyi-agentic/backend/tests/test_checkup_quality_gate.py → Ran 15 tests OK
python zhongyi-agentic/backend/tests/test_esp_app_parity.py → 51 passed, 0 failed
gradle compileDebugJavaWithJavac                  → BUILD SUCCESSFUL
```

未跑（如实记录）：
- `test_bp_calibration_global.py` 第 4 节：缺 `fastapi` 依赖，`ModuleNotFoundError`（前 3 节 PASS）。
- `release_gate_voice.py` / `voice_routing_regression.py`：需真机 + 有效登录态。
- iOS 编译：Windows 无 Xcode，只能语法级检查。
- Harmony 编译：本轮改了 `Index.ets`，构建在后续步骤单独验证。

---

## 7. 本次区分：实测 / 只读推断 / 没查

| 类别 | 内容 |
|---|---|
| **实测跑过** | 全部门禁脚本、KB 评测（生产索引热态 P50=8.7ms）、睡眠口径、落库判定、正则剥离、Android 编译 |
| **只读代码推断** | 上述 11 条修复的「根因」判定（未在真机/生产逐条复现用户场景）；误报剔除依赖 grep + 文件阅读 |
| **完全没查** | ESP 固件行为（只看了源码，未烧录、未抓串口）；iOS 运行时；Web 端到端；生产用户真实数据 |
