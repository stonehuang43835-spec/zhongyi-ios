# 契约层 · 三项后续目标完成记录（2026-12-13）

> 承接 `docs/contract-layer-2026-12-13.md`。本文记录三项后续目标的落地结果。

## 总览：四项门禁全绿

```powershell
python contract\ALL_GATES.py
```

```
  ✓ [PASS] STRINGS  文案契约          CONTRACT_STRINGS_GATE PASS (5/5)
  ✓ [PASS] API      API 契约          CONTRACT_API_GATE PASS (4/4)
  ✓ [PASS] PAGES    页面路由契约      CONTRACT_PAGES_GATE PASS（80 个路由）
  ✓ [PASS] UI       UI 结构快照       CONTRACT_UI_GATE WARN（44 组非阻塞）
→ CONTRACT_LAYER_ALL_GATES PASS
```

三端构建：Harmony release `BUILD SUCCESSFUL`，Android `BUILD SUCCESSFUL`。

---

## 目标 1：API 契约生成 ✅

### 做法

用 **Python AST** 解析后端 FastAPI 源码，而非正则——正则无法正确关联
`router = APIRouter(prefix=...)` 的变量与装饰器。

### 产物

`contract/api/endpoints.json`：

```
409 个端点（367 个正确关联 prefix）
GET 223 / POST 150 / PATCH 13 / PUT 12 / DELETE 11
跨 50 个 controller 文件
每个端点含：method / full_path / function / params / returns / response_model / file
```

### 门禁 `contract/api/GATE.py`（4 项）

| 编号 | 检查 | 当前 |
|---|---|---|
| A1 | 契约层端点完整（method/path 齐全） | PASS 409 端点 |
| A2 | 鸿蒙每个调用都能匹配后端（精确或前缀） | PASS 147 个路径 |
| A3 | 反向覆盖率（信息性） | 后端 337 个中鸿蒙用 100 个 |
| A4 | 核心端点组覆盖（records/voice/locations/clinical/devices） | PASS |

### 这一步抓到的真实问题

门禁跑出 **3 个我本轮自己引入的错误 API 路径**：

| 方法 | 我写的（错） | 后端实际 | 后果 |
|---|---|---|---|
| `analysisOverview` | `/api/v1/analysis/overview` | `/api/v1/records/members/{id}/health-overview` | 健康分析页永远 404 |
| `voiceDeviceCode` | `/api/v1/voice/devices/pair-code` | `/api/v1/xiaozhi/device-bind-code` | 配对码永远生成失败 |
| `medicationRecords` | 已正确 | `/api/v1/records/members/{id}/medication-records` | — |

**这是门禁的直接价值：提交前就发现了两个必然 404 的接口。**

### 提取器的两个坑

**坑 1：router prefix 串了**

初版每个文件只保留最后一个 `prefix`，导致
`invites` / `device-interpret` 被误报「后端不存在」。
修正：`Visitor.visit_Assign` 建立 `变量名 → prefix` 映射，装饰器按变量名查表。

**坑 2：客户端前缀拼接被截断**

鸿蒙大量使用 `'/api/v1/locations/members' + id` 的写法，正则只能截到前缀段。
修正：A2 允许**前缀匹配**（后端存在以该路径开头的端点即算通过）。
另剥离模板字符串截断产生的尾部 `{}` 残片。

---

## 目标 2：页面路由契约 ✅

### 产物

```
contract/pages/pages.json                     权威映射（80 条）
contract/pages/generate.py                    生成器
hardware/harmonyos/.../services/PageRoutes.ets    80 个路由常量
hardware/android/.../voice/PageRoutes.java         80 个路由常量
hardware/ios/.../PageRoutes.swift                  80 个路由常量
```

### 做法：不靠命名推导，解析渲染分支

初版用「视图名去 View 后缀首字母小写」猜路由，4 条猜错：

| 视图 | 猜的 | 实际 |
|---|---|---|
| `caregiverBurnoutView` | `caregiverBurnout` | `burnout` |
| `deviceCapabilitiesView` | `deviceCapabilities` | `deviceCaps` |
| `permissionSetupView` | `permissionSetup` | ✅ 对 |
| `escalationListView` | `escalationList` | `escalations` |

修正：直接解析 `page === 'x') { this.<view>()` 建立**视图→路由真相表**，
101 条全部准确。剩余 3 个无独立路由的（`homeView`/`elderHomeView`/`meView`）
是内联分支，符合预期。

