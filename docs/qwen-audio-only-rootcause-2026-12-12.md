# Qwen Live 只接受音频输入——"10 分钟后才回复"的真凶（2026-12-12）

## 一、现象复现

用真实 token 连 `/api/v1/voice/qwen`，发 `user_text` 提问「我最近血压多少」：

```text
connected        4347 ms
status 就绪      5202 ms
sent user_text   5202 ms
365205 ms error  ← 6 分 5 秒后
```

后端日志同时段每 5 秒一条心跳，之后超时：

```text
[voice-qwen] downstream event=session.usage.updated   （×70+ 次，每 5 秒）
[voice-qwen] downstream fail: {'error': {'code': 'RequestTimeOut',
              'message': 'Request timed out, please try again later.'}}
```

**这就是用户说的「问完没反应，10 分钟后突然回复」。**

## 二、根因：Qwen Live 端点只吃音频

逐个探测文本事件，全部无效：

| 事件 | 结果 |
|---|---|
| `session.input_text.append`（`text`/`delta`） | `invalid_request_error / invalid_value` |
| `session.item.create` + `input_text` | **无回复**，只有心跳，直到超时 |
| `conversation.item.create` | `invalid_request_error / invalid_value` |
| `session.response.create` 补充触发 | `invalid_request_error / invalid_value` |

对比：**音频路径完全正常**（`session.input_audio.append`），发 1.5 秒音频后
立刻返回 `audio_start` + 连续 `audio_chunk`。

结论：该模型走的是端到端语音，**不支持文本输入**。原来代码用
`session.item.create` 注入文本，模型直接忽略、连接空转到 6 分钟超时。

## 三、修复

### 3.1 后端：不再向 Qwen 转发文本

`voice_controller.py`（`client_to_qwen`）：

```python
if payload.get("text"):
    _turn_started["value"] = True
    qwen_turn_texts.append(str(payload["text"]))
    # Qwen Live 只接受音频输入；转发文本会让会话空转到 6 分钟超时
    logger.info("[voice-qwen] user_text observed (audio already streams): %s", ...)
```

文本只用于落库记录，不再发送给模型。用户这句话本身已经在音频流里，
Qwen 的 ASR 会自己听到。

**验证**：同一会话发音频后 `audio_start` 在 0 ms 内出现，不再挂起。

### 3.2 Android：区分「纯唤醒」与「唤醒+问题」

Qwen 会话是在唤醒**之后**才建立的，所以「小安，我今天走了多少步」那句
发生在建连之前，Qwen 根本听不到；而它又不能接收文本。
所以这类轮次必须走既有链路。

`WakeWordService.handleWakeCommand()`：

```java
if (QWEN_VOICE_PILOT && qwenEligible(initialText)) {
    // 纯唤醒：先腾讯说“我在”（快、稳），说完再让 Qwen 接管实时对话，
    // 避免 TTS 尾音被 Qwen 麦克风收进去当用户说话
    speakDirect("我在");
    waitTtsIdle(1500, false);
    if (startQwenVoiceSession()) return;
}
if (QWEN_VOICE_PILOT) {
    // 首句带问题：Qwen 听不到、也不能收文本 → 交给既有链路回答
    if (qwenSession != null) { qwenSession.stop(); qwenSession = null; }
}
```

`qwenEligible` 改为：**空首句（纯唤醒）才返回 true**。

路由结果：

| 用户说法 | 走哪条 | 预期耗时 |
|---|---|---|
| 「小安」 | 腾讯说「我在」→ Qwen 实时对话 | ack <1s，后续轮次 Qwen |
| 「小安，我今天走了多少步」 | 既有确定性链路 | ~1-1.5s（多 worker 后） |
| 「小安，肚子胀怎么回事」 | 既有链路（知识库 + 大模型） | 数秒 |

鸿蒙/iOS 的 Qwen 入口是用户主动打开的**实时语音页**，音频从头就在流，
不受这个限制，无需改动。

## 四、本轮其他修复（承接上一轮）

| 项 | 修复前 | 修复后 |
|---|---|---|
| 3 并发请求 | 5600 ms | 3014 ms |
| 单请求稳态 | 1746 ms | 876~1278 ms |
| Qwen status 就绪 | 8409 ms | 4656 ms |
| Qwen 首个音频 | 9151 ms | 5037 ms |
| 文本提问 | 挂 365 秒超时 | 不再发送，秒回 |
| 容器 worker | 1 个 | 3 个（gunicorn --preload，内存 857MB） |
| 首页副标题缓存 | 旧文案卡 2 小时 | 旧格式强制刷新 |

## 五、构建

