# 首页改版 + 「我的康养」页规划（2026-12-03）

> 需求：首页第一个红框位置新增「我的康养」按钮；原首页的 AI 康养师卡（图1 大红框）、AI 今日行动 + 异常分级 + 分享（图2/3）、快捷入口 + 待办 + 活动与三餐（图3）全部迁入「我的康养」页；首页重新规划。
> 本文只做规划，不改代码。基线 Android 1.5.403（versionCode 437）。

## 1. 目标

1. **首页变“今日仪表盘”**：只保留身份、天气、穿戴数据、健康分入口、今日上报；一屏能看到“今天身体怎么样”。
2. **「我的康养」变“AI 行动中心”**：AI 康养师、AI 今日行动、异常分级、待办、活动三餐、快捷入口全部集中，点一次进入。
3. 不丢功能、不新增假数据；长辈模式、C16/YC 口径、5 分钟刷新、AI 2 小时预取全部保持。

## 2. 现状（代码核对）

`fragment_home.xml` 静态顺序：

```
顶部栏(头像/问候/服务/铃铛) → 天气卡 → AI 康养师 hero(77-106) → 场景 chips(108-123)
→ 快捷入口 5 个(128-176) → 健康数据卡 cardHomeMetrics(182-198) → 健康分按钮(200)
→ 免责声明(207)
```

`HomeFragment` 动态插入：

| 卡片 | 位置 | 代码 |
|---|---|---|
| AI 今日行动（含异常分级/分享） | chips 之后、快捷入口之前 | `insertInterventionCard` 1100-1130，`renderIntervention` 至 1339 |
| 待办 | 健康数据卡之前 | `insertHomeTodoCard` 2084-2117 |
| 活动与三餐 | 健康数据卡之前 | `insertPersonalCareCard` 2317-2376 |
| 今日情况上报 | 健康数据卡之后 | `insertDailyReportCard` 2058-2077 |
| 长辈模式推荐 | 健康数据卡之前 | `insertElderRecommendCard` 676-731 |

视觉顺序与截图一致：hero → chips → AI 今日行动 → 快捷入口 → 待办 → 三餐 → 健康数据 → 今日上报 → 健康分 → 免责声明。

## 3. 新首页（今日）

```
┌ 头像  问候语                    服务  铃铛 ┐
├ 天气 + 穿衣建议（每天 06:00 更新）          ┤
├ ★ 我的康养  [AI 今日行动 · 异常分级 · 待办] → ┤   ← 红框位置，整宽入口卡
├ 健康数据（10 项指标 + 更新于 HH:mm + 电量） ┤
├ [查看健康分与 AI 解读]                      ┤
├ [今日情况上报]（紧凑一条，保留）             ┤
├ 长辈模式推荐（年龄≥50 且未处理时一次性出现） ┤
└ 免责声明                                    ┘
```

**保留**：顶部栏、天气、健康数据卡（唯一穿戴展示位、5 分钟刷新）、健康分入口、今日情况上报、长辈推荐、免责声明。
**迁出**：AI 康养师 hero、场景 chips、AI 今日行动、快捷入口 5 个、待办、活动三餐。

入口卡：整宽 `MaterialCardView`，左「我的康养」+ 一行摘要（如“AI 今日行动 · 1 项重点 · 待办 0”），右箭头；点击 `startActivity(MyCareActivity)`。摘要读本地缓存（`InterventionTodayStore` / `health-overview` / 待办计划），无缓存时显示“AI 康养师 · 今日行动与方案”。

## 4. 我的康养页

```
┌ ← 我的康养                     2026/12/3 ┐
├ AI 康养师 hero（原图1大红框）             ┤
│  您好，我是您的 AI 康养师 / 能力 / 边界    │
│  时段建议卡（08:00-10:00 等）              │
│  [直接说]  查看今日康养方案 · 紧急拨 120   │
├ 场景 chips：报告看不懂/身体不舒服/睡不着/  ┤
│  想找人说说/测体质/紧急 120               │
├ 长辈模式推荐（若未处理）                   ┤
├ AI 今日行动（原图2/3白卡）                 ┤
│  重点提醒 / 依从率+连续天数 / 复查·用药·   │
│  血压趋势（完成/跳过）/ 异常分级 / 数据信任 │
│  分层 / 更新时间 / 免责声明 / 分享健康成果卡│
├ 快捷入口（横滑 5 个：语音问询/健康档案/    ┤
│  今日提醒/家庭/全部服务）                  │
├ 待办（临近复查；空态“暂无临近的复查待办”）  ┤
├ 适合你的活动与三餐（依据/动/吃/少碰/记录）  ┤
└ 免责声明                                  ┘
```

