# 弱网 / 离线行为（X6，2026-12-06）

> 结论：首页、健康档案、成员详情在断网时**可读上次数据**（本地缓存），刷新失败保留旧数据并显示缓存时间；语音离线包已存在。本轮只做核实与门禁，未新增“离线”角标（避免再增一条待翻译文案）。

## 1. 首页

- 数据源：`LocalDataDb.getHealthSnapshot(memberId)`（10 分钟落库）→ 回退 `LastKnownStore.get(..., "home_metrics")`；
- 断网表现：
  - 有缓存：先用缓存渲染，再后台刷新；刷新失败时保留旧值，`tvMetricsUpdated` 显示“缓存于 …”；
  - 刷新失败且已有进度提示：`lk_refresh_failed_keep`（刷新失败，保留最近一次）；
  - 无缓存：显示加载/失败提示，不清空任何已有内容。
- 代码位置：`HomeFragment.loadHomeMetrics` / `handleHomeMetricsTimeout` / `LastKnownStore`。

## 2. 健康档案 / 成员详情

- `HealthArchiveActivity`：`LastKnownStore.key("archive", memberId, period)`，进入即渲染缓存 + “缓存于 …”提示，后台再拉最新；
- `RecordsCenterActivity`：`LastKnownStore.key("member_detail", memberId)` 同理；
- 请求失败时保留已渲染内容，不闪空态。

## 3. 语音

- 离线语音包：`OfflineStore` + `OfflineTtsPack`（离线短句/TTS 缓存），弱网下可播常用回应（详见 `docs/voice-communication-master-2026-12-05.md`）；
- 云端 ASR/TTS 失败时客户端按“本轮没听清”处理，不终止唤醒（`CloudVoice` 空转写分支）。

## 4. 未做（后续）

- 顶部“离线”角标：当前用“缓存于 时间”表达新鲜度，未做网络状态角标；
- 写入类操作（记录/首检/报平安）离线排队重发：当前失败即提示重试，未做本地队列；
- 图片（首检/舌象）离线缓存：未做，断网时显示占位。

## 5. 门禁

`release_gate_known_issues.py` 已检查：
- `HomeFragment` 含 `LastKnownStore` 且失败分支保留缓存；
- `HealthArchiveActivity` 含 `LastKnownStore`；
- `CloudVoice` 对空转写不报错退出。
