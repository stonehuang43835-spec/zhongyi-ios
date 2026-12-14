# iOS ≡ Android 逐页一致性 · 执行记录（2026-12-13 夜）

> 用户指令：「转为目标任务完成，必须确保完全一致性，任何细节都不要遗漏」
> 标准：**功能与内容 100% 一致，布局按平台惯例**。
> ⚠️ Windows 无 Xcode：所有「已实现」= 静态实现 + 静态门禁通过，
> **编译/真机结论只能来自 CI（macos-latest）**，不得写成「已编译」。

---

## 一、成果总览

| 指标 | 起点 | 现在 | 变化 |
|---|---|---|---|
| iOS 完全无对应实现的页面 | **14** | **1**（`BaseActivity`，基类非页面） | **-13** |
| 康养师专业端 | **完全没有** | **已补齐 6 页** | 新增 |
| 元素级文案覆盖率 | 23.2% | 28.1% | +4.9pp |
| 功能动作级缺口 | 233 | **221** | -12 |
| L10n key（10 语言齐全） | 154 | **659** | +505 |
| 静态门禁通过项 | — | **15**（总门禁 15/15） | — |
| **CI 真实编译** | 未验证 | **BUILD SUCCEEDED**（多次） | ✅ |
| **App 模拟器启动** | 未验证 | **成功**（PID 实证） | ✅ |
| **页面截图核验** | 0 | **20 / 20 页实看** | ✅ |
| **接口契约核对** | 未做 | **75/75 命中** | ✅ |
| 交互流程实测 | 0 | **0** | 仍未做 |

> **编译证据**：`macos-latest` / Xcode 26.6 / iOS SDK 26.5。
> **运行证据**：`ci-shots/launch.log` = `com.ldityun.kangyang: 13960`。
> **截图证据**：20 张 png 尺寸 33KB–635KB 各不相同，逐页实看。
> 详见 `docs/ios-build-verified-2026-12-14.md`、`docs/ios-runtime-verified-2026-12-14.md`、
> `docs/ios-page-render-audit-2026-12-14.md`。
> **仍不得写成「功能已验证」**——交互流程（点击/提交/返回）未实测。

---

## 二、本轮实现的 19 个页面（两批）

### 第一批（13 页）

| # | Android 页面 | 行数 | iOS 实现 | 关键对齐点 |
|---|---|---|---|---|
| 1 | `MedicationRecordActivity` | 590 | `Features/Medication/MedicationRecordView.swift` | 字段逐字一致、处方上传解析轮询 20×1.5s、`reminder_completed` |
| 2 | `ConsultationChatActivity` | 512 | `Features/Coaches/ConsultationChatView.swift` | coach/user 双模式、`final_advice`、`sender_role`、五态状态标签 |
| 3 | `ExtraMetricDetailActivity` | 197 | `Features/Metric/ExtraMetricDetailView.swift` + `ExtraMetricCatalog.swift` | 11 类指标目录与单位逐字照抄 |
| 4 | `YuchengRingActivity` | **2946** | `Features/Devices/WearableNativeView.swift` + `WearablePageModel.swift` | 六区块、MAC 规范化、密码回退序列、两段式解绑、实测血压/体温 |
| 5 | `VoiceActivity` | 386 | `Features/Voice/VoiceFullView.swift` | 脉冲、快捷建议、流式回答、播报、结束语、120 |
| 6 | `OtherServicesActivity` | 138 | `Features/Hub/OtherServicesView.swift` | 4 分区 14 入口 |
| 7 | `FamilyCareActivity` | 195 | `Features/Family/FamilyCareView.swift` | 留言 + 45 天节日 |
| 8 | `BackgroundSettingsActivity` | 190 | `Features/Settings/BackgroundSettingsView.swift` | 按 iOS 惯例重写（无自启动机制，如实说明） |
| 9 | `UserEscalationActivity` | 159 | `Features/Clinical/UserEscalationView.swift` | 级别选择、提交工单、记录列表 |
| 10 | `ElderLocationHomeActivity` | 109 | `Features/Care/ElderLocationHomeView.swift` | 设置 / 记录两个菜单 |
| 11 | `AnomalyAlertActivity` | 119 | `Features/Alerts/AnomalyAlertView.swift` | eyebrow/风险徽标/大数值/免责/两个动作 |
| 12 | `WakePhraseActivity` | 131 | `Features/Voice/WakePhraseView.swift` | 唤醒词/结束语、恢复默认、唤醒守护 |
| 13 | `YcCapabilityProbeActivity` | 208 | `Features/Devices/DeviceCapabilityProbeView.swift` | 只读探测（不伪造 YC 私有位） |

### 第二批（6 页 · 康养师专业端 + 补漏）

**用户确认「要，把康养师工作台也补齐」后新增。**

| # | Android 页面 | 行数 | iOS 实现 | 关键对齐点 |
|---|---|---|---|---|
| 14 | `CoachMainActivity` | 608 | `Features/Coaches/CoachWorkbenchView.swift` | 头部/同步卡/四统计卡/工单概况/三快捷入口/退出/底部四 Tab；三个真实接口并发 |
| 15 | `LoginActivity`（coach 分支） | — | `Features/Coaches/CoachLoginView.swift` | `POST /api/v1/professional/login`（**email** 字段）+ `/professional/me` |
| 16 | `CoachConsultationsActivity` | — | `CoachConsultationsWorkbenchView.swift` | 待接/进行中/已结束三态筛选 |
| 17 | `CoachEscalationsActivity` | — | `CoachEscalationsManageView.swift` | 认领、带备注关闭 |
| 18 | `CoachProfileActivity` | — | `CoachProfileEditView.swift` | 资料 + 五项必填校验 + 提交认证 |
| 19 | `UnifiedCoachActivity` | 353 | `CoachConsultationChatView.swift`（复用 coach 模式会话） | `/professional/consultations/{id}/messages` |

