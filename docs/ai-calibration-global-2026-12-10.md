# 全局问询质量与血压校准上下文（2026-12-10）

## 用户要求

1. 所有问题、所有用户都要像睡眠示范回答一样：专业、贴合个人档案/记录/舌象/体检化验/穿戴数据，不得通用模板。
2. 穿戴设备血压有个人校准时，问询中显示和引用必须是校准后的数据。

## 全局上下文

`_direct_voice_prompt_and_llm` 对文字问询统一注入：

- 个人档案、既往史、用药、过敏；
- 今日上报、近 7 天设备指标、最近睡眠、舌象；
- 最近 8 份体检/检查报告摘要；
- 最近 40 项结构化体检/化验指标（异常优先，含正常血常规/肝肾功能/血脂/尿/肿瘤标志物）；
- 最近 6 条同会话上文；
- 时间/时段规则。

并新增硬约束：

```text
所有康养问询都必须结合个人档案、近期日常记录、舌象、体检/化验和穿戴数据；
至少引用 2 条个人事实/数值，数据缺失就明确说缺哪一项，不得只给通用模板。
```

具体主诉（睡眠、血压、血糖等）优先聚焦；只有明确问“身体综合/整体健康”才走
`consultation_assessment` 全身评估。

## 血压校准

### 根因

`BpCalibrationStore` 只在 App 本地展示/图表里叠加偏移；问询请求只传 text/member，
后端 `_live_daily_context` 读到的是设备原始血压，AI 会引用 118/85 而不是校准后的值。

### 修复

- Android `ChatFragment` 把 `BpCalibrationStore.data()` 通过
  `VoiceRobotClient.setBpCalibration()` 随 `/voice/turn/text-stream` 发送；
- `VoiceTurnRequest` 新增 `bp_calibration`；
- `_live_daily_context` / `_direct_voice_prompt_and_llm` / `_direct_voice_stream/reply`
  接收校准偏移；
- 设备指标行和“最新每日健康档案”里的 `血压 118/85` 都替换成校准后值并标注“校准后”；
- 后端原始 metric 不改写。

### 验证

黄磊真机校准偏移：`sysOffset=35`、`diaOffset=18`。

生产容器 live context：

```text
设备最新数据：… 血压 154/103 mmHg（记录时间 12-10 02:18）…（其中血压已按个人校准显示）
最新每日健康档案：…【穿戴数据】血压 150/101（校准后）…
```

校准前原始值约 118/85，现在是 153/103、150/101。

APK 已包含 Android 发送端（`A108531F…`），但未在真实用户下重新发问验证最终回答文本；
后端健康 200；未发布。

## 边界

- 只有 Android 有个人血压校准入口；Web/Harmony/iOS 没有校准时继续使用原始值；
- 其他 AI 栏目若直接读后端 summary（不经 live context），仍可能显示原始值，需后续统一；
- 本次未逐用户回归所有问询类型。
