# 全量复核与修复（2026-12-13）

> 触发：用户 2026-12-12 22:40 指定的计划任务（03:00 执行，仅一次），"全面复核 + 三端发布"。
> 性质：静态审计 + 本地可跑门禁 + 三端构建 + Android/HarmonyOS 线上发布 + iOS CI。
> 边界：ESP 固件只做代码级修复，**未烧录**（USB 调试期，未经用户许可不写 flash）。

---

## 0. 结论先行

| 结论 | 说明 |
|---|---|
| 审计覆盖 | Android 80 Activity / Harmony 99 view / iOS 74 View / Web 32 页；后端 551 个 .py |
| 规则条目 | AGENTS.md 全量 + `docs/RULES_AUDIT_2026-12-12.md` 的 C1–C32、§4.1 P0-1..P0-8、§4.5、§4.6 逐条复核 |
| **前人文档失真** | **13 处**已修但文档仍写成缺口（详见 §2），误导性最高的是「播报开关越界」「时间兜底只有一条链」 |
| **本轮真缺口** | P0 × 6、P1 × 12、P2 × 4（详见 §3） |
| 本轮已修 | **9 项**（后端 4 / Harmony 3 / iOS 3 / Web 1 / ESP 1，含跨端） |
| 门禁 | ISSUE_REGISTRY_GATE PASS(138)、CROSS_PORT_GATE PASS(22)、VOICE_GATE PASS(1.5.475)、VOICE_ROUTING 11/11 |
| 发布 | Android **1.5.475/508** ✅ 线上；HarmonyOS **1.2.62/1002062** ✅ 线上；iOS **1.0(33)** CI 编译通过、TestFlight 上传由 `ios-release` 工作流执行 |

---

## 1. 审计方法与判定口径

1. **规则归一**：同一主题在多处出现时，按"用户最近一次明确指令 > ISSUE_REGISTER 已登记 > 领域 master 文档 > AGENTS.md > 旧事件文档"取最新最全。
2. **代码为准**：文档写"已修复"一律不采信，回到源码核对 `file:line`。
3. **区分差异类型**（避免把平台差异当缺口）：
   - **功能性动作缺失**（真缺口）：用户能做的操作在另一端没有；
   - **运行时提示差异**：措辞不同，不算缺口；
   - **平台机制差异**：如 Android 自启动/电池优化在 HarmonyOS 无对应机制，不适用。
4. **页面级比对**采用"Action 级"而非"文案级"：只看按钮/入口/提交字段，不看字面中文。

---

## 2. 前人文档已失真（代码其实已修，不要再当缺口）

| # | 文档说的缺口 | 代码现状 | 结论 |
|---|---|---|---|
| 1 | C24 播报开关越界拦问话 | `ChatFragment.java:836-847` `speakIfAllowed` 已不读 `VoicePlaybackStore`，只做空判断 | 已修 |
| 2 | C26 `stopWakeByVoice` 含 `setEnabled(false)` | `WakeWordService.java` 全库已无该函数；`:151-179` 改为清 `user_stopped` + `ensureStarted` | 已修 |
| 3 | C8 AI 栏目用 10 分钟判据 | `HomeFragment.java:3193-3197` 已用 `AiSlotCache.isCurrentSlot`；全库无 `MAX_AGE_MS` | 已修 |
| 4 | C9 AI 卡片每次重建都请求 | 同上，`insertCareGuidelinesCard` 有 `isCurrentSlot` 门禁 | 已修 |
| 5 | C20 排除表缺 `local_tongue` | `chat_preanswer_service.py:80-101` 已含 `local_tongue`/`local_first_check`/`local_identity` 等 13 项 | 已修 |
| 6 | P0-5 每日汇总用 UTC 日界 | `daily_report_service.py:92-111` 有 `local_day_bounds`（Asia/Shanghai→UTC 半开区间） | 已修 |
| 7 | C19 MCP 用默认账号兜底 | `xiaozhi_mcp.py:334-341,371-431` 仅显式 env 生效，无证据即拒答 | 已修 |
| 8 | C17 症状兜底不可达 | `xiaozhi_mcp.py:1155-1160` 先算 `symptom_q`；`:1335-1348` 非分析分支先给症状卡 | 已修 |
| 9 | P0-7 `care_mode` 从未上行 | `application.cc:1438-1460` 有真实实现；`protocols/protocol.cc:81-86` 帧格式正确；网关 `:1466-1478` 收 | 已修 |
| 10 | P0-8 19dBm 未生效 | `wifi_board.cc:83-93` + `wifi_station.cc:123-125` 已写 NVS 并 set | 已修 |
| 11 | C14 评分按记录条数抬分 | `records_service.py:1906` 固定 60/20；`score_guard.py:392-401` 兜底 | 已修 |
| 12 | C15 archive 缺 tone | `archive_service.py:272` 已补 | 已修 |
| 13 | C11 每日档案 location 段 | `build_daily_archive` 无 location 段，`format_location_lines` 无调用点——**符合 DAILY-001（已移出）** | 取 DAILY-001 |

