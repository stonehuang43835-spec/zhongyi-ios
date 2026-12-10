# 三端页面逐页一致性验收（2026-12-04）

目标：HarmonyOS / iOS 的所有首页入口与子页面、按钮、交互，逐步与 Android 对齐；不再用“文案改名/占位页”充当完成。

## 规模

- Android Activity：约 58 个（Manifest 统计）
- HarmonyOS `page`：约 64 个（Index.ets 统计）
- iOS Features 目录：29 个，`*View.swift` 数量待逐页映射

## 当前明确不一致（优先级 P0）

| 页面 | Android | HarmonyOS | iOS |
|---|---|---|---|
| 智能穿戴设备 | 单页统一扫描/连接/我的设备/能力按钮/同步/ECG/生理期 | `ring` 页仍是“戒指连接”，偏 IZ18，无我的设备/能力按钮 | `DevicesView` 仅 Veepoo 基础连接 |
| 健康数据→体质分析 | 独立体质分析页 | 已有独立体质分析页，但内容少于 Android（缺雷达/脏腑） | 仍链到 HealthStatus |
| 健康状态 | 独立页 | 独立页 | 有 |
| 首页 | 天气→我的康养→健康数据→上报 | 已对齐结构 | 缺天气/我的康养/上报 |

## 排查方法

1. 以 Android Manifest + 首页/我的/档案/问询入口为根；
2. 每个入口记录：路由、页面标题、区块顺序、按钮文案/动作、空态、返回路径；
3. Harmony/iOS 逐页填矩阵，标 `一致 / 缺区块 / 缺按钮 / 仅占位 / 未实现`；
4. 每页修完给真机截图；iOS 无 Mac 的只标“代码完成/未编译”。

## 验收门槛

- 页面入口、标题、区块顺序、按钮文案与动作一致；
- 不许用占位页/改名冒充；
- Android 与 Harmony 构建通过；iOS 代码完成但编译验证单独列出；
- 最终矩阵每页无 P0 差异。

## 起始页

先修「我的 → 智能穿戴设备」：Android 的 `YuchengRingActivity` 为基准，统一 Harmony `ring` 页的标题、扫描/连接、我的设备、能力按钮、同步与空态；随后逐页推进。


## Round 1 进度：智能穿戴设备页

- Harmony ring 页已改：
  - 标题统一为 `SMART WEARABLE / 智能穿戴设备`
  - 新增「我的设备」当前设备卡
  - 增加「设备能力 / 更多查看」「生理期 / 排卵期」「测一次心电图」按钮
  - 保留扫描/断开/设备列表/同步/血压/体温
- 真机截图：`_scratch/harmony_wearable_parity2.jpeg`
- 已构建/安装验证。
- 仍缺（下一轮）：Android 的手动 MAC 连接、解绑、能力位显隐、我的设备多设备列表、C16/YC/K6 支持。
- Android 端体质分析按钮/标题已改名；iOS 仅改文案，独立体质分析页与穿戴页仍未对齐。


## Round 2 进度：智能穿戴设备页（续）

- 鸿蒙 ring 页新增：
  - 手动 MAC 输入 + 「按 MAC 连接设备」（在已扫描列表中按 MAC 匹配）
  - 「解绑智能穿戴设备」（清本地 device_id/ingest_token；后端解绑仍未接）
  - 能力按钮：设备能力 / 生理期 / 心电图（上一轮已加）
- `RingSync.clearBinding` 新增，清空本地绑定状态。
- 构建/安装成功；自动化点击本轮误进推荐有礼页，未取得新截图。
- 仍缺：云端解绑、多设备「我的设备」列表、按 MAC 重连（未扫描到时不支持）、C16/YC/K6、能力位显隐。
- iOS 仍未对齐穿戴页。


## Round 3 进度：智能穿戴设备页（能力位/解绑）

- 鸿蒙能力位显隐：
  - 静息血压卡：`RingSdk.supportsBloodPressure()`
  - 体温卡：`RingSdk.supportsTemperature()`
  - 生理期按钮：`supportsWomen()`
  - 心电图按钮：`supportsEcg()`
- 云端解绑：`Api.unbindDevice(externalId, memberId)` → `POST /api/v1/devices/unbind-external`，
  成功后清本地 `RingSync.clearBinding` 并断开。
- 构建通过（未重新安装截图）。
- 仍缺：多设备「我的设备」列表、未扫描时按 MAC 重连、C16/YC/K6 入口、iOS 穿戴页。


## Round 4 进度：我的设备列表

- 鸿蒙「我的 → 智能穿戴设备」入口改为 `openDevices()`，进入时拉取 `/api/v1/devices`。
- 穿戴页新增「我的设备」后端列表：名称/平台/型号/MAC，当前设备标记「当前」。
- 构建通过（未重新安装截图）。
- 仍缺：点击列表切换设备、未扫描时按 MAC 重连、C16/YC/K6 入口；iOS 穿戴页未对齐。


## Round 5 进度：我的设备切换

- 鸿蒙「我的设备」列表行可点击：
  - 当前设备 → 提示已是当前；
  - 已在扫描列表 → 直接连接；
  - 未扫描到 → 提示先扫描（SDK 不支持仅凭 MAC 构造连接对象）。
- 构建通过；未重新安装截图。
- 仍缺：真正按 MAC 重连（需 SDK 扫描/连接接口）、C16/YC/K6 入口、iOS 穿戴页。


## Round 6 进度：鸿蒙 C16 真机 + 当前设备状态

