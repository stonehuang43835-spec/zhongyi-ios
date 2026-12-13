# iOS 编译验证报告（2026-12-14）

> 本文是 `docs/ios-parity-progress-2026-12-13.md` 的**验证证据补充**。
> 在此之前，iOS 改动一直处于「未编译」状态（Windows 无 Xcode）。
> 本轮通过 CI 拿到了**真实编译结论**。

---

## 一、结论

**`BUILD SUCCEEDED`** —— 19 个新页面 + 协议扩展 + L10n（659 key）全部通过 Xcode 编译，
**且是在接口契约修正之后重新构建通过的版本**。

| 项 | 值 |
|---|---|
| CI 平台 | `macos-latest` · Xcode 26.6 · iOS SDK 26.5 · deployment target 16.0 |
| 最终结果 | **BUILD SUCCEEDED** |
| 最终校验时间 | 2026-12-13 22:36:28 UTC |
| 编译单元确认 | 8 个新文件全部出现在编译日志中（True） |
| 警告 | 309（均为既有 AppIntents/链接期提示，无我方新增 error） |
| **接口契约核对** | **75 / 75 路径全部匹配后端真实路由** |

---

## 一·补 接口契约核对（本轮新增的独立验证）

编译通过不代表接口对。因此额外做了「iOS 里每个 `/api/v1/...` 路径 vs 后端路由表」的逐一比对
（`_scratch/check_ios_api_contracts.py`），发现并修正了 **3 处推定错误**：

| iOS 原写法 | 后端真实情况 | 修正 |
|---|---|---|
| `POST /escalations/{id}/claim` | **不存在**；真实是 `POST /escalations/{id}/assign` | 改为 assign |
| `POST /escalations/{id}/close` | **不存在**；真实是 `POST /escalations/{id}/notes` + `PATCH /escalations/{id}`（body 带 `status`） | 改为两步 |
| `POST /professional/apply` | **不存在**（只有 register/login/me/logout） | 改为 `PUT /professional/profile` 带 `status=pending` |
| `PUT /voice/wake-phrase` | **不存在**（后端无唤醒词接口） | 改为纯本地存储，并在代码注释与页面文案说明「换机需重设」 |

**结果**：`未匹配到后端路由: 0`（75 条路径全部命中）。

> 这三处若不做核对，编译照样成功，但运行时会 404 —— 属于「编译通过但功能不通」的典型陷阱。

---

## 二、从「失败」到「成功」的完整修复链路

这不是一次通过，CI 逐轮暴露了 **8 类真实编译错误**，每一类都已修复：

| # | CI 报错 | 根因 | 修法 |
|---|---|---|---|
| 1 | `CoolWearWearableService does not conform to protocol` / `UnavailableWearableService ...` | 给 `WearableService` 协议加了方法，实现类没补 | 两个实现类补齐 `connect(mac:)`、`measureBloodPressure()`、`measureTemperature()` |
| 2 | `L10n.swift: unterminated string literal`（多处） | 批量插入 key 时，值里的 `\n` 写成**真实换行**，Swift 字符串不能跨行 | 脚本把 110 处断裂行的真实换行替换为 `\n` 转义，659 key 全部保留 |
| 3 | `CoolWearWearableService.swift:53: consecutive statements must be separated by ';'` | 一次空操作编辑把 `startObserving()` 并到了上一行 | 拆行 |
| 4 | `cannot find type 'WearableDevice'`（多处） | 重写 `WearableService.swift` 时**误删**了 `WearableDevice` / `WearableError` 两个类型 | 恢复两个类型定义 |
| 5 | `invalid redeclaration of 'GhostButtonLabel'` | 同一文件里被定义了两次 | 删重复 |
| 6 | `'CloudVoice' initializer is inaccessible due to 'private'` | `CloudVoice` 是 `private init()`，必须用 `.shared` | 改用 `CloudVoice.shared` |
| 7 | `'async' call in a function that does not support concurrency` | `QwenVoiceClient.start()` 是 `async -> Bool`，未 await | 包进 `Task` 并处理返回值 |
| 8 | `extra argument 'currentPassword' in call` | `DevicePwdSetupView` 持 `WearableService` 静态类型，但协议里没有这个重载 | 把重载加进协议 + 提供默认实现 |
| 9 | `unable to type-check this expression in reasonable time` | 三层嵌套三元 + 字符串拼接超出类型推断 | 抽成 `uploadStatusText()` 方法 |

**关键教训**：前 8 类错误**静态门禁全部查不出**（括号配平、L10n 引用、视图↔模型一致都通过），
只有真实编译器能发现。这印证了 `hardware/ios/AGENTS.md` 的规则：
**Windows 上不得写成「已验证/已编译」，结论只能来自 CI。**

---

## 三、为此新增的 4 个静态检查器

CI 每轮约 9 分钟，为减少往返，把已暴露的错误类型固化成静态检查：

