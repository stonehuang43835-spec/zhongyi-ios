# iOS ↔ Android 一致性：逐页对齐执行记录（2026-12-13）

> 用户要求：「确定 iOS 版本，任何一个页面、布局、字段、字体、按钮、区域等都完全和安卓系统 100% 保持一致性」
> 经确认采用标准：**功能与内容 100% 一致，布局按平台惯例**（不像素级复制 Android 视觉，
> 符合 Android `hardware/android/AGENTS.md` 与 iOS `hardware/ios/AGENTS.md` 的既有分工）。
>
> ⚠️ **边界**：Windows 无 Xcode。本文所有「完成」只代表**静态实现 + 静态校验通过**，
> **不代表已编译、已真机验证**。编译结论只能来自 CI（`macos-latest`）。见 `hardware/ios/AGENTS.md`。

---

## 0. 真实差距（可复现，非感觉）

### 0.1 审计脚本与命令

```powershell
python -X utf8 _scratch\audit_ios_parity_v2.py    # UI 文案覆盖（已过滤正则/代码串）
python -X utf8 _scratch\audit_ios_pages.py         # 页面级逐页对照矩阵
python -X utf8 _scratch\audit_ios_gap.py           # iOS 完全没有的页面
python -X utf8 _scratch\verify_ios_syntax.py       # 新增文件静态语法校验
python -X utf8 _scratch\verify_ios_parity_guard.py # 全仓 L10n 完整性 + 可达性
```

> **v1 审计是错的**：第一版把 Android Java 里的**正则表达式**（如 `.*(不分析|不用分析).*`）
> 当成用户可见文案，得出「缺失 87.6%」的假数字。v2 过滤了正则元字符与代码关键字，才是真值。

### 0.2 基线数字

| 维度 | Android | iOS | 差距 |
|---|---|---|---|
| 页面（Activity/Fragment ↔ View 文件） | 85 | 118 Swift 文件 | **14 个页面无对应实现** |
| UI 文案（过滤后） | 4560 条 | 1631 条 | 缺 3973 条 → 覆盖 **12.9%** |
| 有 UI 文案的页面 | 84 | — | **仅 2 页零缺失**（ShareCard、TokenCenter） |
| 完全无覆盖的页面 | — | — | 10 页 |
| 多语言 | 11 种 `values*` | 10 语言（`L10n.swift` 代码字典） | Android 多 1 种 |
| 本地化调用 | 全量 `getString` | 硬编码 `Text("中文")` **359 处**，`Text(L10n.t(...))` 原先 0 处 | 见 §2 |

### 0.3 iOS 完全没有的 14 个页面

| Android 页面 | 行数 | 控件数 | 说明 |
|---|---|---|---|
| `MedicationRecordActivity` | 590 | 20 | **每日用药记录** ← 本轮已实现 |
| `ConsultationChatActivity` | 512 | 16 | 康养师会话 |
| `VoiceActivity` | 386 | 2 | 语音页 |
| `YcCapabilityProbeActivity` | 208 | 12 | 穿戴能力探针（调试向） |
| `BaseActivity` | 204 | 0 | 基类，非页面 |
| `ExtraMetricDetailActivity` | 197 | 9 | 更多指标详情（对应 PAGE-008） |
| `FamilyCareActivity` | 195 | 17 | 家庭关怀 |
| `BackgroundSettingsActivity` | 190 | 9 | 后台设置（Android 专有机制） |
| `UserEscalationActivity` | 159 | 14 | 用户升级工单 |
| `OtherServicesActivity` | 138 | 14 | 全部服务 |
| `AvatarCropActivity` | 136 | 11 | 头像裁剪 |
| `WakePhraseActivity` | 131 | 12 | 唤醒词设置 |
| `AnomalyAlertActivity` | 119 | 0 | 异常提醒 |
| `ElderLocationHomeActivity` | 109 | 14 | 外出定位首页 |

**需产品判断的（不必强对齐）**：`BaseActivity`（基类）、`BackgroundSettingsActivity`
（Android 自启动/电池优化，iOS 无对应机制，属合理平台差异）、
`YcCapabilityProbeActivity`（调试页）、`WakePhraseActivity`（Android 唤醒词专有）。

---

## 1. 第 1 页：每日用药记录（MedicationRecordView）

### 1.1 对照 Android 实现

来源：`MedicationRecordActivity.java`（590 行），逐段读完后对齐。

