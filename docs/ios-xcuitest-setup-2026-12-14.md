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

## 七、诚实声明（本轮结束时）

- ✅ **交互验证基础设施已就绪**：target、scheme、CI 步骤、测试文件全部打通并真实执行
- ✅ **2 条关键路径已验证通过**（点击跳转、Tab 切换）
- ❌ **4 条用例因元素定位失败**，尚未判定是测试问题还是 App 问题（**倾向测试问题**，有截图佐证）
- ❌ **不能写成「交互已验证」** —— 6 条里只有 2 条有正面结论

这比「没有交互验证」进了一大步，但仍不是终点。
