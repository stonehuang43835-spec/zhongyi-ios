# 穿戴设备跨端一致性基线（Android / HarmonyOS / iOS）

更新时间：2026-12-04

## 结论

统一分为两层，两层都按“单一事实源”执行：

1. **数据、规则、展示、刷新节奏必须 100% 一致**：由共享契约 `shared/wearable/wearable-contract.json` + 后端 `/wearables/*` 统一数据源保证。
2. **原生 BLE 连接能力受厂商 SDK 约束**：某平台没有厂商 SDK 时，只能展示/使用其他端已上报的数据，不能在该平台直接连设备。

不能再出现“每个端各写一套扫描/指标/页面”。页面结构、能力位、指标范围、5 分钟刷新、10 分钟落库、2 小时 AI 预取必须以契约和公共层为准。

## 共享契约

- 文件：`shared/wearable/wearable-contract.json`
- 已同步到：
  - Android 参考实现：`WearableProfiles` / `MetricContract` / `WearableCapabilities`
  - HarmonyOS：`entry/src/main/resources/rawfile/wearable-contract.json`
  - iOS：`LingdongKangyang/Core/wearable-contract.json`
- 内容：设备 profile、能力位、指标合法范围、source、刷新节奏。

后续新增 SDK：**只允许新增 profile + 平台 Driver**；页面从契约读能力位，不允许新增独立设备页。

## 当前原生能力矩阵

| 设备 | Android | HarmonyOS | iOS |
|---|---|---|---|
| IZ18 | ✅ Veepoo | ✅ Veepoo（RingSdk） | ✅ Veepoo（真机未验收） |
| C16 | ✅ Veepoo | ✅ Veepoo（RingSdk） | ✅ Veepoo（真机未验收） |
| YC121 | ✅ 玉成 SDK | ⚠️ 无厂商 SDK，只能展示已上报数据 | ⚠️ 无厂商 SDK，只能展示已上报数据 |
| K6 | ✅ CoolWear AAR | ⚠️ 无厂商 Harmony SDK，只能展示已上报数据 | ⚠️ 有 CoolWear iOS framework，尚未接入 |

## 已做的鸿蒙验证

- HAP 构建成功（hvigor，API22 兼容）；
- 已安装到华为畅享 90 Plus（HDC serial `77UYD26319040679`，JUY-AL50，API22）；
- 已启动进入首页，截图 `_scratch/harmony_home.jpeg`；
- 鸿蒙现有 `RingSdk.ets` / `RingSync.ets` / `RingAutoSync.ets` 是 Veepoo 实现，尚未按共享契约泛化。

## 达到 100% 的剩余工作

1. Harmony/iOS 读取共享契约，设备页/指标页/能力位由契约驱动；
2. Harmony/iOS 统一展示后端设备列表与 summary（与 Android 同字段、同时间口径）；
3. iOS 接入已有 CoolWear K6 framework；
4. YC121 的 Harmony/iOS 原生连接需要厂商提供对应 SDK；否则只能保证数据/展示一致，不能保证本机直连；
5. 三端共用一套验收用例：扫描/连接、指标范围、5 分钟刷新、10 分钟落库、2 小时预取、绑定/恢复/解绑、能力 UI。

## 当前阻塞

- 荣耀 Android 机未出现在 `adb devices`（当前 USB 设备是华为鸿蒙 HDC，不是 Android ADB）；
- YC121 active 绑定在账号 `13222222222@phone.local`，需登录或授权重绑；
- YC/K6 的 Harmony 原生 SDK 当前仓库中不存在。


## 鸿蒙真机继续调试（2026-12-04 15:2x）

### 已通

- HDC：`hdc list targets` → `77UYD26319040679`（华为畅享 90 Plus / JUY-AL50 / API22）。
- HAP 已安装、启动，首页网络数据正常。
- 真实扫描到 C16：`Smart band · 22:B2:64:27:B4:24 · -80 dBm`，点击后连接成功，页面显示 `已连接 · 100%`。
- 无独立 K6 页面的规则同样适用于鸿蒙：设备入口只保留一个。

### 本轮修复

1. 删除鸿蒙「我的」里重复的「设备与数据同步」入口，统一到「智能穿戴设备」页；
   同时把所有 `page = 'devices'` 入口重定向到 `ring` 页，不再进占位页。
2. 增加成员兜底：`onboarding/status` 未返回 `member_id` 时，从家庭列表解析默认成员，
   避免直接报“未登录或未选择成员”。

### 新发现阻塞：鸿蒙登录 token 过期

- 鸿蒙 prefs `lingdong_session` 的 token `sub=0588ba75…`，是 `19900008866` 账号的旧 token；
- 调生产 API 返回 **401 / 请先登录**；
- 所以 C16 已连接、电量 100%，但点「立即同步数据」仍报“未登录或未选择成员”；
- 该账号在生产库也没有 family_members（另一个同名的鸿蒙测试成员属于账号 `13900000001`，不是当前登录账号）。

### 需要

在鸿蒙 App 退出账号，用 `19900008866` 重新登录（拿新 access token），
之后成员兜底 + C16 同步才能继续验证。不要把密码发到对话里，直接在手机上登录。


## 鸿蒙 C16 登录/同步实测（2026-12-04 15:46-15:49）

- 账号 `19900008866` 已重新登录（测试密码 `[已脱敏]`，仅测试账号使用）。
- 完成 onboarding，生产账号成员 `e212b5e7…`。
- 鸿蒙扫描到 C16：`Smart band · 20:F2:EC:64:A7:73 · -71 dBm`，连接成功 `已连接 · 100%`。
- 点「立即同步数据」后：**上报成功：新增 5**，页面 `更新于 15:48`。
- 首页健康数据已出现设备数据：步数 24、卡路里 10 kcal、距离 0.02 km，时间 `今天 15:48`；
  体温/压力/睡眠为空，符合该 C16 固件能力。
- 临时 QA 自动登录代码已移除，build-profile 签名已还原为 release；C16 同步走正式登录态。

## 仍未完成

- Android C16/YC 真机回归（荣耀 ADB 未枚举；YC 在另一账号）。
- iOS 无 macOS/Xcode，只能改代码，不能编译/真机验证。


## 「体质分析」入口修正（2026-12-04）

- 用户指出：健康数据卡的「健康分析」不是健康状态页，应改名「体质分析」。
- Android：`HomeFragment` chip 文案改为「体质分析」；`HealthAnalysisActivity` 标题改为
  `CONSTITUTION ANALYSIS / 体质分析`；构建通过。
- HarmonyOS：健康数据卡 chip 改为「体质分析」，新增独立 `constitutionAnalysis` 页
  （舌象与体质、中医体质、AI 参考、进入完整健康状态），不再进入健康状态页。
  设备截图 `_scratch/harmony_constitution.jpeg`。
- iOS：`HomeTabView` 两处文案已改「体质分析」；目标页仍是 `HealthStatusLoaderView`，
  iOS 独立体质分析页尚未实现（Windows 无 Xcode，不能编译验证）。
- 结论：三端文案已改；Android/Harmony 路由已独立，iOS 路由仍待补。