| 维度 | Android | iOS 实现 | 一致 |
|---|---|---|---|
| 接口 | `GET/POST /api/v1/records/members/{id}/medication-records`、`DELETE .../{recordId}` | 同 | ✅ |
| 表单字段 | `content` / `record_date` / `record_time` / `source=manual` / `document_id` / `parsed_text` | 同（字段名逐字一致） | ✅ |
| 日期时间默认 | 现在（`yyyy-MM-dd` + `HH:mm`） | 同 | ✅ |
| 日期时间修改 | `DatePickerHelper` + `TimePickerDialog` 弹窗 | `DatePicker` sheet（平台惯例） | ✅ 功能等价 |
| 上传处方 | `ACTION_OPEN_DOCUMENT` → multipart `doc_type=prescription` | `fileImporter` → `APIClient.uploadDocument(docType:)` | ✅ |
| 解析轮询 | 最多 20 次 × 1.5s，`status ∈ {parsed, failed}` | 同（`attempt <= 20`、`Task.sleep(1.5s)`） | ✅ |
| 解析回填 | 内容为空时填 `raw_text` 前 200 字 | 同（`String(raw.prefix(200))`） | ✅ |
| 解析失败提示 | 「处方未能识别文字，可手动填写」 | 同（L10n key） | ✅ |
| 保存后提醒 | 读响应 `reminder_completed` → 文案不同 | 同 | ✅ |
| 列表 | 日期时间 + 内容（空则「（已上传处方）」）+「处方已解析」标记 + 删除 | 同 | ✅ |
| 删除确认 | `AlertDialog`「删除这条用药记录？」+「删除后不可恢复。」 | `alert` 同文案 | ✅ |
| 空态 | 「还没有用药记录。上方填写后保存即可，一天可以记录多次。」 | 同 | ✅ |
| 无成员 | 「还没有成员档案，请先完善资料。」 | 同 | ✅ |
| 保存校验 | 内容/解析文本/文档 id 全空 → 提示 | 同 | ✅ |

### 1.2 布局按 iOS 惯例的地方（有意差异）

- Android 用 `NativeUi` 手写 `LinearLayout`；iOS 用 `ScrollView + VStack + HeroCard`。
- 弹窗用 iOS `sheet` 与系统 `DatePicker`，而非 Android 的 `TimePickerDialog`。
- 文件选择用 `fileImporter`（支持 `UTType.image/.pdf/.plainText/.data`），并处理安全作用域资源。

### 1.3 多语言：新增 30 个 key × 10 语言

`medication.eyebrow/title/subtitle/noMember/new/editTime/placeholder/uploaded/notParsed/parsed/
uploading/upload/saving/save/records/countUnit/empty/uploadedPrescription/deleteTitle/deleteMessage/
loadFailed/needContent/savedWithReminder/saved/deleted/uploadFailed/uploadedParsing/parseFailed/
entryTrailing` + `common.confirm`。

语言：`zh-CN / en / th / vi / id / ms / fil / km / lo / my`（与 `L10n.languages` 完全一致）。
`L10n` key 总数 154 → **184**。

### 1.4 入口接入

Android 入口在「首页 → AI 今日行动 → 用药提醒」，iOS 此前**完全没有入口**。
本轮接入 `ProfileTabView`（与「用药咨询」相邻，同一功能分组），并加搜索索引 key。

### 1.5 验证证据

```text
python -X utf8 _scratch\verify_ios_syntax.py
  25 passed, 0 failed
  （括号配平、SwiftUI 约束、契约字段、L10n 引用、工程包含性、全仓括号抽查）

python -X utf8 _scratch\verify_ios_parity_guard.py
  6 passed, 0 failed
  （全仓 127 个 L10n 引用全部已定义、184 个 key 语言齐全、
    新页面被导航引用、无硬编码中文 Text/Button）
```

**未验证项（不得视为完成）**：
- ❌ 未编译（Windows 无 Xcode）
- ❌ 未真机/模拟器运行
- ❌ 未走 CI（`tools/ios_public_sync.ps1`）
- ❌ `fileImporter` 的真实文件权限行为、`doc_type=prescription` 后端解析链路未端到端联调

---

## 1.5 第 2 页：咨询会话（ConsultationChatView）

### 对照 Android `ConsultationChatActivity`（512 行）

