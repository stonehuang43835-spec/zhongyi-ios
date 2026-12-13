# 知识库每日采集：DSH 定时任务取消 + 程序自带定时器修复（2026-12-12）

## 1. DSH 侧

用户要求：知识库采集应由**程序自己后台定时跑**，不再由 DSH 会话执行。

| 项目 | 结果 |
|---|---|
| DSH 定时任务 `schedule-3a362487-998b-4dda-b9fe-7a40764eeddc`（每日 01:00） | **已删除** |
| `schedule_list(active=true)` | **0 条** |
| 保留的另一条 `schedule-ed934d01…`（2026-12-06 一次性夜间计划） | 早已 `ended`，无交付 |
| 本次是否改 APK/HAP/`app-version.json` | **否** |

## 2. 核实中发现的后端缺陷（KB-001，P0，已修）

用户以为「程序自己定时跑」已经在跑；实际后端确实有 celery beat，但**每天跑的不是 1 次，而是 38–42 次**。

### 现象（生产数据）

```
knowledge_harvest_runs, triggered_by='scheduler'
2026-12-07  1 次   new=70
2026-12-08  1 次   new=106
2026-12-09  1 次   new=100
2026-12-10  42 次  new=285   fetched=11,574
2026-12-11  38 次  new=214   fetched=10,450
```

beat 日志：`Scheduler: Sending due task harvest-knowledge-daily` 每 15 分钟一条；
worker 日志：每 30 分钟一次 `Task finished ... stats={'fetched': 275, 'new': 0, 'duplicates': 275}`。

### 根因

`worker/tasks.py` 用 `asyncio.run` 桥接协程。`async_db_manager` 是进程级单例，连接池在
第一次 `asyncio.run` 的临时循环里建立；`asyncio.run` 结束会**关闭**该循环，池内 asyncpg
连接仍绑定在已关闭循环上。于是同一 worker 进程第二次起就会抛：

```
Task <Task pending ... mark_ran_today() ...> got Future <Future pending ...>
attached to a different loop
```

`should_run_now()` 只有「写进 `knowledge_harvest_last_run_date`」才能实现“当天只跑一次”；
`mark_ran_today()` 几乎必然写失败，占位永远为空 → 每次到达 03:00 之后都判定 `due`。

72 小时内该错误出现 **508 次**：`should_run_now()` 261 次、`mark_ran_today()` 240 次、
`process_scan_health_alerts()` 4 次。`daily_health_archive_task` 也命中过（12-10 15:50 那轮
返回 `ok=False`，当天汇总可能整天缺失）。

### 修复

`backend/app/src/worker/tasks.py` 新增模块级常驻事件循环：

```python
_WORKER_LOOP = None

def run_async(coro):
    global _WORKER_LOOP
    if _WORKER_LOOP is None or _WORKER_LOOP.is_closed():
        _WORKER_LOOP = asyncio.new_event_loop()
        asyncio.set_event_loop(_WORKER_LOOP)
    return _WORKER_LOOP.run_until_complete(coro)
```

并把文件内全部 `asyncio.run(...)` 桥接点改为 `run_async(...)`，覆盖
`harvest_knowledge_task`、`daily_health_archive_task`、`scan_health_alerts_task`、
`update_base_profile_task` 四条链路。

## 3. 验证

| 验证 | 结果 |
|---|---|
| 单元测试 `tests/test_worker_event_loop.py` | **5/5 通过** |
| 既有 `tests/test_harvest_schedule_switch.py` | **10/10 通过**（未被破坏） |
| 真实连接池 A/B（同进程连打 5 次） | 旧写法 `ok=3 fail=2` → **FAIL**；修复后 `ok=5 fail=0` → **PASS** |
| 生产镜像内 live 探针（`should_run_now`+`mark_ran_today` × 4） | `LIVE_RESULT ok=4 fail=0` **PASS** |
| 部署后 worker 加载新代码 | `grep -c run_async` = **11**，容器 healthy |
| 修复后首次真实采集（23:15 窗口） | `success`，`new=43 / applied=42`，`fetched=275` |
| `knowledge_harvest_last_run_date` | **`2026-12-11`**（修复前长期为空串） |
| 下一个窗口（23:30） | `Task skipped ... reason=already_ran_today` ✅ |

## 4. 部署

- 上传 `worker/tasks.py` + `tests/test_worker_event_loop.py`，重建 `worker` 镜像并 force-recreate；
- `zhongyi-backend` 未重建（本次只改 worker 任务代码，worker 与 backend 镜像独立）；
- 回滚：`/opt/zhongyi-agentic/backend/_backup_*/app/src/worker/tasks.py` 覆盖回去后重建 worker。

## 5. 仍待办

1. **DB 侧还有 174 条 `overdue_pending`**（采集超时待审），与本修复无关，需要单独分诊；
2. `zhongyi-backend` 镜像里的 `tasks.py` 仍是旧版（0 处 `run_async`）。backend 不执行这些
   定时任务，但为保持源码一致，下一次 backend 重建会自然带上；**不要**为此单独重建 backend；
3. beat 侧仍是每 15 分钟触发一次（设计如此，用于“改时间立即生效”），现在由
   `already_ran_today` 正确短路，不会重复采集；
4. 建议后续把 `should_run_now` 的判断改成在**同一个 `run_async` 调用里**完成
   “判断 + 占位 + 采集”，进一步缩小并发窗口（当前 worker 并发 2，已有极小概率双跑）。
