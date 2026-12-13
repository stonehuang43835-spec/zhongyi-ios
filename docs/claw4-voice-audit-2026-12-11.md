# Claw4 / 语音沟通规则 / 代码现状核查（2026-12-11 14:40）

> 触发：用户担心 Claw4 在 ESP32-S3（1.85B 圆屏）与 E-Ink4-Plus 两个工程的开发过程中被破坏。
> 现象：查询类问题 3–5 秒才回，分析类问题 10 秒才回；前天（12-09）备份时查询秒回、分析约 3 秒。
>
> 本文只写**当前代码 + 日志 + 实测**能证明的事实。凡是推断，明确标"推断"。

---

## 0. 三条结论（先看这里）

| # | 结论 | 置信度 |
|---|---|---|
| 1 | **Claw4（P4）工程本体没有被 S3 / E-Ink4 的改动破坏**：它是独立 git 仓库，E-Ink4 是另一个独立工程（`MetalioEInk4Plus`，上游 2.0.89），S3 的改动全部在 `s3-185b` 分支上、未合入 `main`（P4 基线）。 | 高（已核对分支与合并关系） |
| 2 | **但 Claw4 的"快速应答"能力确实比 12-09 的备份线少了一整条**：备份线 `kang-latest-ui` 有 8 个唤醒/首音优化提交（含"唤醒即播本地『我在』"），`main`/`s3-185b` 上**一条都没有**，两个分支在 `ca3aa3f` 分叉后各自演进，从未合并。 | 高（`git log s3-185b..kang-latest-ui` 33 条，含 2da88e8/0caddf3） |
| 3 | **你昨晚到今天说的"3–5 秒 / 10 秒"不是 Claw4 在测，是 E-Ink4-Plus**：今天所有串口日志（`claw4_run.log`/`cont2.log`/`test_now.log`/`reboot.log` 等）的 `Project name: Metalio-E-Ink4-Plus`，且只有 E-Ink4 具备 `AssistantScreen`/`silence-watch`/`MemBudget`/`UiDispatch`/`EpdPanel`/`chat_store` 这些日志特征，Claw4 源码里一个都没有。当前 COM10 上跑的也是 E-Ink4（`app_init: Project name: Metalio-E-Ink4-Plus / App version 2.0.89`）。 | 高（日志 + 源码特征串双向核对） |

**一句话**：Claw4 没被破坏，但它被"留在了一条没有快速应答优化的旧线上"；而你这两天感受到的延迟，主要是 E-Ink4 这个新工程的串行链路在测。两条都要处理，处理方法不同。

---

## 1. Claw4 代码现状（可核对的硬事实）

### 1.1 仓库与分支

工程：`_scratch/MetalioClaw4`（独立 git 仓库，不属于主仓 `D:\DSH\zhongyi`）。

```
* 15b51f9 (HEAD -> s3-185b) fix(ui): 全页面圆屏适配 + 唤醒/离开语音页竞态   ← 当前检出
* 66b95e6 fix(ui): responsive layout for 360x360 round panel
* 2560d75 fix(build): keep P4 target building after S3 additions
* 3c9b0df feat(s3): ESP32-S3-Touch-LCD-1.85B care firmware bring-up
* 6e0b146 (main) chore: snapshot P4 care work before ESP32-S3 1.85B port   ← P4 基线
* 122bdf7 / c346da0 / bd41344 / 0e65e59 / 1df7c7a                          ← P4 康养线
| * 53d1c11 (kang-latest-ui, tag esp-single-voice-53d1c11)                 ← 12-09 备份线（33 个提交）
| * ... 2da88e8 feat(voice): play local '我在' immediately on wake
| * ... 0caddf3 fix(voice): play local ack before protocol handshake to cut wake latency
* ca3aa3f (grafted, tag latest, origin/main)                               ← 两条线的分叉点
```

- `s3-185b` 与 `kang-latest-ui` **互不包含**（`merge-base` 都是 `ca3aa3f`）。`6e0b146` 也不在 `kang-latest-ui` 里，反之亦然。
- 也就是说：**P4 的"快"优化一直只在 `kang-latest-ui` 上，从来没进过 `main`**；`s3-185b` 是从 `main` 长出来的，所以 S3 分支天然继承"慢"的那一套。

### 1.2 缺失的快速应答能力（关键）

`kang-latest-ui` 有、`main`/`s3-185b` 没有的唤醒/首音优化（33 条里挑相关的）：