> `docs/parity-per-page-2026-12-12.md` 的 38 条"真实缺口"中，**至少 9 条是误报**（隐私导出/删除、设备解绑并清除、GAD-7/PHQ-9、权限页、首检页等，Harmony/iOS 均有实现）。该文档需按 §4 的矩阵重写。

---

## 3. 本轮仍成立的真缺口（按端）

### 3.1 P0（已在本轮修复）

| ID | 缺口 | 端 | 证据 | 修复 |
|---|---|---|---|---|
| BP-002 | 血压校准只有 Android 上传服务端；Harmony/iOS 只写本地、Web 无入口 → 同一句"我的血压是多少"各端答案不同 | 4 端 | `BpCalibration.ets:52-73`（原）、`BpCalibration.swift:22-29`（原）、Web 全库 0 命中 | 见 §5.1 |
| WEAR-006a | Harmony 把 0–4 格当百分比显示（`level` 未判 `hasPercentage`） | Harmony | `RingSdk.ets:277-284`（原） | 见 §5.2 |
| WEAR-006b | Harmony 上报**完全不带 battery**，服务端 `device_meta.battery_*` 永不更新 → 五态恒 `unknown` | Harmony | `RingSync.ets:359-365`（原） | 见 §5.2 |
| WEAR-006c | Harmony 无 `bound_at`，首次绑定当天把设备**全天累计**当增量上报（含绑定前） | Harmony | `RingSync.ets:411-412`（原） | 见 §5.2 |
| ESP-028 | 内部占位/工具名（`% kangyang_qa`）被合成语音播给用户 | 后端 | `xiaozhi_gateway.py:1223-1246`（原无过滤） | 见 §5.3 |
| ESP-035 | 唤醒近似词只认 4 个（小安/嗨小安/喂小安/钛灵），小爱/晓安/小按/肖安 喊不醒 | 后端 | `xiaozhi_gateway.py:593/606/952`（原） | 见 §5.3 |

### 3.2 P1（本轮修复 3 项，其余登记待办）

**已修**

| ID | 缺口 | 修复 |
|---|---|---|
| ESP-036 | 时间建议兜底只覆盖 4/6 出口（`/turn`、`/turn/stream`、`/companion/stream`、`xiaozhi_mcp` 缺） | 见 §5.4 |
| ESP-037 | 官方 OTA 首败即切网关，3/6/12 快重试与 NVS 兜底从未执行 | 见 §5.5 |
| PAGE-001 | iOS `EcgMeasureView`/`MyCareView`/`ConstitutionTestView` 写好但全仓 0 引用（死页） | 见 §5.6 |

**登记待办（未在本轮改）**

| ID | 缺口 | 端 | 严重度理由 |
|---|---|---|---|
| WEAR-009 | iOS `WearableAutoSync` 在"已连接"时直接 return，5 分钟刷新不成立 | iOS | 与 P0-1 穿戴刷新口径冲突 |
| WEAR-010 | iOS `wearable_battery_at` 从未写入 → 首页恒显示"旧值" | iOS | 用户可见误导 |
| PAGE-002 | Harmony 家人实时位置请求缺入口（`Api.ets:2414` 已就绪未调用） | Harmony | 有接口无入口 |
| PAGE-003 | Harmony 沟通记录不能分享 | Harmony | 对齐 Android 分享 |
| PAGE-004 | Harmony/iOS 私库缺上传/删除/分享 | 2 端 | iOS 文案还写"去 Android 上传" |
| PAGE-005 | iOS 缺就医转介单、沟通记录页 | iOS | Android/Harmony 都有 |
| PAGE-006 | iOS 家人留言只能读不能发 | iOS | 有 UI 无提交 |
| PAGE-007 | Harmony voiceHistory 无删除；ecgView 缺重测/分享/重新生成 | Harmony | 动作缺失 |
| PAGE-008 | iOS 首页"更多指标"缺 11 项（MET/血糖/EDA/体脂…） | iOS | 与 Android 11 项不对齐 |
| I18N-002 | Harmony 建档/权限页 26 条 `Text('中文')` + 18 条中文 placeholder；iOS 353 处裸中文 | 2 端 | 切 English 后 P0 页 CJK ≠ 0 |
| TEXT-001 | Android 20 处裸 `optString` 直接 `setText`（未过 `DisplayText.clean`） | Android | 可能展示 null/JSON |

