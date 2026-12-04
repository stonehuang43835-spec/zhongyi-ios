# iOS ↔ Android 组件规格对照（全页面通用）

Android 端所有原生页面共用 `NativeUi` 一套组件；iOS 只要这些组件数值一致，所有主页面/子页面/按钮/颜色/布局就是同一套规格。
本文是**唯一规格来源**，改任何页面样式前先对照这里。

## 一、颜色（`hardware/android/app/src/main/res/values/colors.xml` ↔ `Tokens`）

| 语义 | Android | iOS |
|---|---|---|
| 页面背景 | `care_bg #F6F5FD` | `Tokens.background` |
| 卡片 | `care_surface #FFFFFF` | `Tokens.card` |
| 主文字 | `care_ink #20212F` | `Tokens.ink` |
| 次级文字 | `care_sub #73758A` | `Tokens.sub` |
| 弱化文字 | `care_muted #A6A8BA` | `Tokens.muted` |
| 主色 | `care_purple #6C5CE7` | `Tokens.purple` |
| 深紫 | `care_purple_deep #5140C8` | `Tokens.purpleDeep` |
| 浅紫 | `care_lavender #EEECFF` | `Tokens.lavender` |
| 紫色浅底 | `care_lilac #DCD7FF` | `Tokens.purpleSoft` |
| 描边 | `care_border #E9E7F5` | `Tokens.border` |
| chip 描边 | `#E6E3F4` | `Tokens.chipBorder` |
| 指标格底 | `#FBFAFF` | `Tokens.tileFill` |
| 指标格描边 | `#EDEAF8` | `Tokens.tileBorder` |
| 输入框底 | `care_soft #F9F8FF` | `Tokens.soft` |
| 绿色 | `care_green #2E6B57` | `Tokens.green` |
| 警示橙 | `care_hermes_orange #F37021` | `Tokens.hermes` |

## 二、组件（`NativeUi` ↔ `DesignSystem`）

| 组件 | Android 规格 | iOS 实现 |
|---|---|---|
| 卡片 | 圆角 22dp、白底、`care_border` 1dp 描边、0 阴影、内边距 16dp | `HeroCard`（radius 22 / stroke 1 / padding 16） |
| 主按钮 | 13sp、白字、purple 底、圆角 24dp、最小高 46dp、左右 16dp | `PrimaryButton` |
| 次按钮 | 12sp、purple_deep 字、lavender 底、圆角 22dp、最小高 42dp | `GhostButton` |
| 分区标题 | 15sp bold、ink、上 16dp / 下 8dp | `SectionTitle` |
| 正文 | 12sp、sub | 页面内 `.font(.system(size: 12))` + `Tokens.sub` |
| 页面头 eyebrow | 9sp bold、purple、字距 0.16em | `PageHeader` |
| 页面头标题 | 24sp bold、ink | `PageHeader` |
| 输入框 | 13sp、`soft` 底、圆角 16dp、内边距 14/12dp、提示 muted | `InputField` |
| 图标圆 | 40dp 圆、图标 19dp | `IconCircle`（size 40 / 图标 0.475） |
| chip | 白底 + `#E6E3F4` 描边、最小高 26dp、文字 purple_deep | `Chip` |
| 指标格 | `#FBFAFF` 底、`#EDEAF8` 描边、圆角 18dp、内边距 12dp；标签 10 / 数值 18 bold / 单位 9 muted / 时间 8 muted | 首页 `metricTile`（后续页复用同规格） |
| 空态 | 图标 + 15sp 标题 + 13sp 说明 | `EmptyState` |
| 提示条 | 12sp、10dp 内边距、圆角 10dp、8% 底色 | `Banner` |

## 三、页面级布局常量

| 项 | Android | iOS |
|---|---|---|
| 页面左右留白 | 16dp | `.padding(16)` |
| 卡片间距 | 12–14dp | `VStack(spacing: 14)` |
| 底部为悬浮麦克风留白 | 120dp | `.padding(.bottom, 120)` |
| 首页天气卡圆角 | 24dp | 24 |
| 首页分段/胶囊高 | 44dp | 44 |

## 四、落地检查清单（每改一页）

1. 颜色只用 `Tokens.*`，禁止裸 `Color(...)`；
2. 卡片用 `HeroCard`，按钮用 `PrimaryButton` / `GhostButton`；
3. 标题层级用 `PageHeader` 或 `SectionTitle`，不手写字号；
4. 输入用 `InputField`；
5. 改完跑 `tools/ios_public_sync.ps1 -Shots`，用 `ci-shots` 核对；
6. 与 Android 截图/源码仍有差异时，写进 `docs/ios-parity-progress.md`，不留在"看起来差不多"。

## 五、当前已知未对齐项

| 项 | 状态 |
|---|---|
| 今日情况上报表单（Android `DailyReportActivity`） | iOS 未实现独立表单，按钮进日报页 |
| 电量显示 | Android 连设备后显示真实电量；iOS 固定 `--` |
| 天气数据源 | Android IP 定位 + Open-Meteo；iOS 仅档案城市 + Open-Meteo |
| 长段说明文案 | 各页仍有中文未抽取（93 key × 10 语言已覆盖高频项） |
