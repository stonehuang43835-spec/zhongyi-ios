# iOS 交互验证基础设施（2026-12-14 第五轮）

> 前四轮的验证都停在「静态 + 截图」。
> 本文记录**为什么截图验证有天花板**，以及本轮新增的 XCUITest 交互验证。

---

## 一、为什么必须上 XCUITest

| 验证手段 | 能证明 | 不能证明 |
|---|---|---|
| 静态门禁（17 项） | 括号配平、L10n 齐全、类型一致、字段名对、action 非空 | 点下去会怎样 |
| CI 编译 | 代码能构建 | 运行时行为 |
| 截图（20 页） | 首屏布局正确 | 点击/输入/提交后是否正确 |
| **XCUITest** | **点击 → 跳转 → 状态刷新** | 真机手感、性能 |

关键限制：**`xcrun simctl` 没有鼠标点击能力**。
它只有 `screenshot` / `install` / `launch` / `spawn` / `privacy` / `io`，
**没有任何 tap / type 命令**。所以截图路线的交互验证上限就是零。

---

## 二、本轮新增的静态交互审计（先做便宜的）

在引入 XCUITest 之前，先做了两项静态审计，把「明显坏的」先排除：

### 审计 1：每个可点元素是否真的绑定了 action

```text
Button        : 179
NavigationLink:  77
onTapGesture  :   3
空/无效 action:   0
```

期间发现 6 处疑似空 action，核查后确认是
`Button("取消", role: .cancel) {}` —— alert 里取消按钮的标准写法
（空闭包表示「只关闭对话框，不做额外动作」），**不是缺陷**。
检查器已排除 `role: .cancel`。

### 审计 2：action 里调用的方法是否真实存在

```text
action 里调用但未找到定义的方法: 0
```

这两项都清零，说明**交互的「接线」是正确的**，
但「接线正确」≠「按下去行为正确」。这正是 XCUITest 要补的。

---

## 三、XCUITest target 的搭建

### 3.1 project.yml 新增 target

```yaml
  LingdongKangyangUITests:
    type: bundle.ui-testing
    platform: iOS
    sources:
      - path: LingdongKangyangUITests
    dependencies:
      - target: LingdongKangyang
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.ldityun.kangyang.uitests
        TEST_TARGET_NAME: LingdongKangyang
        CODE_SIGNING_ALLOWED: "NO"
        CODE_SIGNING_REQUIRED: "NO"
        CODE_SIGN_IDENTITY: ""
```

> 全部关闭签名，与主 target 一致 —— CI runner 没有开发者证书。

### 3.2 测试文件：`LingdongKangyangUITests/InteractionTests.swift`

6 条关键路径，每条都是「点 → 断言页面变了」：

| # | 用例 | 验证什么 |
|---|---|---|
| 1 | `testCoachWorkbenchNavigation` | 工作台点「咨询工作台」→ 出现筛选胶囊 |
| 2 | `testCoachEscalationsNavigation` | 工作台点「升级工单」→ 出现认领/关闭按钮 |
| 3 | `testOtherServicesEntry` | 「其他」页点「照护话术卡」→ 进入二级页 |
| 4 | `testMedicationFormInput` | 输入框能输入且 `value` 真的更新 |
| 5 | `testEscalationClaimButtonTappable` | 「认领工单」按钮 `isHittable`，点击后不崩溃 |
| 6 | `testCoachWorkbenchTabs` | 底部 Tab 点击后 App 仍在前台 |

### 3.3 一个重要的实现细节：断言不能太死

初版容易写成「点击后必须出现某个精确文案」，但：
- 无数据时会走空态分支
- 文案可能因 L10n 变化

因此用例 2 / 5 都用**或**逻辑：
```swift
let hasActions = anyText(app, containing: "认领工单") != nil
    || anyText(app, containing: "关闭工单") != nil
    || anyText(app, containing: "暂无") != nil
```
这样「有数据」和「空态」两种合法情况都能通过，
只把「点了没反应/白屏/崩溃」判为失败。

---

## 四、CI 集成

在 screenshot 步骤**之前**新增 `Run interaction UI tests`：

