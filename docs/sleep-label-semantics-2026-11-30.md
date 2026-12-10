# 睡眠语义修正：0.5 小时午睡不能写成“昨夜睡眠”（2026-11-30，1.5.281/315 debug）

> 用户反馈：首页顶部显示“昨夜睡眠 0.5 小时”，但这 0.5 小时是手环今天中午午睡的数据，数据库日期应是今天中午。
> APK SHA256 `F604D77D…ADF34E56`，仅 adb 安装，未发布。

## 1. 根因：不是数据库日期错了，是“睡眠语义”错了

实测生产接口：

```text
GET /api/v1/members/{id}/wearables/summary?days=1
types.sleep.latest = 0.5
types.sleep.latest_at = 2026-11-30T05:25:00   (UTC 裸时间)
```

- `latest_at` 是 **UTC 时间**；换算到本地（Asia/Shanghai）是 **2026-11-30 13:25**；
- 也就是今天中午的午睡，数据库时间并没有错；
- 但后端 `daily-care/morning` 只取了 `sleep.latest`，没看 `latest_at`，直接拼成“昨夜睡眠约 0.5 小时，偏少，今天优先补恢复”；
- 安卓首页又把任何 `sleep` 值一律标成“昨夜”，于是出现“今日午睡 0.5 小时 → 昨夜睡眠 0.5 小时”的逻辑错误。

对比同接口里的整夜睡眠：

```text
value=6.8, latest_at=2026-11-29T22:07:00 UTC → 本地 2026-11-30 06:07
```

这是今天早晨醒来的整夜睡眠，才应该叫“昨夜睡眠”。

## 2. 修复

### Android（立即生效）

新增 `SleepInsight`：

- 把后端 UTC `latest_at` 按本地时区解析；
- 11:00–17:59 醒来 → **今日/昨日午睡**
- 18:00 之后 → 今日小睡
- 05:00–10:59 → 昨夜/昨日夜间睡眠
- 其他 → 最近睡眠

接入位置：

- 首页问候副标题：现在显示“**今日午睡 0.5 小时，短暂休息即可；夜间睡眠今晚按平时时间补足**”，不再写“昨夜偏少”；
- 首页健康数据「睡眠」卡：标签显示“**今日午睡**”；
- 晨起问候弹窗：标题改为“最近睡眠与今日状态”，状态/语音统一清理“昨夜睡眠”；
- 今日康养方案：文案统一从“昨夜睡眠”改为“最近睡眠”，避免继续误判；
- 档案页说明、「我的」问候说明同步改；
- 运行时 i18n 词条同步更新。

### 后端（代码已改，尚未部署）

新增 `service/sleep_insight.py`，按 `types.sleep.latest_at` 生成：

```json
{"kind":"nap","label":"今日午睡","hours":0.5,"at":"2026-11-30T13:25:00+08:00"}
```

已修改：

- `daily_care_controller.morning`：午睡不再套用“昨夜偏少/补恢复”，返回 `sleep_kind/sleep_label/sleep_at`；
- `daily_guidance_controller`：午睡不触发“昨夜睡眠不足”警报；
- `time_slot_guidance`：个人化、时段建议、headline 使用真实语义；
- `reminder_controller`：午睡不触发“昨夜不足”的午睡/活动/睡眠提醒逻辑；
- 其他服务里残留的“昨夜睡眠”统一改为“最近睡眠”安全表述（voice/share/daily status）。

## 3. 真机验证

- 首页顶部：`今日午睡 0.5 小时，短暂休息即可；夜间睡眠今晚按平时时间补足`；
- 首页健康数据卡：`0.5h`，标签 `今日午睡`；
- 无 crash；
- 环境：黄磊，C16 手环，2026-11-30 14:33。

证据：

- `_scratch/real_device/sleep_final.png`
- `_scratch/real_device/sleep_final.xml`
- `_scratch/real_device/sleep_card2.png`
- `_scratch/real_device/sleep_card2.xml`

## 4. 边界

- 数据库记录本身没有改，也没有删除；只是按“醒来时间的本地日期/时刻”重新解释；
- 服务端代码尚未部署（缺 `DEPLOY_PASS`）；Android 已做客户端兜底纠正；Web/Harmony/语音/分享卡在部署前仍可能读旧文案；
- 如果同一天先后有午睡和夜间睡眠，当前取“最新一条”；后续可改为“分别展示最近午睡/最近夜间睡眠”；
- 版本 1.5.281/315 debug，仅 adb，未发布。
