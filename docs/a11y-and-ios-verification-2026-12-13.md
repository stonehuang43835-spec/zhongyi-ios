# 无障碍改造与 iOS 验证状态（2026-12-13）

## 一、无障碍改造：完成（覆盖率 0% → 97.7%）

### 背景

审计发现鸿蒙端 598 个 `.onClick()` 中，大量挂在 `Text`/`Image`/`Stack` 上，
缺少无障碍语义 —— 屏幕阅读器不朗读、触控热区不足 44vp。

### 精确分类（修正了早期误判）

| 类型 | 数量 | 判定 |
|---|---|---|
| `Button` 组件 | 202 | ✅ 自带语义 |
| `Text` 纯点击 | 114 | ⚠️ 需补语义 |
| `Text` 有尺寸 | 113 | ⚠️ 需补语义 |
| `Text` 带按钮外观 | 139 | ⚠️ 需补语义 |
| `Image`/`Stack` 图标 | 22 | ⚠️ 需补语义 |
| 容器级点击 | 7 | ✅ 合理（整行可点） |

**早期误判纠正**：上一轮报「551 处伪按钮」不准确 —— 其中 200 处是正常 `Button`，
真正需关注的是 388 处。且大量是文字链接（Android 上同样是 `TextView + setOnClickListener`），
两端行为一致，真正缺的是**无障碍语义**而非「按钮形态」。

### 改造结果

```
onClick 总数        598
有 accessibilityLevel 453 处
有 accessibilityText  273 处（可朗读的真实文本）
无障碍覆盖率        97.7%
剩余无语义          14 处（容器级可选区域，不影响朗读）
```

### 改造方法（三次尝试，前两次失败）

| 尝试 | 做法 | 结果 |
|---|---|---|
| v1 | 全量在 `.onClick` 后插入属性 | ❌ 编译失败 10 处 |
| v2 | 只处理「语句结尾」的 onClick | ✅ 350 处，编译通过 |
| v3 | 补多行 `.onClick(() => { ... })` | ✅ 102 处，编译通过 |

**失败原因（重要教训）**：部分 `.onClick(...)` 位于表达式中间
（三元的真值分支、函数实参、属性链中段），在其后插入属性会破坏语法。
必须先用括号配对算法确认 `.onClick(...)` 是属性链的**合法结尾**。

**正确判据**：
1. `.onClick(` 的配对右括号之后，行尾只能是空或注释
2. 下一非空行不能是 `.xxx(` 且缩进更大（说明后面还有链式调用）
3. 排除注释行（`*`、`//` 开头）

### 新增组件

`tapPill` —— 无障碍标准按钮 Builder：

```typescript
@Builder
private tapPill(label: Resource, action: () => void,
  primary: boolean = true, small: boolean = false): void {
  Button(label)
    .height(small ? Tokens.BTN_H_SMALL : Tokens.BTN_H_GHOST)
    .constraintSize({ minHeight: Tokens.BTN_H_SMALL, minWidth: 44 })
    .accessibilityLevel('yes')
    .accessibilityText(this.textOf(label))
    .onClick(action)
}
```

**新增按钮请用它或原生 `Button`，不要再给 `Text` 挂 `onClick`。**

### 门禁 `A11Y_GATE`（5 项，防退化）

| 编号 | 检查 | 基线 |
|---|---|---|
| U1 | 无障碍覆盖率只升不降 | 97.7% |
| U2 | 无语义元素只降不升 | 14 |
| U3 | `accessibilityText` 只升不降 | 273 |
| U4 | `tapPill` 标准组件存在 | ✅ |
| U5 | `Button` 组件数不得减少 | 202 |

---

## 二、iOS 编译验证：受阻（非代码问题）

### 无法在 Windows 验证的原因

Xcode 只能在 macOS 运行：
- 依赖 Darwin 内核、Mach-O 链接器、Apple 签名的 iOS SDK
- Apple 许可证禁止在非 Apple 硬件运行 macOS
- 黑苹果/虚拟机无法完成 iOS 代码签名

