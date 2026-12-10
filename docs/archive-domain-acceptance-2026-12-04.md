# 「档案」域阶段验收（2026-12-04）

> 仅记录本会话有代码/构建/真机证据的内容；iOS 一律未编译。

## 鸿蒙

| 页面 | 证据 | 状态 |
|---|---|---|
| 历史健康档案 | 截图 `_scratch/harmony_archive_r46.jpeg` | eyebrow、summary 合卡、综合分析、每日记录、去指标卡、提示、返回来源页 |
| 家庭健康档案 | 截图 `_scratch/harmony_family_records2.jpeg`、`_scratch/harmony_me_r97b.jpeg` | 成员选择、体检/文档/每日、筛选、上传、详情、全列表 |
| 体检记录 | 真机从家庭进入，返回家庭 | 成员参数、筛选、返回来源页 |
| 健康文档 | 真机从家庭进入，返回家庭 | 解析状态筛选、成员参数、返回来源页 |
| 体检详情/文档详情 | 构建 | 返回来源页已修 |
| 舌象 | 构建 | 返回来源页已修 |
| 指标详情 | 构建 | eyebrow/标题核对，返回来源页已修 |
| 今日日报 | 构建 | eyebrow、康养调理、类型、回显、重置、保存返回已修 |
| 今日康养方案 | 构建 | 标题统一、返回来源页 |
| 每日健康记录 | 真机档案页底部 | 来自 timeline daily_summary |

## iOS（仅代码）

- 历史健康档案：summary/综合分析/每日记录/动态评分/重试
- 家庭健康档案：成员、三块记录、筛选、重试
- 今日情况上报：表单、预填、保存、查看日报
- 日报：编辑入口
- 今日方案：已有六段

## 仍未完成

- iOS 全部未编译/未真机
- 档案页空态只在无数据账号未完整模拟
- 体检/文档列表与 Android `RecordsCenter` 视觉/交互未逐项比对
- 每日记录点击详情未做
- 多成员真机回归（测试账号仅一个成员）
- 语音/AI 等跨模块联动未回归

## 结论

「档案」域核心页已对齐，不能标记整体完成；剩余是 iOS 验证、空态/视觉细节和多成员回归。


## Round 101：每日记录可展开

- 家庭记录中心「每日健康记录」行可点击展开/收起摘要。
- 摘要为空显示「暂无摘要」，不再只有一行标题。
- 构建通过（22s 增量）；未真机验证（测试账号暂无每日汇总）。
- 仍不是完整详情页；只展开 timeline summary。


## Round 102：iOS 每日记录展开

- `FamilyRecordsView` 新增 `expandedDailyKey`，点击每日记录展开/收起 `summary`。
- 空摘要显示「暂无摘要」。
- Swift 结构审计 7/7 PASS（非编译）。


## Round 103：iOS 每日行抽取

- 把 `FamilyRecordsView` 每日记录行从 ForEach 内联抽成 `dailyRow(_:)`，避免 ResultBuilder 内声明局部变量。
- Swift 结构审计 7/7 PASS（非编译）。


## Round 104：iOS 上报页日期

- `DailyReportFormView` 头部增加「今天 · yyyy-MM-dd」。
- 与 Android 日报页日期行对齐。
- 未编译验证（Windows 无 Xcode）。


## Round 105：iOS 工程包含性检查

- `project.yml` target sources 为整个 `LingdongKangyang` 目录，新增 Swift 文件无需手动登记，XcodeGen 重新生成时会包含。
- `Core/strategy_matrix_v1.json` 位于 sources 路径下，XcodeGen 会作为资源处理；需在 Mac 上 `xcodegen generate` 后确认 Copy Bundle Resources。
- 仍未编译；本项只是工程包含性检查。


## Round 106：症状程度枚举统一

- Android 提交值为 `light/moderate/severe`；鸿蒙/iOS 原来提交「轻/中/重」，三端口径不一致。
- 修复：
  - 鸿蒙 `drSeverityCanonical` 改为 `['light','moderate','severe']`，界面仍显示中文
  - 旧数据「轻/中/重」加载时归一化
  - iOS 表单 severity 值改为 light/moderate/severe，显示中文；预填兼容旧中文值
- 鸿蒙构建通过（22s 增量）；iOS 未编译。


## Round 107：活动/症状枚举统一

- Android 活动 9 项英文值（walk/brisk_walk/jog/tai_chi/baduanjin/square_dance/housework/cycling/stretch），
  鸿蒙原来只有 6 项中文值。