### 3.3 P2

| 项 | 说明 |
|---|---|
| ESP `application.cc:795` DNS 预检探的是网关域名而非当前 OTA 域名 | 预检通过≠官方域名可解析 |
| ESP `application.cc:83` 注释"2s 切片 / 0.8s 尾音"与 `CHUNK_BYTES`(2.5s)/`WAKE_WINDOW_OVERLAP_BYTES`(1.2s) 不一致 | 纯注释误导 |
| Web `DevicesPanel` 撤销后不重新拉取，只改本地 status | 小瑕疵 |
| `docs/android-ui-baseline.md` 只抓到 1/12 页 | 基准文件无效，需重抓 |

### 3.4 不适用（平台差异，不是缺口）

- Android 自启动/电池优化引导、`InstallPromptActivity` 升级安装、`BaseActivity` 权限基类：HarmonyOS/iOS 无对应机制。
- iOS 无"康养师运营工作台"：`AboutView.swift:40` 明写"运营功能不在本 App"，属产品口径（若要与 Android 一致需产品决策）。
- 玉成 YC 戒指：iOS/Harmony 均未集成 YC SDK，`DeviceFactoryReset.swift:18` 已声明，属硬件侧排期。

---

## 4. 页面矩阵（Action 级，节选）

| Android | Harmony | iOS | 状态 |
|---|---|---|---|
| OnboardingActivity（4 步） | onboardingView（4 步） | OnboardingView（4 步） | ✅ 一致（本轮修 iOS 性别默认值） |
| DevicesActivity（解绑/清除/密码） | devicesView | DevicesView | ✅ 一致 |
| MetricDetailActivity（血压校准） | metricDetailView | MetricDetailView | ✅ 一致（本轮起三端都上传服务端） |
| EcgMeasureActivity | ecgView | EcgMeasureView | 部分（iOS 本轮补入口；Harmony 缺重测/分享） |
| MyCareActivity | careOnly 模式 | MyCareView | 部分（iOS 本轮补入口） |
| ConstitutionTestActivity | constitutionTestView | ConstitutionTestView | 部分（iOS 本轮补入口） |
| CommunicationRecordsActivity | 只读列表 | **无** | ❌ 缺口 |
| ReferralActivity（就医转介单） | referralPackView | **无** | ❌ 缺口 |
| PrivateKbActivity（上传/删除/分享） | 仅提问+笔记 | 只读 | ❌ 缺口 |
| LiveLocationActivity（实时查询） | **无入口**（接口就绪） | LiveLocationView | ❌ 缺口 |
| FamilyCareActivity（留言发送） | ✅ | 只读 | ❌ 缺口 |
| 更多指标（11 项） | ✅ | 10 项 | ❌ 缺口 |
| 儿童模式 | ✅ | **无** | ❌ 缺口 |

---

## 5. 修复明细（file:line）

### 5.1 BP-002 血压校准四端统一

- **Harmony**：`services/BpCalibration.ets` 新增 `syncToServer(data, port)` / `syncIfCalibrated(context, port)`；`save()`/`clear()` 后 PUT 服务端（clear 传 0/0）。
  `services/Api.ets` 新增 `ApiBpCalibrationPort` 接口 + `putBpCalibration()` + `setMemberId()`；
  `pages/Index.ets` 新增 `syncCalibrationMember()`，在 `loadProfile()`、保存/清除前绑定当前成员，首页加载时对"已校准但上次没传上去"补同步。
- **iOS**：`Features/Metric/BpCalibration.swift` 新增 `syncToServer(memberId:token:language:data:)`；
  `Features/Metric/MetricDetailView.swift` 在保存/清除/打开血压页三处调用。
- **Web**：`api/types/records.types.ts` 新增 `BpCalibrationState/BpCalibrationPatch`；
  `api/modules/records.ts` 新增 `recordsApi.getBpCalibration/saveBpCalibration`；
  `views/Records/components/DevicesPanel.tsx` 新增「血压个人校准」卡片（参考收缩/舒张 + 保存/清除 + 偏移展示）。
- **三端都不做本地二次叠加**：服务端分析链路已校准，客户端只展示服务端口径（避免 BP-001 的"二次偏移"）。

### 5.2 WEAR-006 鸿蒙电量三处

