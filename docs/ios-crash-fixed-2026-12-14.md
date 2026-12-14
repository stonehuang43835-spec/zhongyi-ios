# iOS 启动崩溃已修复：26/26 测试全通过（2026-12-14 第十四轮）

> **里程碑**：连续 6 轮 CI 全部失败后，崩溃彻底修复。

---

## 一、验证结果（CI 实测，非推测）

```text
Executed 14 tests, with 0 failures (0 unexpected) in 228.643 seconds
Executed  6 tests, with 0 failures (0 unexpected) in 108.756 seconds
Executed  6 tests, with 0 failures (0 unexpected) in  96.778 seconds
Executed 26 tests, with 0 failures (0 unexpected) in 434.177 seconds

crashed 次数: 0
passed: 26 | failed: 0
```

| 项 | 修复前 | 修复后 |
|---|---|---|
| UI 测试 | 26 条**全失败** | **26 条全通过** |
| `crashed` 出现次数 | 22–23 次 | **0 次** |
| 截图尺寸 | 3107624（桌面特征值） | 209949–384193（真实页面） |

**CI run**：`49291627036`（13:31 UTC）

---

## 二、根因回顾（一句话）

`Core/L10n.swift` 的 `table` 字典字面量里，**3 个 key 被重复定义**：
`coach.esc.overdue` / `coach.esc.contact` / `coach.esc.claim`。

Swift 在**运行期** trap（`Dictionary literal contains duplicate keys`），
而 `L10n.table` 是 `static let` → **App 启动即崩溃**。

编译期完全不报错，所以 `BUILD SUCCEEDED` 与「启动即崩溃」并存了 6 轮。

---

## 三、修复后的实测成果

### 3.1 工单页重写生效

`route-coachescalations.png` 实测（已实看截图）：

- **工单统计**四宫格：工单总数 0 / 待处理 0 / 处理中 0 / 已关闭 0（各带配色）
- **状态筛选**四个胶囊：「全部」高亮，待处理 / 处理中 / 已关闭
- **工单卡片**：「待处理」徽标 +「未填写工单原因」+ 创建时间 `11-29 09:00`
  + 处理人「未认领」+ 三按钮（认领工单 / 关闭工单 / 工单详情）
- **底部提示**：「当用户在问询中出现高风险信号时，系统会生成升级工单。」

对照 Android `CoachEscalationsActivity`（918 行）的结构，**逐项对应**。

### 3.2 元素覆盖率变化

| 页面 | 修复前 | 修复后 | 变化 |
|---|---|---|---|
| `coachescalations` | 10.9%（8 元素） | **30.9%（15 元素）** | **+20.0pp** |
| 整体（14 页） | 28.9% | **30.6%** | +1.7pp |

> 其余页面的数字未变，说明本轮改动只影响工单页 —— 侧证「改动范围可控」。

### 3.3 元素采集恢复

`elements.log` 从 229 条恢复到 **237 条**，覆盖 14 个页面。

---

## 四、新增的两道防回归门禁

| 检查器 | 抓什么 | 为什么必须有 |
|---|---|---|
| `check_l10n_dup_keys.py` | L10n 表顶层 key 重复 | **本次崩溃的直接原因** |
| `check_all_static_dict_tables.py` | 全仓所有 `static let xxx: [String: ...]` 表的重复 key | 把教训推广到其他 2 张表（`PageRoutes.androidToRoute`、`ProfileSearchL10n.table`） |

扫描结果：全仓仅 3 张静态字典表，**全部无重复**。

总门禁：**25 / 25**。

---

## 五、这次 6 轮弯路的完整教训

### 5.1 我的排查顺序完全错了

| 应该的第一步 | 我实际做的 |
|---|---|
| 二分回滚（1 轮定位） | 连续猜 DemoMode 4 次（4 轮浪费） |

回滚到 `87340f9` 后**仍然全崩**，那一刻就应该意识到「不是 DemoMode」。
但我在第 5 轮才做这个动作。

### 5.2 三个「假线索」误导了我

| 假线索 | 真相 |
|---|---|
| `Fatal error: Dictionary literal contains duplicate keys` 出现在 `uitest-app.log` | 我以为是我的 demo 数据，实际是 L10n |
| `demomode.log` 为空 | 我以为是「日志被截断」，实际是「代码真的没执行到」 |
| 「26 条失败 vs 2 次 Fatal」不匹配 | 我以为是「追错了东西」，实际是日志窗口限制 |

### 5.3 我的扫描器有结构性盲区

写的全仓「同层重复 key」扫描器要求 key 在**同一对 `[...]`** 内重复。
但 L10n 里两个 `"coach.esc.claim": [` 分散在 table 的**不同位置** ——
它们同属 `table` 这个字典，但不在同一个方括号内。

**正确做法**：对已知结构的顶层字典，用**行级正则统计 key 出现次数**，
而不是括号配对扫描。

### 5.4 `print` 与 `tail` 两个小坑，让我多花 2 轮

- `print` 只写 stdout，CI 采集的是 `os_log` → 所有 `print` 诊断都白打
- `log show | tail -200` 把早期日志全冲掉 → 诊断信息看不到

---

## 六、当前项目状态

| 项 | 状态 |
|---|---|
| CI 编译 | ✅ BUILD SUCCEEDED |
| UI 测试 | ✅ **26 / 26 通过** |
| App 启动 | ✅ 正常（0 次崩溃） |
| 截图 | ✅ 真实页面（5 页抽检尺寸正常） |
| 静态门禁 | ✅ 25 / 25 |
| 元素覆盖（14 页） | 30.6% |
| 登记册 | `PAGE-015` 已登记，门禁 PASS |

---

## 七、仍未做

1. **元素采集只覆盖 14 / 70 个页面**
2. **真机验证** — 只在模拟器
3. **后端端到端** — 接口字段修正未经真实后端验证
4. **i18n 两套体系归一**（`L10n` 703 key vs `xcstrings` 1976 条）
5. **布局与 Android 逐区块对照** — 只做了元素级，没做视觉级