## 5. 区块 ↔ 现有实现映射

| 新区块 | 复用 | 迁移要点 |
|---|---|---|
| hero | `fragment_home.xml` 77-106 + `loadDailyGuidance`/`refreshGuidanceIfSlotChanged`/`startGuidanceTicker` + `tvViewCarePlan`/`tvDial120`/`btnStartChat` | 抽成 `view_ai_hero.xml`，两处 `<include>` |
| chips | 108-123 + `bindScenarioChip`(292) | 抽成 `view_scenario_chips.xml` |
| 长辈推荐 | `insertElderRecommendCard` 676-731 | 整段迁移 |
| AI 今日行动 | `insertInterventionCard`+`loadInterventionToday`+`renderIntervention` 1100-1339；`InterventionTodayStore`；`AiSlotCache.KIND_INTERVENTION` | 最大一块，抽 `CareActionCard` 构建器 |
| 快捷入口 | 128-176 + 点击处理 364-375 | 抽 `view_quick_actions.xml` |
| 待办 | `insertHomeTodoCard` 2084-2117 + `CareTrendPlanner`/`PlanUrgency` | 抽 `CareTodoCard` |
| 活动三餐 | `insertPersonalCareCard` 2317-2517 + `PersonalCarePlan`/`AiSnapshotStore` | 抽 `PersonalCareCard` |
| 分享健康成果卡 | `renderIntervention` 1331-1338 → `ShareCardActivity` | 随 AI 今日行动一起搬 |

## 6. 技术方案（推荐：独立页面 + 抽卡片构建器）

**新建**：
- `MyCareActivity.java` + `activity_my_care.xml`（滚动容器 + 各卡片槽位）；Manifest 注册 `exported=false`。
- `CareHubCards.java`：把 AI 今日行动 / 待办 / 三餐 / 长辈推荐 的“构建 + 数据加载”从 `HomeFragment` 抽出，首页与新页共用（首页后续只保留入口，不再构建这些卡）。
- `view_ai_hero.xml`、`view_scenario_chips.xml`、`view_quick_actions.xml` 三个可复用布局。

**首页改造**：
- `fragment_home.xml`：删除 hero/chips/快捷入口，插入「我的康养」入口卡（红框位置）；保留天气/数据卡/健康分/今日上报/免责声明。
- `HomeFragment`：删除/停用 `insertInterventionCard`、待办、三餐、长辈推荐的调用（方法保留给 `CareHubCards` 复用后删除）；`loadDailyGuidance` 等只在新页调用；保留 5 分钟轮询、`ACTION_RING_SYNCED`、天气、健康数据。
- 首页与「我的康养」都要能收到 `ACTION_RING_SYNCED` 刷新；`HealthMonitorService` 的 5 分钟/10 分钟/2 小时调度不变（新页读缓存即可）。

**分阶段**：
1. 布局拆分 + 首页入口 + `MyCareActivity` 骨架（hero/chips/快捷入口）——可编译、可返回。
2. 迁 AI 今日行动（含异常分级/分享）——最复杂，先保证缓存渲染再刷新。
3. 迁待办 + 三餐；首页删除对应调用，完成最终信息架构。
4. i18n（11 个 values 目录 + 9 语言 `ui_consent_i18n.json`）、长辈模式重排、回归。

## 7. 风险与回归

| 风险 | 处置 |
|---|---|
| HomeFragment 是 5 分钟轮询/AI 2h 预取/广播刷新的宿主 | 轮询保留在 MainActivity/HomeFragment；新页 onResume 读缓存 + 监听广播 |
| 长辈模式重排依赖首页 View 结构 | `arrangeElderHome`/`convertElderQuickActions` 只作用于首页；新页单独套长辈字号 |
| 首页变短后 AI 栏目曝光下降 | 入口卡显示摘要（重点提醒/待办数），保留“直接说”在底部导航问询页 |
| 新页重复网络请求 | 全部先读 `LocalDataDb`/`LastKnownStore`/`InterventionTodayStore`，再按 slot 新鲜度刷新；不新增独立轮询 |
| i18n 强制 | 文案统一走 `R.string`/`UiTranslator`，新增词条补 11 语言 |
| 导航依赖 MainActivity | 新页跳转统一 `startActivity`，不依赖 `getActivity() instanceof MainActivity` |

