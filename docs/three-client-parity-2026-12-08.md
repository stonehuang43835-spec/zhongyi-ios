# 三端穿戴指标详情/会话一致性（2026-12-08）

> 目标：Android、iOS、HarmonyOS 在**同一账号、同一成员、同一后端数据**下，指标名称/数值/单位/时间/分级/解读/删除/上下文一致。
> 本文是差异矩阵与验收口径；「100%」按本文矩阵逐项勾选，不以口头声明代替。

## 0. 本轮已完成（代码级）

### iOS

| 项 | 改动 | 文件 |
|---|---|---|
| summary 字段错位（首页 10 卡/档案/设备页大量 `--`） | 统一适配 `latest_text/latest/latest_at`（兼容旧 `value_text/value`） | `Core/WearableFields.swift`；`HomeTabView`、`ArchiveTabView`、`DevicesView`、`HealthStatusView`、`ShareCardView` |
| 详情时间/排序 | 改读 `start_at`，按时间升序；`latest` 取最大时间；请求带 `metric_type` | `Features/Metric/MetricDetailView.swift`、`Core/HealthAPI.swift` |
| 血压 | 主值 `value_text`、mmHg、收缩/舒张平均/最高/最低、中国指南分级、收缩/舒张双线图、个人校准 | `MetricDetailView.swift`、`HomeTabView.swift`、`BpCalibration.swift` |
| 累计指标 | 日/周/月；周/月走 `/wearables/daily`，按天累计；主值/统计/图表使用日累计 | `MetricDetailView.swift`、`Core/HealthAPI.swift` |
| 历史续聊 | 历史 sheet 增加「继续问询」；问询页头部增加「新对话」清 `conversationId`/消息；继续后回填该会话消息 | `ConversationHistoryView.swift`、`ChatTabView.swift` |
| 失败重试 | 流式首败自动重试一次；仅“会话不存在/404”清 `conversationId`，普通网络错误保留上下文 | `ChatTabView.swift` |
| 逐项解读 | 新增 `MetricInsight`：每指标最新/平均/范围/记录数 + 2–4 条发现/建议 + 参考范围 + 口径说明；睡眠解析深睡/浅睡/REM；步数/卡路里/距离按本地日累计 | `Features/Metric/MetricInsight.swift`、`MetricDetailView.swift` |
| 健康档案个性化 | 新增 `HealthProfileContext`：从 dossier 解析年龄/性别/BMI/慢病/用药/体质标签，按指标追加高血压/糖尿病/心脏病/甲减/β阻滞剂/BMI/睡眠/脾虚提示 | `Features/Metric/HealthProfileContext.swift`、`MetricDetailView.swift` |
| 多语言（新增标签） | 补 `metric.insight.title`、`metric.profile.title`、`sleep.night/nap/none`、`history.delete*`、`common.delete/cancel` 10 语言 | `Core/L10n.swift`、`MetricDetailView.swift`、`HomeTabView.swift`、`ConversationHistoryView.swift` |
| 健康状态页穿戴段 | 单独拉 `/wearables/summary`，不再依赖 health-overview 里不存在的 `types` | `Features/Health/HealthStatusView.swift` |
| 校准一致性 | `MetricInsight` 的血压维度/分级使用校准后数值，避免解读卡与主值不一致 | `MetricInsight.swift`、`MetricDetailView.swift` |
| 睡眠 | 首页/档案优先 `sleep_night_hours`，标注「昨晚整夜/今日午睡」；详情单独拉 summary 并区分整夜/午睡 | `HomeTabView.swift`、`ArchiveTabView.swift`、`MetricDetailView.swift` |
| 删除 | 历史问询长按/右键「删除对话」→ 确认 → 后端删除 → 刷新；删当前会话清 `conversationId` | `Features/History/ConversationHistoryView.swift` |
| 上下文 | `conversationId` 持久化到 `SessionStore`/UserDefaults，冷启动恢复；修错误分支数组越界崩溃 | `Core/SessionStore.swift`、`Features/Chat/ChatTabView.swift` |

