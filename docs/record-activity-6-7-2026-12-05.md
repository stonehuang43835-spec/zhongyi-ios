# “早上6-7点在玩手机”为什么会反复“没听清”（1.5.440 修复）

## 1. 现象

用户唤醒后说：

> 小安，帮我记录早上6-7点在玩手机

小安连续回复：

> 我没有完全听清，请再重复说一次吗？！

重复 3 次仍然一样，记录没有保存。

## 2. 根因（不是麦克风没听清）

生产接口原样复现：

```text
intent=record_diet  confidence=0.45
needs_confirmation=true
saved=false
reply_text=我没有完全听清，能再说一次吗？
occurred_at=2026-12-05T07:00:00
```

四个具体问题：

1. **“玩手机”不在活动词典**：`_ACTIVITIES` 只有散步/太极/家务等，没有玩手机；
2. 解析器最后默认 `record_diet 0.45`，低于 0.6 阈值 → `needs_confirmation=true`；
3. 客户端显式记录分支把后端 `reply_text` 直接播，所以三次都播同一句“没听清”；
4. “早上6-7点”被单点正则抓成 **7 点**，且没有时间段/时长。

另外发现两个连带问题：

5. 活动句被通用食物切词误存成“食物”；
6. `build_confirmation` 把时间段的“早上”当成早餐，活动记录会播成“已帮您记录早餐”；
7. 通用记录（如“帮我记录今天去公园”）`occurred_at` 带 `+08:00`，写 `health_events` 时和数据库 naive 时间冲突，`save_failed`。

## 3. 修复

### 后端 `voice_elder.py`

- `_ACTIVITIES` 增加：玩手机、看手机、刷手机、看电视、看电脑、打麻将；
- 新增 `_TIME_RANGE_RE`：支持 `6-7点`、`6点到7点`、`6:30-7:00`，**取开始时间**；
- 活动记录保存 `duration_min=60`，`occurred_at=06:00`；
- 活动句只有在出现吃/喝/餐次词时才保留食物，避免“玩手机”变成食物；
- 新增 `record_note` 通用记录：明确“帮我记录…”但内容不属于现有分类时保存到 `notes`，不再丢内容；
- `record_diet` 才使用早餐/午餐标签；活动不再被播成“记录早餐”；
- `parse_time` 的无明确时间分支统一转 naive，避免 `event_time` 时区错误；
- 确认回复：活动保存成功统一“好的，已帮您记录并存档”，不再出现“没听清”。

### Android `WakeWordService`

- 显式记录 + 隐式记录（省略“帮我记录”）两个分支；
- 隐式记录自动补“帮我记录”前缀，避免后端按“非明确记录”只当沟通；
- 记录请求网络失败自动重试一次；
- 保存失败只提示一次“这次没有记录成功，请再说一次”，不再把“没听清”当作成功回复反复播。

## 4. 验证（生产 + App 实际路由）

生产接口：

```text
小安，帮我记录早上6-7点在玩手机
intent=record_activity saved=true needs=false
occurred_at=2026-12-05T06:00:00
activities=[{"name":"玩手机","duration_min":60}]
reply_text=好的，已帮您记录并存档。
```

App 注入：

```text
session record reply saved=true: 好的，已帮您记录并存档。
session implicit record reply saved=true: 好的，已帮您记录并存档。
```

无 thinking/LLM。

回归：

```text
VOICE_ROUTING PASS 6/6
```

新增用例：

- `record_activity_range`：“小安，帮我记录早上6-7点在玩手机”
- `record_implicit_activity`：“小安，早上6-7点在玩手机”

发布门禁：

```text
VOICE_GATE PASS appVersion=1.5.440
```

## 5. 边界

- 本条记录已保存在 **2026-12-05** 今日上报，活动“玩手机 60 分钟”，时间 06:00。
- 真机声学未验证；当前为模拟器文本注入 + 生产接口真实保存。
- “帮我记录”后面完全没内容时仍会追问，这是正确行为，不会把空记录写进档案。