| 提交 | 作用 |
|---|---|
| `2da88e8` | 唤醒立即本地播"我在"（不依赖服务端首包） |
| `665f835` | 点「康」环先本地播"我在"再聆听 |
| `0caddf3` | 把 `EncodeWakeWord()` 挪到通道打开之后，避免编码抢占音频拉长"听到我在" |
| `e7d2ae2` | 单一音色：唤醒只播短提示音，不再本地人声"我在"（音色统一） |
| `1578dbf` / `566e665` / `edd2c99` | 唤醒 ack 音量恢复与埋点 |
| `a6c71f4` / `1c6f668` | 开机直连已保存 SSID，不等扫描（联网快 = 首音快） |
| `4f5b175` / `57ff2f2` | 低内存保护（内 RAM < 阈值先重启，避免唤醒失败重试） |

核对方法（可复现）：

```powershell
cd D:\DSH\zhongyi\_scratch\MetalioClaw4
git log --oneline s3-185b..kang-latest-ui          # 33 条，全部是 P4 上"快/稳"的修复
git merge-base --is-ancestor 2da88e8 6e0b146       # 退出码 1 → main 不含本地即时应答
git ls-tree -r --name-only s3-185b | Select-String wozai   # 0 个文件
```

### 1.3 S3 的改动对 P4 的**实际**影响（要分清"共享文件"和"条件编译"）

`6e0b146..HEAD` 改了 90 个文件、+16761/−2115 行，但绝大多数是**新增**且带目标芯片条件：

| 项 | 是否影响 P4 | 证据 |
|---|---|---|
| `main/CMakeLists.txt` 按 `CONFIG_IDF_TARGET_*` 选板 | 否 | P4 仍选 `metalio-claw-4`，S3 专属屏幕用 `s3_unsupported_stubs.cc` 顶替 |
| `main/idf_component.yml` 给 P4 专属依赖加 `rules: target in [esp32p4]` | 否（反而是修正） | 边改边注释"必须保留给 P4，否则 esp_wifi.h 找不到符号" |
| `parts/v1/32m_dual.csv` 去掉 ota_1、resources 固定到 0xB00000 | 是（P4 也是这张表） | 但改动来自 `0e65e59`（12-04 P4 自己的"16MB-safe resources"），**不是 S3 引入的** |
| `wakeword/srmodels.bin` 被换成 `wn9_nihaoxiaoan_tts2` | 是 | 由 `3c9b0df`（S3 提交）改的。P4 原厂是 `wn9l_hai1tai4ling2`，旧包已备份为 `srmodels.bin.haitailing_backup`（292606 B） |
| `main/application.cc` 的 OTA 默认地址 | 是 | 工作区未提交改动已把 `kDefaultOtaUrl` 改成官方 `https://api.tenclass.net/xiaozhi/ota/`，并强制写 NVS 覆盖旧值（`HEAD` 里还是 `tend.ldityun.com`） |
| `main/audio/audio_service.cc/h`、`audio_codec.h/cc` | 是（P4/S3 共用） | 工作区未提交：播放队列 2→12、I2S DMA 6×240→8×320、音频任务优先级 4→6 / 2→7、输入空闲不再关麦（`voice_active` 保护） |
| `main/audio/codecs/box_audio_codec.cc` | 否（仅 S3 板用） | `grep -l BoxAudioCodec` 只命中 `waveshare-s3-touch-lcd-1.85b.cc`；P4 是 `BTAudioCodecDuplex` |
| `main/audio/wake_words/afe_wake_word.cc` | 是（共用），但按目标芯片分支 | S3 走 `AFE_MEMORY_ALLOC_INTERNAL_PSRAM_BALANCE` + detect 任务提到 core0/优先级 9；P4 仍是 `AFE_MEMORY_ALLOC_MORE_PSRAM` |

**判断：没有"把 P4 改坏"的代码级破坏。** 真正需要回看的是两处**跨目标生效**的改动：唤醒模型换包、OTA 地址改官方——这两条会直接改变 P4 的行为，且都是 12-09 之后才发生的。

### 1.4 P4 固件的"最后一版好版本"在哪

| 目录 | target | 固件 | 时间 | 说明 |
|---|---|---|---|---|
| `MetalioClaw4_locked_src` | `esp32p4` | `build/xiaozhi.bin` 8,786,800 B | 12-09 17:50 | 停在 `53d1c11`（备份线 HEAD），含 33 条快优化；**工作区有 31 个未提交改动**，不可直接当"干净基线" |
| `MetalioClaw4_latest` | `esp32p4` | 8,588,896 B | 12-09 20:18 | 同上，另一份产物 |
| `MetalioClaw4_full_53d1c11` | `esp32p4` | 无 bin | — | 纯源码副本 |
| `MetalioClaw4_official` | `esp32p4` | 无 bin | `826371e` 12-04 | 官方 worktree |
| **`MetalioClaw4`（当前）** | **`esp32s3`** | 7,186,160 B | 12-10 16:30 | **当前工程被切成 S3 了**（`sdkconfig: CONFIG_IDF_TARGET="esp32s3"`，`build/project_description.json target=esp32s3`） |

