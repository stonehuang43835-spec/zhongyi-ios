# 我的康养：三版块每日康养准则（2026-12-11）

## 需求

- 首页「我的康养」入口保持图1样式；
- 进入后依据近 3–5 天饮食/运动记录、个人健康档案/慢病、体质分析、
  昨晚睡眠和最新身体状况，生成初版三餐/运动/康养建议；
- 每日滚动更新，逐步贴近个人；
- 康养准则只显示三块：
  1. 每日三餐
  2. 每日运动
  3. 其他康养建议（未来约 3 天健康趋势、内在性疾病风险观察、总体趋势）

## 后端

- `daily_guidance_controller._collect()` 新增最近 5 天 `DailyReport`：
  饮食、活动、睡眠感受、身心状态、症状；
- 新增 `_build_health_forecast()`：
  - 依据风险封顶、异常检查、血压/睡眠；
  - 输出 `trend / watch / internal_risk / disclaimer`；
  - 只写趋势和需观察信号，不诊断具体疾病；
- 响应新增：
  - `health_forecast`
  - `care_blocks = { meals, exercise, other: {headline, suggestions, avoid, forecast} }`
- AI 提示词增加：结合近 3–5 天饮食运动睡眠，不允许通用模板；
- 未来 3 天趋势必须克制、标注非诊断。

## Android

- `HomeFragment` 的 `careOnly` 分支改为 `insertCareGuidelinesCard()`；
- 卡片只显示：
  - 1·每日三餐
  - 2·每日运动
  - 3·其他康养建议（趋势 + 未来 3 天观察 + 内在风险观察）
- 支持档案 + 近 5 天记录 + 昨日睡眠；缓存优先，网络返回后刷新；
- 保留「记录/修改三餐」「查看今日方案」按钮。

## 验证

- 后端编译/部署，health 200；
- Android `assembleDebug` 成功，APK sha256
  `B5DE71723E492E1573DEE10D3B2828FA1A0E53FBA48A2224181ECA136D157603`
  （待设备在线后安装）；
- 设备 `R5CY92FPJMR` 当前 ADB 不在线，未安装/未截图；
- 未发布新 APK/HAP。