- Android 症状 9 项英文值（fatigue/dizzy/poor_sleep/joint_pain/bloating/cough/palpitations/low_mood/other），
  鸿蒙原来 7 项中文值。
- 修复：
  - 鸿蒙活动/症状 canonical 改为 Android 英文枚举，补齐缺失项
  - 界面中文标签保留
  - 旧中文数据加载时按标签映射回英文值
- 构建通过（22s 增量）；未真机勾选/保存回归。


## Round 108：iOS 活动/症状多选

- iOS 上报页活动改为 Android 同款 9 项多选：walk/brisk_walk/jog/tai_chi/baduanjin/square_dance/housework/cycling/stretch。
- 症状改为 9 项多选：fatigue/dizzy/poor_sleep/joint_pain/bloating/cough/palpitations/low_mood/other。
- 保留「其他活动」「其他不适」自由文本。
- 提交 activities/symptoms 为多选英文值 + 自定义项；预填兼容英文值与中文旧标签。
- Swift 结构审计 7/7 PASS（非编译）。


## Round 109：iOS 多选布局

- 活动 9 项、症状 9 项原来用 HStack，横排会挤出屏幕。
- 改为 `LazyVGrid` 自适应列，最小宽度 72，胶囊等宽。
- Swift 结构审计 7/7 PASS（非编译）。


## Round 110：iOS 结构审计扩展

- 审计文件从 7 个扩到 11 个，加入：
  - DailyReportView
  - HealthArchiveView
  - MembershipView
  - HomeTabView
- 结果：11/11 PASS（括号/字符串配平，非编译）。


## Round 111：日报标签 10 语言

- 9 项活动/症状补齐到 base + 9 个语言 `string.json`：
  - `dr_activity_tags`
  - `dr_symptom_tags`
- 鸿蒙页面恢复从资源读取标签，不再硬编码中文。
- 中文顺序与 canonical 英文值一一对应。
- 构建通过（22s 增量），资源编译通过；非中文译文需母语复核。


## Round 112：回归核验

- `_scratch/check_report_tag_counts.py`：10 个语言资源的活动/症状标签均为 9 项，10/10 PASS。
- `_scratch/swift_balance_check.py`：11 个 iOS 文件结构审计 11/11 PASS（非编译）。
- 仍未做语言切换真机、iOS 编译。


## Round 113：鸿蒙构建留档

- versionName 1.2.48 / versionCode 1002048
- HAP：entry-default-signed.hap
- size 12,759,859 bytes
- SHA256 20668FD73D7FD3B7B638DF707B7F3D80718902A919569BB5107B1333FA4CD458
- 构建 BUILD SUCCESSFUL（2s 增量缓存）
- 未安装/未发布；真机当前包可能仍是较早构建（Round 91 前后）。


## Round 114：最新 HAP 真机启动

- 安装最新 HAP（含日报枚举/i18n/返回路径等改动）：
  - install bundle successfully
  - 冷启动成功，首页/「我的」正常
  - HDC dump 确认 MY CARE SPACE / 我的 / 历史健康档案
- 未进入日报页逐项验证标签。
- 构建配置恢复 release；未发布。


## Round 115：日报页真机标签

- 首页 → 今日情况上报 → 去上报：
  - `DAILY REPORT / 今日情况上报`
  - 活动区可见：散步、慢跑、广场舞、家务、骑行（9 项滚动）
  - 康养调理
  - 身体感觉：乏力等
- 说明英文 canonical + 中文资源标签映射生效；未保存。


## Round 116：英文运行时核验未完成

- 尝试从首页进入设置切换英文，点击右上区域误入「今日康养陪伴」页，未找到设置入口。
- 本轮未改代码，未完成英文标签真机核验；不把资源计数 PASS 当成运行时已验证。


## Round 117：英文标签真机验证

- 我的 → 语言 / Language → English。
- 首页 → Today's report → Report now：
  - `DAILY REPORT`
  - 活动标签实际显示 Walk / Jog / Square dance / Housework / Cycling
  - 说明 9 项英文 canonical 与英文资源标签映射生效
- 已切回简体中文并确认设置页恢复「设置」。
- 未保存日报。


## Round 118：最终回归打包

- 鸿蒙 BUILD SUCCESSFUL（13s 增量）
- HAP size 12,759,879 bytes
- HAP SHA256 1FBDFB5B213B581884ADEA048C7544C8A36155BAEEDA4F14B9B1A393EF0271C0
- 语言标签计数 10/10 PASS（每语言活动/症状均 9 项）
- iOS 结构审计 11/11 PASS（仍非编译）
- 未安装本轮 HAP；未发布。


