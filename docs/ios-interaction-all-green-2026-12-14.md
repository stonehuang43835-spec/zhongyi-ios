# iOS 交互验证全部通过（2026-12-14 第六轮）

> **里程碑**：`Executed 6 tests, with 0 failures`。
> 这是本项目第一次所有交互用例全部通过。

---

## 一、最终结果

```
Test Case 'testCoachEscalationsNavigation' passed (19.655 seconds).
Test Case 'testCoachWorkbenchNavigation'   passed (13.202 seconds).
Test Case 'testCoachWorkbenchTabs'         passed (14.398 seconds).
Test Case 'testEscalationClaimButtonTappable' passed (11.947 seconds).
Test Case 'testMedicationFormInput'        passed (16.768 seconds).
Test Case 'testOtherServicesEntry'         passed (14.308 seconds).

Executed 6 tests, with 0 failures (0 unexpected) in 90.278 seconds
```

| 用例 | 验证的交互 | 结论 |
|---|---|---|
| `testCoachWorkbenchNavigation` | 工作台点「咨询工作台」→ 出现筛选胶囊 | ✅ |
| `testCoachEscalationsNavigation` | 工作台点「升级工单」→ 进入工单页 | ✅ |
| `testCoachWorkbenchTabs` | 底部 Tab 点击后不崩溃 | ✅ |
| `testEscalationClaimButtonTappable` | 「认领工单」按钮可点 | ✅ |
| `testMedicationFormInput` | 输入框可输入且值真的更新 | ✅ |
| `testOtherServicesEntry` | 点「照护话术卡」进入二级页 | ✅ |

---

## 二、通关前修掉的 2 个 P0（都是本轮才发现）

### P0-1：权限引导 sheet 盖住了所有页面

**现象**：`-demoRoute coachescalations` 截出来的不是工单页，而是「先把权限配齐」引导页。
所有 `-demoRoute` 深链都被这一层挡住；XCUITest 因此永远点不到任何入口。

**根因**：`RootView.showPermissionSetup = !PermissionSetupState.isDone` 默认 false
（未授权状态即 true），而 demo 模式没有跳过它。

**修法演进（两次）**：
| 尝试 | 写法 | 结果 |
|---|---|---|
| ① | `@State = !isDone && !DemoMode.isEnabled` | ❌ **无效**，sheet 仍弹出 |
| ② | `@State = false` + `.onAppear` 里 `if !DemoMode.isEnabled { showPermissionSetup = true }` | ✅ 生效 |

教训：`@State` 的初值表达式在 View 构造时求值，**不能可靠地依赖 `ProcessInfo.arguments`**；
把判定移到 `.onAppear` 才稳。

### P0-2：`isCoach` 分流绕过 `-demoRoute`

**现象**：`-demoRoute coachescalations` 截出来的是**工作台**（不是工单页）。
`coachescalations` 与 `coachworkbench` 两张截图**字节数完全相同**。

**根因**：`RootView` 在 `session.isCoach == true` 时直接渲染 `CoachWorkbenchView`，
**完全绕过 `-demoRoute`**。而 demo 下 role 由路由前缀决定，
`coachescalations` 以 `coach` 开头 → role=coach → 走 isCoach 分支 → 深链失效。

**修法**：demo 模式下若存在 `-demoRoute`，**优先**渲染 `DemoRouteHost`：

```swift
if DemoMode.isEnabled, DemoMode.route != nil {
    NavigationStack { DemoRouteHost() }
} else if session.isCoach {
    NavigationStack { CoachWorkbenchView() }
} else {
    MainTabView()
}
```

新增 `Features/Main/DemoRouteHost.swift`，把 66 条路由映射集中一处。

---

## 三、修复后的截图证据

三个路由的截图**尺寸各不相同**，证明深链各自生效：

| 路由 | 字节数 | 实际内容（已实看） |
|---|---|---|
| `coachescalations` | 128,336 | `ESCALATIONS` / 升级工单 / 待处理 / 认领·关闭按钮 |
| `coachworkbench` | 284,198 | 李静 / 已认证 / 在线接单 / 四统计卡 / 快捷入口 |
| `medication` | 228,516 | `MEDICATION RECORD` / 每日用药记录 / 新增表单 |

> 修复前 `coachescalations` 与 `coachworkbench` 字节数完全一致（都是 242485），
> 即同一张图 —— 这是判伪的可靠信号。

---

## 四、门禁从 19 项扩到 20 项

| 新增检查器 | 抓什么 |
|---|---|
| `check_demo_modal_blockers.py` | 演示模式下会遮挡路由页的模态（P0-1） |
| `check_demo_route_sync.py` | `HomeTabView` 与 `DemoRouteHost` 两处路由表不同步（P0-2 的衍生风险） |

后者特意设计成比对**两个文件**的 case 集合 —— 因为本轮把路由表拆成两处，
必须防止以后只改一处。

---

## 五、这一轮的真正价值

不是「测试全绿」这个数字，而是**终于发现了两个长期存在、所有其他手段都查不出的 P0**：

| 手段 | 能否发现 P0-1 / P0-2 |
|---|---|
| 静态门禁（19 项） | ❌ 全过 |
| CI 编译 BUILD SUCCEEDED | ❌ 全过 |
| 20 页截图逐页实看 | ❌ 看不出（截图本身被污染） |
| **XCUITest** | ✅ **两轮内全暴露** |

**P0-1 尤其隐蔽**：它让此前所有截图的可信度都打了折扣 ——
只要权限页盖着，截出来的就不是目标页。而我之前「逐页实看 20 页」时，
看的是**更早批次**的截图（当时权限页还没出现，或恰好在别的状态），因此没发现。

---

## 六、仍未做

| 项 | 状态 |
|---|---|
| 真机验证 | ❌ 只在模拟器 |
| 后端端到端调用 | ❌ 字段修正未经真实后端验证 |
| i18n 归一 | ❌ `L10n` 659 vs `xcstrings` 1976 |
| 其余 60+ 页的交互 | ❌ 只覆盖 6 条关键路径 |
| 布局逐页 vs Android 截图比对 | ❌ 只做了「页面渲染正确」，没做「与 Android 逐像素/逐区块对照」 |

**「6 条交互全过」≠「所有交互都对」**，只证明这 6 条关键路径可用。
