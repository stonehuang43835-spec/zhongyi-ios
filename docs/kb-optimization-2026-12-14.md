# 康养知识库优化 + 数据库/代码效率（2026-12-14）

> 计划任务「任务四 + 任务五」产物。所有数字为本次实测，脚本与命令附在文末。

---

## 0. 结论先行

| 项 | 结论 |
|---|---|
| KB 检索延迟 | **热态 P50 = 8.7ms / P95 = 15.0ms**（6 个真实问句 ×3 次）。文档声称的 6.8ms 量级准确。 |
| KB 冷启动 | 首个问句 41–101ms（打开 1.79GB sqlite 首次读 FTS 页），**不是 4 秒**——之前评测脚本报 4091ms 是因为它把「容器内 python 进程启动 + 模块导入」算进了单句耗时。 |
| 人群判定准确率 | 修前 **38/40**，修后 **39/40**（剩 1 条是正确的 common 兜底） |
| 跨人群错配 | **0 条**（40 个问句 Top3 里没有把孕妇知识答给老人这类错配） |
| 版块命中率 | **40/40**（期望版块或 base 出现在 Top3） |
| 数据库 | **不加新索引**。EXPLAIN 证明现有查询都在 10ms 内；`medical_records` 的中文 `ILIKE` 用 pg_trgm 反而更慢（历史已有定论，本次复核仍成立）。 |
| 数据库真实问题 | `medical_records` 全表扫 9.4ms × 2856 次 = 累计约 27s；**但这是中文模糊检索的固有成本，索引解决不了**。 |

---

## 1. 知识库现状（生产实测）

```
索引：/opt/zhongyi-agentic/backend/data/kb_v2.sqlite3   1.79 GB
文档：362,760        FTS 行：362,760
schema_version：2    embedding：bge-m3 / 1024 维
index_version：1.21425a190d011b0f
audience 分布：
  base      357,827  (98.6%)
  common      3,535
  elder         430
  child         396
  serious       376
  maternal      196
kind 分布：classic 333,079 / case 12,900 / topic 5,437 / symptom 4,103 /
          drug 3,034 / formula 1,855 / syndrome 943 / herb 614 / disease 561 /
          lab 131 / guideline 93 / cpm 10
```

> `KBSEC-004`（版块语料严重不均）**仍然成立**：98.6% 是跨人群基础层。
> 机制已上线，缺的是语料本身，不是代码。

---

## 2. 本次修的知识库 bug（2 处人群误判）

### 2.1 「高龄老人压疮怎么预防」被判成 `serious`（重症）

**根因**：`压疮/褥疮/卧床/失能` 四个词**同时**出现在 `_SERIOUS_WORDS` 与 `_ELDER_WORDS` 里，
而 `detect_from_text` 的判定顺序是 maternal → child → serious → elder，`serious` 先命中。

**后果**：老人最常见的照护问题被推给「重症/肿瘤/透析」版块，答出来是临终照护口径。

**修复**：把 `卧床/失能/压疮/褥疮` 从 `_SERIOUS_WORDS` 移除（它们仍在 `_ELDER_WORDS`）。
理由：压疮/卧床是**养老照护常态**，不是重症专属；重症侧保留真正的重症词（化疗/透析/心衰/卒中…）。

### 2.2 「体检报告血脂偏高怎么办」被判成 `elder`

**根因**：`高血压/血糖高/血脂/胆固醇/痛风/尿酸` 这些**跨年龄慢病词**放在 `_ELDER_WORDS` 里。
40 岁体检人群问血脂，被推去老人版块（多重用药/失能照护），属明显错配。

**修复**：抽出 `_CHRONIC_WORDS`（慢病词）与 `_ELDER_CONTEXT_WORDS`（老年语境词）；
新增 `_is_chronic_only()`：**只命中慢病词、且没有老年语境词时，跳过 elder 继续往下判**。
即「八十岁老人血脂高」→ elder，「体检报告血脂偏高」→ 兜底 common。

### 2.3 回归

`zhongyi-agentic/backend/tests/test_kb_audience.py` 新增 5 条断言（79 passed，修前 74）：

```
PASS 老人压疮归 elder 不归 serious
PASS 卧床老人归 elder
PASS 慢病词单独不判 elder（体检血脂）
PASS 慢病词 + 老年语境才算 elder
PASS 重症词仍归 serious（化疗）
```

评级脚本：`_scratch/kb_eval/kb_eval.py`（40 条真实问句，可按需扩充）。

---

## 3. 检索质量实测（生产索引，40 问句）

```
期望版块命中（Top3 含期望或基础层）：40/40
跨人群错配条数：0
延迟 P50=229.94ms  P95=4090.77ms  max=7118.89ms   ← 这是「每句都新建 KbStore」的冷测
```

上表那个 P50=230ms / max=7.1s 是**进程内首次打开索引**的代价，不是稳态。
同进程复用 `KbStore` 后再测：