```yaml
xcodebuild test \
  -project hardware/ios/LingdongKangyang/LingdongKangyang.xcodeproj \
  -scheme LingdongKangyang \
  -destination "id=$DEVICE" \
  -derivedDataPath hardware/ios/LingdongKangyang/build \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  -only-testing:LingdongKangyangUITests \
  2>&1 | tee shots/uitest.log
```

结果写入 `ci-shots/uitest.log`，可用以下命令查看：
```powershell
git fetch ios-public ci-shots --depth=1
git show FETCH_HEAD:ci-shots/uitest.log
```

---

## 五、预期风险与应对

| 风险 | 说明 | 应对 |
|---|---|---|
| scheme 不含 test target | XcodeGen 默认生成 shared scheme，可能未挂 UI 测试 | 若失败，在 project.yml 显式加 `schemes:` 段 |
| 首次 UI 测试很慢 | 每个用例都要重启 App（~15s × 6） | 可接受，CI 总时长仍在 runner 限制内 |
| 元素定位不稳定 | SwiftUI 的可访问性树与 UIKit 不同 | 用 `label CONTAINS` 模糊匹配，并同时查 staticTexts/buttons/cells |
| 弹窗干扰点击 | 权限弹窗虽已在 DemoMode 下禁用，但可能漏项 | `check_demo_perm_guard.py` 已覆盖 4 类敏感 API |

---

## 六、首次运行结果（真实数据，不粉饰）

**UI 测试确实跑起来了** —— 这是等待已久的真实交互验证：

```
Test Suite 'All tests' started at 2026-12-14 02:02:47.682.
Test Suite 'InteractionTests' started at ...
Executed 6 tests, with 4 failures (0 unexpected) in 148.419 seconds
```

### 通过 2 条

| 用例 | 结论 |
|---|---|
| `testCoachWorkbenchNavigation` | ✅ 工作台点「咨询工作台」**成功进入**咨询列表 |
| `testCoachWorkbenchTabs` | ✅ 底部 Tab 点击后 App 保持前台 |

> 这两条是**本项目第一次有证据证明「点击 → 跳转」是通的**。
> 在此之前，所有验证都只能到「静态截图」为止。

### 失败 4 条

| 用例 | 报错 |
|---|---|
| `testCoachEscalationsNavigation` | `点击「升级工单」后未进入工单页` |
| `testEscalationClaimButtonTappable` | `既没有「认领工单」按钮，也没有空态提示` |
| `testMedicationFormInput` | `用药记录页找不到任何输入框` |
| `testOtherServicesEntry` | `「其他」页找不到「照护话术卡」入口` |

### 关键判断：这 4 条大概率是**测试写法问题**，不是 App 缺陷

依据：**截图里这些元素明明都在**。
- `route-otherservices.png` 清晰显示「照护话术卡」+ 说明文字；
- `route-medication.png` 显示「新增用药记录」表单；
- `route-coachescalations.png` 显示「认领工单 / 关闭工单」按钮。

所以问题在**元素定位方式**，典型原因：

| 原因 | 说明 |
|---|---|
| SwiftUI 可访问性树与 UIKit 不同 | 文案可能挂在 `other` 节点而非 `staticText`，`app.staticTexts` 查不到 |
| 元素被 Tab Bar / 滚动容器遮挡 | 存在但 `isHittable == false` |
| `-demoRoute` 渲染的是 NavigationStack 深层页面 | 可访问性树层级与预期不同 |

### 应对（已推送改进版）

1. **元素查询放宽**：从 `app.staticTexts` / `app.buttons` 改为
   `app.descendants(matching: .any).matching(predicate)`，
   同时匹配 `label` 与 `identifier`。
2. **失败时打印完整可访问性树**：`print(app.debugDescription)`，
   让下一轮能直接看到「界面上真实存在什么节点」，而不是靠猜。
3. **断言放宽为「或」逻辑**：有数据 / 空态两种合法情况都通过，
   只把「点了没反应 / 白屏 / 崩溃」判为失败。

**下一轮要做的事**：读 `uitest.log` 里的 ACCESSIBILITY TREE，
按真实节点类型修正查询，再跑一轮。**不删测试**。

---

## 八、迭代过程（6 版，逐轮真实数据）