> ⚠️ 这一条最容易踩：**在 `_scratch/MetalioClaw4` 里直接 `idf.py build` + 烧 `0x200000`，现在烧进去的是 S3 固件，不是 P4。** P4 正确的构建/烧录必须在 P4 目标下重新 `set-target`，且分区地址是 `0x200000` + `--flash_size 32MB`（见 AGENTS.md 烧录硬规则）。

---

## 2. 你测到的延迟到底是哪台设备

### 2.1 判定证据（今天 09:33–14:20 的串口日志全部指向 E-Ink4）

| 日志文件 | 首个特征行 |
|---|---|
| `_scratch/boot_now.log` | `app_init: Project name: Metalio-E-Ink4-Plus` |
| `_scratch/claw4_run.log` | `AssistantScreen: launch AssistantScreen` |
| `_scratch/test_now.log` | `AssistantScreen: launch AssistantScreen` |
| `_scratch/reboot.log` / `wd_test.log` | `CareRing: care screen created mode=C` |
| `_scratch/autotest.log` | `CareRing: AUTO-TEST: triggering session via care ring path` |
| 当前 COM10（14:20 实抓 `_live_boot.log`） | `app_init: Project name: Metalio-E-Ink4-Plus / App version: 2.0.89` |

特征串在源码里的归属（`Select-String` 计数）：

| 特征串 | `MetalioClaw4/main` | `MetalioEInk4Plus/main` |
|---|---|---|
| `AssistantScreen` | 0 | 12 |
| `silence-watch` | 0 | 有（`conversation_controller.cc`） |
| `MemBudget` / `UiDispatch` / `chat_store` | 0 / 0 / 0 | 2 / 1 / 31 |
| `PanelVcom` / `EpdPanel` | 0 | 有（`metalio_e_ink4_plus_board.cc`） |
| `TCP+handshake` | 0 | 有（`websocket_protocol.cc:223`） |

当前 PnP 只有 `COM10`（VID_303A，USB 串口）在线，COM4/COM9 均为 `Unknown`。`docs/esp-device-rules-2026-12-09.md` 里 Claw4 是 COM4，E-Ink4 在 COM10 —— 与上面一致。

### 2.2 从今天日志里能读到的真实耗时（E-Ink4）

`_scratch/cont2.log`（14:15 前后一轮）：

```
I (305555) AudioService: wake word detected: nihaoxiaoan
I (305565) Conversation: Starting Xiaozhi voice session (PTT: prepare only)
I (310105) WS: Websocket TCP+handshake ok in 4154 ms      ← 通道握手 4.15s
I (310165) Conversation: StartListening: reuse open audio channel
I (310415) Conversation: silence-watch probe: ... turn=242ms window=1600ms
I (310555) Conversation: silence-watch: first voice detected
I (312845) Conversation: silence-watch: auto-stop after 1634 ms (stt_len=0, window=1600)
```

`_scratch/test_now.log`：

```
I (36864) wake word detected
I (41634) WS: Websocket TCP+handshake ok in 4446 ms      ← 4.45s
```

而同一批日志里快的那些：

```
autotest.log   WS: Websocket TCP+handshake ok in 1036 / 1073 ms
autotest2.log  ... in 1016 ms
autotest3.log  ... in 1046 ms
claw4_run.log  ... in 1071 ms
silence_test.log ... in 1103 ms
cont_test.log  ... in 1414 ms
```

**这是一条非常干净的对照**：同一天、同一台设备，握手要么 ~1.0s，要么 4.1–4.4s，差 3–3.4 秒——正好等于你说的"3–5 秒"这个量级。也就是说：**查询类慢的这 3–4 秒，主要花在"每次唤醒都要重建 WSS 通道"的 TLS+WS 握手上，不是花在查询本身。**

补充实测（本机 → 服务器，2026-12-11 14:35）：

```
tend.ldityun.com   TLS 握手 [282, 206, 216, 215] ms
api.xiaozhi.me     TLS 握手 [418, 206, 215, 299] ms
api.tenclass.net   TCP 443 连通 1749 ms（DNS 47.112.110.152）
```

网络侧 TLS 只要 200–300ms，所以 4 秒不是纯网络，而是"设备端 AFE/编码/解码与 TLS 抢 CPU + 多次往返"。这也解释了为什么快的时候 1 秒、慢的时候 4 秒：**它是抖动的，取决于当时设备在跑什么。**