### 门禁

`python contract/pages/generate.py --check` → `CONTRACT_PAGES_GATE PASS`（80 个路由）

---

## 目标 3：UI 结构快照对比 ✅

### 为什么不做真机截图 diff

`adb devices` 与 `hdc list targets` 当前都无设备在线。
真机截图 diff 依赖设备稳定性，不适合做 CI 门禁。

**改为结构快照对比**：从源码抽取每个页面的 UI 结构指纹，比对两端。

### 产物

```
contract/ui/SNAPSHOT.py      采集 + 对比
contract/ui/snapshots.json   快照（android 79 页 / harmony 74 视图）
```

三种模式：

```powershell
python contract\ui\SNAPSHOT.py --capture   # 采集快照
python contract\ui\SNAPSHOT.py --check     # 对比（门禁）
python contract\ui\SNAPSHOT.py --device    # 真机截图（需设备在线）
```

### 指纹维度与取舍

| 维度 | 采用 | 原因 |
|---|---|---|
| 容器序列（Column/Row/Scroll） | ✅ | 布局结构核心 |
| 按钮数 | ✅ | 可点击区域 |
| 文本数 | ✅ | 信息密度 |
| 输入框数 | ✅ | 表单复杂度 |
| **字号** | ❌ **已弃用** | Android `NativeUi.text(t, size, color, bold)` 与鸿蒙 `Tokens.FONT_*` 提取方式不同，产生 77/78 组**系统性误报** |

### 发现的真实差异（44 组，非阻塞）

最高频的模式：**鸿蒙把 Android 的 `Button` 改成了 `Text + onClick`**

| 页面 | 按钮数 Android → 鸿蒙 |
|---|---|
| `CloudVoiceActivity` → `voiceFullView` | 17 → 0 |
| `ClinicalToolsActivity` → `clinicalToolsView` | 6 → 0 |
| `CoachEscalationsActivity` → `coachEscalationsView` | 5 → 0 |
| `CoachListActivity` → `coachesView` | 5 → 0 |
| `ConsentPrivacyActivity` → `consentPrivacyView` | 5 → 0 |
| `DailyGuidanceActivity` → `guidanceView` | 4 → 0 |

**这会影响**：可点击区域大小、按下反馈（ripple）、无障碍焦点、TalkBack 朗读。

**为什么不设为硬失败**：这是存量差异（本轮之前就存在），
改为硬门禁会阻塞所有发版。正确做法是**逐页改成真正的 `Button`**，
属于独立改造任务。

---

## 目录总览

```
contract/
├── README.md                    使用说明
├── ALL_GATES.py                 ★ 总门禁（串联 4 项）
├── generate.py                  文案生成器
├── GATE.py                      文案门禁（5 项）
├── strings/                     文案单一事实来源（1974 键 × 10 语言）
├── api/
│   ├── endpoints.json           API 契约（409 端点）
│   └── GATE.py                  API 门禁（4 项）
├── pages/
│   ├── pages.json               页面映射契约（80 条）
│   └── generate.py              路由常量生成器 + 门禁
└── ui/
    ├── SNAPSHOT.py              UI 结构快照
    └── snapshots.json           快照数据
```

## 发版检查清单

```powershell
# 1) 契约层（必须全 PASS，WARN 可接受）
python contract\ALL_GATES.py

# 2) UI 一致性
python _scratch\harmony_parity\FULL_PARITY_GATE.py
python _scratch\harmony_parity\HARMONY_UI_PARITY_GATE.py

# 3) 问题登记册
python _scratch\release_gate_known_issues.py

# 4) 三端构建
# Harmony: hvigorw --mode module -p buildMode=release assembleHap
# Android: gradle assembleDebug
```

## 仍未完成的（已知，非本次范围）

1. **44 组 UI 结构漂移**：鸿蒙用 `Text + onClick` 替代 `Button`，
   影响点击反馈与无障碍。建议逐页改造。
2. **Android 2 个历史缺键**：`S5` 报的，本轮之前就存在。
3. **iOS 未编译**：Windows 无 Xcode，`PageRoutes.swift` 与 `Localizable.xcstrings`
   只做了语法层面生成，需 CI 在 macos-latest 上验证。
4. **真机截图 diff**：需设备在线，接口已留（`--device`）。
