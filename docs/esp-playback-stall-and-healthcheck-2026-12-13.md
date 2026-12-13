# claw4 播一小段后停顿 + MCP 健康检查误配（2026-12-13）

> 用户报障：「claw4 又出现播放一小段后停顿了，画面显示回答中」
>
> 登记册：`ESP-037`（健康检查误配）、`ESP-038`（播一半停顿）

## 0. 结论

**三个缺陷叠加导致停顿**，与设备硬件无关：

| # | 缺陷 | 后果 |
|---|---|---|
| ① | 流式预算 `30s` > MCP 硬超时 `20s` | 超时**丢弃已生成的 600–700 字** |
| ② | `min_first_chars=6` + 首句放宽逗号 | 首句仅 **8 字**，播 1 秒就断档 |
| ③ | `on_sentence` 从未被调用点传入 | 流式对 ESP **是死代码** |

另外 `unhealthy` 是独立的健康检查误配（假警报），但与本次停顿**无因果关系**。

## 1. 缺陷①：流式预算与硬超时冲突（主因）

```python
# dialog_voice_bridge.py
STREAM_TOTAL_BUDGET_SECONDS = 30.0    # 流式允许跑到 30 秒
# xiaozhi_mcp.py
ANSWER_TIMEOUT = 20                    # 但 20 秒就放弃
```

**30 > 20**，所以流式"安全阀"**永远不会触发**。

20 秒一到：

```python
except asyncio.TimeoutError:
    answer = "这个问题查得有点久，我先记下了。..."   # ← 已生成内容全部丢弃
```

设备侧的时间线：

```
0–4s    服务端取数（live_context 2.0s 等）
4s      首句生成，设备开始播「黄叔叔，夜里了，」（只有 8 字）
5s      播完，没内容了
5–20s   等后续内容……（服务端还在生成）
20s     MCP 硬超时，返回一句「查得有点久」
        → 设备收到的是无关话术，前面的分析全丢
        屏幕上一直是"回答中"
```

## 2. 缺陷②：首句只有 8 个字

实测日志：

```
first_sentence ms=4451 len=8      ← 只吐 8 个字就下发
```

`min_first_chars=6` 意味着第 6 个字（逗号处）就允许切句，而分析类模型常以「黄叔叔，夜里了，」起句。

**播 8 个字只需约 1 秒，之后必须干等下一段生成完（数秒）——这就是"播一小段后停顿"。**

修复后：

```
first_sentence ms=3940 len=59     ← 59 字，播约 5 秒，衔接得上
```

## 3. 缺陷③：`on_sentence` 是死代码

`dialog_voice_bridge._stream_answer` 完整实现了逐句回调：

```python
async def _stream_answer(..., on_sentence=None):
    ...
    if on_sentence is not None:
        await on_sentence(sentence)     # 每凑满一句就下发
```

但查 `xiaozhi_mcp.py` 全部 6 个 `_answer_dialog_choice` 调用点：

```
行 1044  → 未传 on_sentence
行 1077  → 未传 on_sentence
行 1100  → 未传 on_sentence
行 1351  → 未传 on_sentence
行 1403  → 未传 on_sentence
行  557  → 接收了参数但上游没人给
```

**全链路未接通。** 而且即使接通也没用：

**MCP 协议 `tools/call` 是一问一答，返回一个完整字符串，没有"推送句子"的通道。**

所以流式对 ESP **无从生效**，不要再指望它救场。

## 4. 修复

| # | 改动 | 理由 |
|---|---|---|
| ① | `STREAM_TOTAL_BUDGET_SECONDS` **30.0 → 15.0** | 必须**小于** 20s 硬超时，留 5s 组包；到点前交出已生成内容而非全丢 |
| ② | `min_first_chars` **6 → 30** | 首句至少 30 字才切，避免播 1 秒就断档 |
| ③ | 新增 `_late_answer` 超时兜底缓存 | dialog 成功即写缓存（60s TTL、8 条），硬超时后读回真实内容 |

## 5. 验证

```
热路径（同进程连跑）:
  第1次  18966ms  ← 含模块导入，不代表真实
  第2次   7309ms  ← 真实
  第3次   7128ms  ← 真实
  平均   7218ms  （ESP 上限 20000ms）✅

超时兜底:
  late answer hit len=96  ✅

首句长度:
  8 字 → 59 字  ✅

答案质量:
  825 / 695 / 792 字，6 段结构完整
  引用真实数据（睡眠 9h54m、深睡 14%、夜间血压 128/74、舌苔黄厚腻）✅
```

**注意测量方法**：每次 `prod_py` 都在容器内**新起 python 进程**，导入 langchain 等模块本身要 10+ 秒，会被误算进回答耗时。真实 ESP 请求打到已运行进程，应看第 2、3 次。

## 6. 附带修复：健康检查误配（ESP-037）

### 问题

`zhongyi-xiaozhi-mcp` 是**纯出站 WebSocket 客户端**，不监听任何 HTTP 端口：

```
netstat/ss: 空
8000/8080/8001/3000 探测: 000
```

但健康检查是 `curl -f http://localhost:8000/health` → **永远失败**，`FailingStreak=534`，容器永久 `unhealthy`。

### 危害

1. **掩盖真故障**：我看到 `curl: (7) Could not connect` 一度误判"进程死了"，实际业务完全正常；
2. 每次排查都要额外花时间排除假警报；
3. 若有自动重启策略会**无故重启正在服务的好进程**。

### 修复时又踩了一个坑（重要教训）

`fix_mcp_healthcheck.py` 重建容器时只取了 image/network/env/binds，**没有保留 `Cmd`**：

```
正确: /app/.venv/bin/python -m app.src.service.xiaozhi_mcp
误建: /app/.venv/bin/gunicorn main:app --workers 3 --bind 0.0.0.0:8000
```

结果 MCP 客户端变成 backend 的 Web 服务，`mode` 从 `standalone` 变 `backend`，8000/health 反而是 gunicorn 在应答（**假健康**）。

**教训：重建容器必须完整保留 `Cmd`/`Entrypoint`，只取 image/env/binds 会掉进镜像默认 Cmd。**

### 最终修复

健康检查改为查**真实工作证据**——`status.json` 的 `manager_heartbeat_at` 在 90 秒内刷新：

```
Status: Up (healthy)
mode=standalone
handshake ok / last_method=tools/list
```

## 7. 已固化规则

1. **超时预算必须分层且单调**：`STREAM_BUDGET < MCP_TIMEOUT < ESP_TIMEOUT`。
   上层预算大于下层超时 = 上层永远不触发，等于没有。
2. **超时不得丢弃已生成内容**——用短 TTL 缓存兜底，远好于返回一句空话。
3. **首句不能太短**：`min_first_chars` 至少 30，否则播 1 秒就断档，用户感知是"卡住"。
4. **MCP 协议无推送通道**：`tools/call` 一问一答，流式回调对 ESP 无从生效。
5. **重建容器必须保留 Cmd/Entrypoint**。
6. **健康检查必须探测真实工作证据**，不能探测不存在的端口——假警报会掩盖真故障。
7. **测耗时要在同一进程内连跑**，每次新起进程的模块导入开销会污染结果。
