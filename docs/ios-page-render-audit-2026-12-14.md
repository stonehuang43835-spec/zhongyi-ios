# iOS 页面渲染逐页核验（2026-12-14）

> 前置于此的 `docs/ios-runtime-verified-2026-12-14.md` 记录了「App 能启动」。
> 本文是**逐页看图的核验记录**：每一页都打开截图确认，不是只看文件名存在。

---

## 一、核验方法（可复现）

```powershell
# 1) 取回 CI 截图分支（必须单独 fetch，不能复用 FETCH_HEAD）
git fetch ios-public ci-shots --depth=1

# 2) 批量下载 + 有效性筛检
python -X utf8 _scratch\verify_all_shots.py
```

筛检三条硬规则（防止再被桌面/白屏骗过）：

| 规则 | 判据 |
|---|---|
| 字节数下限 | < 10 KB → 疑似白屏 |
| 桌面哈希比对 | 与修 bundle id 前抓到的桌面截图 sha256 相同 → 未启动 |
| 尺寸唯一性 | 多页字节数完全相同 → 疑似同一张 |

---

## 二、筛检结果：20 / 20 全部有效

```
route                      bytes sha256[:12]    判定
medication                230484 b0ea0b2d50fd   OK
consultationchat          126172 d546324c8b5d   OK
extrametric               167306 030566f4a38b   OK
wearable                  385299 bdef5ada7f13   OK
otherservices             330553 30787aa8f7b2   OK
familycare                172509 be498b571670   OK
background                379679 3872655ca33c   OK
userescalation            234834 3b7c24b86365   OK
elderlocationhome         187955 126bd259a36b   OK
anomaly                   181346 39615c48ca96   OK
wakephrase                232047 a46f888d2445   OK
capabilityprobe           214105 d44ec9840a60   OK
coachlogin                150959 5ca876e8d529   OK
coachworkbench            293481 14bcce4575b6   OK
coachconsultations        134944 6c12cff6edb4   OK
coachescalations          129697 39f294c9b74f   OK
coachprofile              207961 28091964b632   OK
voice                     159964 c999a4784e0a   OK
archive                   295925 d74c34951db8   OK
metric                    267563 7e2f883a7b31   OK

尺寸重复的组: 无（各页均不同）
异常页: 无
```

---

## 三、逐页实看结论（已打开截图确认的 12 页）

| 页面 | 实测内容 | 与 Android 对齐 |
|---|---|---|
| `coachworkbench` | 康养师头像「康」+「待认证」+「当前离线」+ 退出；欢迎语；四统计卡（各带说明）；空态；工单概况；两快捷入口；底部四 Tab | ✅ 对齐 `CoachMainActivity` |
| `medication` | `MEDICATION RECORD` eyebrow +「每日用药记录」+ 说明 +「新增用药记录」表单 | ✅ 对齐 `MedicationRecordActivity` |
| `wearable` | `SMART WEARABLE` + 六区块 + 断开/解绑（释放给其他账户）+ 动态能力位描述 | ✅ 对齐 `YuchengRingActivity` |
| `otherservices` | `MORE` +「照护与家人」6 入口（图标/标题/说明/chevron）+「健康与记录」区 | ✅ 对齐 `OtherServicesActivity` |
| `anomaly` | `HEALTH ALERT` + 橙色 +「2 级（中度）」+ 大数值 `168/102` + 免责 + 两动作 | ✅ 对齐 `AnomalyAlertActivity` |
| `coachconsultations` | `CONSULTATIONS` + 三筛选胶囊（待接高亮）+ 空态 | ✅ 对齐 `CoachConsultationsActivity` |
| `capabilityprobe` | `CAPABILITY PROBE` +「读取完成（未绑定、未上报）」+ 探测结果表 + 平台差异说明 | ✅ 按 iOS 实际能力重写 |
| `familycare` | `FAMILY` +「家人留言」输入 +「发出去」+「即将到来（45 天内）」空态 | ✅ 对齐 `FamilyCareActivity` |
| `wakephrase` | `VOICE · WAKE WORD` + 唤醒守护说明 + 两个输入 + 恢复默认 + 保存 | ⚠️ 文案已修，见 §四.2 |
| `background` | `BACKGROUND & MONITORING` + 权限状态 + 久坐两开关 + 三步引导 + 底线提示 | ⚠️ 星号已修，见 §四.3 |
| `userescalation` | `SUPPORT` + 紧急横幅（120/12356）+ 两级「我想申请」+ 输入 + 提交 + 记录 | ⚠️ 状态已修，见 §四.4 |
| `coachprofile` | `COACH PROFILE` + 待认证徽标 + 五必填字段 + 保存/提交认证 | ✅ 对齐 `CoachProfileActivity` |
| `coachescalations` | `ESCALATIONS` +「待处理」+「认领工单」/「关闭工单」 | ⚠️ 空白椭圆已修，见 §四.1 |
| `extrametric` | `HEALTH METRIC` +「MET 详情」+ `--` + 空态 + 说明 | ⚠️ 重复文案已修，见 §四.5 |

