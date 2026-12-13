# claw4「死机」根因：上下文注入性能回归（2026-12-12）

> 用户报障：「claw4 又死机了」，随后补充关键线索：
> 「我告诉你后，你在检查，claw4 屏幕闪了一下，又活过来了」
>
> 登记册：`ESP-033`

## 0. 结论

**这是我上一轮（ESP-031）引入的性能回归，不是设备硬件问题。**

我给 `_live_daily_context()` 补 5 个数据域时用了**串行 await + 全量重查询**，
其中 `kb_v2_quick_answer()` 单次要 **23.6 秒**，
把整轮回答拖到 **18.5 秒**，逼近 ESP 的 20 秒上限 → 设备卡在「回答中」→ 屏幕定格。

## 1. 「屏幕闪一下又活过来」= 我触发了复位

用户这句话是关键证据。我在排查时执行了 esptool 读 coredump，其输出：

```
Hard resetting via RTS pin...
```

**RTS 复位就是那一下"闪"**。也就是说：

- 设备此前是**卡死（hang）**，不是 panic 崩溃；
- 我读 coredump 的动作顺手把它复位了，于是"又活过来"。

### 佐证：本次没有新崩溃

```
coredump 分区：非 0xFF 字节 32993，结尾 0x84BF
上一次读的：  非 0xFF 字节 32993，结尾 0x84BF   ← 完全相同
```

**字节完全一致 = 本次没有产生新 coredump**，排除了固件崩溃。
串口实时读也证实设备健康：`CPU 22-27%、内存 99KB、net online=1`。

## 2. 真正的元凶：MCP 日志

```log
q=我现在的综合健康状态如何？
→ preanswer type=health_assessment len=120     ← 答案其实已经生成
→ tools/call ms=18563                          ← 18.5 秒才返回
→ WARNING live_context TIMEOUT ms=2631
→ ERROR _GatheringFuture exception was never retrieved
→ ERROR CancelledError
→ 容器状态：Up 2 hours (unhealthy)
```

## 3. 逐项 profile：23.6 秒的元凶

```
公共知识库 kb_v2_quick_answer()   23661ms   返回空     ← 同步扫 36 万文档 SQLite
健康概览                          896ms
full_record                       210ms
康养准则                          189ms
个人知识库                         25ms
定位                               2ms
```

### 为什么 `wait_for(timeout=1.2)` 没救回来

```python
await asyncio.wait_for(asyncio.to_thread(_kbq, ...), timeout=1.2)
```

`wait_for` 超时只是**放弃等待**，线程仍在后台跑满 23 秒，
持续占用 GIL 与 SQLite → 整个容器变 unhealthy → ESP 等不到返回。

**教训**：`to_thread` 包同步函数时，光有 `wait_for` 不够，
必须控制"不要发起这次调用"或给整个 gather 加预算。

### 更关键：这次查询本来就是多余的

`dialog_voice_bridge` **已经有** `_public_kb()` + `_self_public_kb()` 两路知识库检索。
我在 live context 里再加第三路，纯属重复；而且这一路命中率极低（实测返回空），
等于**花 23 秒买一个空结果**。

## 4. 修复

| # | 修法 | 效果 |
|---|---|---|
| ① | 5 项注入改 `asyncio.gather` **并发** | 耗时取最慢而非累加 |
| ② | 每项**硬超时**（评分 2.5s / 定位 1.2s / 准则 1.5s / 私库 1.5s） | 单项慢就跳过 |
| ③ | 整体 **4 秒总预算**兜底 | 超时用已拿到的部分 |
| ④ | **复用已有 `_full`**，不再重复 `get_full_record` | 省 210ms |
| ⑤ | **移除** live context 的公共知识库查询 | 省 23.6 秒 |

## 5. 验证

| 指标 | 修复前 | 修复后 |
|---|---|---|
| 「我现在的综合健康状态如何」 | **18563ms** | **531ms**（快 35×） |
| live context 平均 | 4670ms+（曾达 23s） | **3490ms** |
| live context 最慢 | — | **4042ms** |
| 「我今年的年龄是多大」 | — | 202ms |
| 「今天的首检情况怎么样」 | — | 10ms |
| 「帮我分析一下我的化验结果」 | — | 6942ms（引用真实化验值） |

**5 项上下文注入仍全部生效**（7194 字，18/18 数据域）——修性能没有牺牲能力。

回归：`tests/test_context_perf_prod.py` **10 项 PASS**。

## 6. 固化规则

1. **`_live_daily_context()` 是每条问询都要跑的**，任何新增查询必须：
   - 并发执行，不串行累加；
   - 单次 ≤1.5 秒，整体 ≤4 秒；
   - 已经取过的数据**复用**，不重复查。
2. **`to_thread` 包同步函数时，必须有外层预算**——`wait_for` 只放弃等待，
   线程照样跑满，照样拖垮容器。
3. **知识库检索不要在 live context 里重复做**：`dialog_voice_bridge` 已有两路；
   live context 只放"事实数据"，知识库交给 bridge。
4. **判断"设备死机"先看 MCP 耗时**：`tools/call ms=` 超过 15 秒就是后端慢，
   不是设备问题；coredump 字节没变 = 没有新崩溃。
5. **屏幕闪一下 = RTS 复位**：别把排查动作当成设备自愈。
