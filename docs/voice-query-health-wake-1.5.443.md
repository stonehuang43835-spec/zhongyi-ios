# 查询/健康分流/唤醒回归修复（2026-12-05，1.5.443）

## 用户反馈

- 安装 1.5.440 后，查询类“全部失效”，回复“没有查到记录”；
- “早上肚子胀，放屁，帮我分析原因”被当成无数据查询，没有走知识库/思考；
- 语音记录仍正常，要求不要再改坏；
- 唤醒仍不灵敏。

## 复核到的真实根因

### 1. 短查询没有疑问词，被后端判成 unknown

这些说法没有“多少/怎么样/查一下”等疑问词：

```text
我的血压
我的步数
我的心率
我的睡眠
今天体检
```

旧 `parse_intent` 只按“query_words + data_words”判断；`query_words` 不含“我的”，于是返回 `unknown`，客户端数据分支拿到空回复，最终显示“没有查到数据”。

**修复**：
- 后端增加 metric-only 查询：无数字、无建议、无记录语义时，命中
  `血压/血糖/心率/血氧/体温/体重/睡眠/步数/体检/检查报告/指标/档案` → `query_data`。
- 客户端同步把短查询送入数据分支。
- 数据查询网络失败自动重试一次。

### 2. 腹部症状不在健康问题匹配词里

旧 `isHealthChat/isHealthTopic` 有“胃/肝/肾/恶心/腹泻”等，但没有：

```text
肚子胀、腹胀、放屁、排气、嗳气、反酸、烧心、消化不良、腹痛、
肚子疼、胃疼、呕吐、打嗝、肠鸣、积食、大便、小便、尿频、尿急
```

所以“早上肚子胀，放屁，帮我分析原因”落成 unknown，既不查数据，也不进知识库。

**修复**：
- 症状词加入健康问题匹配；
- “分析/原因”加入健康问法；
- 健康分支先播“请稍等，我先思考一下”，再走知识库/康养问答。

### 3. 记录链路

没有改记录解析/确认逻辑；1.5.443 仍验证：

```text
小安，帮我记录早上6-7点在玩手机 → saved=true，玩手机60分钟
小安，早上6-7点在玩手机 → implicit saved=true
```

### 4. 唤醒灵敏度

- 唤醒词增加 ASR 近似“小爱/小艾”；
- 切片重叠 1.0s → 1.2s，减少“小安”跨切片被截断；
- 能量门限 60 → 45，轻声/远场更容易进入 ASR；
- 提醒：这是声学链路参数优化，**真机声学仍需用户实测**，模拟器文本注入不能证明。

## 实际回归（1.5.443）

```text
RUN steps 小安，今天我走了多少步？ PASS
RUN short_bp 小安，我的血压 PASS
RUN sleep 小安，今天中午我睡了多久？ PASS
RUN record_wake 小安，帮我记录一下今天5点就醒来了 PASS
RUN record_activity_range 小安，帮我记录早上6-7点在玩手机 PASS
RUN record_implicit_activity 小安，早上6-7点在玩手机 PASS
RUN health_symptom 小安，早上肚子胀，放屁，帮我分析原因 PASS
VOICE_ROUTING PASS 7/7
VOICE_GATE PASS appVersion=1.5.443
```

健康问题的实际链路：

```text
session routing flags data=false record=false health=true healthTopic=true
thinking prompt start
session health stream: 早上有点肚子胀还总放屁…
```

记录仍：

```text
session record reply saved=true: 好的，已帮您记录并存档。
```

## 发布

- Android **1.5.443 / 477**
- SHA256 `ABE8BEBF6FF444B382C7815338B9DB205538063893C31EAAE0359D2569118CB5`
- 下载：https://tend.ldityun.com/downloads/lingdong-kangyang-1.5.443.apk
- 线上 HEAD 200，VOICE_GATE PASS（7/7）
