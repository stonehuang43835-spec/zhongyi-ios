# iOS 启动崩溃排查：Dictionary 重复 key（2026-12-14 第十轮）

> 本轮最有价值的发现：**`BUILD SUCCEEDED` 但 App 启动即崩溃**。
> 这是之前所有验证手段都覆盖不到的一类问题。

---

## 一、现象

编译通过（`BUILD SUCCEEDED × 2`），但：

```
Executed 20 tests, with 21 failures (0 unexpected) in 147.702 seconds
```

**20 条 UI 测试全失败，且每条只跑 2.7 秒**（正常用例 10–20 秒）。
截图也全部退回成 iOS 桌面（尺寸 3106940，是桌面特征值）。

XCUITest 的错误：
```
error: -[...] : Failed to resolve query: Application com.ldityun.kangyang is not running
error: -[...] : com.ldityun.kangyang crashed in <external symbol>
```

而截图步骤的 `launch.log` 里**有 PID**（`com.ldityun.kangyang: 30597`）——
说明 `simctl launch` 返回成功，但**进程随即崩溃**。

---

## 二、根因

`ci-shots/uitest-app.log` 里给出了明确原因：

```
LingdongKangyang: (libswiftCore.dylib)
Swift/Dictionary.swift:840: Fatal error: Dictionary literal contains duplicate keys
```

**字典字面量里有重复 key**。

来源：我本轮为工单页补 demo 数据时，写了一大段嵌套字典字面量：

```swift
if path.contains("/clinical/escalations") {
    if path.contains("/stats") {
        return [
            "total": 3, "open": 1, "in_progress": 1, "closed": 1,
            "by_status": ["open": 1, "in_progress": 1, "closed": 1],  // ← 嵌套
            "overdue": 1,
        ]
    }
    ...
}
```

在这种大段字面量里，键名重复一旦发生，**编译期不报错**，
Swift 只在**运行期 trap** —— 于是形成「编译成功 + 启动崩溃」的组合。

---

## 三、为什么之前没发现

| 验证手段 | 能否发现 |
|---|---|
| 静态门禁（当时 23 项） | ❌ 全过 |
| CI 编译 BUILD SUCCEEDED | ❌ 成功 |
| L10n / Tokens / 结构检查 | ❌ 全过 |
| **UI 测试** | ✅ 全部用例同时失败 |
| **截图尺寸回落桌面值** | ✅ 3106940 是桌面特征 |

**这是我第一次遇到「编译通过但运行崩溃」**，之前的假设一直是
「编译通过 = 至少能启动」。本轮打破了这个假设。

---

## 四、修法

把大段嵌套字面量改为**逐项构建**，从根本上消除重复 key 的可能：

```swift
if path.contains("/stats") {
    var stats: [String: Any] = [:]
    stats["total"] = 3
    stats["open"] = 1
    stats["in_progress"] = 1
    stats["closed"] = 1
    stats["overdue"] = 1
    var byStatus: [String: Any] = [:]
    byStatus["open"] = 1
    byStatus["in_progress"] = 1
    byStatus["closed"] = 1
    stats["by_status"] = byStatus
    return stats
}
```

每个字典单独一个变量、逐键赋值 —— 键重复会被编译器当作**赋值覆盖**，
最多丢数据，**不会崩溃**。

---

## 五、尝试过的检测器（未成功，如实记录）

写了 `_scratch/check_ios_dup_dict_keys.py`，想静态检测重复 key。
两个版本都失败：

| 版本 | 做法 | 结果 |
|---|---|---|
| v1 | 把字符串替换成占位符 `"S"` 再统计 key | ❌ 849 条误报（key 名丢失） |
| v2 | 保留字符串，按括号深度统计本层 key | ❌ 0 条（`notes` 数组里各元素同名是合法的，判不出来） |

**结论**：静态检测「字典字面量重复 key」在 Swift 里很难做准
（同名 key 出现在不同嵌套字典里是合法的）。
所以**删掉了这个检查器**，改为在编码规范上避免：
**不要写超过 5 个键的字典字面量，用逐项赋值**。

---

## 六、教训

1. **「编译通过」不等于「能启动」** —— 本轮实证。
2. **UI 测试的价值再次被证明**：它是唯一能发现「运行期 trap」的手段。
   20 条用例同时失败 + 每条 2.7 秒，这个模式本身就指向「启动即崩溃」。
3. **截图尺寸是廉价的判伪信号**：3106940 这个值 = iOS 桌面。
4. **大段嵌套字典字面量是危险写法**，应逐项赋值。
5. **不能因为"检测器写不出来"就假装问题不存在** —— 记录失败尝试同样重要。

---

## 七、当前状态（诚实口径）

| 项 | 状态 |
|---|---|
| 崩溃根因定位 | ✅ `Dictionary literal contains duplicate keys` |
| 修法 | ✅ 改为逐项构建（`a6b4887`） |
| 静态门禁 | ✅ 23 / 23 |
| **CI 编译** | ⏳ 上一版 `ad69c92` 是 BUILD SUCCEEDED |
| **崩溃是否修复** | ⏳ **未验证** —— `a6b4887` 的构建尚在进行 |

**不能写成「崩溃已修复」**，只能说「已定位根因并按最可能的方式修复，待验证」。
