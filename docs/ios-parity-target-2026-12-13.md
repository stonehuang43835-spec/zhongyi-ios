# iOS ≡ Android 逐页一致性 · 目标与元素清单（2026-12-13 起）

> 用户指令：「转为目标任务完成，必须确保完全一致性，任何细节都不要遗漏」
> 标准：**功能与内容 100% 一致，布局按平台惯例**。
> ⚠️ Windows 无 Xcode：所有「已实现」只代表静态实现 + 静态校验通过，
> **编译/真机结论只能来自 CI（macos-latest）**，不得写成「已编译」。

---

## 一、元素级基线（可复现）

```powershell
python -X utf8 _scratch\audit_ios_elements.py     # 元素级：文案/按钮/输入/分区/接口
python -X utf8 _scratch\audit_ios_gap.py           # 页面存在性
python -X utf8 _scratch\audit_ios_pages.py         # 逐页矩阵
python -X utf8 _scratch\audit_ios_parity_v2.py     # 文案覆盖率
```

**起点实测（2026-12-13 晚）**：

| 指标 | 数值 |
|---|---|
| 参与比对页面 | 82 |
| Android 文案元素总数 | 3736 |
| iOS 缺失元素 | **2869（76.8%）** |
| 整体覆盖率 | **23.2%** |
| 零缺失页面 | **0 / 82** |
| 完全没有对应实现的页面 | **11** |

---

## 二、页面清单与状态

### A. 本轮已完成（7）

| 页面 | iOS 文件 | 状态 |
|---|---|---|
| `MedicationRecordActivity` | `Features/Medication/MedicationRecordView.swift` | ✅ 实现 + 静态校验 |
| `ConsultationChatActivity` | `Features/Coaches/ConsultationChatView.swift` | ✅ 实现 + 静态校验 |
| `ExtraMetricDetailActivity` | `Features/Metric/ExtraMetricDetailView.swift` + `ExtraMetricCatalog.swift` | ✅ 实现 + 静态校验 |
| **`YuchengRingActivity`**（2946 行） | `Features/Devices/WearableNativeView.swift` + `WearablePageModel.swift` | ✅ **六区块 + 状态机全部补齐** |
| **`VoiceActivity`**（386 行） | `Features/Voice/VoiceFullView.swift` | ✅ 麦克风脉冲/快捷建议/流式回答/播报/结束语/120 |
| **`OtherServicesActivity`** | `Features/Hub/OtherServicesView.swift` | ✅ 4 分区 14 入口 |
| **`FamilyCareActivity`** | `Features/Family/FamilyCareView.swift` | ✅ 留言 + 45 天节日 |
| **`BackgroundSettingsActivity`** | `Features/Settings/BackgroundSettingsView.swift` | ✅ 按 iOS 惯例重写（无自启动机制，如实说明） |

附带新增基础件：`Core/ChildModeStore.swift`（儿童模式开关）。

### B. iOS 完全无对应实现（1）

| 页面 | Android 行数 | 处理决策 |
|---|---|---|
| `BaseActivity` | 204 | **基类非页面**，其能力由各页直接继承实现，不做页面级对齐 |

### C. 当前进度（2026-12-13 夜 · 第二轮完成）

| 指标 | 起点 | 现在 |
|---|---|---|
| 完全无实现的页面 | 14 | **1**（仅 BaseActivity 基类） |
| 康养师专业端 | **完全没有** | **已补齐 6 页**（登录/工作台/咨询/工单/资料/会话） |
| 元素级文案覆盖率 | 23.2% | **28.1%** |
| 功能动作级缺口 | 233 | **221** |
| L10n key 数 | 154 | **659**（全部 10 语言齐全） |
| 静态门禁通过项 | — | syntax 25 + parity 44 + viewmodel 23 + capability 54 = **146** |
| **已编译 / 已真机验证** | — | **0（Windows 无 Xcode）** |

### D. 19 个已实现页面

**第一批 13 页**：`MedicationRecord` / `ConsultationChat` / `ExtraMetricDetail` /
`YuchengRing`(2946 行) / `Voice` / `OtherServices` / `FamilyCare` / `BackgroundSettings` /
`UserEscalation` / `ElderLocationHome` / `AnomalyAlert` / `WakePhrase` / `YcCapabilityProbe`

**第二批 6 页（专业端）**：`CoachWorkbench`(608 行) / `CoachLogin` /
`CoachConsultationsWorkbench` / `CoachEscalationsManage` / `CoachProfileEdit` / `CoachConsultationChat`

**附带**：`SessionStore.role` + `loginAsCoach()`、`RootView` 按 role 分流、
`ChildModeStore`、`WakePhraseStore`、`WearableService` 协议扩展、
`DeviceIdentity` 我的设备列表、`ClinicalToolsView` 补 PHQ-9。

### E. 关键方法论：能力级门禁替代文案比对

`UnifiedUserActivity` 在文案审计报缺 31 项，但按接口核查 **27/27 全可用**。
说明「文案差异 ≠ 功能缺失」。因此新增 `verify_ios_capability.py`（54 项）
作为「功能动作是否缺」的权威判据。

实施记录：`docs/ios-parity-progress-2026-12-13.md`
登记册：`PAGE-008`（fixed）、`PAGE-009`（in_progress）

### C. 已有页面但细节缺失（71）

按 `_scratch/ios_element_matrix.json` 的 `text_missing` 降序处理。

---

## 三、YuchengRingActivity 元素级清单（最复杂，2946 行）

### 3.1 页面结构（Android `onCreate` 逐段对应）