- 真机扫描并连接 C16（`Smart band · BC:B6:B0:B5:A7:7F`），显示 `已连接 · 100%`。
- 能力位显隐生效：C16 不显示静息血压/体温卡。
- 修复当前设备状态：新增 `ringCurrentMac/ringCurrentName`，连接/断开更新；
  「我的设备」卡和列表“当前”标记不再依赖静态 `RingSdk.currentMac()`。
- 指标摘要按能力位拼接：C16 不再显示 BP/ECG 假 0 值。
- 构建通过；最新状态修复未重新安装截图。
- 仍缺：C16 读取/同步实测（本轮只连接）、YC/K6 鸿蒙入口、iOS 穿戴页。


## Round 7 进度：鸿蒙 C16 同步闭环

- 鸿蒙真机连接 C16（`BC:B6:B0:B5:A7:7F`），点「立即同步数据」：
  - 页面显示 **上报成功：新增 5**
  - 截图 `_scratch/harmony_c16_sync_success.jpeg`
- 说明鸿蒙穿戴页已能完成 C16 连接 → 读取 → 上报健康档案。
- 仍缺：YC/K6 鸿蒙入口、按 MAC 重连、iOS 穿戴页、其余 50+ 页面逐页对齐。


## Round 8 进度：体质分析页补区块

- 鸿蒙 `constitutionAnalysis` 页新增：
  - 综合健康评分（分数/标签/摘要/评分口径）
  - 身体信号（穿戴指标）
  - 每日健康数据（体质佐证：症状/睡眠感受）
  - 个性化养生建议
- 保留：舌象与体质、中医体质、AI 参考、完整健康状态入口。
- 真机截图：`_scratch/harmony_constitution_r8.jpeg`。
- 仍缺：六维雷达图、五脏六腑可视化；心率异常值 1 bpm 是设备数据问题，非页面问题。


## Round 9 进度：体质分析六维雷达

- 新增 ArkUI Canvas 组件 `HealthRadarView`，按 Android 六维雷达绘制网格/轴线/数据多边形/标签。
- 体质分析页新增「六维健康雷达」卡，数据来自 `healthOverview.dimensions`，缺失按 0。
- 真机验证：雷达图正常渲染，截图 `_scratch/harmony_radar_page.jpeg`。
- 仍缺：五脏六腑雷达、iOS 体质分析页、其余页面。


## Round 10 进度：五脏六腑雷达

- `HealthRadarView` 支持自定义主色（`accent`），六维雷达仍紫色，脏腑雷达用金色 `#B4894A`。
- 新增 `organScores()`：按体质/备注文本与 Android 同口径扣分（肝心脾肺肾胆），限制 40–95。
- 体质分析页新增「五脏六腑」雷达卡，标签肝/心/脾/肺/肾/胆。
- 构建通过；未重新安装截图。
- 仍缺：iOS 体质分析页、其余页面逐页对齐。


## Round 12 进度：我的设备空态/状态

- 鸿蒙「我的设备」顶部文案：
  - 有当前设备 → 名称/当前/MAC；
  - 无当前但有账号设备 → “账号下 N 台设备 · 当前未连接”；
  - 都没有 → “暂无已登记设备 · 扫描后连接”。
- 设备状态中文化：active→已绑定、pending→待配对、revoked→已解绑。
- 构建通过；未重新安装截图。
- 仍缺：按 MAC 直连、YC/K6 原生连接、iOS 穿戴页、其余页面。


## Round 13 进度：iOS 原生穿戴页代码

- 新增 `Features/Devices/WearableNativeView.swift`：
  - 标题 `SMART WEARABLE / 智能穿戴设备`
  - 状态卡（当前设备/未连接）
  - 扫描、连接、断开
  - 本次读取（电量/步数/心率）
  - 错误/空态提示
- `DevicesView` 顶部新增「智能穿戴设备」入口，进入该原生页。
- 该文件基于现有 `WearableService` 协议；Windows 无 Xcode，**未编译验证**。
- 仍缺：iOS 解析/上报、能力位按钮、YC/K6（CoolWear framework 未接）、其余页面。


## Round 14 进度：iOS 体质分析独立页代码

- 新增 `Features/Health/ConstitutionAnalysisView.swift`：
  - 综合健康评分/摘要
  - 舌象与体质（最近一次 summary、舌色、苔色）
  - AI 参考
  - 刷新体质分析
  - 边界声明
- 首页健康数据卡 chip 改为「体质分析」，指向 `ConstitutionAnalysisView`，不再进健康状态。
- 基于 `HealthAPI.healthOverview/tongueHistory/healthOverviewAi`；Windows 无 Xcode，**未编译验证**。
- 仍缺：iOS 六维雷达/脏腑、穿戴解析上报、其余页面。


## Round 15 进度：iOS 六维雷达

- `ConstitutionAnalysisView` 新增「六维健康雷达」卡：
  - `ConstitutionRadarView`（SwiftUI Path）绘制四层网格、六轴、数据多边形、维度标签；
  - 数据来自 `health-overview.dimensions`，缺失按 0。
- 未编译验证（Windows 无 Xcode）。
- 仍缺：iOS 五脏六腑、穿戴解析上报、其余页面。


## Round 16 进度：iOS 五脏六腑雷达

- `ConstitutionAnalysisView` 新增「五脏六腑」雷达：
  - 复用 `ConstitutionRadarView`，标签肝/心/脾/肺/肾/胆，金色。
  - `organValues` 按体质/舌象摘要关键词扣分，限制 40–95，与 Android/Harmony 口径一致。
- 未编译验证（Windows 无 Xcode）。
- 仍缺：iOS 穿戴上报、其余 50+ 页面。
