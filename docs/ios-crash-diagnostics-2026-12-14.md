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

这个认知很重要：此前我一直按「启动即崩溃」排查，方向可能偏了。

---

## 四、本轮的可复现诊断方案

已推送 `f61fd1a`：
1. `NSLog("[DemoMode] path=%@", path)` 在入口打印；
2. 诊断与业务逻辑分离（`payload` / `payloadInner`）。

**预期**：下一轮从 `ci-shots/uitest-app.log` 里 grep `DemoMode`，
即可看到崩溃前最后处理的 path，从而直接定位到具体分支。

```powershell
# 复现命令
git fetch ios-public ci-shots:refs/remotes/ios-public/ci-shots --force --depth=1
git show refs/remotes/ios-public/ci-shots:ci-shots/uitest-app.log | Select-String 'DemoMode'
```

---

## 五、状态（诚实口径）

| 项 | 状态 |
|---|---|
| 编译 | ✅ BUILD SUCCEEDED（`1f077c2`，11:04 UTC） |
| 崩溃是否修复 | ❌ **未修复** —— `ci-shots` 仍停在旧 run，测试结果未拿到 |
| 根因 | ⚠️ 已缩小到 DemoMode，但**不是**字典重复 key（扫描已排除） |
| 新增诊断 | ✅ `f61fd1a` 已推送，待验证 |
| 静态门禁 | ✅ 23 / 23 |

**不能写成「崩溃已修复」。**

---

## 六、我这一轮的教训

1. **`print` 在 CI 里等于没打印** —— os_log 与 stdout 是两条通道。
   之前所有 `print` 诊断都是白打的。
2. **连续猜 3 次是浪费** —— 每轮 15–20 分钟，共浪费约 1 小时。
   正确做法是**先加诊断、拿到证据再改**。
3. **「启动即崩溃」的判断可能是错的** —— 测试时间线显示 App 跑过 16 秒。
4. **写不出静态检测器时，运行期诊断更可靠**。