回归清单：首页 5 分钟数据刷新、戒指同步后广播刷新、AI 2h 边界刷新、长辈模式首屏健康数据、C16/YC 过滤、返回键、空态、11 语言无 CJK 泄漏。

## 8. 默认决策（无异议按此执行）

1. 首页保留「今日情况上报」紧凑入口，不移入我的康养。
2. 快捷入口 5 个全部进「我的康养」，首页不再保留。
3. 长辈模式推荐留在首页顶部（一次性提示）；我的康养内不再重复。
4. 入口卡放在天气卡与健康数据卡之间（即截图红框位置），整宽可点，不是小按钮。
5. 页面名「我的康养」，与「今日康养方案」（DailyGuidanceActivity）区分：前者是聚合页，后者是方案详情。

## 9. 实施记录（2026-12-03，已真机验证）

**已完成**
- 首页/我的康养双模式：`HomeFragment` 增加 `careOnly`（`newCareInstance()`），两页复用同一套卡片与数据逻辑，按模式显隐。
- 首页：新增「我的康养」入口卡（天气卡与健康数据卡之间），移除 AI 康养师、场景 chips、AI 今日行动、快捷入口、待办、三餐。
- 我的康养：`MyCareActivity` + 顶部返回 + `HomeFragment(careOnly=true)`，包含 hero、场景 chips、AI 今日行动（异常分级/分享）、快捷入口、待办、三餐。
- 天气只保留首页：修复康养页 `startGuidanceTicker` 调 `HomeWeather.refreshPeriod` 把隐藏天气卡重新显示的问题。
- i18n：`ui_consent_i18n.json` 补 9 语言「我的康养」「AI 康养师 · 今日行动与方案」。

**改动文件**
- `res/layout/fragment_home.xml`：加 `homeHeader`/`heroCard`/`scenarioChips`/`quickActions` 锚点。
- `HomeFragment.java`：`careOnly` 双模式、模式显隐、入口卡、各卡片方法守卫、天气/问候/指标按模式加载、聊天/档案跳转兜底。
- `MyCareActivity.java`（新增）、`AndroidManifest.xml`（注册）、`MainActivity.java`（`onNewIntent` 支持 `tab`）。
- `assets/ui_consent_i18n.json`。

**验证**
- `gradle assembleDebug` BUILD SUCCESSFUL。
- 真机 `R5CY92FPJMR`：`adb install -r` 后启动，首页为“问候 → 天气 → 我的康养 → 健康数据 → 今日上报”；进入我的康养为“hero → chips → AI 今日行动 → 快捷入口 → 待办 → 三餐”；康养页无天气、无首页问候；返回键回首页；crash buffer 空。
- 截图：`_scratch/home_mycare_3.png`（首页）、`_scratch/mycare_top.png`（康养页顶部）、`_scratch/mycare_3.png`（康养页中段）。
- 按用户规则：**仅本地 adb 安装，未发布**（未动 `app-version.json`/未上传 APK）。

**待清理**
- `HomeFragment` 目前是双模式复用（卡片构建逻辑未抽 `CareHubCards`），后续可拆。
- 快捷入口 5 项在康养页横滑，第 4/5 项（家庭/全部服务）需滑动；若要求一屏全见可改两行网格。
- 新增文案走 `UiTranslator` 词典；若后续要进 `values-*` 资源，需补 11 目录。

**补充：入口摘要动态化（2026-12-03）**
- 首页「我的康养」副标题改为动态：`重点 N 项 · 待办 M` / `重点 N 项 · 暂无待办` / `待办 M 项 · AI 今日行动`，无数据回退 `AI 康养师 · 今日行动与方案`。
- 重点数来自 `InterventionTodayStore` 本地缓存（2 小时预取写入，首页不再现场打 AI 接口）；待办数与待办卡共用 `CareTrendPlanner.analyze + PlanTodoStore + PlanUrgency.todoVisible` 过滤，10 分钟缓存，最多两次轻量 GET。
- 切换账号/成员时重置待办缓存；`onDestroyView` 清理副标题引用。
- 真机验证：显示「重点 1 项 · 暂无待办」，crash buffer 空；截图 `_scratch/home_summary2.png`。