- `services/RingSdk.ets`：新增 `RingBattery` 接口与 `batteryInfo()`，**`hasPercentage=false` 时 `percent=-1`、只给 `levelGrade`**；`batteryLevel()` 降级为"仅百分比模式返回值"，防止旧调用点误用档位。
- `services/RingSync.ets`：新增 `boundAtMs` 持久化与 `dateKeyOf()`；首次绑定写入 `bound_at` 并把当时累计写成基线（首轮只报绑定后增量，对齐 `RingReader.java:964`）；新增 `readBatterySafely()`，`buildUploadPayload` 带上 `battery{percent,percent_mode,level,charging,at}`。
- `services/Api.ets`：`RingIngestPayload` 增 `battery?: RingBatteryUpload`。
- `pages/Index.ets`：新增 `ringBatteryInfo` 状态；`ringStatus`/`hpBatteryLabel()`/`hpWearableStatus()`/`hpWearableStatusColor()` 在无百分比时显示「N/4 格」并按档位判低电，**不再出现"N%"**。

### 5.3 ESP-028 + ESP-035 出口过滤与唤醒词表

- `service/xiaozhi_gateway.py`：
  - 新增 `_INTERNAL_PLACEHOLDER_PATTERNS`（`% kangyang_qa`、`%s`、`%(name)s`、`${}`、`{{}}`、`{tool}`、`tool_call`、纯工具名）+ `is_internal_placeholder()` + `strip_internal_placeholders()`（**只删占位片段，删完只剩标点才丢整句**，内容完整优先）；
  - `speak_text()` 合成音频前调用，命中打 `[xiaozhi] tts drop internal placeholder`；
  - 新增 `WAKE_ALIASES`（14 个词，含 小按/小爱/小艾/晓安/肖安/小暗）+ `is_wake_alias_text()` + `wake_only_alias()`，`_is_wake_event`/闸门 ASR/`wake_only` **三处复用同一常量**（旧实现三处各写 4 个词，历史上每次只补一处）。
- `service/xiaozhi_mcp.py`：新增 `_sanitize_mcp_outgoing()`，在 `tools/call` 返回前做占位剔除 + 时间兜底；整段都是占位时回一句真实兜底，而不是让设备无声。

### 5.4 ESP-036 时间建议兜底补齐 5 条链路

- `controller/voice_controller.py`：`_sanitize_time_text` 调用点 0 → 4（`/companion/stream` done.reply、`/turn/stream` 逐句、本地直答分支、`/voice/turn` reply）。
- `service/xiaozhi_mcp.py`：MCP 出口统一兜底（ESP 唯一出口）。

### 5.5 ESP-037 官方 OTA 主线

- `_scratch/MetalioClaw4/main/application.cc` `CheckNewVersion()`：改为"失败累计 → <3 次仍打官方 → 满 3 次优先 NVS 缓存开机 → 无缓存且仍是官方域名才**显式降级一次** → 已在网关且无缓存则 30s 慢重试"。**未烧录**。

### 5.6 PAGE-001 iOS 三处死页补入口

- `Features/Devices/DevicesView.swift`：加「心电图测量」→ `EcgMeasureView()`。
- `Features/Main/HomeTabView.swift`：加「测体质」→ `ConstitutionTestView()`。
- `Features/Hub/ServiceHubView.swift`：加「我的康养」→ `MyCareView(tab:onVoice:)`（该页需要 `@Binding tab`，故在 Hub 内提供 `@State tab`）。
- 顺带修 `Features/Onboarding/OnboardingView.swift`：性别默认值 `"female"` → `""`，且未选时不提交 `gender` 字段（规范里性别**非必填**，与 Android 空则不发、Harmony 默认空串一致）。

---

## 6. 门禁与回归

```text
python _scratch/release_gate_known_issues.py   -> ISSUE_REGISTRY_GATE PASS (138 checks)
python _scratch/release_gate_cross_port.py     -> CROSS_PORT_GATE PASS (22 checks)
python scripts/i18n_coverage.py                -> 1623 条，覆盖 1518，缺 105，layout 硬编码 0
python zhongyi-agentic/backend/tests/test_gateway_tts_guard.py      -> 10 tests OK（本轮新增）
python zhongyi-agentic/backend/tests/test_rules_audit_fixes.py      -> 17 tests OK
python zhongyi-agentic/backend/tests/test_esp_app_parity.py         -> 51 passed, 0 failed
python zhongyi-agentic/backend/tests/test_analysis_scope_data_objects.py -> 29 passed
python zhongyi-agentic/backend/tests/test_branding.py               -> 5420 文件 0 违规
GATE_SERIAL=emulator-5554 python _scratch/release_gate_voice.py     -> VOICE_GATE PASS (1.5.475)
                                                                    -> VOICE_ROUTING PASS 11/11
```

构建：

