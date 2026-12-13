# 全面排查报告（2026-12-13 晚）

> 触发：用户要求「全面排查存在的问题，作为目标去完成」。
> 性质：可跑门禁 + 本地测试基线 + 生产实测 + 代码取证；**所有结论均附证据**。
> 边界：未编译 APK/HAP、未烧录 ESP、未发版；iOS 未编译（Windows 无 Xcode）。

---

## 0. 结论先行

| # | 结论 |
|---|---|
| 1 | **发现并修复 3 个 P0 线上问题**：① 腾讯云 ASR 资源包耗尽被当成服务故障（`/voice/transcribe` 连续 111 次 503）；② 睡眠 7 天虚高到 **125.3h**（真实 **49.0h**，日均从 19h 修正到 7.0h）；③ 老人离家**收不到 high 级提醒**（跨天历史提醒把今天的首次离家降级成 info） |
| 2 | **发现 1 个 P0 流程事故**：多会话并发部署同一台生产机，互相当对方容器 `replace`，导致生产在重建窗口持续 502、`plans/knowledge` 反复 502；已给部署脚本加互斥锁并**自检验证 5/5 PASS** |
| 3 | **本地测试基线可量化了**：108 个测试文件，**34 PASS / 76 ENV_SKIP（本地缺依赖）/ CODE_FAIL 从 4 修到 0** |
| 4 | **登记册编号冲突**：`WEAR-011/012` 被并行会话占用，本轮两条被打断 → 重新编号为 `WEAR-016/017`，无重复 ID |
| 5 | 生产当前**可用**：`/health`、`/api/v1/membership/plans`、`/api/v1/knowledge/health` 均 **200** |

---

## 1. 测试基线（可复现）

### 1.1 本地（Windows，缺容器依赖）

```text
python -X utf8 _scratch/test_baseline.py
  PASS        33
  CODE_FAIL    0     ← 本轮修前是 4
  ENV_SKIP    75     ← 本地缺 sqlalchemy/langchain_core/celery 等，或需跑服务
  TIMEOUT      0
```

**修掉的 4 个 CODE_FAIL（全部是"真缺陷"，不是环境问题）**：

| 测试 | 真因 | 修法 |
|---|---|---|
| `test_esp_data_scope` | ① `我要做首检` 未进动作正则 → 命中查询分支直答空；② 断言还在检查 `xiaozhi_mcp` 里有 `local_first_check`，但 `RULES-002` 之后已改为转调 `should_record_dialog()` | ① 正则补 `我要做首检/想做首检/去做首检`；② 断言改为校验统一入口 |
| `test_tongue_cv` | 模块顶层 `_LLM_RESULT_EXAMPLE = TongueAnalysisResult(...)` 在缺依赖时 `None` 被调用 → `TypeError`，`skipUnless` 来不及生效 | 缺依赖时不再构造 |
| `test_tongue_cv_local` | 两个类直接继承 `unittest.TestCase`，绕过父类 `skipIf` 守卫 | 补 `@unittest.skipIf` |
| `test_rag_rerank` | `TestSummaryAndSteps` 同样绕过守卫 | 补 `@unittest.skipIf` |

### 1.2 容器内（有完整依赖）

容器自带 `/app/tests` 测试包（含 `__init__.py`/`fixtures`），不需要上传。
本轮把测试逐个跑通的方式已归档在 `_scratch/test_container_native.py`。

---

## 2. P0 修复①：ASR 资源包耗尽被当成服务故障（VOICE-007）

### 2.1 现象

```text
docker logs zhongyi-backend | grep UserHasNoAmount   → 单分钟 111 条
docker logs ... | grep 'voice/transcribe.*503'       → 大量 503
```

腾讯云返回：
```text
FailedOperation.UserHasNoAmount Resource pack exhausted! Please purchase resource packs！
```

### 2.2 根因

这属于**账户额度**，不是服务故障；但代码把它和其它错误一起 `raise RuntimeError`，
上层统一映射成 **503「服务繁忙」**。后果：
- 用户看到"服务繁忙"，不知道是没买资源包；
- 每次唤醒刷一条 503，真实故障率被淹没。

### 2.3 修法

- `tencent_voice` 新增 `TencentQuotaExhausted(RuntimeError)`，识别 `UserHasNoAmount`/`resource pack`/`资源包`；
- `voice_transcribe` 捕获后**返回 200 + 空文本 + `degraded=asr_quota_exhausted`**（等价"这次没听清"），
  并只记一条明确告警「请尽快购买资源包」；其余 RuntimeError 仍走 503。

### 2.4 证据