### 2.3 分析类 10 秒的构成（后端侧，代码可核对）

`zhongyi-agentic/backend/app/src/service/xiaozhi_mcp.py::_answer`（ESP 官方 MCP 主线）里，分析类问句的路径是：

1. `_looks_like_health_question()` 命中 → 先跑一次公共知识库：
   ```python
   public_kb_context = await asyncio.wait_for(_voice_kb_context(text), timeout=2.5)
   ```
   **这个结果取到后只打了一条日志，后面再没被用过**（`Select-String public_kb_context` 只有 4 处，全在 1043–1050）。即：**每次健康类问句白等最多 2.5 秒，结果丢弃。**
2. `preanswer()`：数据/知识库/日期，命中就直接返回（查询类走到这里就结束）。
3. 未命中且是健康问题 → `_answer_dialog_choice()` → `dialog_voice_bridge.answer_through_dialog(detail=True)`：
   - `_latest_conversation_id()` + `resolve_voice_model()` + `_live_daily_context()` + `build_metric_analysis_context()`
   - `records_service.get_full_record()`（详细模式再加一轮）
   - `private_knowledge_service.search()`
   - `ChatOpenAI(... timeout=20, max_tokens=520, thinking disabled).ainvoke(...)` ← **同步等满整段生成，不流式**
   - 返回后 `speak_text()` 才逐句 TTS（`tencent_stream_tts.stream_audio`）

所以"分析 10 秒"≈ 2.5s（白等的 KB）+ 1–3s（档案/私库/上下文）+ 3–6s（LLM 整段生成）+ TTS 首包。**其中第一项是纯浪费。**

### 2.4 一个必须知道的稳定性问题

探测生产接口时出现间歇 502：

```
0 mcp-status: HTTP 502 (380ms)   health: HTTP 502 (307ms)
1 mcp-status: 200 (379ms)        health: HTTP 404
...
5 mcp-status: 200 (697ms)        health: HTTP 404 (730ms)
```

`/api/v1/xiaozhi/mcp-status` 偶发 502、`/api/v1/health` 是 404（路径本就不对，不算故障）。502 说明 backend 在那一刻不可用或正在重建——如果设备正好在这时提问，会表现成"问了没反应/很久才回"。这条要单独盯（见 §5 todo）。

---

## 3. 语音沟通规则现状

单一事实来源按 AGENTS.md 是 `docs/voice-communication-master-2026-12-05.md`（235 行，12-09 更新）与 `docs/esp-device-rules-2026-12-09.md`。规则本身**没有被破坏**，仍是：

- 意图优先级：安全/急症 → 结束语 → 天气/日期 → 明确记录 → 隐式记录 → 数据查询 → 餐食 → 提醒 → 健康知识/大模型 → 未知澄清
- 数据直接查、不播"先思考"；只有健康知识/大模型允许一次"我先思考下，请稍等"
- ESP 语音主线：**官方 MCP → Qwen Live → 腾讯 TTS 兜底**
- 睡眠口径、2 小时 AI 预取、5 分钟穿戴刷新等 P0 均未变

**但代码与规则之间有一处实质偏离（新发现，建议登记）**：

> `xiaozhi_mcp._answer` 在"健康类"分支里先查公共 KB（≤2.5s）却**不使用结果**，随后 `preanswer()` 内部又会自己查一次 KB（`_voice_kb_direct_answer` → KB v2），对话链路 `chat_servcie` 还会再注入一次私库/上下文。
> 结果是：**分析类问句在同一轮里做了 2–3 次知识库检索，其中一次纯等待且丢弃。** 这与"分析类必须先查公共知识库"的规则不矛盾（规则要的是"查了而且用上"），但当前实现是"查了没用上"，属于性能与口径双输。

---

## 4. 结论与建议动作（按优先级）

### P0-1　先确认你要修的是哪台设备
- 若目标是 **Claw4（P4）**：当前工程已是 `esp32s3`，不能直接 build 烧录。需 `idf.py set-target esp32p4`（或用 `MetalioClaw4_full_53d1c11` 干净副本），并核对 `32m_dual.csv`、`srmodels.bin`。
- 若目标是 **E-Ink4**（今天实际在测的）：改动应落在 `_scratch/MetalioEInk4Plus`，不要动 Claw4 仓库。

