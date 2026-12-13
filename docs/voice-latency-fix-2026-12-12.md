# 手机端语音响应慢 / 延迟回复——根因与修复（2026-12-12）

用户反馈两点：
1. 首页红框（问候副标题）还是「昨天您提到…」，运势没生效；
2. 唤醒变快了，但回答问题仍慢，甚至 10 分钟后突然回复。

## 一、运势没生效：App 2 小时时段缓存

`HomeFragment.loadGreetingSubtitle()` 把 `/daily-care/morning` 响应存进
`LastKnownStore`，键含日期 + 2 小时时段；只要
`AiSlotCache.isCurrentSlot(KIND_MORNING)` 为真就**直接复用、不再请求**。

所以后端 07:20 改成「今日运势…」后，手机仍会显示 06:00 时段的旧文案，
最长要等 2 小时。

**修复**（`HomeFragment.java`）：旧格式强制刷新。

```java
final boolean cachedOutdated = cachedMorning != null
        && !cachedMorning.optString("life_text", "").contains("今日运势");
if (!cachedOutdated && cachedMorning != null
        && AiSlotCache.isCurrentSlot(..., KIND_MORNING)) {
    // 仅在缓存是新格式时才跳过刷新
    return;
}
```

## 二、回答慢 / 延迟回复：串行排队

### 2.1 单 worker（本次首要根因）

`Dockerfile` 原来是 `CMD ["/app/.venv/bin/python", "main.py"]`，
`uvicorn.run(app)` **没有 workers 参数** → 容器内只有 1 个 python 进程，
2 核机器只用 1 核。

实测（生产 API，真实计时）：

```text
                        修复前        修复后
3 并发 voice/command    5600 ms  →  3014 ms   (-46%)
单请求（稳态）          1746 ms  →   876~1278 ms  (-49%)
```

并发时每个请求都膨胀到 5.6s、串行只要 1.7s —— 这就是「排队」的铁证，
也是「等很久才突然回复」的来源。

### 2.2 为什么之前多 worker 失败 / 这次怎么成功

第一次尝试用 `uvicorn.run(workers=N)`：子进程**反复崩溃**（OOM）。
原因：uvicorn 的多进程是 **spawn**，每个子进程重新 import 应用 →
各自加载 36 万文档的 KB 索引（约 480MB）→ 3.5GB 机器装不下。

这次改用 **gunicorn + UvicornWorker + `--preload`**：

- master 先 import 应用、加载 KB 一次；
- 再 fork 出 worker，子进程通过**写时复制（COW）共享**已加载的内存；
- 实测 3 worker 总内存 **857MB**，不再 OOM。

`Dockerfile` 改动：

```dockerfile
RUN uv pip install --python /app/.venv/bin/python --no-cache-dir "gunicorn==21.2.0"

CMD ["/app/.venv/bin/gunicorn", "main:app", \
     "--worker-class", "uvicorn.workers.UvicornWorker", \
     "--workers", "3", "--preload", "--bind", "0.0.0.0:8000", \
     "--timeout", "300", "--keep-alive", "65", ...]
```

部署后容器内可见 **3 个 gunicorn worker** 进程，内存 857MB / 3.5GB。

### 2.3 Qwen 建连前阻塞式预取（第二根因）

`/voice/qwen` 原来在**连接 DashScope 之前**串行 `await` 了：

- 4 次 `/voice/command` 数据查询（睡眠/血压/心率/步数）
- 1 次舌象查询
- 1 次 `_live_daily_context`（知识库 + 档案 + 报告，最重）

每一项都是 1-2 秒，累计把首音拖到 **8.4-9.1 秒**。

**修复**（`voice_controller.py`）：

1. 预取改 `asyncio.gather` 并发；
2. **建连优先**：先用最小指令连 DashScope、发 `session.update`、
   等 `session.updated` → 立刻回 `status`；
3. 上下文改后台任务 `_push_enriched_context()` 加载，完成后再发第二次
   `session.update` 补充（用 `_turn_started` 标记，本轮已开口就不打扰）。

实测：

```text
                    修复前      修复后
status 就绪          8409 ms →  4656 ms
首个 audio_chunk     9151 ms →  5037 ms
```

> 其中「connected 3442ms」是**本机到服务器**的 TLS 建连
> （`GET /health` 冷连 3474ms、热连 223ms 可复现），手机端保持长连接不受此影响。

### 2.4 关于「10 分钟后才回复」

逐项排查客户端等待：

| 位置 | 超时 |
|---|---|
| `commandResult` latch | 10 s |
| 转写 latch | 12 s |
| `ApiClient.readTimeoutMs` | 90 s |
| 唤醒会话硬超时 | 60 s |
| Qwen 重连窗口 | 180 s |

**没有任何 10 分钟级的等待**。该现象最可能来自本轮期间后端被反复重建
（7:20-8:10 共重建 6 次，每次 2-4 分钟），期间请求挂在 nginx→容器切换上，
重启后才返回。多 worker + 后续稳定部署可消除。

## 三、当前状态与验证

```text
后端：gunicorn 3 worker + --preload，KB 内存共享，health 200
     /voice/qwen 上下文延迟加载已上线
Android 1.5.472 / 505   assembleDebug + lintDebug SUCCESS
     APK 7899A8EF1A4399E01F47423A353606A39D4B7B6401321CD623D75829E8F089B2
     （手机 USB 又断开，本轮未安装）
Harmony 1.2.59 / 1002059  已含 QwenVoice 主线（上一轮构建通过）
iOS：QwenVoiceClient 已实现，未编译（Windows 无 Xcode）
```

## 四、遗留

1. **验证待补**：手机连接后需确认红框已变「今日运势…」；
2. 多 worker 后各 worker 有独立进程内缓存（AI 时段快照等），
   命中率略降但正确性不受影响（Redis 仍共享）；
3. 冷启动首个请求仍 ~4s（单 worker 内首次打开 KB 连接），
   若要消除需在 gunicorn worker 启动钩子里预热。


## 五、运势口径修正（2026-12-12 09:10，用户要求）

用户明确：**「今日运势，不是卦象，不要提卦象」**。

- `fortune_service.build_fortune()` 输出改为 `今日运势：<白话建议>；<个性化提示>`，
  六十四卦只保留**内部取象**用于同日稳定（`member_id+日期` 哈希），
  **卦名不进文案**；
- 同时清掉带卦辞原文的意象：`天行健/地势坤/云上于天/如履虎尾/天地交泰/谦谦君子/
  一阳来复/水行险中/附丽而明/光入于地/行路难/宜修井/鸿雁渐进/柔胜刚` 等，
  统一改成白话运势（如「宜主动，把要紧事往前推」「宜承纳，多听少驳」）；
- Android `HomeFragment` 缓存判定同步：`life_text` 不含「今日运势」或仍含「卦象」
  一律视为旧缓存强制刷新。

生产验证：

```text
life_text: 今日运势：宜顾家，先把家里理顺；清晨缓起，先静坐两分钟再下床
```

真机（1.5.474 / 507）：

```text
早上好, 黄磊
今日运势：宜顾家，先把家里理顺；清晨缓起，先静坐两分钟再下床
```
