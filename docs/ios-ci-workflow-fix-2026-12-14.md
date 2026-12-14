# iOS 编译验证工作流修正（2026-12-14 第十轮）

> 本轮没推进功能，而是**修好了「怎么可靠地读 CI 结果」**，
> 以及**把编译错误提前到静态门禁能发现的范围**。

---

## 一、坑 1：`FETCH_HEAD` 被覆盖，读错分支（这个坑我踩了两次）

`git fetch <remote> <branch>` 会**覆盖** `FETCH_HEAD`。
所以这种顺序会读错：

```powershell
git fetch ios-public main --depth=1       # FETCH_HEAD → main
git show FETCH_HEAD:ci-logs/last-build.log   # ← 报 "path does not exist"
```

更糟的是：如果先 fetch `ci-logs` 再 fetch `main`，
`FETCH_HEAD` 指向 main，`git show FETCH_HEAD:ci-logs/...` 也会失败，
但用 `git log -1 FETCH_HEAD` 看 message 却是源码提交的 message —— **看起来像读对了**。

**根因判断失误**：我曾以为「ci-logs 的 message 是 e05bfe6 = 工单页构建已跑完」，
实际那是 main 分支的提交。

**修法**：新增 `_scratch/read_ci_log.py`，**用显式远端跟踪引用**
（`refs/remotes/ios-public/ci-logs`）而不是 `FETCH_HEAD`：

```python
git("fetch", "ios-public", "ci-logs:refs/remotes/ios-public/ci-logs", "--force", "--depth=5")
log = git("show", "refs/remotes/ios-public/ci-logs:ci-logs/last-build.log")
```

从此不会再读错。

---

## 二、坑 2：`Tokens.white` 不存在

工单页重写时用了 `Tokens.white`，但 `Tokens` 里没有这个成员：

```
CoachEscalationsManageView.swift:139:79: error: type 'Tokens' has no member 'white'
CoachEscalationsManageView.swift:173:53: error: type 'Tokens' has no member 'white'
```

`Tokens` 的 18 个真实成员：

```
background, border, card, chipBorder, green, hermes, ink, lavender,
muted, padding, purple, purpleDeep, purpleSoft, radius, soft, sub,
tileBorder, tileFill
```

卡片底色就是 `Color.white`，对应 **`Tokens.card`**。

**修法**：`Tokens.white` → `Tokens.card`（2 处）。

**新增门禁** `check_ios_tokens.py`：从 `DesignSystem/Tokens.swift` 解析真实成员，
与全仓 `Tokens.xxx` 引用求差集。这类错误现在能在本地 1 秒发现，不用等 15 分钟 CI。

---

## 三、本轮的工程价值

| 之前 | 现在 |
|---|---|
| 读 CI 日志靠 `FETCH_HEAD`，读错分支 2 次 | 显式 ref，不会错 |
| `Tokens.xxx` 写错要等 CI 15 分钟 | 本地门禁 1 秒发现 |
| 门禁 21 项 | **23 项** |

累计把下列「只能靠 CI 发现」的错误类型，提前到本地门禁：

| 检查器 | 对应 CI 错误类型 |
|---|---|
| `check_ios_stray_files.py` | `.swift.bak` 重复定义 |
| `verify_l10n_struct.py` | L10n 结构破坏 / `] = [` 拼接 |
| `check_ios_tokens.py` | `Tokens` 成员不存在 |
| `check_swift_line_join.py` | 语句粘连 |
| `check_swift_dup_types.py` | 类型重复声明 |
| `check_swift_compile_hazards.py` | private init / 条件编译 / 键路径 |
| `check_swift_complex_expr.py` | 类型推断超时 |

---

## 四、当前状态（诚实口径）

| 项 | 状态 |
|---|---|
| 工单页重写（635 行） | ✅ 代码完成 |
| `Tokens.white` 错误 | ✅ 已修（`87340f9`） |
| 静态总门禁 | ✅ **23 / 23** |
| **CI 编译结论** | ⏳ **未拿到** —— 最后一次日志仍是 `Tokens.white` 那版的 `BUILD FAILED` |

**不能写成「工单页已编译通过」。**

---

## 五、待办

1. 等 `87340f9` 的构建结果；
2. 工单页元素采集，确认覆盖率从 10.9% 提升；
3. 扩展元素采集到剩余 56 个页面；
4. 真机、后端端到端、i18n 归一。