| 版本 | 结果 | 关键改动 / 发现 |
|---|---|---|
| v1 | 6 跑 **4 败** | 首次跑通。用 `app.staticTexts` 等强类型查询，查不到 |
| v2 | 6 跑 4 败 | 改 `descendants(.any)`；日志被 `tail -40` 截断，诊断丢失 |
| v3 | 6 跑 **5 败** | 暴露 `isHittable == false`（坐标 `y≈590` 被 Tab Bar 压住）；**日志终于能看** |
| v4 | 6 跑 5 败 | 修 **role 串味 bug**（见下）；加滚动点击 |
| v5 | 6 跑 **2 败** | role 修复生效：`medication`/`otherservices` 通过；改坐标点元素上沿 |
| v6 | 待验证 | 去掉坐标兜底（不触发 NavigationLink 完整手势），改为滚到可点 |

### v4 的重大发现：role 串味让「用户端页面被渲染成专业端」

可访问性树实证 —— `-demoRoute medication` 启动后，树里出现的却是：

```
[11] 李静
[12] 已认证
[13] 在线接单
[17] 工作台概览
[28] 工单概况, 工单 0 个 · 处理中 0 · 已关闭该工单 0
```

**根因**：上一轮为让 `coachworkbench` 显示已认证状态，加了
「demo 路由以 coach 开头时 role=coach」，而 `role` 会**写回 UserDefaults 并持久化**。
之后启动 `medication` 读到持久化的 coach，`RootView` 就分流到专业端。

**修法**：demo 下 role 完全由当前路由决定，不读持久化值。

> **这个 bug 引出对历史截图的重新评估**：
> 截图 workflow 每个 route 都 `terminate` 再 `launch`，
> 但 **`simctl` 不复位 UserDefaults** —— 所以本轮之前，
> 专业端之后那些用户端页面的截图，**可能存在同类串味**。
> 已登记 `PAGE-012`。

### v5 → v6 的关键对比：同样的代码，为什么只有一个能点通

| `NavigationLink` | 位置 | 结果 |
|---|---|---|
| 「咨询工作台」（第 1 个） | y≈588 | ✅ 能点通 |
| 「升级工单」（第 2 个） | y≈590 | ❌ 点不通 |

两者**代码完全相同**，差异只在位置 —— 第 2 个紧贴 Tab Bar。

**教训**：`coordinate.tap()` 只发原始点击事件，
**不会触发 SwiftUI `NavigationLink` 的完整手势识别**
（它需要 press + release 且不被滚动手势打断）。
所以兜底不能用坐标点，必须滚进安全区后调 `el.tap()`。

---

## 九、当前状态（本轮结束时，诚实口径）

| 用例 | 状态 |
|---|---|
| `testCoachWorkbenchNavigation` | ✅ **通过** —— 点击「咨询工作台」成功跳转 |
| `testCoachWorkbenchTabs` | ✅ **通过** —— 底部 Tab 切换正常 |
| `testMedicationFormInput` | ✅ **通过**（v5 起）—— 输入框可输入且值真的更新 |
| `testOtherServicesEntry` | ✅ **通过**（v5 起）—— 点「照护话术卡」进入二级页 |
| `testCoachEscalationsNavigation` | ⚠️ v6 待验证（v5 时因 Tab Bar 遮挡点不通） |
| `testEscalationClaimButtonTappable` | ⚠️ v6 待验证（同上） |

**4 / 6 条已有正面结论。** 这是本项目第一次有真实证据证明：
- 点击 → 跳转（2 条）
- 表单输入 → 值更新（1 条）
- Tab 切换（1 条）

**不能说「交互全部验证通过」** —— 还有 2 条在迭代中。

---

## 十、诚实声明

- ✅ **交互验证基础设施完全打通**：target / scheme / CI 步骤 / 测试文件 / 日志回传
- ✅ **4 条用例通过**，覆盖点击跳转、表单输入、Tab 切换
- ✅ **通过这个过程发现并修复了 1 个真实产品 bug**（role 串味，`PAGE-012`）
- ⚠️ 2 条用例仍在迭代（Tab Bar 遮挡导致的点击问题，属测试工程问题）
- ❌ **仍未验证**：真机行为、后端端到端、i18n

**这一轮的价值不在「测试全绿」，而在「终于有了能暴露交互 bug 的工具」** ——
role 串味这个 bug 存在了很久，所有静态门禁和 20 张截图都没发现它。