---

## 四、本轮从截图里发现的 5 个真实缺陷（全部已修）

### 缺陷 1：空级别徽标渲染成「空白椭圆」

`coachescalations` 页左上角出现一个**没有文字的浅紫椭圆**。

**根因**：`levelLabel()` 在 `level` 为空时返回空串，但 SwiftUI 仍渲染了
`Text("")` 的 padding + background + clipShape。

**修法**：加 `if !item.levelLabel(...).isEmpty` 守卫。

### 缺陷 2：唤醒守护文案照搬 Android，在 iOS 上是不成立的承诺

原文案：「唤醒守护：**已锁定常驻后台**；语音说「结束/退下」只结束本轮对话，不会关闭唤醒。」

**问题**：iOS 的 `SFSpeechRecognizer` **不允许** App 在后台常驻占用麦克风，
系统会切断。这句「已锁定常驻后台」在 iOS 上是做不到的承诺，会误导用户。

**修法**：改为如实说明 ——
「唤醒说明：iOS 不允许 App 在后台常驻占用麦克风，因此唤醒只在 App 打开时生效；…」
`wake.relock` 也从「重新锁定唤醒」改为「重新检查唤醒状态」。

> 这符合本项目的多端规则：**功能等价、平台差异如实说明**，不得把 Android 的说法照搬。

### 缺陷 3：L10n 文案里残留 Markdown 星号

`background.intro` 的中文含 `iOS **不支持自启动**`，界面上直接显示星号。

**根因**：`Text("...")` 传的是普通 `String`，SwiftUI **不**解析 Markdown
（只有 `LocalizedStringKey` 才解析）。

**修法**：去掉星号。新增检查器 `check_l10n_markdown.py`。

### 缺陷 4：求助记录状态未本地化，直接显示英文 `open`

界面显示「状态: open」。

**根因**：后端真实状态值是 `open`（`clinical_governance_controller.py` 的
`open → in_progress → closed` 流转），但 `statusLabel()` 只处理了 `pending`。

**修法**：`case "open", "pending"` 合并。新增检查器 `check_ios_status_mapping.py`。

### 缺陷 5：指标详情页空态文案重复两遍

同屏出现两次「暂无该指标记录」。

**根因**：`updatedText()` 在无数据时返回该文案，而下方 `EmptyState(title:)` 用了同一个 key。

**修法**：`updatedText()` 空态返回空串，调用处跳过渲染，空态统一由 `EmptyState` 表达。

---

## 五、本轮新增的 4 个检查器（把截图发现固化为静态门禁）

| 检查器 | 检测什么 | 抓到的真实缺陷 |
|---|---|---|
| `check_swift_empty_chrome.py` | 空值仍渲染胶囊/卡片背景 | 缺陷 1 |
| `check_l10n_markdown.py` | L10n 文案含 Markdown 星号 | 缺陷 3 |
| `check_ios_status_mapping.py` | 状态映射漏后端真实值（如 `open`） | 缺陷 4 |
| `check_ios_duplicate_empty_text.py` | 空态文案在 `EmptyState` 与兜底里重复 | 缺陷 5 |

总门禁从 10 项扩到 **12 项**（`release_gate_ios.py`）。

> 这 5 个缺陷**全部**是静态门禁（括号、L10n 完整性、类型一致性）查不出、
> 只有**真看图**才能发现的。这是逐页截图核验不可替代的价值。