```
cold（每问句首次）:  6.2 ~ 101.1 ms
warm（每问句 3 次）: P50=8.7ms  P95=15.0ms  max=15.0ms
不带 audiences 基线: P50=5.2ms  P95=12.2ms
单字兜底（最坏）:    3.8 ~ 8.6 ms
```

**结论**：版块软过滤（`audiences`）的额外成本约 **+3.5ms P50**，可接受；
生产 backend 常驻进程复用 `KbStore`，用户感知的是热态数字。

### 已核实的实现细节（不是缺口，别再修）

- `store.py::_rank_by_audience` 早已从「×1.35/×0.6 加权」改成**档位排序**
  （本版块 tier0 → base tier1 → 其他 tier2），候选窗口从 `limit×3` 提到 **`limit×30`**。
  原因：古籍 bm25 可达 40–230，新采短条目只有 20–80，纯加权永远进不了 top3。
- `pipeline.search` 的 `cache_key` **已含 audiences**（`pipeline.py:291-293`），
  不会出现「孕妇/老人问同一句串缓存」。
- `xiaozhi_mcp` 的公共 KB 预查**已真正注入 prompt**（`:1370-1384` 查、`:1484-1491` 传 `extra_context`）。
- `PRAGMA mmap_size=268435456` + `cache_size=-65536` 已设置（`store.py:50-52`）；
  `warmup()` 预读热门 FTS 页。

---

## 4. 数据库：为什么这次**不加索引**

生产 PG：725 MB / 114 表 / 10 容器 healthy。

### 4.1 EXPLAIN 实测（加索引前先证明需要）

| 查询 | 计划 | 耗时 |
|---|---|---|
| `medical_records WHERE is_active ORDER BY created_at DESC LIMIT 20` | Seq Scan 12,900 行 + top-N heapsort | **10.8 ms** |
| `medical_records WHERE syndrome_diagnosis = '肝郁气滞'` | **Index Scan**（已用 `idx_medical_records_syndrome_diagnosis`） | **1.97 ms** |
| `messages WHERE conversation_id=? AND NOT is_deleted ORDER BY created_at` | Bitmap Index Scan（已用 `idx_messages_conversation_id`） | **0.14 ms** |
| `voice_utterances ORDER BY created_at DESC LIMIT 50` | Seq Scan（表仅 114 行） | **0.14 ms** |

> 全部在 10ms 内，没有一条需要新索引。

### 4.2 `medical_records` 的真实成本与为何索引无效

`medical_records` 有 **2856 次 seq_scan / 每次约 12,247 行**。
热点是中文模糊检索：`tcm_case_service.py:189-194` 与 `medical_tools.py:1073-1078`
对 6 列做 `ILIKE '%词%'`。

`docs/db-perf-2026-12-10.md` 已实测并留有结论（本次复核仍成立）：
- 加 `pg_trgm` GIN 索引后走三角索引 **14.9 ms**，且 `Rows Removed by Index Recheck: 12900`；
- 全表扫 **9.4 ms**。
- 原因：`pg_trgm` 提三元组，中文**两字词**（「失眠」）提不出三元组 → 退化成「全匹配 + recheck」，比全表扫更慢。
- 当时已把 4 个 GIN 索引 + `pg_trgm` 扩展 **全部 DROP**。

**所以本次不加索引**（加了会更慢，属于负优化）。真要解决中文模糊，需 `pg_bigm` 或 `zhparser`，
那是换扩展级别的事项，不在本轮「可回滚、幂等、不删数据」的授权范围内。

### 4.3 `classic_texts` 的 dead tuples

`n_dead_tup = 6,564`，`last_autovacuum = 2026-12-06`。
阈值内（默认 20% + 50 行，338,568 行表 → 阈值约 6.7 万），**未达自动清理线**，不构成问题。
本次不做 `VACUUM FULL`（会长时间锁表）。

### 4.4 结论

**数据库层本轮零改动**。理由不是"懒得做"，而是：
①现有查询都在 10ms 内；②唯一的慢路径（中文 ILIKE）加索引会更慢，已有实测证据；
③授权范围内的动作（CREATE INDEX / ANALYZE / VACUUM）解决不了它。

---

## 5. 代码效率：真正值得改的一处

审计发现的效率/正确性问题里，**睡眠聚合**同时是 bug 和性能问题：

`devices/integration.py:376-386`（改前）
```python
daily_sleep[row.start_at.date()] = daily_sleep.get(row.start_at.date(), 0.0) + row.value
...
summary["sleep_hours"] = round(avg_minutes / 60.0, 1)
```
①同一天多段相加（午睡+整夜被合计）；②库里已是小时，再 `/60` → 7.2h 报成 0.1h。

改后走 `sleep_insight.summarize()`（既有唯一实现），`night_hours` / `nap_hours` 分开输出。
实测：`night_hours=7.2  nap_hours=0.4`（不再相加、不再除 60）。