```text
后端 voice_controller.py 已部署，health 200，3 worker 运行中
Android 1.5.473 / 506   assembleDebug + lintDebug SUCCESS
        APK C71C7E3FE8233EFE0B078B3EE9C2A2D8C1B6A1AA686B04870B830E9BA7C6E2AF
        手机 USB 未连接，未安装
```

## 六、遗留

1. **真机未验证**：手机连接后需确认
   - 首页红框显示「今日卦象…」
   - 说「小安」→ ack 后进入 Qwen，接着说话能快速回应
   - 说「小安，我走了多少步」→ 1-2 秒出数字
2. 鸿蒙/iOS 的 Qwen 只覆盖「实时语音页」，未覆盖唤醒常驻场景
   （它们没有 Android 那样的后台唤醒服务）。
3. 若将来阿里开放文本输入，可去掉 3.2 的分流。


## 七、补充：个人上下文必须限时加载 + 缓存（2026-12-12 晚）

第二次 `session.update` 实测同样被阿里云拒绝：

```text
first session.updated OK
  52ms error {'code': 'invalid_value', 'message': 'The request parameter is invalid'}
=> second update REJECTED
```

所以**个人上下文必须在首次 `session.update` 之前就绪**，不能中途补。

改造（`voice_controller.py`）：

1. 先查 Redis 缓存 `qwen:ctx:{member_id}`（TTL 600s），命中直接秒开；
2. 未命中时 `asyncio.wait_for(_load_enriched_instructions(), 2.5s)`；
3. 超时则用基础指令先建连，同时后台继续加载并写缓存，供下一次会话命中。

实测：

```text
首次（未命中）status 6661ms / audio 10689ms  ← 含 2.5s 上下文等待
第二次（命中）  status 4279ms / audio  5794ms  ← 上下文 4858 字直接可用
```

日志佐证：

```text
[voice-qwen] context load timed out (2.5s), use base instructions
[voice-qwen] enriched instructions from cache chars=4858
```

## 八、最终构建版本

```text
Android 1.5.473 / 506
        APK C71C7E3FE8233EFE0B078B3EE9C2A2D8C1B6A1AA686B04870B830E9BA7C6E2AF
Harmony 1.2.60 / 1002060
        HAP 3B4A9BD30270C2EB19A2987885F05D2DDE0C955A33215B032ABC7E140E1C0C43
        （原 1.2.59 构建用的 app.json5 仍是 1.2.57，已修正并重建）
后端：3 worker + 上下文缓存已部署，health 200
```


## 九、最终结论：Android 唤醒链路暂不启用 Qwen（2026-12-12 09:00）

曾尝试让纯唤醒（空首句）交给 Qwen，结果**语音门禁回归失败**：

```text
RUN wake_only 小安
FAIL wake_only wake-only did not ack 我在 / no listening ready
VOICE_ROUTING FAIL 5/11
```

原因：唤醒 ack「我在」与 `listening ready` 是既有产品的硬性验收点，
Qwen 接管后这条链路不再成立；而 Qwen 又收不到唤醒前那句话的文本。
两者不可兼得。

**决定**：`QWEN_VOICE_PILOT = false`（回到已提交状态），并在常量处写明
重新启用前必须先实现「唤醒音频转发」。回退后门禁恢复：

```text
VOICE_ROUTING PASS 11/11
VOICE_GATE PASS
GATE PASS (update prompt)
ISSUE_REGISTRY_GATE PASS (138 checks)
```

后端「不再向 Qwen 转发文本」的修复**保留**——鸿蒙/iOS 的实时语音页仍用 Qwen，
即使将来误发文本也不会再挂 6 分钟。

### 若要真正启用 Qwen，下一步必须做

在 `WakeWordService` 把触发唤醒的那段 PCM（`recordUtterance()` 的音频）
在 `QwenVoiceSession` 连接成功后按帧推给上游，让 Qwen 直接听到
「小安，我走了多少步」。这一步完成后才可重新打开 `QWEN_VOICE_PILOT`，
并同步调整 `wake_only` 验收点（改为检查 Qwen `status=ready` 而非腾讯 ack）。

## 十、真机实测时延（1.5.473 / 506，R5CY92FPJMR）

数据查询（步数）：

```text
09:04:17.500  session heard: 今天我走了多少步
09:04:18.707  session query reply: 今天没有记录到步数。   +1.21s
09:04:18.723  direct tts wait                          +0.02s 开始播
```

知识定义（高血压是什么）：

```text
09:02:29.020  session heard: 高血压是什么
09:02:29.470  session health stream: 高血压是血液在血管里的压力…  +0.45s
```

即：**识别完成到开口，数据查询 1.2 秒、知识问答 0.45 秒**。
