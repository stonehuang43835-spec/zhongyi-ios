# iOS 启动崩溃根因确认：L10n 表重复 key（2026-12-14 第十三轮）

> **折腾了 6 轮 CI（约 3 小时）才找到的真正根因。**
> 记录完整排查路径，因为每一环都值得记住。

---

## 一、根因

`Core/L10n.swift` 的 `table` 是**字典字面量**：

```swift
private static let table: [String: [String: String]] = [
    "tab.today": [...],
    ...
]
```

而我分两批插入工单相关 key 时，**有 3 个 key 被插了两次**：

```
coach.esc.overdue   出现 2 次
coach.esc.contact   出现 2 次
coach.esc.claim     出现 2 次
```

Swift 对字典字面量的重复 key 会在**运行期 trap**：

```
Swift/Dictionary.swift:840: Fatal error: Dictionary literal contains duplicate keys
```

**为什么是「启动即崩溃」**：`L10n.table` 是 `static let`，
**App 启动时就会初始化整张表** → 立即 trap → 进程死亡。

**为什么编译期不报错**：Swift 允许字典字面量重复 key（后值覆盖前值），
只有在 `Dictionary.init(dictionaryLiteral:)` 检测到重复时才 trap。

---

## 二、完整排查路径（每一环都是弯路）

| 轮次 | 假设 | 验证方式 | 结果 |
|---|---|---|---|
| 1 | DemoMode 大段字面量有重复 key | 改写为逐项赋值 | ❌ 仍崩 |
| 2 | 类型推断问题 | 再改一版 | ❌ 仍崩 |
| 3 | 抽成 DemoPayload 助手 | 重构 | ❌ 仍崩 |
| 4 | 完全不写字面量 | 纯 var+赋值 | ❌ 仍崩 |
| 5 | 回滚 DemoMode 到「已知可用」版 | 二分 | ❌ **仍崩** → 排除 DemoMode |
| 6 | **L10n 表** | 统计顶层 key 出现次数 | ✅ **3 个重复** |

### 几个关键转折点

**转折 1：`demomode.log` 是空的**

我加了 `NSLog("[DemoMode] path=%@", path)`，并修好了日志采集（去掉 `tail -200`），
但 `demomode.log` **一行都没有**。

这说明 `DemoMode.payload` **从未被调用** → 崩溃发生在更早的位置。

**转折 2：回滚 DemoMode 后仍然全崩**

把 `DemoMode.swift` 回滚到崩溃前的 `87340f9` 版本，**26 条测试仍全部失败**。
这彻底排除了 DemoMode。

**转折 3：34 行日志全是 Fatal**

修好采集后，`uitest-app.log` 只剩 34 行，**全部是 `Fatal error`**，
每个不同 PID 一条 —— 即「每次启动都崩、崩在同一个地方」。

**转折 4：统计 L10n 顶层 key**

```python
keys = re.findall(r'^\s{8}"([\w.]+)"\s*:\s*\[', src, re.M)
counts = Counter(keys)
dups = {k: v for k, v in counts.items() if v > 1}
```

结果：`{'coach.esc.overdue': 2, 'coach.esc.contact': 2, 'coach.esc.claim': 2}`

**一击命中。**

---

## 三、修复

删除第 2 次出现的整块（保留第一次定义），共删除 36 行：

```
删除 coach.esc.overdue 的重复块：行 7299-7310
删除 coach.esc.contact 的重复块：行 7311-7322
删除 coach.esc.claim   的重复块：行 7287-7298
```

复查：`key 总数 703 | 去重后 703` → **无重复**。

---

## 四、新增门禁（本地 1 秒可查）

`_scratch/check_l10n_dup_keys.py`，已接入总门禁（第 24 项）：

```python
keys = re.findall(r'^\s{8}"([\w.]+)"\s*:\s*\[', src, re.M)
counts = Counter(keys)
dups = {k: v for k, v in counts.items() if v > 1}
```

**这个检查器本该在第一次插入 key 后就存在。**

---

## 五、为什么之前写的检测器都没抓到

我写过一个全仓「同层重复 key」扫描器（`scan_all_dup_keys.py`），结果是 0。

**原因**：我的扫描器要求 key 在**同一个 `[` ... `]`** 内重复才算。
而 L10n 的结构是：

```swift
"coach.esc.claim": [          ← 第 1 次
    "zh-CN": "认领工单",
    ...
],
...
"coach.esc.claim": [          ← 第 2 次（在不同位置！）
    ...
],
```

这两个 `"coach.esc.claim": [` **不在同一个方括号内**，
而是**在 table 这个大字典的不同位置**。

我的扫描器对每个 `[...]` 单独统计**其直接子键**，
所以永远发现不了「table 里同一个键名出现两次」。

**正确做法**：对 `L10n.table` 这种「已知结构的顶层字典」，
用**行级正则统计 key 出现次数**，而不是括号配对扫描。

---

## 六、教训（每条都很贵）

1. **字典字面量重复 key = 运行期 trap，编译期完全正常。**
   所以 `BUILD SUCCEEDED` 不能证明「能启动」。
2. **`static let` 的初始化在 App 启动时执行** ——
   一张 7000 行的 L10n 表重复一个 key，就能让整个 App 起不来。
3. **我的括号配对扫描器有盲区**：它只看「单个字典内部」的重复，
   看不到「同一个字典里同名 key 出现两次但位置分离」。
4. **二分回滚应该是第一步，不是第六步** ——
   回滚一次就排除了 DemoMode，而我前面猜了 4 次。
5. **修好日志采集比加更多日志更重要** ——
   `tail -200` 让我白等了一轮。
6. **`demomode.log` 为空是关键信号** ——
   它说明「代码没执行到那里」，这比任何 Fatal 信息都直接。

---

## 七、状态

| 项 | 状态 |
|---|---|
| 根因 | ✅ **已确认**：L10n 表 3 个 key 重复定义 |
| 修复 | ✅ 已推送 `32c1866`（删除 36 行重复） |
| 新门禁 | ✅ `check_l10n_dup_keys.py`（总门禁 24/24） |
| 编译 | ✅ 上版 BUILD SUCCEEDED |
| **崩溃是否消失** | ⏳ **待 CI 验证** |

**在拿到 `uitest.log` 的 `0 failures` 之前，不能写成「已修复」。**