### P0-2　把 P4 的"快优化"带回主线（这是你感觉"变慢"的根本原因之一）
两条线从 `ca3aa3f` 分开后，`main` 少了 33 条优化。建议**不要**直接 merge（`kang-latest-ui` 的 UI 与 `s3-185b` 的圆屏适配会冲突），而是挑与首音/唤醒/联网相关的 8 条 cherry-pick 到 `main`：
`2da88e8`、`665f835`、`0caddf3`、`e7d2ae2`、`1578dbf`、`a6c71f4`、`1c6f668`、`4f5b175`。

### P0-3　查询类"3–5 秒"→ 目标 1 秒内
根因是**每次唤醒都重建 WSS 通道**（实测 1.0s vs 4.1–4.4s）。两个方向：
1. 设备端：待命期保持通道（或预开通道），唤醒即发音频，不等握手。E-Ink4 已有 `re-preload channel after standby/idle drop` 的思路，Claw4 的 `ParkVoiceUiProtocol()` 是**关通道**，方向相反。
2. 服务端：查询类完全不经过 LLM 已经是现状（`preanswer` 命中即返回），所以首音时间几乎全在"握手 + TTS 首包"，优先压这两段。

### P0-4　分析类"10 秒"→ 目标 3 秒
1. **删掉 `_answer` 里那次白等的公共 KB 预查**（或改为把结果真正注入 prompt，只查一次）。省 2.5s。
2. `answer_through_dialog(detail=True)` 的 `llm.ainvoke` 改**流式**，首句到了就 `speak_text()`，不等整段。这是 10 秒里最大的一块。
3. `get_full_record()` 与 `private_knowledge_service.search()` 并行（`asyncio.gather`），当前是串行。

### P1　稳定性
盯生产 `/api/v1/xiaozhi/mcp-status` 的间歇 502（`docs/xiaozhi-mcp-persistence-2026-12-11.md` 的回滚/健康检查口径已有，按它排查）。

### P1　回滚路径（万一要退回"前天很好"的状态）
- **P4**：`_scratch/MetalioClaw4_locked_src` 的 `build/xiaozhi.bin`（8,786,800 B，12-09 17:50，P4 目标）。但它带 31 个未提交改动，严谨做法是 `git -C MetalioClaw4 checkout kang-latest-ui` 后重建。
- **烧录**：`python -m esptool --chip esp32p4 -p COM4 -b 921600 --flash_size 32MB write_flash 0x200000 build/xiaozhi.bin`（地址 + 长度必须 < 0x1000000）。
- **唤醒模型回退**：`wakeword/srmodels.bin.haitailing_backup` → 覆盖 `wakeword/srmodels.bin` 重建（恢复原厂"Hi 钛灵"）。

---

## 5. 未能验证 / 未做的事（不许写成已验证）

- **没有对 Claw4（P4）做真人声学验收**：COM4 离线（PnP `Unknown`），只有 COM10 在线，且 COM10 上是 E-Ink4。
- **没有重建任何固件**：本轮只做读取与对照，未 build、未烧录、未发布（遵守 USB 调试期规则）。
- **没有调用生产 voice/chat 链路做端到端计时**：`DEPLOY_PASS` 未设置，无法进容器；外部探测已发现间歇 502，实际首音耗时应以设备日志为准。
- **E-Ink4 的 10 秒延迟未逐段拆解**：本文只给出代码级构成与"握手 4 秒"的硬证据，LLM 段与 TTS 段需要设备日志 + backend 日志对齐时间戳才能定量。

## 6. 复现命令（照抄可跑）

```powershell
# 1) 看两条 P4 线的分叉与缺失
cd D:\DSH\zhongyi\_scratch\MetalioClaw4
git log --oneline s3-185b..kang-latest-ui
git merge-base --is-ancestor 2da88e8 6e0b146   # 1 = main 不含即时应答

# 2) 看当前工程是哪个目标（关键：现在是 S3）
Select-String -Path sdkconfig -Pattern 'CONFIG_IDF_TARGET='
python -c "import json;print(json.load(open('build/project_description.json',encoding='utf-8'))['target'])"

# 3) 判定今天日志属于哪台设备
cd D:\DSH\zhongyi\_scratch
Select-String -Path *.log -Pattern 'Project name:\s+(\S+)' | Select-Object Filename, Line

# 4) 抓当前 COM10 的启动横幅
python -c "import serial,time;s=serial.Serial('COM10',115200,timeout=1);s.dtr=False;s.rts=False;time.sleep(6);print(s.read(60000).decode('utf-8','replace')[:2000])"

# 5) 看后端那次白等的知识库预查
cd D:\DSH\zhongyi
Select-String -Path zhongyi-agentic\backend\app\src\service\xiaozhi_mcp.py -Pattern 'public_kb_context'
```
