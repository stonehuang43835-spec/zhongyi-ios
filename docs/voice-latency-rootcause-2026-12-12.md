# 手机端语音延迟根因与优化（2026-12-12，P0）

用户反馈：手机端唤醒、查询、分析每次间隔都超过 5 秒，比 ESP 还慢；并询问是否 Qwen 优先。

## 一、实测数据（生产 API，真实计时）

```text
GET  /health                 3400 ms   ← 冷连接
GET  /membership/plans        299 ms
GET  /sync/state              278 ms

POST /voice/command #1       4732 ms
POST /voice/command #2       1388 ms
POST /voice/command #3       1050 ms
POST /voice/command #4       1100 ms
POST /voice/command #5       5307 ms
POST /voice/command #6       1750 ms

POST /voice/tts  #1          1021 ms
POST /voice/tts  #2          3734 ms
```

**并发对比（决定性证据）**：

```text
3 个并行 voice/command：5615 / 5603 / 5599 ms   ← 排队
3 个串行 voice/command：1746 / 1794 / 2042 ms   ← 单请求本来只要 1.7s
```

并发时每个请求都膨胀到 5.6s，而串行只要 1.7s → **请求在服务端串行排队**，不是网络慢。

## 二、根因（两个，都是代码级）

### 根因 1：uvicorn 单 worker

`backend/main.py`：

```python
uvicorn.run(app, host="0.0.0.0", port=8000, ...)   # 没有 workers 参数
```

容器里只有 **1 个 python 进程**（容器内 `ls /proc` 确认），2 核机器只用 1 核，
任何并发都排队。CPU 负载仅 0.55/2，**根本不是资源不够，是没并行**。

### 根因 2：KB v2 用同步 sqlite 阻塞事件循环

`knowledge_v2/store.py` 是同步 `sqlite3`，而 `pipeline.search()` 是 `async def`，
内部直接 `self.store.find_entities(...)` / `self.store.search(...)`；
`detect_books` / `book_titles` / `related` 同理。

同步 IO 跑在事件循环里 → **一个请求独占整个事件循环**，
其它请求（含 TTS）全部等它，这就是并发 5.6s 的来源。

## 三、修复

### 3.1 尝试多 worker → 失败并回滚

`main.py` 增加 `UVICORN_WORKERS`（默认 `min(4, cpu)`）后，
子进程**反复崩溃**：

```text
INFO:  Started parent process [1]
INFO:  uvicorn workers=2（并行处理语音/问询请求）
INFO:  Waiting for child process [97]
INFO:  Child process [97] died
（循环重启）
```

原因：每个 worker 都要重新加载 `kb_v2.sqlite3`（36 万文档、约 480MB 内存），
2 核 / 3.5GB 机器装不下两个副本 → OOM。

**已回滚 main.py 到备份**（`main.py.bak_20261212_062809`），服务恢复 health 200。
多 worker 不可行，用异步化解决。

### 3.2 KB v2 同步调用改线程池（已部署）

`knowledge_v2/pipeline.py`：

```python
async def _store_search_async(self, *args, **kwargs):
    """同步 sqlite3 的 FTS 查询放到线程池，避免阻塞事件循环。"""
    return await asyncio.to_thread(self.store.search, *args, **kwargs)
```

并把这些调用改为 `await asyncio.to_thread(...)`：

- `store.find_entities`（实体卡，2 处）
- `store.search`（FTS，4 处 → 统一走 `_store_search_async`）
- `store.detect_books` / `store.book_titles` / `store.related`

`quick_answer()` 是同步方法，内部调用保持原样（它的调用方已有线程隔离）。

## 四、优化效果（同一测试脚本，部署后复测）

```text
                 修复前              修复后        改善
3 并发 voice/command   5600 ms      3014 ms      -46%
串行 voice/command     1746 ms       883 ms      -49%
```

单请求已接近服务层理论下限（容器内直调 `preanswer` 热态 857-982ms）。

## 五、Qwen 优先级核实（用户第二个问题）

**代码现状：Qwen 被全局关闭，全部走腾讯 TTS。**

`WakeWordService.java`：

```java
private static final boolean QWEN_VOICE_PILOT = false;
// 2026-12-07：分析/康养规则优先，语音统一走对话框链路
```

`handleWakeCommand()` 里 `if (QWEN_VOICE_PILOT && qwenEligible(...))` 因此永远不成立，
所有播报走 `speakLocal()` → `ServerTts`（腾讯云 TTS）。

**已按要求改为 `QWEN_VOICE_PILOT = true`**，仍保留边界（`qwenEligible`）：

| 走 Qwen Live | 走本地/后端（不让 Qwen 猜数据） |
|---|---|
| 开放式康养对话 | 数据查询（步数/睡眠/血压…） |
| 症状咨询（非分析） | 天气、日期、结束语 |
| | 记录指令 |
| | 分析类问题（走对话框问简短/详细） |
| | 定义/科普题（本地知识库） |

Qwen 握手失败或能力不足时自动回退腾讯 TTS（`startQwenVoiceSession()` 返回 false）。

## 六、构建

```text
Android 1.5.470 / 503   assembleDebug SUCCESS
         APK SHA256 4D1F42E2B4C399E947E41F7C13372066579BA975EB8B6881543075612F56F78D
         已 adb install 到 R5CY92FPJMR
后端 knowledge_v2/pipeline.py 已部署，health 200
```

## 七、遗留与后续

1. **多 worker 需要更多内存**：若要真正多进程并行，需先把 KB 索引改成
   共享内存映射（`sqlite3` mmap）或外部服务，否则 3.5GB 机器只能单进程。
2. **分析类问题仍走对话框 + 腾讯 TTS**：这是产品设计（要先问「简短还是详细」），
   所以分析类天然比数据查询慢；若要更快，需要改交互（默认直接给简短版）。
3. **未发布**：语音门禁 `VOICE_GATE` 仍需通过后由用户确认发布。
