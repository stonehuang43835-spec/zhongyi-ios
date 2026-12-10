# 记录类指令统一慢响应垫句（1.5.446）

## 规则

所有记录类指令（显式“帮我记录”、隐式活动/饮食/症状记录）统一：

- 后端 1.2 秒内返回：不播垫句，直接播确认；
- 超过 1.2 秒未返回：先播 **“稍等，我正在记录。”**
- 保存返回后，**等垫句播完**，再播 **“好的，已帮您记录并存档。”**
- 保存失败：垫句后只播“这次没有记录成功，请再说一次”，不谎称已存档。

## 实现

`WakeWordService.commandRecordWithFiller(text)`：

1. 主线程 `Handler.postDelayed` 1.2 秒；
2. 超时且请求未完成 → `speakDirect("稍等，我正在记录。")`；
3. 网络失败自动重试一次；
4. 请求结束取消定时器；
5. 如果垫句已经播过，先 `waitTtsIdle(3500, false)`，避免成功确认调用 `speakDirect` 时 `serverTts.stop()` 把垫句截断；
6. 再返回结果，由原记录分支播确认。

显式/隐式记录两个分支都使用同一个 helper；查询、健康、唤醒链路未改。

## 实测

App 日志（模拟器，真实 app 路由）：

```text
session routing flags data=true meal=false record=true health=false
record slow, filler spoken
session record reply saved=true: 好的，已帮您记录并存档。
direct tts wait len=12 bargeIn=false
```

时间线：

```text
请求开始 02:52:53.816
垫句 02:52:55.054（1.24s）
确认 02:52:57.934（垫句后约 2.9s）
```

这证明确认语没有在垫句刚播时抢断。

## 回归

```text
VOICE_ROUTING PASS 10/10
steps / short_bp / last_night_sleep / meal_query / sleep /
wake_only / record_wake / record_activity_range /
record_implicit_activity / health_symptom

VOICE_GATE PASS appVersion=1.5.446
```

## 发布

- Android **1.5.446 / 480**
- SHA256 `BCBE044C49F4D1FB4C85FC3BFF9E5EEFB5A32EB8C9C6A4CDBFC5605D775E1A93`
- 下载：https://tend.ldityun.com/downloads/lingdong-kangyang-1.5.446.apk