### HarmonyOS

| 项 | 改动 | 文件 |
|---|---|---|
| 睡眠 `start_at` 恒当天 00:00 | 改为「睡眠日期 + wakeTime」，后端可区分昨晚整夜/今日午睡 | `services/RingSync.ets` |
| 短午睡被当小时 | `sleepMinutesOf` 去掉 `<=24 → ×60`，统一按分钟 | `services/RingSdk.ets` |
| 只读今天 + 最长段 | 三天全读、多段全收；按醒来时间新→同时间更长选段 | `RingSdk.readSleepSummary` |
| 首页睡眠被午睡顶替 | 优先 `sleep_night_hours`；无整夜时标「今日午睡/昨夜未完整记录」 | `pages/Index.ets` |
| 睡眠被按天相加 | 从累计指标判定移除 `sleep` | `pages/Index.ets` |
| 详情无最新值/解读 | 新增最新值+更新时间+一句话分级建议卡；血压不再按 `value<=0` 过滤 | `pages/Index.ets` |
| 会话冷启动丢失 | `conversationId` 存 preferences，启动恢复；新会话/切换/删除同步 | `pages/Index.ets` |
| 删除确认 | 历史问询行「删除」改为确认框，10 语言资源 | `pages/Index.ets`、`resources/*/element/string.json` |
| 档案个性化 | 详情页新增年龄/BMI/慢病/用药/体质标签 + 按指标提示 | `pages/Index.ets` |
| 周/月总结 | 统计卡按 7/30 天显示「本周总结/本月总结」，补「较上一日/持平」；10 语言资源 | `pages/Index.ets`、`resources/*/element/string.json` |
| 详情折线图 | 用 Canvas 绘制折线+数据点，替换横向条形；血压双线（收缩紫/舒张绿）；首尾日期标签 | `pages/Index.ets` |
| summary 字段 | `WearableTypeSummary` 补 `latest_text/sleep_kind/sleep_night_hours/sleep_nap_hours` | `services/Api.ets` |

## 1. 差异矩阵（剩余）

图例：✅ 已对齐；🟡 部分；❌ 未对齐；⏳ 待运行验证。

| 维度 | Android 基线 | iOS | HarmonyOS |
|---|---|---|---|
| summary 字段/首页 10 卡 | ✅ | ✅ 本轮修复（⏳ 无 Xcode） | ✅ 本轮修复（⏳ 无真机） |
| 详情日/周/月 + 图表 | ✅ 折线 | ✅ 折线；血压双线；周/月累计走 daily | ✅ Canvas 折线；血压双线 |
| 最新值/更新时间/分级 | ✅ | ✅ 最新/时间/血压分级 | 🟡 最新/时间/分级本轮加 |
| 逐项解读/关键发现/建议 | ✅ `MetricAnalysis` | ✅ `MetricInsight` 基础规则；🟡 无 Android 同等级多维/百分位 | 🟡 一句话建议；无多维 |
| 健康档案个性化 | ✅ `HealthContext` | ✅ `HealthProfileContext` 标签+按指标提示；🟡 无完整 Android 建议库 | 🟡 详情卡已加年龄/BMI/慢病/用药/体质标签+按指标提示；无完整 Android 建议库 |
| 参考来源/免责 | ✅ 每指标 | 🟡 通用免责 | 🟡 通用免责 |
| 血压双线/校准 | ✅ | ✅ 双线+分级+个人校准；⏳ 未编译 | 🟡 校准已有；无双线 |
| 睡眠整夜 vs 午睡 | ✅ 后端口径 | 🟡 首页/档案/详情已分区；无评分 | 🟡 首页/详情已分区；无评分 |
| 睡眠 REM/深睡/浅睡 | ✅ | 🟡 `value_text` 解析 + 结构/占比提示；无原始分钟存储 | 🟡 上报含 REM；详情只显示结构文本 |
| 累计指标按日聚合 | ✅ | ✅ 周/月走 `/wearables/daily` | ✅ 首页/图表按日 |
| 删除会话 | ✅ 长按+确认 | ✅ 长按+确认（⏳ 未编译） | ✅ 行内删除+确认（⏳ 未真机） |
| 会话上下文 | ✅ 持久化+重试 | ✅ 持久化+首败重试 | ✅ 持久化；🟡 无重试/非流式 |
| 历史续聊/新对话/进入恢复 | ✅ | ✅ 续聊/新对话/消息回填；⏳ 未编译 | 🟡 有列表/新对话；无进入恢复 |
| 多语言 | ✅ 11 目录/9 门运行时 | 🟡 新增标签/删除已走 L10n；分析长文与 Android 一样为中文 | 🟡 新增标签/删除/总结已走资源；分析长文与 Android 一样为中文 |
| 异常标记 | ✅ `AnomalyNotifier` | ❌ | 🟡 仅颜色；无标签/图标 |
| 设备同步能力 | ✅ 原生读数 | ❌ 只读不 ingest（长期无数据根因） | ✅ 原生读数（SDK 单位/真机待核） |

