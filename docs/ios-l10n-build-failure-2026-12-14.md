# iOS 编译失败排查记录（2026-12-14 第八轮）

> 本轮没有推进功能，**全部时间用于定位并修复两个编译失败**。
> 记录下来，因为这两个坑都很隐蔽。

---

## 一、现象

上一轮补 L10n key 后，CI 持续 `BUILD FAILED`，报错位置指向 `L10n.swift:15`：

```
L10n.swift:15:56: error: expected ']' in dictionary type
L10n.swift:16:9: error: expected declaration
```

后来变成：

```
L10n.swift:15:60: error: cannot assign to immutable expression of type '[String : [String : String]]'
L10n.swift:111:13: error: cannot convert value of type '()' to specified type '[String : [String : String]]'
```

**报错行号（15）与实际故障行号（111）不一致**，是这次排查最耗时的原因。

---

## 二、根因 1：残留的 `.swift.bak` 文件造成重复定义

远端仓库里混进了：

```
hardware/ios/LingdongKangyang/LingdongKangyang/Core/L10n.swift.bak_stale_071051
```

这个文件**后缀是 `.swift`**（`.bak_stale_071051` 在 `.swift` 之后），
而 `project.yml` 的 sources 是 `- path: LingdongKangyang`（整目录），
XcodeGen 会把**所有 `.swift` 结尾的文件**都当源文件编译。

该文件内部同样定义了 `enum L10n`，于是：
- `L10n.swift` 定义一次
- `L10n.swift.bak_stale_071051` 又定义一次
- → **重复定义**，但 Swift 编译器先报的是第 15 行的字典类型问题（具迷惑性）

**怎么来的**：我用 `robocopy /MIR` 把本地目录同步到 CI worktree，
本地有备份文件，就被一起带进去了。

**修法**：
1. 删除该文件（`git rm` + 本地删除）；
2. 新增门禁 `check_ios_stray_files.py`：扫 `hardware/ios` 下的
   `.bak` / `.orig` / `.tmp` / `.stale` / `~` / `.DS_Store`，
   发现即失败；
3. `robocopy` 命令加 `/XF "*.bak*"` 排除。

---

## 三、根因 2：插入脚本把 `= [` 插到了错误位置

删除 `.bak` 后，错误变成 `L10n.swift:111`：

```swift
            "my": "One per line: title|summary|outcome"
        ],] = [                        ← 多余的 `] = [`
        "tab.today": [
```

**怎么来的**：上一轮我用脚本往 `table` 里插 8 个新 key。
脚本逻辑是「找到 table 的闭合 `]`，在它前面插入」，
但它**把 `]` 之后紧跟的 ` = [` 一起截断了**，
于是新 key 插进来后，原本的 `= [` 残留在了第 111 行。

因为我先手工修过一次第 15 行（补回 ` = [`），
结果变成「第 15 行正确 + 第 111 行多余」，两个错误叠加。

**修法**：删除第 111 行残留的 `] = [`。

---

## 四、给检查器的补强

原有 `verify_l10n_struct.py` 只统计**括号总数是否配平**，
而 `],] = [` 这种错误括号总数仍然配平，所以**抓不到**。

补充规则：
1. 检测 `] = [` / `],] = [` 这类「数组闭合后紧跟赋值」的模式
   —— 但要**排除合法的 `static let table: [...] = [` 声明行**（初版误报了它）；
2. 检测 `table` 声明完整性；
3. key 数下限 600（表被破坏时通常数量会骤降）。

---

## 五、当前状态（诚实口径）

| 项 | 状态 |
|---|---|
| 残留 `.bak` 文件 | ✅ 已从本地与远端删除 |
| `L10n.swift:111` 多余 `] = [` | ✅ 已删除，**远端已确认** |
| 本地结构门禁 | ✅ PASS（667 key / 括号配平 / 无多余拼接） |
| **CI 编译结论** | ⏳ **未拿到** —— 最后一次日志仍是修复前的 `07:37` 构建 |

**不能写成「已编译通过」。** 远端代码已确认修好，但 CI 尚未跑完该提交。

---

## 六、教训

1. **`robocopy /MIR` + 整目录 sources 是危险组合** ——
   任何一个 `.swift` 结尾的备份文件都会进编译。
2. **Swift 报错行号可能指向类型声明的开头，而不是真正的语法故障点** ——
   本例报 15 行，实际在 111 行。
3. **括号总数配平 ≠ 语法正确** —— `],] = [` 就是反例。
4. **手工修一处、脚本又改一处，会产生叠加错误** ——
   这次是两个错误叠在一起，导致我一度以为修复没生效。