> 按规则「不为精简重构没坏的东西」，其余大文件（`records_service.py` 211KB、
> `voice_controller.py` 325KB）**本轮不拆**，只登记。

---

## 6. 复现命令

```powershell
# KB 人群判定评测（不需要索引，秒级）
python _scratch\kb_eval\kb_eval.py --audience-only

# KB 检索评测（需本地或容器内索引）
python _scratch\kb_eval\kb_eval.py --index <kb_v2.sqlite3 路径>

# 容器内热态测延迟
docker exec zhongyi-backend sh -c 'python /tmp/kbtime.py'

# KB 单测
cd zhongyi-agentic\backend; python tests\test_kb_audience.py

# 数据库 EXPLAIN
docker exec -i zhongyi-postgres psql -U zhongyi -d zhongyi_db -X -A -c "EXPLAIN (ANALYZE, BUFFERS) ..."
```

## 7. 没做 / 没查

- **语料补齐（`child`/`maternal`/`serious`/`elder`）没做**：需要可商用语料源。
  WHO 中文默认 CC BY-NC-SA 3.0 IGO（禁商用入库，只能"要点+原文链接"）；
  `nhc.gov.cn` 对脚本一律 412，无法程序化抓取。这属于需要人工选定来源的工作。
- 向量检索（bge-m3 dense）未评测：生产 `dense_available` 状态未在本轮验证。
- 生产用户真实问句分布未采样（只用了我构造的 40 条）。

---

## 8. 追加：腾讯 ASR 计费口径（2026-12-14 07:0x，VOICE-012）

> 用户提供腾讯云控制台截图与两篇官方文档后定位：**不需要续费资源包**。

### 8.1 现象与根因

控制台显示「语音识别大模型-实时语音识别_2.0」60 小时包 **已用 0.01h / 剩余 59.99h**，
但生产日志一直报 `FailedOperation.UserHasNoAmount Resource pack exhausted!`。

根因不是余额，是**计费项不匹配**：

| 链路 | 接口 | 引擎 | 计费项 | 能否扣 2.0 包 |
|---|---|---|---|---|
| 旧 `/voice/transcribe` | 一句话识别 `asr.tencentcloudapi.com` | `16k_zh` | **1.0 独立计费** | ❌ 扣不到 |
| 流式唤醒（已正确） | 实时识别 V2 `wss://asr.cloud.tencent.com/asr/v2/{appid}` | `16k_zh_en_2.0` | 2.0 | ✅ |
| 官方 SDK 示例 | 同上 | `16k_zh_en_speaker` | **1.0 计费项** | ❌ |

所以「一句话识别」这条支路是唯一扣不到包的路径，而它恰好是 `/voice/transcribe`（唤醒 ASR）的实现。

### 8.2 修复

新增 `tencent_stream_asr.recognize_file()`，把一句话识别也切到 V2 的 `_2.0` 引擎，
与流式链路共用同一个资源包。三个协议细节是实测踩出来的：

1. **`voice_format` 合法集合是 `[0,1,4,6,8,10,12,14,16]`**（服务端 4001 报错原话）。
   mp3 = **0**，不是 2。
2. **必须 200ms 分片、1:1 实时率**发送（16k/16bit → 6400B）。一次性灌整段回 4007「音频解码失败」。
3. **服务端 VAD 会提前关闭连接**（静音/短句），此时继续 send 会抛
   `no close frame received`。修法是每片发送前检查接收协程是否已结束。

另外容器内**没有 ffmpeg / pydub / soundfile**，压缩格式无法本地解码，
所以只直发 `wav`（剥 RIFF 头取 data 段）与裸 `pcm`；其它格式明确回退，不硬发。

### 8.3 实测证据（生产容器，真实凭证）

```
[stream-asr] recognize_file engine=16k_zh_en_2.0 fmt=1 chars=13
V2_TEXT: '你好，小安，今天天气不错'          ← 含「小安」，无 UserHasNoAmount
静音 WAV   -> ''  NO_QUOTA_ERROR
纯正弦 WAV -> ''  NO_QUOTA_ERROR
TTS codec=wav -> HTTP 200 / 44844 字节 / RIFF 头
TTS 默认 mp3  -> HTTP 200 / 5472 字节        ← 生产播报口径未变
```

### 8.4 门禁配套

`release_gate_voice.py` 的「TTS→ASR 回识」改用 **wav** 自检（`codec: "wav"`），
否则它测的是一条**用户在线上根本不会走**的 1.0 计费路径。
生产 TTS 仍返回 mp3，客户端行为不变。

### 8.5 未完成

真机 `VOICE_GATE PASS` 未拿到——设备 USB 在 07:47 掉线（`adb devices` 为空）。
已通过的部分：TTS 200 / ASR 识别含「小安」/ WakeWordService 前台运行 / 静音 200 空文本。
待设备重新插上后重跑 `python _scratch\release_gate_voice.py`。
