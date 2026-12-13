# UI 结构漂移治理（2026-12-13 批次 1-2）

## 目标

把鸿蒙端「用 Text 冒充按钮」改造为真正的 `Button`，恢复：
- 点击反馈（ArkUI Button 原生 stateEffect）
- 按钮语义（屏幕阅读器识别为 button）
- 键盘/辅助触控焦点
- 44vp 最小触控区

## 已完成的批次

### 批次 1：档案页筛选 chip（6 处）

`familyRecordsView` 里的体检/文档筛选标签：

```
pf_all / fa_severity_high / ui_abnormal_items
ui_parsed / ui_pending_parse / ui_failed
```

`Text(...)` → `Button(...)`，删除 `.textAlign(TextAlign.Center)`（Button 默认居中），
删除冗余的 `accessibilityLevel/accessibilityText`（Button 自带语义）。

### 批次 2：按钮形态 Text 批量转换（42 处）

**严格判定条件**（必须全部满足）：

| 条件 | 原因 |
|---|---|
| `Text(` 开头 | 只处理 Text |
| 属性链含 `.height(N)` | 有固定高度，是按钮而非正文 |
| 属性链含 `.backgroundColor(` | 有填充背景 |
| 属性链含 `.onClick(` | 可点击 |
| **不含** `.linearGradient(` | Button 不支持同名链式写法 |
| **不含** `.maxLines(` / `.textOverflow(` | 是长文本提示，不是按钮 |

转换动作：`Text(` → `Button(`，删除 `textAlign(TextAlign.Center)` 与冗余无障碍声明。
随后把新增 Button 上的 48 处数字高度统一改为 `Tokens.BTN_H_*`。

## 结果

| 指标 | 改造前 | 改造后 |
|---|---|---|
| Button 组件数 | 202 | **250**（+48） |
| Button 占 onClick 比例 | 33.8% | **41.8%** |
| 无障碍覆盖率 | 97.7% | **98.3%** |
| UI 结构漂移组数 | 44 | **40** |
| 仍需补语义 | 14 | **10** |

## 关键教训：三次失败

### 失败 1：批量插 accessibilityText

在 `.onClick(...)` 后统一插入属性 → 编译失败多处。

**根因**：部分 `.onClick` 位于表达式中间（三元真值分支、函数实参、属性链中段），
在其后追加属性会破坏语法。

**正确做法**：必须用括号配对算法确认 `.onClick(...)` 是属性链的**合法结尾**：
1. 配对右括号之后，行尾只能是空或注释
2. 下一非空行不能是 `.xxx(` 且缩进更大

### 失败 2：给容器内 Text 补语义

想给内层 Text 补 `accessibilityLevel` → 编译失败。

**根因**：那些 `.onClick` 属于**外层容器**的属性链，不是内层 Text 的。
在 Text 的属性链里插入属性，实际插到了容器的链上。

### 失败 3：粗暴清理

用「删除所有 `accessibilityLevel` 行」的方式清理，删掉了 422 行合法属性。

**教训**：清理必须精确匹配上下文，不能按行内容全局删除。

## 统计口径漂移（已修）

`A11Y_GATE` 与基线更新脚本各写了一份统计逻辑，窗口行数不同（`-28/+5` vs `-28/+4`），
导致同一文件算出 13 vs 14 的偏差，门禁误报。

**修复**：抽出 `contract/ui/a11y_stats.py` 作为**唯一实现**，两处都 `from a11y_stats import compute`。
现在基线 98.3% / 10 处，门禁读到同样数值。

## 门禁调整（U3 语义变更）

原 U3：`accessibilityText 只升不降`。

**问题**：`Text→Button` 后 `accessibilityText` 会合法减少（Button 自带语义），
原规则会误判为退化。

**新 U3**：`Button 数只升不降` —— 这才是防止「用 Text 替换 Button」的正确指标。

| 编号 | 检查 | 基线 |
|---|---|---|
| U1 | 无障碍覆盖率只升不降 | 98.3% |
| U2 | 无语义元素只降不升 | 10 |
| U3 | **Button 数只升不降** | 250 |
| U4 | `tapPill` 存在 | ✅ |
| U5 | `Button` 数不得减少 | 250 |

## 剩余 40 组漂移的性质（已分析）

| 类型 | 组数 | 性质 |
|---|---|---|
| 仅按钮数差异 | 18 | 其中一半是**鸿蒙按钮更多**（鸿蒙更完善），非缺陷 |
| 仅文本数差异 | 6 | 鸿蒙内容量不同，其中多组是鸿蒙**更丰富** |
| 仅输入框差异 | 3 | 表单复杂度不同 |
| 多项混合 | 17 | 需逐页人工评估 |

**结论**：40 组里相当一部分是**鸿蒙功能更完整**造成的差异，不应盲目对齐。
例如 `dailyReportView` 文本 14 → 50、`referralView` 7 → 25，
都是鸿蒙把内容做得更细。

## 剩余 10 处无独立语义元素

宿主是 Text/Image，但外层 Row/Column 已有 onClick。这类**不应**再标 `yes`
（会导致父子重复朗读）。正确做法是外层容器标 `yes` 并给 `accessibilityText`，
内层标 `no`。这 10 处留作后续，不影响当前朗读效果。

## 验证

```
鸿蒙 release 构建        BUILD SUCCESSFUL
CONTRACT_LAYER_ALL_GATES PASS（6 项）
HARMONY_ANDROID_FULL_PARITY_GATE PASS (6/6)
ISSUE_REGISTRY_GATE      PASS（138 checks）
```

## 后续可继续

1. 剩余 40 组漂移逐页人工评估（多数是鸿蒙更完善，不需改）
2. 剩余 10 处容器的无障碍语义（外层标 yes + 内层标 no）
3. 继续把「按钮形态但缺 backgroundColor」的 Text 转 Button（估计 20-30 处）