## Round 119：英文语言标签

- 真机英文设置页显示 `Language / Language`（en_US `hp_language` 值重复）。
- 已改为 `Language`。
- 鸿蒙构建通过（14s 增量）；未重新安装确认。
- km/lo/my 仍有「本地语 / 本地语」重复，未改。


## Round 120：阶段收口（未完成）

### 已完成并有证据

- 历史档案：summary 合卡、综合分析 focus/counts、每日记录、返回来源页
- 家庭记录：成员选择、体检/文档/每日、筛选、上传、详情、全列表、按成员拉取
- 文档筛选统一为解析状态
- 日报：eyebrow、康养调理、枚举统一、回显、跨天重置、保存返回
- 我的：菜单入口真机确认、会员/推荐/语言/设备/关于等
- 语言：中文/英文标签真机验证，测试机已切回中文
- 构建：HAP 1.2.48 / SHA256 1FBDFB5B…71C0（Round 118）
- iOS：代码同步 + 结构审计 11/11（非编译）

### 未完成

1. iOS 无 Xcode/macOS，全部 iOS 改动未编译、未真机。
2. iOS 唤醒词/语音机器人为平台差异，已明确不做占位页。
3. 档案空态未用无数据账号完整模拟。
4. 多成员真机回归未做（测试账号仅一个成员）。
5. 体检/文档列表与 Android `RecordsCenter` 视觉/交互未逐项比对。
6. 会员套餐卡片视觉未逐项比对。
7. 部分页面只有构建证据，无最新安装截图。
8. 最新 HAP（含英文 Language 修复）未重新安装。

### 结论

目标未完成，不标记 complete。剩余主要是 iOS 编译环境、空态/多成员回归和视觉细节。


## Round 121：iOS Swift 语法解析

- 本机无 Swift 编译器；已安装 tree-sitter + tree-sitter-swift，新增 `_scratch/swift_syntax_parse.py`。
- 对 iOS 全部 61 个 Swift 文件做真实语法解析（不是括号配平）：
  - 61/61 PASS
  - 无 ERROR / MISSING 节点
- 边界：只证明语法可解析，不做类型检查、模块解析或 SwiftUI 语义验证；仍非 Xcode 编译。


## Round 121：最新 HAP 英文标签

- 安装含 `hp_language=en_US Language` 修复的最新 HAP。
- 我的 → 语言 → English：
  - 设置页显示 `Settings` + `Language`，不再是 `Language / Language`
- 已切回简体中文，确认「设置」+「语言 / Language」。
- 说明：启动时 AI 晨间问候弹窗会挡住滚动，需先点「知道了」；不是崩溃。


## Round 129：历史档案空态 + 返回真机

- 最新 HAP，测试账号无睡眠/体检/每日汇总：
  - 日综合评分 35、风险较高
  - 汇总：本周期暂无睡眠记录；步数 197；心率 1 bpm；健康事件 14 条
  - 「本周期无检查报告，扣 3 分」
  - 本期综合分析与建议：活动量偏少
  - 检查报告 0 份 / 中高风险 0 份 / 健康文档 0 份
  - 每日健康记录：「暂无每日汇总；当天记录会在 23:50 汇总后出现。」
  - 更新时间 + 10 分钟刷新说明
- 返回键回到「我的」。
- 截图：`_scratch/harmony_arc_r129.jpeg`


## Round 133：我的健康档案真机

- 我的 → 我的健康档案：
  - `MY CARE ARCHIVE / 健康档案`
  - 编辑入口
  - 成员：鸿蒙测试 · 本人 · 年龄未填 · 体质未评估
  - 完整度 0%，缺失项：基本信息、康养体质、过敏史、用药、既往史、家族史、手术史、疫苗接种、生活方式、补充剂、备注、体检、文档
  - 健康综合概览：加载中、语音解读、刷新分析、光电口径提示
  - 分栏：档案 / 体检 / 家人 / 设备
  - 指标：血压 --、睡眠 --、步数 221，更新于昨天 18:05
  - 更多档案功能：体检列表 / 健康文档 / 历史记录
  - 底部 tab 正常
- 截图：`_scratch/harmony_care_r133.jpeg`
- HDC dump 中 Progress 内部出现 `0.000000`，截图中不可见，不是用户可见串。


## Round 134：我的健康档案分栏