| 维度 | Android | iOS 实现 | 一致 |
|---|---|---|---|
| 双模式接口 | `mode=user` → `/coach-consultations/{id}`；`mode=coach` → `/professional/consultations/{id}` | 同（`mode` 属性 + 两个 path 计算属性） | ✅ |
| 详情字段 | `coach_name` / `title` / `status` / `messages` / `final_advice` / `final_advice_at` | 同 | ✅ |
| 消息角色 | `sender_role` 优先，空则 `role` | 同 | ✅ |
| 最终建议 | `final_advice` 追加为 **system** 气泡「最终建议：\n…」 | 同 | ✅ |
| 气泡样式 | system=浅紫块；mine=紫底白字右对齐；other=白底深字左对齐 | 同 | ✅ |
| 时间戳 | `prettyTime`：`T`→空格、超 16 字符截断 | 同 | ✅ |
| 状态标签 | open/pending/in_progress/closed/cancelled 五态 | 同（五态逐条） | ✅ |
| 标题合成 | coach 模式用 title；user 模式 `coachName · title`，title 以 coachName 开头时去重 | 同 | ✅ |
| 副标题 | 「与康养师沟通/康养师回复」+ 状态 + 康养师名 | 同 | ✅ |
| 空态 | 「还没有消息，先打个招呼吧。」 | 同 | ✅ |
| 加载遮罩 | 「正在加载消息…」；失败显示错误 + 「重新加载」 | 同 | ✅ |
| 发送后处理 | 有返回消息体则追加；否则整页重载 | 同 | ✅ |
| 缺 id | 「缺少会话信息，请返回重新进入」/「…无法发送」 | 同 | ✅ |

### 与 iOS 既有实现的取舍

iOS 原本在 `CoachConsultationsView` 里用 **sheet 内嵌**会话，缺少：
coach 模式、`final_advice`、`sender_role`、完整状态标签、空态、加载遮罩。

本轮新建**独立页** `ConsultationChatView` 对齐 Android，并把 `CoachConsultationsView`
的列表项改为 `NavigationLink` 进入该页；同时删除因改造而失效的 sheet 内嵌代码
（`detailSheet`/`bubble`/`open`/`send`/`ConsultationBox` 等，属本次改动产生的孤儿代码）。

### 新增 L10n（18 key × 10 语言）

`consult.title/eyebrow.user/eyebrow.coach/subtitle.user/subtitle.coach/empty/loading/
missing/missingSend/emptyDetail/finalAdvice/placeholder/status.{open,pending,inProgress,closed,cancelled}`
+ `common.refresh`、`common.reload`。L10n key 总数 184 → **202**。

---

## 1.7 第 3 页：更多指标（ExtraMetricDetailView + ExtraMetricCatalog）

### 缺口性质：不是「缺一页」，而是「缺一整个指标类别」

iOS 原只有 `MetricDetailView`，**绑定 `MetricKey` 枚举的 10 种固定指标**
（心率/血压/血氧/HRV/体温/压力/睡眠/步数/卡路里/距离）。
Android 另有 `ExtraMetricDetailActivity` 承接**任意** `metric_type`，由
`HomeFragment.renderExtraMetrics()` 在首页渲染卡片。iOS 侧此前**完全没有入口**。

### 对照 Android（逐字）

| 类型 | Android `extraLabel()` | Android `extraUnit()` | iOS 实现 |
|---|---|---|---|
| `met` | 梅脱 MET | MET | 同 |
| `glucose` | 血糖 | mmol/L | 同 |
| `eda` | 皮电 EDA | µS | 同 |
| `body_fat` | 体脂率 | % | 同 |
| `body_water` | 体水分 | % | 同 |
| `muscle_mass` | 肌肉量 | kg | 同 |
| `bone_mass` | 骨量 | kg | 同 |
| `protein` | 蛋白质 | kg | 同 |
| `respiratory_rate` | 呼吸率 | 次/分 | 同 |
| `sleep_apnea` | 睡眠呼吸暂停 | 次 | 同 |
| `ecg` | 心电记录 | （无） | 同 |

行为对齐点：
- 固定 `GET /members/{id}/wearables/metrics?days=30&limit=500`；
- `value` 为 0 或缺失 → 跳过该点，但保留 `value_text` 作兜底展示；
- 最新值 `%.1f <unit>`；无数据时显示 `value_text` 或 `--`；
- 统计行「记录数 N · 平均 · 最低 · 最高」；
- 首页只渲染**后端确实返回了数据**的类型（对齐 `types[type]` 存在才出卡）。

### 与 `MetricDetailView` 的分工（不是替代）

| 页面 | 输入 | 能力 |
|---|---|---|
| `MetricDetailView` | `MetricKey` 枚举（10 种） | 血压校准、AI 解读、睡眠分期、个人档案标签 |
| `ExtraMetricDetailView` | 任意 `metric_type` 字符串 | 趋势 + 统计 + 参考说明（对齐 Android） |

### 新增文件与 L10n

- `Features/Metric/ExtraMetricDetailView.swift`（通用详情页）
- `Features/Metric/ExtraMetricCatalog.swift`（目录 + 首页网格 `ExtraMetricGrid`）
- L10n 新增 `extraMetric.*` 34 key × 10 语言（含 11 个指标名 + 10 个单位）

---

## 2. 发现的系统性问题（比单页缺口更严重）

### 2.1 iOS 有完整本地化资源却几乎没被使用