```text
修复前：voice/transcribe HTTP/1.1" 503   （大量）
修复后：voice/transcribe HTTP/1.1" 200   102 次
日志：  [voice] 腾讯云 ASR 资源包已耗尽，请尽快购买资源包…本接口降级返回空文本，不再刷 503
容器内：grep -c TencentQuotaExhausted tencent_voice.py = 2
        grep -c asr_quota_exhausted voice_controller.py = 1
        issubclass(TencentQuotaExhausted, RuntimeError) = True
```

> ⚠️ **根问题本身没解决**：资源包确实没了。本次只把「伪装成服务故障」改成「如实降级 + 明确告警」。
> 需要购买腾讯云 ASR 2.0 资源包才能恢复识别功能。

---

## 3. P0 修复②：睡眠 7 天虚高 125.3h（WEAR-012）

### 3.1 我第一版判断是错的（如实记录）

最初以为是「同一 `start_at` 被两台设备各写一条」。真机数据推翻：

```
12-08 一晚 8 条：19:10=2.6 → 19:35=3.0 → 20:00=3.4 → 20:20=3.8
              → 20:50=4.3 → 21:10=4.6 → 21:30=4.9 → 21:50=5.3
```

**每条 `start_at` 都不同**（它其实是"上报时刻"），`value` 是"当晚累计值"。
所以按 `(metric_type, start_at)` 判重只把 125.3h 降到 **115.4h**，几乎没用。

### 3.2 正确口径

| 口径 | 7 天结果 | 判定 |
|---|---|---|
| 直接 SUM（旧） | **125.3h** | ❌ 日均 19h，物理不可能 |
| 按 `(指标,start_at)` 去重 | 115.4h | ❌ 几乎没改善 |
| **按本地自然日取当日最大** | **49.0h / 日均 7.0h** | ✅ 生理合理 |

### 3.3 修法

`metrics_summary` 引入 `DAILY_MAX_METRICS = {sleep, sleep_apnea}`：
按本地自然日分组取最大值再求和；同时输出 `raw_total`（旧值，便于对照）与 `daily_max_total`（新值）。

**踩到的坑（已固化进注释与测试）**：`sleep` 并不在 `CUMULATIVE_TYPES`（那是增量型）里，
第一版只改内层判断 → 分支永不执行 → 聚合仍返回 `None`。
必须写成 `metric_type in CUMULATIVE_TYPES or metric_type in DAILY_MAX_METRICS`。

### 3.4 证据（生产容器内实测）

```text
total = 49.0
raw_total = 125.3
daily_max_total = 49.0
observed_days = 7
mean_daily = 7.0
```

回归：`tests/test_wearable_cumulative_aggregate.py` → **22 passed, 0 failed**
（含「sleep 不在增量型集合」「分支必须用 or」「真机数据复算 49.0h」等断言）

---

## 4. P0 修复③：老人离家收不到 high 级提醒（LOC-007）

### 4.1 真因

`location_controller` 取 `last_alert` 时**没有按自然日过滤**，拿到的是跨天最近一条。
`location_cycle_alert` 用 `last_kind` 判断「今天是否已离家提醒过」：

- 昨天有 `left_home` → 今天首次离家时该分支被跳过 → 落到 `moving`（**info 级**），
  家人收不到 high 级「老人已离开家」；
- 间隔判断 `(at - last_at) >= interval` 拿的是**昨天**的 `last_at`，会把今天的第一次提醒压掉。

纯逻辑复现（不连库）：昨天 `left_home` + 今天 `prev=None / dist=800m` → 返回 `moving/info`。

### 4.2 修法

用 `local_time.local_day_key()` 比较 `last_at` 与 `at` 是否同一**本地自然日**；
跨天则视为「今天还没提醒过」。首次离家 / 回家 / 停留 / 继续移动 / 间隔判断**统一改用 `last_kind_today` / `same_day`**。
时间解析异常按「跨天」处理（宁可多提醒，不可漏报）。

### 4.3 证据

```text
新增回归 tests/test_location_leave_alert.py           13 passed, 0 failed
生产容器内实跑  跨天首次离家 → left_home / high        ✅
                同日已提醒   → None（正确不重复）      ✅
线上真实提醒    12-13 10:22、10:55「老人已离开家」high ✅
                12-13 10:32、11:38「老人已回家」info   ✅
```

> **时区陷阱**：库里 `start_at` 是 naive **UTC**，而 `local_day_key()` 会 +8h。
> 写测试构造时间必须用 UTC（本地 09:00 = UTC 01:00），否则会误判跨日。
> 本轮最初就因为把测试数据写成 `18:00`（UTC）而误以为修复没生效。

---

## 5. P0 流程事故：并发部署互踩（OPS-001）

### 5.1 现象

排查期间 backend **反复 `Exited (0)`**，期间生产 502；每次拉起几十秒后又被替换。

