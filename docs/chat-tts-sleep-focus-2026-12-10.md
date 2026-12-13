# 语音播报开关与睡眠问询聚焦修复（2026-12-10）

## 1. 右上角语音播报关闭仍自动播报

### 现象

真机问询页右上角「语音播报」开关为关闭，回答仍自动播放。

### 根因

`ChatFragment` 在流式回答、本地回答、记录提示、失败提示处直接调用
`tts.speak(...)`，没有检查 `VoicePlaybackStore.isEnabled()`。

### 修复

新增 `ChatFragment.speakIfAllowed()`：

```java
if (tts == null || text == null || text.trim().isEmpty()) return;
if (!VoicePlaybackStore.isEnabled(requireContext())) return;
tts.speak(text);
```

所有问询页 TTS 调用统一走该入口；右上角开关切到关闭时还会立即 `tts.stop()`。

### 验证

- 真机 `voice_playback.xml`：`enabled=false`；
- APK `FFA69D72…29CC` 已安装；
- 代码层已确认问询页不再有裸 `tts.speak` 调用；
- 未做“关闭开关后实际听不到声音”的声学录音验收。

## 2. 睡眠问题被改成全身综合评估

### 现象

用户问：

```text
我最近睡眠不好，晚上半夜醒来就睡不着了，全面分析一下咋回事
```

选择“详细”后，回答是综合健康分 59、血压、舌象、近 7 天步数等全身评估，
没有聚焦“半夜醒来睡不着”。

### 根因

`consultation_assessment.is_comprehensive_health_query()` 的正则把
「全面 + 分析」直接判为综合评估，即使前面主诉是睡眠；随后
`chat_preanswer_service` 走 `health_assessment`，绕过睡眠问题分析。

### 修复

- 新增 `_TOPIC_SPECIFIC_RE`（睡眠/睡不着/半夜醒/夜间醒/早醒/血压/血糖/头晕/腹胀等）；
- 新增 `_WHOLE_BODY_RE`（身体/健康/全身/体质/整体 + 综合/整体/全面/情况/评估）；
- 具体主诉存在、且没有明确“身体综合/整体健康”时，不判综合评估；
- 文字提示词要求：用户问具体症状时先聚焦主诉，不得改写成全身综合评分/体检总评模板。

### 验证

`is_comprehensive_health_query` 生产容器实测：

```text
我最近睡眠不好，晚上半夜醒来就睡不着了，全面分析一下咋回事 → False
我现在身体综合情况如何 → True
全面分析一下我的身体健康状况 → True
```

生产 QA 同一问题：

```text
首轮 choice_prompt
回“详细”：voice_direct，705 字
```

回答聚焦“睡眠维持困难”，分析夜醒、慢性炎症背景、睡眠卫生，给了睡眠日记和复查建议，
不再以综合健康分/全身评估开头。

## 当前版本

- APK `FFA69D72…29CC`，已安装真机；
- 后端已部署，健康 200；
- 未发布。


## 2026-12-10 10:10 追加：答案 81 字截断

真机 10:07 的睡眠回答只到「晚餐偏油偏」，数据库 assistant 内容也只有 81 字，
不是用户看到的前端截断，而是后端模型输出提前结束。

根因：文字直连使用 `deepseek-v4-flash` 推理模型，`max_tokens=1200` 同时包含
reasoning 与正文；复杂睡眠/体检上下文把预算耗尽，只吐出半句就结束。

修复：

- 文字模式 `max_tokens` 提到 **4096**；
- 直连流结束若正文 <120 字且不以句号/问号结尾，视为不完整，回退 Agent，
  不把残句落库；
- 提示词增加睡眠专项结构：夜醒模式、4 条可能原因、3 条今天可做、
  2 周睡眠日记、红旗与就医边界。

生产 QA 同一睡眠问题：`voice_direct` 694 字，完整到“以上是康养参考…”；
不再出现 81 字残句。