- `Resources/Localizable.xcstrings`：**1976 条 × 10 语言，全部 `state: translated`**（质量完好）。
- 但代码里 `Text("中文")` 硬编码 **359 处**（本次新增前 `Text(L10n.t(...))` 为 0 处）。
- 后果：非中文用户看到中文界面；改 `.xcstrings` 不生效。

**这说明差距不是"没翻译"，而是"翻译了没用"**——修复成本远低于重建 1976 条翻译。

### 2.2 两个并存的本地化体系

| 体系 | 位置 | 条目 | 使用情况 |
|---|---|---|---|
| 代码字典 `L10n.t(key, lang)` | `Core/L10n.swift` | 184 key | 少数页面在用 |
| 资源 `Localizable.xcstrings` | `Resources/` | 1976 key | **几乎未被代码引用** |

正确处理方向（下一步）：统一到 `.xcstrings` + `String(localized:)`，或明确保留 `L10n`
并停止维护 `.xcstrings`。**不能两套并行**，否则新增文案不知道写哪。

---

## 3. 后续执行顺序（按影响面）

1. **P0 页面缺口**：`ConsultationChatActivity`（512 行，康养师会话）、`VoiceActivity`（386 行）、
   `ExtraMetricDetailActivity`（197 行，对应已登记 `PAGE-008`）。
2. **系统性 i18n**：把 359 处硬编码中文迁到 `L10n`（或 `.xcstrings`），并统一体系。
3. **逐页文案补齐**：按 `_scratch/ios_page_matrix.json` 的差距排序，先补 25 个差距最大的页面。
4. **产品判断**：`BackgroundSettingsActivity`/`WakePhraseActivity` 等 Android 专有页是否需要 iOS 等价物。

## 4. 本轮新增/修改的文件

| 文件 | 动作 |
|---|---|
| `Features/Medication/MedicationRecordView.swift` | 新增（约 470 行） |
| `Features/Coaches/ConsultationChatView.swift` | 新增（约 380 行） |
| `Features/Metric/ExtraMetricDetailView.swift` | 新增（通用指标详情） |
| `Features/Metric/ExtraMetricCatalog.swift` | 新增（11 类指标目录 + 首页网格） |
| `Core/L10n.swift` | 追加 83 个 key × 10 语言（154 → 237） |
| `Features/Profile/ProfileTabView.swift` | 接入「每日用药记录」入口 |
| `Features/Coaches/CoachConsultationsView.swift` | 改为进入独立会话页；删除失效内嵌代码 |
| `Features/Main/HomeTabView.swift` | 接入「更多指标」网格 + 保留 `types` 字典 |
| `_scratch/audit_ios_*.py`、`verify_ios_*.py`、`add_*_l10n.py` | 审计/校验/补词脚本 |

## 5. 当前进度（诚实计数）

| 项 | 起点 | 现在 |
|---|---|---|
| iOS 完全无对应实现的页面 | 14 | **11**（已补 3：用药记录、咨询会话、更多指标） |
| UI 文案覆盖率 | 12.9% | **14.0%** |
| L10n key 数 | 154 | **237**（全部 10 语言齐全） |
| 静态校验通过项 | — | syntax 25 + parity guard **44** |
| **已编译 / 已真机验证** | — | **0（Windows 无 Xcode，须走 CI）** |

### 剩余 11 个缺失页面

仍需实现：`VoiceActivity`(386) / `FamilyCareActivity`(195) / `UserEscalationActivity`(159) /
`OtherServicesActivity`(138) / `AvatarCropActivity`(136) / `AnomalyAlertActivity`(119) /
`ElderLocationHomeActivity`(109) / `YcCapabilityProbeActivity`(208，调试向) /
`BackgroundSettingsActivity`(190，Android 专有机制) / `WakePhraseActivity`(131，Android 唤醒词) /
`BaseActivity`(204，基类非页面)。

**需产品确认是否要做**：`BackgroundSettingsActivity`（iOS 无自启动/电池优化对应机制）、
`YcCapabilityProbeActivity`（调试页）、`WakePhraseActivity`、`BaseActivity`。

## 6. 验证命令（可复现）

```powershell
python -X utf8 _scratch\audit_ios_parity_v2.py     # 文案覆盖
python -X utf8 _scratch\audit_ios_pages.py          # 逐页矩阵
python -X utf8 _scratch\audit_ios_gap.py            # 缺失页面
python -X utf8 _scratch\verify_ios_syntax.py        # 25 项静态语法
python -X utf8 _scratch\verify_ios_parity_guard.py  # 44 项 L10n/可达性/契约
```

**编译验证（尚未执行）**：
```powershell
powershell -File tools\ios_public_sync.ps1
```