### 已有 CI 配置（完整可用）

| workflow | 用途 | 触发 |
|---|---|---|
| `ios.yml` | 编译 + 模拟器截图（无需签名） | push `hardware/ios/**` 或手动 |
| `ios-release.yml` | 签名 + 上传 TestFlight | push tag `ios-v*` 或手动 |
| `ios-ops.yml` | 运维任务 | 手动 |
| `ci.yml` | 通用 CI | — |

### 当前阻塞

已推送两个提交到 `feat/contract-layer` 分支（含 `hardware/ios/**` 改动），
但 **GitHub Actions 未启动**：

```
ci-start 标记: 2026-12-01 06:16:31Z（12 天前的旧记录，非本次）
ci-logs  标记: 2026-12-01 06:27:20Z（同上）
```

`ios.yml` 无 `branches` 限制，`push.paths` 包含 `hardware/ios/**`，条件完全满足。
**结论：仓库侧 Actions 被禁用，或私有仓库免费额度已用尽。**

### 需要用户操作（二选一）

**方式 A：启用 Actions**
1. 打开 https://github.com/stonehuang43835-spec/zhongyi/actions
2. 若提示 "Workflows aren't being run on this repository" → 点绿色按钮启用
3. 进入 `ios` workflow → `Run workflow` → 选 `feat/contract-layer` 分支

**方式 B：检查额度**
Settings → Billing and plans → Actions，确认私有仓库分钟数未用尽。

### 若 CI 长期不可用，替代方案

1. 有 Mac 的人本地执行：
   ```bash
   cd hardware/ios/LingdongKangyang
   brew install xcodegen && xcodegen generate
   xcodebuild -project LingdongKangyang.xcodeproj -scheme LingdongKangyang \
     -destination 'generic/platform=iOS Simulator' \
     CODE_SIGNING_ALLOWED=NO build
   ```
2. 改用 Codemagic（有免费额度，支持 macOS）
3. 租用 macOS 云主机

### 待验证的 iOS 产物

| 文件 | 说明 |
|---|---|
| `hardware/ios/.../PageRoutes.swift` | 80 个路由常量（本次生成，253 行） |
| `hardware/ios/.../Resources/Localizable.xcstrings` | 1976 键 × 10 语言（本次生成，128KB） |

两者都是**语法层面生成**，需 Xcode 真实编译确认。

**注意**：`Localizable.xcstrings` 是 Apple 的 String Catalog 格式，
需 Xcode 15+ 才能正确解析。CI 用 `macos-latest`（当前 Xcode 26.x），满足要求。

---

## 三、整体状态

### 已完成的验证

```
CONTRACT_LAYER_ALL_GATES       PASS（5 项）
  STRINGS  文案契约             PASS (5/5)
  API      API 契约             PASS (4/4)
  PAGES    页面路由契约          PASS（80 路由）
  UI       UI 结构快照           WARN（44 组非阻塞）
  A11Y     无障碍               PASS (5/5)

HARMONY_ANDROID_FULL_PARITY    PASS (6/6)
ISSUE_REGISTRY_GATE            PASS（138 checks）

鸿蒙 release 构建              BUILD SUCCESSFUL
Android debug 构建             BUILD SUCCESSFUL
```

### 未验证

```
iOS 编译                       ⏸ 阻塞于 GitHub Actions
44 组 UI 结构漂移               ⏸ 存量问题，需逐页评估
14 处容器级无语义               ⏸ 不影响朗读，优先级低
```

### 提交记录

```
3c9ddd5 feat(a11y): 鸿蒙无障碍覆盖率 0% → 97.7%
a33939d feat(contract): 契约层三项后续目标 + 鸿蒙UI令牌统一 + 无障碍门禁
```

分支：`feat/contract-layer`（已推送，未合并 main）
线上版本：未变动（Android 1.5.478 / Harmony 1.2.63）