| 脚本 | 检测什么 | 本轮实测 |
|---|---|---|
| `_scratch/check_swift_line_join.py` | 两条语句粘连在一行（`}  identifier`） | 0 处 |
| `_scratch/check_swift_dup_types.py` | 重复类型声明（识别 `#if/#else` 与嵌套，避免误报） | 0 处 |
| `_scratch/check_swift_compile_hazards.py` | ① private init 被直接实例化 ② `#if canImport` 内类型在条件外引用 ③ 键路径比较 `\.x ==` | 0 处 |
| `_scratch/check_swift_complex_expr.py` | 易触发类型推断超时的长表达式 | 0 处 |

> 这些检查器**不能替代编译**，只是把已知错误类型的发现成本从 9 分钟降到 1 秒。

---

## 四、可复现命令

```powershell
# 1) 同步源码到 CI 仓库并推送（触发 macos-latest 构建）
#    注意：脚本从 master 检出 iOS 文件，而本轮改动在 feat/contract-layer 分支，
#    因此改用「基于远端 main 的 worktree + robocopy 覆盖」的方式推送。
robocopy "hardware\ios\LingdongKangyang\LingdongKangyang" `
         "D:\DSH\_ios_manual\hardware\ios\LingdongKangyang\LingdongKangyang" /MIR
cd D:\DSH\_ios_manual
git add hardware/ios
git commit -m "ci: ..."
git push ios-public HEAD:main

# 2) 取回 CI 日志
cd D:\DSH\zhongyi
git fetch ios-public ci-logs --depth=1
git show FETCH_HEAD:ci-logs/last-build.log | Select-String 'BUILD SUCCEEDED|error:'
```

**注意**：`tools/ios_public_sync.ps1` 用 `git checkout master -- hardware/ios`，
所以它只会同步 **master 分支**的 iOS 文件。改动在其它分支时，脚本会报 `No changes`。
本轮因此改用 worktree + robocopy 的方式，已验证可用。

---

## 五、仍然未做的验证

| 项 | 状态 |
|---|---|
| 真机 / 模拟器运行 | ❌ 未做 |
| 各页面交互流程实测 | ❌ 未做 |
| 截图对比（`-Shots`） | ❌ 未做 |
| 专业端登录 → 工作台 → 工单闭合全流程 | ❌ 未做（路由已核对，但未端到端点过） |

**编译通过 + 路由核对通过 ≠ 功能正确。** 本轮证明了两件事：
① 代码能构建；② 调用的接口都真实存在。
但**不证明**「行为与 Android 一致」—— 那需要真机逐页点。

---

## 六、给下一轮的清单

1. **触发截图构建**：`powershell -File tools\ios_public_sync.ps1 -Shots`，
   用 `ci-shots` 分支的截图与 Android 截图逐页比对布局。
2. **真机/模拟器跑一遍专业端**：登录 → 工作台四统计 → 认领工单 → 写备注关闭 → 资料提交认证。
3. **核对后端** `PUT /professional/profile` 是否接受 `status` / `submit_review` 字段
   （本轮按合理推断写入，后端 `account_service` 是否会拒绝需实测）。
4. **i18n 归一**：`L10n`(659) vs `xcstrings`(1976) 两套并存，需定一个。

### 六·补 截图路由已接通（本轮补做）

原 CI 截图只覆盖 39 个**旧路由**，19 个新页面**完全没有布局证据**。根因有两处：

| 缺口 | 说明 | 修法 |
|---|---|---|
| `demoDestination` 无对应 case | `HomeTabView.demoDestination(_:)` 的 switch 里没有新页面，`-demoRoute medication` 会落到「未知演示页面」 | 新增 16 个 case（本地 `a8fe1a5`） |
| CI workflow 的 `CORE_ROUTES` 是硬编码列表 | 不含新路由 → 循环里根本不会截这些页 | 把 16 个路由追加进 `.github/workflows/ios.yml` 的 `CORE_ROUTES`（CI 仓库） |

新增的截图路由：`medication consultationchat extrametric wearable otherservices familycare
background userescalation elderlocationhome anomaly wakephrase capabilityprobe
coachlogin coachworkbench coachconsultations coachescalations coachprofile`

> 注意：`tools/ios_public_sync.ps1` 只同步 `hardware/ios` 与固定的几个 tools 文件，
> **不同步** `.github/workflows/ios.yml`，所以 workflow 改动必须直接在 CI worktree 里提交。

---

## 七、脚本资产（本轮新增，可复用）

| 脚本 | 用途 |
|---|---|
| `_scratch/fix_l10n_v2.py` | 修复 L10n 里被真实换行打断的字符串（保 key 数、校验括号） |
| `_scratch/check_swift_line_join.py` | 语句粘连检测（排除 SwiftUI 尾随闭包标签） |
| `_scratch/check_swift_dup_types.py` | 重复类型检测（识别 `#if/#else` 与嵌套作用域） |
| `_scratch/check_swift_compile_hazards.py` | private init / 条件编译类型 / 键路径比较 |
| `_scratch/check_swift_complex_expr.py` | 类型推断超时风险表达式 |
| `_scratch/check_ios_api_contracts.py` | **iOS 路径 vs 后端路由表逐一比对**（本轮抓到 3 个 404） |
