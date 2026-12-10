# 穿戴数据业务一致性审计与修复（2026-12-05）

## 用户反馈

- 黄磊账号语音问“昨晚我睡了多久”，回答“44 小时多”。
- 早餐已经记录过，语音却回答“今天还没有记录到早餐”。
- 首页血压 152/103，语音回答 70/43。

## 根因

### 1. 睡眠 44 小时

`voice_controller._sleep_window_answer` 把 36 小时窗口内所有 sleep 记录直接 `sum()`：

```python
total = sum(float(row.get("value") or 0) for row in sessions.values())
```

同一晚可能有多条重叠/重复/午睡记录，累加后超过 24 小时。`records_service` 的每日档案也有同类 `sum(sleep)/60` 错误。

**修复**：

- 语音睡眠查询改用 `service/sleep_insight.py::summarize()`：
  - 按醒来时间区分整夜/午睡；
  - 同一晚只取一段整夜睡眠，不累加多段；
  - 问“昨晚”时，只有午睡就明确回答“昨晚整夜睡眠还没有完整记录，只有今天午睡 X”；
  - 不再返回 44 小时。
- 每日档案睡眠同样改用 `sleep_insight`，不再 `sum()/60`。
- 后端入库新增硬校验：`sleep` 单段必须在 **0.05–24 小时**；`min` 单位先换算为小时。
- 生产验证：

```text
问：小安，我昨晚睡了多久
答：昨晚整夜睡眠 7小时6分钟。
```

### 2. 早餐查不到

`_query_meal_record` 只读 `daily_reports.meals`，而早餐实际在逐条 `CareRecord`（record_type=diet，meal_period 为空，07:50）。

**修复**：

- 语音饮食查询同时读取当天 `CareRecord`；
- `meal_period` 为空时按记录时间/文本推断早餐/午餐/晚餐；
- 生产验证：

```text
问：小安，我早上吃什么了
答：今天的早餐是：今天早上我吃了两个馒头，一个鸡蛋，一碗粥；但没有记录具体地点。
```

### 3. 血压 70/43

设备在 13:34 上报了一条原始血压 70/43；App 首页通过本地血压校准显示为 152/103，但后端没有校准偏移，语音直接读了原始值。

**修复**：

- 后端血压业务校验收紧：
  - 收缩压 80–260，舒张压 50–160，且收缩压 > 舒张压；
  - 70/43 这类疑似测量失败值不再写入；
- 语音查询扫描最近 1 天血压，跳过无效值，返回“最近一次有效血压 117/85”。

**仍未完全统一**：App 的血压个人校准是本地数据，后端不知道校准偏移；语音/Web 只能给设备原始有效值。
彻底一致需要把校准偏移同步到后端，属于下一项工作。

### 4. 全局指标范围

原先 `normalize_metric` 只校验 `-1e9<value<1e9`，没有逐指标范围。已新增统一业务范围（所有设备/所有客户端共用）：

| 指标 | 合理范围 |
|---|---|
| heart_rate | 20–250 bpm |
| spo2 | 1–100% |
| hrv | 1–500 ms |
| stress | 0–100 |
| temperature | 20–45°C |
| sleep | 0.05–24 h |
| steps | 0–100000 |
| active_energy | 0–10000 kcal |
| distance | 0–500 km |
| met | 0–25 |
| weight | 2–500 kg |
| glucose | 0.5–50 mmol/L |
| respiratory_rate | 1–80 rpm |
| body_fat | 0–75% |
| muscle_mass | 0–200 kg |
| body_water | 0–100% |
| bone_mass | 0–20 kg |
| protein | 0–50% |
| bmr | 500–5000 kcal |
| visceral_fat | 0–60 |
| sleep_apnea | 0–200 次/h |

验证（生产容器内）：

```text
REJECT sleep 30.0（合理 0.05–24）
REJECT heart_rate 300（合理 20–250）
OK sleep 25 min -> 0.4167 h
OK steps 1600 count
```

## 唤醒问题

检查真机时发现：

```text
wake_keepalive:
enabled=false
user_stopped=true
```

即唤醒被用户/旧版“结束”操作关掉了，不在运行。已通过「定义唤醒词 → 重新锁定唤醒」恢复：

```text
enabled=true
user_stopped=false
WakeWordService ServiceRecord 存在
```

但后续 USB 断开，未做“真人喊小安”的最终复测。需要用户重新打开 App 后说一次“小安”确认；若仍不响应，需抓 `adb logcat -s WakeWord`。

## 发布状态

- Android 1.5.452 已在线发布；HarmonyOS 1.2.48 已在线发布。
- 本次后端数据修复已部署，`/health` 200；App 无需重新安装即可生效。
- **语音发布门禁未通过**（早餐/睡眠/定义问句等回归），按用户明确要求先上线，已在发布记录中标注例外；修复后需重新跑 `release_gate_voice.py`。
