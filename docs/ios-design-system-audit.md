# iOS 设计系统一致性巡检（2026-12-02）

对象：`hardware/ios/LingdongKangyang/LingdongKangyang/Features` 下 **39 个页面文件**。
方法：对全部 Swift 源做静态扫描（颜色/组件/导航标题/硬编码中文），再人工复核例外项。

## 一、扫描结果

| 检查项 | 结果 |
|---|---|
| 裸颜色（`Color(.)`、`.black`、`.gray`、`Color(` 背景） | **0 处**，全部走 `Tokens.*` |
| 使用 `HeroCard` 卡片 | 36 / 39 页；3 个例外均为有意设计 |
| 使用共享组件（Chip / GhostButton / IconCircle / NavigationLink） | 38 / 39 页 |
| 裸 `Button {}`（无共享样式的自定义按钮） | 改造前 1 处（健康档案周期胶囊），**已改为 `SegmentPills`** |
| 缺 `navigationTitle` | 3 页，均为有意（见下） |

## 二、例外项（判定为合理，不计为不一致）

| 页面 | 例外 | 理由 |
|---|---|---|
| `ChatTabView` | 不使用 HeroCard | 对话气泡是自定义结构，用普通卡片会破坏聊天气泡语境 |
| `VoiceSheet` | 无 navigationTitle、无 HeroCard | 全屏实时语音页，自带「小安在听」头部与关闭按钮 |
| `ShareCardView` | 无 HeroCard | 分享卡本身就是一张可导出的卡片画布 |
| `LoginView` | 无 navigationTitle | 根视图，无导航栈 |
| `HomeTabView` | 无 navigationTitle | 自定义问候头，工具栏显式隐藏 |

## 三、本轮新增共享组件

| 组件 | 用途 | 已迁移 |
|---|---|---|
| `PageHeader(eyebrow:title:subtitle:)` | 统一「eyebrow + 大标题 + 副标题」页头，对应 Android 的 `MY CARE ARCHIVE` / `MEMBERSHIP` 风格 | 新建，供后续页面接入 |
| `SegmentPills<Item>` | 统一横向胶囊切换（选中实心紫、未选中白底描边） | 档案 Tab（档案/体检/家人/设备）、会员中心（个人/家庭）、历史健康档案（日/周/月/年） |

## 四、本地化缺口（按文件统计硬编码中文）

| 文件 | 硬编码中文字符串数 |
|---|---|
| `ArchiveTabView` | 42 |
| `ClinicalToolsView` | 41 |
| `DevicesView` | 41 |
| `RecordsCenterView` | 38 |
| `MembershipView` | 35 |
| `FamilyView` | 32 |
| `MetricDetailView` | 31 |
| `ReferralView` | 29 |
| `LegalView` / `ProfileTabView` | 27 / 27 |
| 其余页面 | 均 < 25 |

当前 `L10n` 共 **47 key × 10 语言**；上述合计约 **430 条**中文尚未抽取。

## 五、后续一致性待办

1. ~~把 `PageHeader` 接入仍用裸标题的页面~~ ✅ 已完成两批：临床工具、历史问询、全部服务、后台监测、预警、隐私、知情同意、女性健康、日报、语音指令上报；
2. 本地化按文件分批抽取，优先 4 个 Tab 与 20 个已比对页面；
3. 每个接入改动都走 `tools/ios_public_sync.ps1` 编译 + 截图复核。

## 结论

- 设计系统层面**没有发现裸色值或不一致的中心色**，色板与卡片/按钮组件使用率接近 100%；
- 唯一的结构性不一致是分段胶囊有 3 份重复实现，本轮已收敛为 1 个共享组件；
- 本地化是当前最大缺口（47 / 约 480 条），后续按文件推进。