- 我的健康档案 → 体检 tab：
  - tab 选中态切换
  - 显示「最近体检」+ 添加 + 上传康养文档
- 截图：`_scratch/harmony_care_tab_r134.jpeg`
- 家人/设备 tab 未逐一截图；健康档案主体见 Round 133。


## Round 135：健康档案家人/设备分栏

- 家人 tab：显示「家庭空间 / 我的家庭」。
- 设备 tab：显示「康养手环 / 设备能力」，保留光电口径提示。
- 截图：
  - `_scratch/harmony_care_fam_r135.jpeg`
  - `_scratch/harmony_care_dev_r135.jpeg`
- 分栏导航 4 项（档案/体检/家人/设备）均已在真机切换。


## Round 144：编辑档案真机

- 我的健康档案 → 右上编辑：
  - `编辑档案`
  - 姓名/未知字段、出生日期选择
  - 可滚动到生活方式等分组
  - 底部「保存档案」
- 未修改任何字段、未保存，避免改测试账号档案。


## Round 145：舌象观察真机

- 全部服务 → 舌象观察：
  - 标题「舌象观察」
  - 提示：光线充足处拍摄正面舌面照片
  - 拍照分析 / 相册选图
  - 历史记录：暂无舌象历史
- 未拍照/未选图，避免写入测试舌象。


## Round 146：体质分析真机

- 首页健康数据卡 → 体质分析：
  - `CONSTITUTION ANALYSIS / 体质分析`
  - 综合健康评分 38、风险较高
  - 结合档案、检查与穿戴数据
  - 缺失维度提示
  - 六维健康雷达
  - 五脏六腑
  - 评分边界说明
- 说明此前的「健康分析 → 体质分析」改名在鸿蒙真机生效。
- 未刷新/未上传，避免触发 AI 调用。


## Round 146（续）：今日康养方案真机

- 首页 AI 康养师 · 今日行动与方案 → 方案页：
  - `TODAY'S CARE PLAN / 今日康养方案`
  - AI · 时段康养建议 · 黎明健康守护（04–06）
  - 日期 2026-12-05
  - 健康提醒：心率 1 bpm、血氧 1% 异常提示
  - 夜间健康守护：0–6 点只监测预警、不安排活动
  - 起夜安全、运动建议（散步/八段锦 20–30 分钟）
  - 依据：本时段暂无完整记录，按日常节律安排
  - 更新于今天 13:48
- 未点刷新，避免触发 AI 调用。


## Round 147：iOS 家庭记录上传

- `APIClient` 新增 multipart `uploadDocument`：
  - 字段 file / doc_type / title
  - Authorization Bearer + Accept-Language
  - POST `/api/v1/records/members/{id}/documents`
- `FamilyRecordsView` 新增：
  - 上传卡：体检报告 / 检查报告 / 健康文档
  - fileImporter（PDF / 图片 / 文本）
  - 安全作用域读取、文件名、上传中状态、错误提示
  - 成功后重载该成员记录
- Swift tree-sitter 全量解析：61/61 PASS（非编译）。
- 仍未做检查/文档详情页；iOS 未编译。


## Round 148：iOS 体检详情

- 新增 `Features/Records/CheckupDetailView.swift`：
  - CHECKUP DETAIL / 日期 / 机构
  - 类型、风险 chip、分析摘要
  - 结构化指标：名称、参考、值/单位，异常高亮
  - 非诊断声明
- 家庭记录体检区增加「查看最近一次体检详情」入口。
- Swift tree-sitter 全量解析：62/62 PASS（非编译）。
- 未做文档详情；iOS 未编译。


## Round 149：iOS 健康文档详情

- 新增 `Features/Records/DocumentDetailView.swift`：
  - HEALTH DOCUMENT / 标题 / 类型
  - 状态、上传时间、解析失败原因
  - 解析摘要
  - 报告原文
  - 重新解析（调用已有 `reparseDocument`）
  - 非诊断声明
- 家庭记录文档区增加「查看最近一份文档详情」入口。
- Swift tree-sitter 全量解析：67/67 PASS（非编译）。
- iOS 仍未编译/未真机。


## Round 156：最终回归构建

- 鸿蒙 BUILD SUCCESSFUL（1min9s）
- HAP size 12,775,175 bytes
- HAP SHA256 7FCB9843D718A2E682C8781694DA4067D06103EFF14D768A5952E2A973D55122
- 语言标签计数 10/10 PASS
- iOS Swift tree-sitter 67/67 PASS（非编译）
- 未安装本轮 HAP；未发布。