```text
Android  assembleDebug -> BUILD SUCCESSFUL，aapt: versionCode=508 versionName=1.5.475
Harmony  hvigorw --mode module -p buildMode=release assembleHap -> BUILD SUCCESSFUL
iOS      GitHub Actions run（macos-latest）-> ** BUILD SUCCEEDED **（ci-logs 分支取证）
```

---

## 7. 发布结果

| 端 | 版本 | 状态 | 证据 |
|---|---|---|---|
| Android | 1.5.475 / 508 | ✅ 已上线 | 线上清单 `versionName=1.5.475`、`sha256=F2F4A927…4B6F`、`/downloads/lingdong-kangyang-1.5.475.apk` |
| HarmonyOS | 1.2.62 / 1002062 | ✅ 已上线 | 线上清单 `harmonyVersion=1.2.62`、`harmonySha256=D2EB69E7…6BA8` |
| iOS | 1.0 (33) | ⏳ CI 编译通过，TestFlight 上传由 `ios-release` 工作流执行 | `ios-v1.0.51` / `ios-v1.0.52` 标签已推送；App Store 正式版仍受旧 submission `a01f9691` 阻塞 |

---

## 8. 剩余风险

1. **ESP 固件未烧录**：`application.cc` 的 OTA 与垫句修复只到代码级，真机需重新烧录并抓 COM4 日志（`wake → stt final → tts sentence_start → 首个二进制音频帧 → tts stop`）才算验收。
2. **iOS 未真机验证**：Windows 无 Xcode，仅 CI 编译证据；TestFlight 安装与交互需真机。
3. **本地无 Docker/后端重依赖**：848 个后端单测中 110 个因缺 sqlmodel/celery/langchain 无法导入，未纳入本轮结论。
4. **i18n 仍缺 105 条**（Android 可见中文），Harmony/iOS 硬编码中文未清（I18N-002 已登记）。
5. **iOS App Store 上架**：旧 reviewSubmission `a01f9691` 占用，API 侧 DELETE/PATCH 均 403/409，只能账号持有人在网页 Resolution Center 处理。

---

## 9. 部署补正（2026-12-13 08:0x，用户追问「落地了吗」后核查发现）

### 发现的问题

首次报告把「代码已写入本地文件」当成「已上线」，这是**不成立的**：

- 后端 3 个文件（xiaozhi_gateway.py、xiaozhi_mcp.py、oice_controller.py）只改了本地源码，
  **生产 zhongyi-backend 容器里仍是旧代码**（grep WAKE_ALIASES 返回 0）；
- zhongyi-xiaozhi-mcp 是**独立容器、不在 compose**，docker compose build backend 不会更新它，
  而 ESP 语音链路**全走它**——即使 backend 重建，ESP 上仍是旧逻辑；
- 该容器长期 unhealthy：健康检查探 http://localhost:8000/health，但它是不监听端口的独立进程。

### 补做

1. python _scratch/deploy_backend_fix.py --files service/xiaozhi_gateway.py service/xiaozhi_mcp.py
   controller/voice_controller.py --services backend → 重建 backend，3 个文件 sha256 与本地一致；
   备份 /opt/zhongyi-agentic/backend/_backup_20261213-080146。
2. _scratch/rebuild_xiaozhi_mcp_20261213.py：用同一份新镜像重建 MCP 容器（保留 env/挂载/网络/重启策略），
   先 rename 旧容器作备份、校验新容器代码后才删除备份，失败可回滚。
3. _scratch/fix_mcp_healthcheck_20261213.py：健康检查改为读
   /app/data/xiaozhi_mcp_status.json，**至少一个接入点 state=ready 才算健康**（比判进程存活更有意义）。

### 复核结果（生产）

| 检查项 | 结果 |
|---|---|
| zhongyi-backend | 
unning healthy |
| zhongyi-xiaozhi-mcp | 
unning healthy（FailingStreak 0） |
| MCP 接入点 | 2779051 ready / 2813568 ready（host pi.xiaozhi.me） |
| backend 内 WAKE_ALIASES / strip_internal_placeholders | 3 / 2 |
| MCP 内 WAKE_ALIASES / _sanitize_mcp_outgoing / _sanitize_time_text( | 3 / 2 / 5 |
| 线上冒烟 | plans 200、kb_health 200、manifest 200、records/families 401（需登录，正常） |

> **教训**：本项目后端有 4 个镜像（backend / worker / beat / xiaozhi-mcp），其中 xiaozhi-mcp 不在 compose。
> 任何 service/*.py 改动，验收必须包含「每个相关容器内 grep 新符号」，不能只看本地文件与 CI。