## 2. 「100%」验收口径

1. 同一测试账号/成员，同一时间窗，三端调用同一后端接口：
   - summary：10 项均有值（无数据项显示 `--`，不得字段错位）；
   - metrics：最新值/时间一致，排序一致（升序展示）；
   - 睡眠：整夜与午睡分开展示，不得相加、不得午睡顶替整夜。
2. 详情页：同一指标三端展示同一最新值、单位、分级、参考范围；解读文案允许平台排版差异，但结论/阈值一致。
3. 会话：同一 `conversation_id` 三端追问均能衔接；删除后列表消失；删当前会话后下一句新开会话。
4. 多语言：切换语言后无中文残留（P0 页面 0 CJK 节点）。
5. 证据：Android 构建/模拟器或真机截图；Harmony 构建 + 真机（如可用）；iOS 需 macOS/Xcode 构建 + 模拟器截图。**Windows 不能构建 iOS，不能写“已验证”。**

## 3. 下一批优先级

1. iOS `MetricInsight` 长文/参考范围全量 10 语言；Harmony 档案标签/建议全量资源化。
2. Harmony 周/月总结、天级对比、详情折线图；iOS 历史消息回填（续聊后气泡）。
3. 两端失败自动重试（iOS 已有持久化/新对话，未重试；Harmony 仍非流式）。
4. 真机：Harmony 睡眠 `sleepDuration` 单位/唤醒时间、iOS 字段/排序/删除/双线、Android 删除 UI。

## 4. 构建与证据

- Android：`assembleDebug` 成功，APK SHA256 `C9CC127C…ACD6B`（仅本地，未发布）。
- HarmonyOS：`assembleHap` 成功（2026-12-08 23:03），HAP 13,195,385 B，SHA256 `3FAF3EE4…10ACA`（仅本地，未发布）。
- iOS：**未编译**（Windows 无 Xcode/Swift 工具链）；本轮 Swift 改动需在 macOS 上 `xcodebuild` 验证。
- 后端：已部署上下文修复；三端共用同一 API。

## 5. 复现/回归

```powershell
# Harmony 构建
$env:JAVA_HOME='C:\Program Files\Huawei\DevEco Studio\jbr'
$env:DEVECO_SDK_HOME='C:\Program Files\Huawei\DevEco Studio\sdk'
Set-Location hardware\harmonyos\LingdongKangyang
hvigorw --mode module -p product=default -p module=entry@default assembleHap --no-daemon

# Android 构建
$env:JAVA_HOME='D:\tools\jdk17'; $env:ANDROID_HOME='D:\tools\android-sdk'
Set-Location hardware\android
D:\tools\gradle-8.2.1\bin\gradle.bat assembleDebug --console=plain
```