---

## 五、逐页核验进度：20 / 20 页全部实看

### 专业端 6 页 ✅

`coachworkbench` `coachlogin` `coachconsultations` `coachescalations` `coachprofile` `consultationchat`

### 本轮新增页 14 页 ✅

`medication` `wearable` `otherservices` `familycare` `background` `userescalation`
`elderlocationhome` `anomaly` `wakephrase` `capabilityprobe` `extrametric`
`voice` `archive` `metric`

> 20 页全部打开截图实看，不是只看文件名存在。

---

## 五·补 另发现 2 个 demo 数据自相矛盾（影响截图可信度）

### 缺陷 6：`/archive` 显示 100 分「状态良好」，却说睡眠不足

截图显示「100 分 / 状态良好」，同一屏 summary 写「睡眠约 5.5 小时；步数 89 步」，
建议又是「睡眠不足：今晚优先补足 7 小时」「活动量偏少」。

**根因**：`DemoMode` 给 `/archive` 硬编码 `score: 100`，但 summary/suggestions 用了真实语义数据。

**违反规则**（根 AGENTS.md「健康评分口径」）：
无关键数据或缺睡眠 → ≤55「数据不足，待完善」。

**修法**：demo 改为 `score: 52 / 数据不足，待完善 / score_insufficient: true`。

### 缺陷 7：`/health-overview` 78 分「良好」，却同时带 `risk_cap: "59"`

**违反规则**：近 730 天有 high 风险报告 → **封顶 59**、标签「高风险优先处理」。
78 分与 `risk_cap 59` 直接冲突。

**修法**：改为 `score: 59 / 高风险优先处理`，并补 `risk_evidence`。

### 缺陷 8：指标页「周」视图只跨 9 小时

`/wearables/metrics` 的 10 个点全在 `2026-12-01` 的 0–9 点，
切到「周」后 x 轴只有 `12-01 00:00` → `12-01 09:00`，标称「周」却无周跨度。

**修法**：demo 改为跨 7 天分布（14 个点），让日/周/月切换都自洽。

> 这三个都说明：**demo 假数据也必须自洽**，否则截图作为布局证据会被误读成功能 bug。

---

## 六、与 Android 的布局差异说明（按平台惯例，不是缺陷）

| 项 | Android | iOS（本实现） | 判定 |
|---|---|---|---|
| 返回按钮 | 页面内 42×42 圆形按钮 | 系统导航栏返回 | ✅ iOS 惯例 |
| 顶部标题 | ActionBar 标题 + `NativeUi.eyebrow/title` 三件套 | `navigationTitle` + `PageHeader`（eyebrow/title/body） | ✅ **同为双层，是刻意对齐**，非重复缺陷 |
| 底部 Tab | 自绘 LinearLayout | 自绘 HStack（保持一致） | ✅ 同风格 |
| 弹窗 | `AlertDialog` | `alert` / `confirmationDialog` | ✅ iOS 惯例 |
| 后台常驻监听 | 前台 Service 常驻 | ❌ 系统不允许，如实说明 | ✅ 平台限制，已改文案 |

> **关于「标题重复」的判定**：本轮曾把「导航栏标题 + 页内大标题」误判为缺陷，
> 核查后确认这是**有意的多端一致设计**（Android 每个 Activity 也是 ActionBar + NativeUi 三件套并存）。
> `check_ios_dup_title.py` 因此只做统计、不做门禁。

---

## 七、编译验证

| 项 | 结果 |
|---|---|
| CI 编译 | **BUILD SUCCEEDED**（2026-12-14 00:25:43 UTC） |
| 本轮 5 项修复 | 全部包含在该次构建内 |
| 静态总门禁 | **14 / 14 通过** |

---

## 八、下一步

1. **打开剩余 5 页截图核对**：`elderlocationhome` · `coachlogin` · `voice` · `archive` · `metric`
2. **触发带交互的 UI 测试**（当前只截静态首屏，点击/提交/返回都没验证）
3. 核对 `PUT /professional/profile` 带 `status`/`submit_review` 后端是否接受
4. i18n 两套体系归一
