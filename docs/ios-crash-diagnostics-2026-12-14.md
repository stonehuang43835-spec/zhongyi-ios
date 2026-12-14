# iOS 崩溃排查第 12 轮：诊断手段的修正（2026-12-14）

> 上一轮连续猜了 3 次都没修好。本轮改变了策略：**不再猜，改加诊断**。

---

## 一、关键认知修正：之前的诊断信息是无效的

我此前一直用 `print(...)` 打印诊断，但从没在 `uitest-app.log` 里看到过。

**原因**：`print` 只写 **stdout**，而 CI 采集的是 **os_log**
（`xcrun simctl spawn ... log show --predicate 'process == "LingdongKangyang"'`）。
stdout 不进系统日志，所以诊断信息全部丢失。

**修法**：改用 `NSLog`：

```swift
static func payload(for path: String) -> Any? {
    guard isEnabled else { return nil }
    NSLog("[DemoMode] path=%@", path)
    return payloadInner(for: path)
}
```

同时把真正的分发逻辑拆到 `payloadInner` —— 这样诊断打印与业务逻辑解耦，
以后不会因为加日志而影响数据构造。

---

## 二、范围确认：崩溃在 DemoMode，但不在「字典重复 key」

用 `git diff --stat 87340f9..ad69c92` 确认：崩溃起始提交只改了 `DemoMode.swift`。

但**新写的扫描器**（`_scratch/scan_startup_dicts.py`）对启动必经的 4 个文件
（`AppDelegate` / `LingdongKangyangApp` / `SessionStore` / `DemoMode`）做了
「同层重复 key」精确扫描：

```
=== AppDelegate.swift (78 行) ===        未发现同层重复 key
=== LingdongKangyangApp.swift (104 行) === 未发现同层重复 key
=== SessionStore.swift (184 行) ===      未发现同层重复 key
=== DemoMode.swift (402 行) ===          未发现同层重复 key
```

**这说明 v4（纯 var+逐键赋值）已经没有字面量重复 key 了。**
那么 `Dictionary.swift:840` 这个 Fatal 要么来自旧构建，
要么只是崩溃的表象之一，不是真正根因。

---

## 三、另一个重要发现：崩溃不是「启动瞬间」

`uitest.log` 显示每条用例的时间线：

```
t = 16.57s  Waiting 0.4s for Any (First Match) to exist
t = 17.99s  Checking existence of ... (retry 1)
t = 19.00s  Collecting debug information to assist test failure triage
t = 20.42s  error: com.ldityun.kangyang crashed in <external symbol>
```

**测试在 16–19 秒时仍在正常轮询元素** —— 说明 App **曾经启动并运行过一段时间**，
崩溃发生在**渲染/取数过程中**，不是启动瞬间。

---

## 三·补 第三个发现：诊断日志被 `tail -200` 冲掉了

v4（`1f077c2`）的 `uitest-app.log` 里 **`[DemoMode]` 一条都没有**，
我一度据此判断「崩溃发生在 DemoMode 之前」。

查 workflow 才发现采集命令是：

```bash
xcrun simctl spawn "$DEVICE" log show --last 10m \
  --predicate 'process == "LingdongKangyang"' | tail -200 >> shots/uitest-app.log
```

**`tail -200` 只保留最后 200 行。** 崩溃时 UIKit 会刷出大量
`BackgroundTask` / `xpc` / `FrontBoard` 日志，把 App 自己打的诊断全冲掉。
所以「NSLog 为 0 条」**不能推断崩溃在 DemoMode 之前** —— 那是日志被截断的假象。

**修法**（`ecc72ec`）：
```bash
# 不再 tail，改为按关键词过滤
| grep -a -E 'DemoMode|Fatal error|Dictionary|crash|Exception|precondition' \
  >> shots/uitest-app.log
# 另外单独保存一份未被污染的 DemoMode 日志
| grep -a -F '[DemoMode]' > shots/demomode.log
```

---

## 三·补 2 Fatal 仍在，且 v4 逐项赋值没消除它

v4 的 `uitest-app.log` 里依然有：

```
Swift/Dictionary.swift:840: Fatal error: Dictionary literal contains duplicate keys
```

出现 2 次（pid 42746 / 46186），时间是 10:55 / 10:56。

**这说明 v4「纯 var + 逐键赋值」并没有消除该 Fatal** ——
所以要么根因不在我改的那段代码里，
要么这个 Fatal 与测试失败**不是同一个原因**（26 条测试失败，只有 2 次 Fatal）。

---

## 四、已排除的假设

| 假设 | 排除方式 | 结论 |
|---|---|---|
| DemoMode 工单数据有重复 key | `scan_startup_dicts.py` 对 4 个启动必经文件做同层 key 扫描 | ❌ 未发现 |
| `AppDelegate` 有字典字面量 | 全文 78 行通读 | ❌ 无字面量 |
| `CoachEscalationRow` 有重复 key | 扫描 | ❌ 只有 `["text": note]`、`["status":..., "note":...]` 两处单/双键，无重复 |
| 崩溃在启动瞬间 | 测试时间线显示 16–19s 仍在轮询 | ❌ 跑过一段时间才崩 |

---

## 五、本轮的真正产出：可复现的诊断通道

已推送 `ecc72ec`，下一轮可以用这条命令直接拿到崩溃前最后一个 `path`：

```powershell
git fetch ios-public ci-shots:refs/remotes/ios-public/ci-shots --force --depth=1
git show refs/remotes/ios-public/ci-shots:ci-shots/demomode.log | Select-Object -Last 30
```

这是**第一次**有了不被日志截断影响的诊断数据源。

---

## 六、状态（诚实口径）

| 项 | 状态 |
|---|---|
| 编译 | ✅ BUILD SUCCEEDED（`1f077c2`，11:04 UTC） |
| 崩溃是否修复 | ❌ **未修复** —— 26 条测试仍全部失败，v4 也未消除 Fatal |
| 根因 | ⚠️ **未确定** —— 已排除字典重复 key / AppDelegate / CoachEscalationRow / 启动瞬间崩溃 |
| 新增诊断通道 | ✅ `ecc72ec` 已推送（不截断的 demomode.log） |
| 静态门禁 | ✅ 23 / 23 |

**不能写成「崩溃已修复」。**

---

## 七、这一轮的教训

1. **`print` 在 CI 里等于没打印** —— os_log 与 stdout 是两条通道。
2. **`tail -200` 会让诊断数据完全丢失** —— 采集日志时不能用 tail 截断。
3. **「NSLog 为 0 条」不能作为「没执行到」的证据**，除非确认日志未被截断。
4. **连续猜 3 次是浪费**（每轮 15–20 分钟）—— 应先加诊断、拿到证据再改。
5. **26 条测试失败 vs 只有 2 次 Fatal** —— 这两个数字不匹配，
   说明我可能一直在追错的东西。**这是下一轮首先要澄清的**。