| # | 区块 | Android 元素 | iOS 现状 | 需补 |
|---|---|---|---|---|
| 1 | 顶部 | 圆形返回按钮 42×42 + `SMART WEARABLE` eyebrow + 大标题（有 target 时显示 targetLabel） | 有 eyebrow/标题，无返回按钮（用系统导航栏代替，属平台惯例） | — |
| 2 | 连接状态卡 | `status` 文本 + 横向进度条 `measureBar` + `statusHint` 提示 | 只有 status 文本 | **进度条 + statusHint** |
| 3 | 连接操作卡 | 标题「连接智能穿戴设备」/「连接 X」+ 说明 + 主按钮`扫描` + 分隔 + 「手动连接」标题 + MAC 输入框 + 两个 ghost「按 MAC 连接设备」+ 断开 + 解绑 | 只有「扫描穿戴设备」+「断开」 | **MAC 输入 + 按 MAC 连接 + 解绑** |
| 4 | 健康数据卡 | 标题 + 能力位描述（动态拼「读取电量、步数…」，按 caps 追加血压/HRV/压力/体温）+ syncStatus + 主按钮「立即读取并同步」+ 实测血压/体温按钮 + 「设备能力/更多查看」+ 「生理期/排卵期」+「测一次心电图」 | 有「读取并同步到健康档案」+ 快照网格 | **能力位描述 + 实测按钮 + 能力页 + 生理期 + ECG** |
| 5 | 我的设备 | `sectionTitle`「我的设备」+ 多设备卡（名称 + `profileLabel · 当前设备/已绑定/未绑定 · MAC` + `当前/切换`） | **完全没有** | **整块** |
| 6 | 附近设备 | `sectionTitle`「附近设备」+ 说明「点击设备卡连接；已识别的智能穿戴设备会在扫描结束后自动置顶。」+ 设备卡（图标 + 名称 + `MAC · RSSI dBm` + 「连接」）+ K6 兜底卡 | 有扫描结果列表（简化） | **说明文案 + RSSI + 置顶规则 + K6 兜底卡** |

### 3.2 交互与状态（必须有）

| 能力 | Android 实现 | iOS 需补 |
|---|---|---|
| MAC 规范化 | `normalizeMac()`：去非十六进制 → 必须 12 位 → 加冒号大写；非法返回空串并提示「MAC 应为 12 位十六进制，例如 41:42:1D:C0:9C:BA」 | ✅ |
| 连接超时 | 20 秒无回调 → 「设备无响应：请把设备放上充电器 10–15 秒唤醒后重试」 | ✅ |
| 密码回退序列 | `0000` → 本地缓存 → 邀请用户输入 | 部分有 |
| 密码正确判定 | 必须看 `EPwdStatus`，收到回调≠通过 | ✅ |
| 连上即绑定 | `ensureBoundThenRead()`（不等指标） | ✅ |
| 已绑定冲突 | 「已绑定其他智能设备」→ 提示解绑旧设备，避免步数/睡眠混算 | ✅ |
| 解绑（两段式） | `unbind/prepare` → 能力判定 → 设备指令 → `unbind/confirm`；4 种结果文案 | ✅ |
| 解绑并清除 | 二次确认「确认清除设备数据？」+ 不可撤销说明 | ✅ |
| 密码清理规则 | **仅 `clearResult == "cleared"` 才清缓存** | ✅ |
| 设备密码设置 | 连上后必弹（`bindJustCompleted` 不得被短路）；同一时刻只允许一个设置页 | ✅ |
| 实测血压 | 90s 超时、真实进度、5 种设备状态文案、分级分析、自动建档、单条上报 | ✅ |
| 实测体温 | 70s 超时、真实进度、4 种状态、分级分析、自动建档、单条上报 | ✅ |
| 扫描时长 | 25 秒（原 13 秒太短） | ✅ |
| 扫描命名补漏 | 同 MAC 首包无名、次包有名需**再处理一次** | ✅ |
| 置顶规则 | 扫描结束后一次性把 `IZ18/LZ18` 置顶（**不用 VEEPOO**） | ✅ |
| 型号识别 | 认不出时返回空、不默认 IZ18 | ✅ |
| 已配对待处理 | 已配对设备也加入列表（厂商 App 占用时停止广播） | ✅ |
| 电量五态 | FRESH/AGING/STALE/SUSPECT/UNKNOWN，不得把旧值当当前值 | ✅ |

### 3.3 能力位显隐（不得屏蔽硬件）

- 血压按钮：`caps.supports("blood_pressure")` 才显示
- 体温按钮：`caps.supports("temperature")` 才显示
- 心电图：只看 profile 能力位 **`caps.supports("ecg")`**，**不看 native 库是否加载**（P0 规则）
- 生理期：`caps.supports("women_health")`

---

## 四、执行顺序

1. **YuchengRingActivity 补齐**（最大缺口 + 用户反复反馈的痛点）
2. 剩余 8 个确定要做的页面
3. 71 个已有页面按 `text_missing` 降序补细节
4. i18n 体系归一（`L10n` vs `xcstrings` 二选一）
5. 元素级门禁纳入发版流程

## 五、验证纪律

- 每个页面必须有：`verify_ios_syntax.py`（结构）+ `verify_ios_parity_guard.py`（L10n/可达性/契约）双通过
- L10n key 必须 10 语言齐全，禁止硬编码中文 `Text("…")`
- **不得**把静态检查写成「已验证/已编译」
- CI 验证命令：`powershell -File tools\ios_public_sync.ps1`
