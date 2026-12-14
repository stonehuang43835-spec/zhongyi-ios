# iOS 编译恢复 + 工单页重写（2026-12-14 第九轮）

---

## 一、里程碑：连续 8 轮编译失败后恢复

```
** BUILD SUCCEEDED **    (2026-12-14 08:45 UTC, ci-logs 提交 08:45:57)
```

这个成功覆盖了三个叠加的编译错误修复（详见 `ios-l10n-build-failure-2026-12-14.md`）：

| # | 错误 | 根因 | 修法 |
|---|---|---|---|
| 1 | `expected ']' in dictionary type`（报 15 行） | `.swift.bak` 残留文件重复定义 `enum L10n` | 删除 + 新增残留文件门禁 |
| 2 | `cannot assign to immutable expression`（报 15/111 行） | 插入脚本截断了 ` = [`，产生 `],] = [` | 删除残留 + 门禁检测该模式 |
| 3 | `extra argument in call`（84 行） | `fieldLabel` 只接受 1 个参数 | hint 移到 `InputField` placeholder |

> **注意**：该次 BUILD SUCCEEDED 覆盖的是 `8ede86e`，
> 而工单页重写（`e05bfe6`）的构建尚在进行中，**不能把两者混为一谈**。

---

## 二、本轮主要工作：工单页功能重写

### 发现过程（逐页元素比对的直接产出）

`coachescalations` 覆盖率只有 **10.9%**（iOS 8 个元素 / Android 55 条文案）。
核实后确认**是实质功能缺失，不是文案差异**：

| 功能 | Android | iOS 原实现 |
|---|---|---|
| 工单统计（总数/待处理/处理中/已关闭） | ✅ | ❌ |
| 状态筛选（全部/待处理/处理中/已关闭） | ✅ | ❌ |
| 工单详情（创建时间/处理人/联系方式/SLA/逾期） | ✅ | ❌ |
| 处理记录时间线 | ✅ | ❌ |
| 处理备注（**必填**，≤2000 字） | ✅ | ⚠️ 仅输入框 |
| 处理结论（可选，≤500 字） | ✅ | ❌ |
| 认领 | ✅ | ✅ |
| 关闭 | ✅ | ✅ |

**规模对比**：Android `CoachEscalationsActivity` **918 行 / 12 个方法**，
iOS 原实现 **234 行**。

### 重写内容

新增/重写两个文件：
- `Features/Coaches/CoachEscalationsManageView.swift`（视图，约 470 行）
- `Features/Coaches/CoachEscalationRow.swift`（Model + 行数据，约 250 行）

对齐的接口（与 Android 完全一致）：
```
GET   /api/v1/clinical/escalations?status=&page=&page_size=
GET   /api/v1/clinical/escalations/stats?scope=all
GET   /api/v1/clinical/escalations/{id}
POST  /api/v1/clinical/escalations/{id}/assign
POST  /api/v1/clinical/escalations/{id}/notes
PATCH /api/v1/clinical/escalations/{id}
```

新增 **39 个 L10n key**（10 语言齐全）。

---

## 三、本轮踩的坑：L10n 插入脚本连错两次

这是同一类错误犯了两次，值得记下来：

| 版本 | 做法 | 结果 |
|---|---|---|
| v1 | 在 table 闭合 `]` 前插入 | ❌ 截断 ` = [` → `],] = [` |
| v2 | 用方括号配对定位最外层 | ❌ 定位到内层，仍产生 `] = [` |
| v3 | **在最后一个条目行 `        ],` 之后追加** | ✅ 成功 |

**教训**：往一个 6800 行、嵌套字典的 Swift 字面量里插内容，
**不要试图定位「结构的边界」**，而应定位「最后一个已知格式的条目行」，
在它之后追加。边界定位容易错在内层。

已把 `] = [` 模式加入 `verify_l10n_struct.py` 门禁（排除合法的 `static let` 声明行）。

---

## 四、当前状态（诚实口径）

| 项 | 状态 |
|---|---|
| 三处编译错误修复 | ✅ **BUILD SUCCEEDED**（08:45 UTC，已确认日志无 error） |
| 工单页重写 | ⏳ **已推送 `e05bfe6`，构建尚在进行** |
| 静态总门禁 | ✅ 22 / 22 |
| L10n 结构 | ✅ PASS（711 对方括号、无 `] = [`） |
| L10n 引用完整性 | ✅ 587 个引用 key 全部已定义 |
| 登记册 | ✅ `PAGE-014` 已登记，门禁 PASS |

**不能写成「工单页已验证」** —— 它的编译结果未拿到，
更没有截图或交互测试覆盖它。

---

## 五、下一步

1. 等 `e05bfe6` 构建结果，确认工单页重写能编译；
2. 采集工单页的元素清单，确认覆盖率从 10.9% 提升；
3. 扩展元素采集到剩余 56 个页面（当前 14 个）；
4. 真机、后端端到端、i18n 归一仍未做。
