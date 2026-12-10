# 问询上下文（三餐/睡眠/心率）与心率折线图修复

日期：2026-12-02 · 版本：Android 1.5.384 / 418 · 后端修改待部署 · 未发布

## 一、用户反馈

- 账号 13222222222、黄磊账号：
  - 已上报今日情况（午餐：土豆鸡肉、烧麦、米饭），问“今天中午吃了什么”回答不出；
  - 问“中午睡了多久”回答不出；
  - YC 戒指连接正常、首页显示心率；问“当前心率”回答“看不到实时数据”；
  - 让 AI“用历史心率显示折线图”无法回答。

## 二、根因

### 1. 问询走直连 LLM，缺少今日实时上下文

`ChatFragment` 调 `/api/v1/voice/turn/text-stream`；该接口默认 `VOICE_TURN_STREAM_DIRECT=1`，
走 `_direct_voice_prompt_and_llm`，只注入：

- 档案基本信息（`_companion_profile_text`）；
- `companion_memory_service` 每日记忆。该记忆对饮食只写“今日饮食已记录 N 餐”，**没有具体内容**；
- 语音 V3 提示词。

没有注入今日 `daily_report` 的具体 meals、睡眠、设备最新心率/血压/血氧。所以模型只能回答
“看不到/不知道”，即使首页/数据库里已经有数据。

### 2. 问询界面没有图表能力

`ChatAdapter` 只有文本（用户/AI两种 ViewType），不能渲染折线图；即使 AI 想给趋势图也没有承载位置。

## 三、修复

### 1. 后端：每轮注入今日实时上下文

新增 `daily_status_context.build_live_daily_context()`（并在 `voice_controller` 保留同口径 helper）：

- 并发加载 `daily_report_service.get_today` + `device_service.metrics_summary(days=7)`；
- 输出：
  - 今日已上报饮食：早餐/午餐/晚餐/加餐的具体内容（如“午餐：土豆鸡肉、烧麦、米饭”）；
  - 今日活动、不适、睡眠感受（good→睡得好）、心情、康养项目、备注；
  - 设备最新：心率（含记录时间）、血压、血氧、最近一次睡眠、HRV、压力、体温、近 7 天步数合计/平均心率；
  - 明确提示“回答必须优先引用，禁止说看不到/不知道；缺失才说暂无记录”。

注入位置：

- `voice_controller._direct_voice_prompt_and_llm`（`/voice/turn`、`/turn/stream`、`/turn/text-stream` 直连）；
- `voice_controller` 的 `/companion/stream` 系统提示词；
- `chat_servcie._resolve_user_profile` 的 `wearable_daily_context`（Agent 回退路径）。

### 2. Android：问询内嵌心率折线图

- `ChatAdapter` 新增 `TYPE_CHART`、`item_message_chart.xml`、`MetricChartView.setLineData()`；
- `ChatFragment.send()` 检测“心率 + 折线图/趋势/历史/曲线/图表”意图，插入图表气泡并请求：
  `/api/v1/members/{id}/wearables/metrics?metric_type=heart_rate&days=7&limit=500`；
- 数据 ≥2 天：按天平均绘制近 7 天折线；只有今天/刚连接：回退最近 30 个原始点（避免空图）；
- 图表标题/说明走 9 语言词典（最近心率趋势、近 7 天平均心率…、最近心率记录…）。

## 四、验证

- 后端：`python -m py_compile voice_controller.py daily_status_context.py chat_servcie.py` 通过；
- Android：`assembleDebug` + `lintDebug` BUILD SUCCESSFUL；APK 1.5.384/418；
- **未真机验证**：当前无设备连接；模拟器登录态 401，无法验证真实三餐/心率数据与图表接口；
- **后端未部署**：本机 `DEPLOY_PASS` 未设置，按规则不能静默部署；部署后问询上下文才会在生产生效。
- **Android 未发布**：只构建，未安装到用户手机、未更新线上清单。

## 五、部署/复测

后端（需 `DEPLOY_PASS`）：

```powershell
$env:DEPLOY_PASS='***'
python _scratch\deploy_backend_fix.py --files controller/voice_controller.py service/daily_status_context.py service/chat_servcie.py
```

部署后用一个有上报/配戴设备的账号问：

1. “我今天中午吃了什么？” → 应引用午餐具体内容；
2. “中午睡了多久？” → 有午睡记录则引用；无记录应说“今天没有午睡记录，最近一次睡眠是…”；
3. “我现在心率多少？” → 引用设备最新心率与时间；
4. “用历史心率画折线图” → 问询气泡内出现折线图。

Android 安装（USB 调试期只 adb install）：

```powershell
adb -s R5CY92FPJMR install -r hardware\android\app\build\outputs\apk\debug\app-debug.apk
```
