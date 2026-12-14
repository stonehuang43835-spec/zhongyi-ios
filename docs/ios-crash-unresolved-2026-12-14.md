# iOS 启动崩溃：四轮修复未果的排查记录（2026-12-14 第十/十一轮）

> 这是一份**未完成**的排查记录。诚实记录失败尝试，比假装已解决更有价值。

---

## 一、问题

App **编译通过但启动即崩溃**，所有 20+ 条 UI 测试与截图全部失败。

`uitest-app.log` 给出：
```
libswiftCore.dylib Swift/Dictionary.swift:840:
Fatal error: Dictionary literal contains duplicate keys
```

崩溃发生于**所有页面**（anomaly / background / capabilityProbe / coachEscalations / …），
说明问题在**共用的 DemoMode 数据层**，不是某个页面。

判伪信号：截图尺寸 `3107748`（≈ 桌面特征值），且 `launch.log` 有 PID 但进程随即死亡。

---

## 二、已确认的时间线

| 提交 | 时间 | DemoMode 改动 | 测试结果 |
|---|---|---|---|
| `87340f9` | 17:03 | 未动工单数据 | ✅ 崩溃前最后正常版本 |
| `ad69c92` | 17:28 | **大段嵌套字面量**（v1） | ❌ 20 条全崩 |
| `a6b4887` | 17:59 | 逐项 append（v2） | ❌ 26 条全崩 |
| `8315f21` | 18:27 | DemoPayload 助手（v3） | ❌ 26 条全崩 |
| `1f077c2` | — | **纯 var+逐键赋值**（v4） | ⏳ 待验证 |

**已确认**：`git diff --stat 87340f9..ad69c92` 显示只有 `DemoMode.swift` 变化。
所以元凶一定在我加的工单 demo 数据里。

---

## 三、四轮尝试与失败原因分析

### v1：大段嵌套字典字面量

```swift
return [
    "total": 3, "open": 1, "in_progress": 1, "closed": 1,
    "by_status": ["open": 1, "in_progress": 1, "closed": 1],
    "overdue": 1,
]
```

**失败**。理论上这没有重复 key，但可能是我漏看了某个位置。

### v2：逐项 append

```swift
var stats: [String: Any] = [:]
stats["total"] = 3
...
```
**仍失败**。这说明问题可能不在字典字面量本身，而在**类型推断**：
`[String: Any]` 中混入 `[[String: Any]]` 时，Swift 有时会做隐式桥接，
在特定组合下触发同一 trap。

### v3：DemoPayload 助手

抽成 `DemoPayload.ticket(...)` / `.escalationStats(...)`。
**仍失败** —— 因为助手内部仍是字典字面量/逐项赋值，本质没变。

### v4（当前）：完全不写字面量

```swift
var t1: [String: Any] = [:]
t1["id"] = "demo-ticket-1"
...
var items: [[String: Any]] = []
items.append(t1)
```

连数组也用 `var` + `append`，全程零字面量。

---

## 四、尝试过但失败的静态检测器

写了 `_scratch/check_ios_dup_dict_keys.py`，想静态定位重复 key：

| 版本 | 做法 | 结果 |
|---|---|---|
| v1 | 字符串替换成占位符 `"S"` 再统计 | ❌ 849 条误报（key 名丢失） |
| v2 | 保留字符串，按括号深度统计本层 key | ❌ 0 条（同名 key 在不同嵌套层合法） |

**根本困难**：Swift 里
```swift
["a": 1, "b": ["a": 2]]   // ← 两个 "a" 合法，分属不同字典
```
所以「按文本统计 key 出现次数」一定会误判。

**结论**：静态检测不可行，已删除该检查器。

---

## 五、如果 v4 仍失败，下一步

按优先级：

1. **二分回滚**：把 DemoMode 恢复到 `87340f9` 版本（确认可运行），
   然后只加 `/stats` 一个分支，验证；再加 `/demo-ticket-`，再验证。
   逐步定位到具体哪一行。
2. **检查 `DemoMode.payload` 的调用点**：可能有别处（如 `APIClient`）在
   把返回值强制转换为特定类型时触发 trap。
3. **检查是否与 `[[String: Any]]` → `[Any]` 桥接有关**。

---

## 六、教训

1. **静态检查有明确边界**：Swift 的字典字面量重复 key 无法可靠静态检测。
2. **「逐项赋值」不一定能解决问题** —— v2 已经逐项赋值但仍崩溃，
   说明我对根因的理解还不完整。
3. **二分回滚是最可靠的定位手段**，我应该更早用它，而不是连续猜三次。
4. **每次 CI 15–20 分钟**，连续猜错 3 次 = 浪费 1 小时。
   教训：**不确定时先用最小改动验证假设**。

---

## 七、当前状态（诚实口径）

| 项 | 状态 |
|---|---|
| 崩溃存在 | ✅ 已确认（v1/v2/v3 均复现） |
| 根因 | ⚠️ **未完全确定** —— 已锁定在 DemoMode 工单数据，但具体行未定位 |
| 修复 | ⏳ v4 已推送，**未验证** |
| 静态门禁 | ✅ 23 / 23 |
| 编译 | ✅ 上一版 BUILD SUCCEEDED |

**不能写成「崩溃已修复」。**