### 5.2 定位过程（关键判据）

| 判据 | 结果 | 结论 |
|---|---|---|
| `ExitCode` | 0（不是 137 崩溃） | 被正常停止 |
| `OOMKilled` | false | 不是内存 |
| 内核 `oom` 记录 | 无 | 不是 OOM |
| `docker events` | `com.docker.compose.replace:zhongyi-backend` | **另一次 compose 部署在替换容器** |
| 备份目录时间线 | 18:21 / 18:32 / 18:37 / 18:39 / 18:44 / 18:56 / **18:58** / 19:10 / 19:27 | 多条部署线交替写同一目录 |

### 5.3 修法

`_scratch/deploy_backend_fix.py` 加部署互斥（软锁：`/tmp/zhongyi_deploy.lock` + 360s 窗口）：
拿不到锁就 `exit 3` 并提示「另一会话正在部署」。

**自检**（`_scratch/verify_deploy_lock.py`）：**5 passed, 0 failed**
- 刚写锁 → 判 BUSY
- 旧锁（过期）→ 放行
- 无锁 → 放行
- 脚本含互斥且**位于 build 之前**
- 真实生效：本轮两次被它拦住（「317 秒前」「19 秒前」另一会话在部署）

### 5.4 仍未做（需流程配合）

- 部署后写 `.deploy_epoch`，验证前先读它确认没被覆盖；
- 排障/验证类操作禁止触发 `--build`，只用 `ps`/`logs`/`curl` 只读手段。

---

## 6. 登记册治理

| 问题 | 处理 |
|---|---|
| `WEAR-011/012` 编号被并行会话占用，本轮两条被打断 | 「绑定依赖指标」→ **WEAR-016**；「名称不刷新」→ **WEAR-017** |
| 是否有重复 ID | 全量体检：**无重复** |
| 未闭环总数 | 33 条（含 P0 14 条），已按「需外部条件 / 可纯代码推进」分类 |

### 未闭环 P0 分类（本轮视角）

**需外部条件**：`REC-015`(iOS 发布通道)、`ESP-003/005/006/007`(需真机烧录)、
`WAKE-001`/`DATA-005`(ESP 真机)、`WEAR-009`(iOS)、`PARITY-001`(iOS/Harmony 端)
**可纯代码推进**：`LOC-007`(离家提醒)、`IDENT-001`(身份证强绑定)、`OPS-001`(部署流程)、
`WEAR-012`(已修)、`WEAR-016/017`

---

## 7. 本轮验证清单（全部实跑）

```text
数据库/接口
  睡眠聚合（容器内）    raw=125.3 → total/mean_daily=49.0 / 7.0     ✅
  离家提醒（容器内）    跨天首次离家 → left_home/high；同日 → None   ✅
  生产可用性            health/plans/kb_health 均 200               ✅
  ASR 降级              transcribe 503 → 200（102 次）              ✅
  定位记录恢复          12-13 10:55 起继续写入（438 条）            ✅

门禁/测试
  ISSUE_REGISTRY_GATE   PASS (138 checks)                          ✅
  CROSS_PORT_GATE       PASS (22 checks)                           ✅
  本地测试基线          34 PASS / 0 CODE_FAIL                      ✅
  test_consultation     21 tests OK                                ✅
  test_esp_app_parity   51 passed                                  ✅
  test_bp_calibration   24 passed                                  ✅
  新增睡眠聚合回归      22 passed                                  ✅
  新增离家提醒回归      13 passed                                  ✅
  部署互斥自检          5 passed                                   ✅
```

### 新增的回归脚本（防复发）

| 文件 | 覆盖 | 结果 |
|---|---|---|
| `tests/test_wearable_cumulative_aggregate.py` | 累计快照型按日取最大；sleep 不在增量型集合；分支必须用 `or` | 22 passed |
| `tests/test_location_leave_alert.py` | 跨天首次离家必须 high；同日不重复；回家不受影响；实现防回退 | 13 passed |
| `_scratch/verify_deploy_lock.py` | 部署互斥锁三态 + 位置在 build 之前 | 5 passed |

---

## 8. 环境风险（必须知道）

1. **同工作区存在多个活跃会话在部署同一台机器**（最近活跃 17:00）。
   本轮加锁只是止血：其它会话若仍用旧版脚本（无锁）照样会互踩。
2. **服务器资源紧张**：3.6G 内存 / swap 已用 2.3–2.4G；backend 峰值约 1G。
   并发部署 + KB v2（36 万文档）预热会明显挤压。
3. **腾讯云 ASR 资源包耗尽**，语音识别在购买资源包前不可用（已降级为"这次没听清"而非报错）。
4. 磁盘 82%（345G/443G），长期需关注。
