# 睡眠口径修复：夜间睡眠与午睡必须分开（2026-12-05）

## 用户反馈

语音问“我现在身体情况怎么样”时，程序把 **0.4 小时**说成睡眠总时长；实际 0.4 小时是今天午睡，昨晚整夜睡眠是 7.1 小时。这是综合评估错误，不是简单文案问题。

## 根因

- 设备 `sleep` 的 `latest_at` 是**醒来时间**（UTC 裸时间），0.4 小时这次记录是本地 **13:13**，属于午睡；
- 7.1 小时这次记录是本地 **06:15**，属于昨晚整夜；
- 旧 `consultation_assessment` 只取 `metrics_summary.types.sleep.latest`，拿到最新的 0.4 后写成：
  - “最近睡眠 0.4 小时”
  - “睡眠可能有点不足”
  - 并据此给出睡眠不足建议；
- 旧 `/companion/stream` 没有走综合评估，直接进入 LLM，模型又按 0.4 小时自由发挥，进一步放大错误；
- 只改一个页面会漏，所以按全局链路修。

## 修复

### 1. 数据层：多段睡眠分类

新增 `service/sleep_insight.py::summarize()`：

- 按本地时间把每次睡眠分为 `night`（整夜/夜间）和 `nap`（午睡/小睡）；
- **不把多段午睡和整夜相加**；
- 同日多个夜间读数取最完整的一段（如 7.1 小时，而不是 6.0/5.4 等碎片）；
- 返回 `night_hours`、`nap_hours`、`kind`、`label`。

### 2. 综合评估

`service/consultation_assessment.py`：

- 额外查询最近 36 小时 `wearable_metrics(metric_type=sleep)`，用 `summarize()` 分类；
- 输出明确：
  - “昨晚整夜睡眠 7.1 小时，基本够用；今天午睡（小睡）0.4 小时（24分钟）（两者分开记录，不把午睡算进整夜）”；
- 只有整夜睡眠小于 6 小时才提示“睡眠不足/睡眠门诊”；
- 只有午睡时明确说“昨晚整夜睡眠还没有完整记录，不能把午睡当成整夜睡眠”；
- 修复英文版、行动建议、复测建议、LLM 事实块。

### 3. 语音入口

`/api/v1/voice/companion/stream` 在进入 LLM 前增加综合评估分支：

- `is_comprehensive_health_query` 命中“我现在身体情况怎么样/我的身体状况怎么样/整体评估”等；
- 直接调用 `comprehensive_assessment_answer(..., brief=True)`；
- 流式返回确定性评估，不再让 LLM 拿 0.4 小时自由生成；
- 不扣 AI 配额，不进入 LLM。

### 4. 其它睡眠展示位

- `voice_controller._metric_reply` / 睡眠查询：使用“今日午睡/昨晚整夜睡眠”标签，午睡不再叫“最近一次睡眠”；
- `daily_status_context`：LLM 上下文明确标注午睡，不再用午睡触发“睡眠不足”；
- `daily_report_service`：每日汇总写“今日午睡（不是整夜）”，不写“睡眠0.4小时”。

## 实测

生产服务层（2026-12-05 20:24，黄磊）：

```text
晚上好，综合评分 58 分（需关注）。血压 116/84；
昨晚整夜睡眠 7.1 小时，基本够用；
今天午睡（小睡） 0.4 小时（24分钟）
（两者分开记录，不把午睡算进整夜）；
舌象倾向脾虚湿困、阴虚夹湿。
明天上午安静坐 5 分钟后复测一次血压，记下来；
以上是康养参考，不替代医生面诊。
```

Android 语音实际日志：

```text
session routing flags data=false ... health=true healthTopic=true
thinking prompt start
session health stream: 晚上好，综合评分 58 分（需关注）。
session health stream: 血压 117/84；昨晚整夜睡眠 7.1 小时，基本够用；
今天午睡（小睡） 0.4 小时（24分钟）（两者分开记录，不把午睡算进整夜）；…
session health stream: 明天上午安静坐 5 分钟后复测一次血压，记下来；…
```

回归：

```text
python _scratch/backend_fix/test_consultation_quality.py
Ran 21 tests ... OK
```

新增测试 `test_night_and_nap_are_separated` 锁定“7.1 整夜 + 0.4 午睡分开”。

## 当前边界

- 本次为 **后端修复**，Android 仍为 **1.5.447 / 481**，无需重新安装 APK；
- 评估查询最近 36 小时睡眠明细；更早历史仍按各自日期展示；
- 如果设备只有一条最新睡眠且无法判断时段，会写“最近睡眠/短睡”，不会冒充整夜；
- 真机声学唤醒仍未验证，与本次睡眠口径无关。