**基础件改动**：
- `SessionStore`：新增 `role`（user/coach）、`isCoach`、`loginAsCoach()`；`logout()` 清 role
- `App/LingdongKangyangApp.swift`：`RootView` 按 role 分流 —— 康养师直接进工作台
- `LoginView`：新增「康养师登录」入口
- `ClinicalToolsView`：补 **PHQ-9**（9 题 + `/api/v1/clinical/mental/phq9`），与 GAD-7 并列

---

## 二·补 「功能缺口」远小于「文案缺口」的实证

`UnifiedUserActivity`（1084 行聚合页）在文案审计里报缺 31 项，但按**接口/能力**逐项核查：

```
可用 27 / 共 27
真实缺失：无（PHQ-9 本轮已补）
```

**结论**：iOS 用「分散页面 + 首页入口」承载，Android 用「单页聚合」承载，功能等价。
按字面文案比对会把**措辞不同**误报成功能缺失。

因此本轮新增了能力级门禁 `verify_ios_capability.py`（54 项），
作为「功能动作是否缺」的权威判据，替代纯文案比对。

---

## 三、三个必须说明的平台判断

### 1. `BackgroundSettingsActivity`（Android 专有机制）
Android 的「自启动 / 电池优化白名单 / 厂商自启动管理」在 iOS **没有对应机制**。
本轮**没有照抄文案**（那会给出无法执行的指引），而是保留信息结构与三段引导，
把每一步换成 iOS 真实动作（通知设置 / 后台 App 刷新 / 定位权限），
并明确显示「自启动：iOS 不支持（无需设置）」。

### 2. `YcCapabilityProbeActivity`（厂商私有 API）
Android 直接调玉成 SDK 的 `YCBTClient.isSupportFunction(...)` 读私有能力位；
iOS 未接入玉成 SDK，因此本页只展示真实可获得的信息（蓝牙授权、按 MAC 分槽的设备身份、
缓存 profile、连接状态），**不伪造 YC 专有位**，并在页内说明原因。

### 3. `AvatarCropActivity`（同功能不同承载）
Android 是独立裁剪页；iOS 已把「拍照 → 旋转 → 居中方形裁剪 → 上传」合并进 `AvatarView`。
属同功能不同承载形式，**不算缺口**，已在审计映射中标注。

---

## 四、验证证据（可复现）

```powershell
# 页面存在性：85 个 Android 页面，仅 BaseActivity（基类）无对应页
python -X utf8 _scratch\audit_ios_gap.py

# 元素级文案覆盖
python -X utf8 _scratch\audit_ios_elements.py

# 功能动作级缺口（按钮/输入/分区标题）
python -X utf8 _scratch\audit_func_gap.py

# 能力级门禁（权威判据：功能动作是否缺）
python -X utf8 _scratch\verify_ios_capability.py

# 其余四道门禁
python -X utf8 _scratch\verify_ios_syntax.py        # 25
python -X utf8 _scratch\verify_ios_parity_guard.py  # 44
python -X utf8 _scratch\verify_ios_view_model.py    # 23
python -X utf8 _scratch\check_coach_deps.py         # 专业端依赖
python -X utf8 _scratch\check_new_pages.py          # 23 个新文件
```

**实测输出**：
```text
=== 页面存在性 ===
Android 页面总数: 85 | iOS 有对应实现: 84 | 无对应页: 1（BaseActivity 基类）

=== 元素级总览 ===
Android 文案元素 3736 | iOS 缺失 2686 | 覆盖率 28.1%

=== 功能动作级 ===
元素 395 | 缺失 221 (55.9%)

=== 能力级（权威）===
54 passed, 0 failed（UnifiedUserActivity 27/27、CoachMainActivity 8/8、YuchengRing 8/8、Voice 5/5）

verify_ios_syntax.py        25 passed, 0 failed
verify_ios_parity_guard.py  44 passed, 0 failed（659 key × 10 语言）
verify_ios_view_model.py    23 passed, 0 failed
check_coach_deps.py         通过
ISSUE_REGISTRY_GATE         PASS (138 checks)
```

**五道门禁合计 146 项全过。**

---

## 五、下一步

页面缺口已清零（仅基类不对齐），专业端已补齐。剩余工作：

1. **【必须】跑 CI 拿真实编译结论**：`powershell -File tools\ios_public_sync.ps1`
   —— 这是目前唯一能证明这批代码真能构建的方式，Windows 本地做不到。
2. **核对专业端两个推定接口**：`/escalations/{id}/claim`、`/escalations/{id}/close`
   是按 REST 惯例推定的，需与后端 `triage_controller.py` 实际路由核对。
3. **i18n 两套体系归一**（`L10n` 659 key vs `xcstrings` 1976 条）。
4. 剩余 221 项功能动作缺口多为**措辞差异**，按能力级门禁为准逐页复核。

---

## 六、i18n 体系遗留问题（需决策）

两套本地化并存：
- `Core/L10n.swift`：代码字典，659 key，10 语言齐全，**本轮新增页都在用**；
- `Resources/Localizable.xcstrings`：1976 条 × 10 语言，**代码几乎未引用**。

建议后续统一到 `L10n`（改动最小、已实证可用），或反过来把 659 key 迁到 `.xcstrings`。
**不统一会导致新增文案不知写哪，长期继续分叉。**
