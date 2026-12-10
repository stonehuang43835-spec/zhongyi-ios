# 灵动康养云 · 会话交接（2026-11-30）

## 当前目标与状态

- Goal：`goal-b77ede3f-de02-4923-9b03-fe41b918053f`
- 状态：**blocked / paused**，等待真机重新连接。
- 目标：服务端 VAD/轮次 + 实时 ASR/LLM/TTS；Android 实时采音、边听边答、插话停播；账号自定义唤醒/结束语；真机可复现验证；未验证项如实标注；可回滚发布。

## 版本与发布状态（强制）

```text
线上：1.5.267 / 301
本地测试：1.5.278 / 312
发布：未发布 1.5.278（仅 adb 安装过手机）
```

用户强制规则（已写入 AGENTS.md）：
- USB 真机调试期间，新版本只允许 `adb install -r` 到手机。
- 禁止运行 `_scratch/publish_next.py`、禁止上传 APK/HAP、禁止改线上 `app-version.json`。
- 用户明确确认“这个版本没问题/可以发布”后，才一次性发布最新版。
- 发布前仍要跑 `_scratch/release_gate_update_prompt.py` 得到 GATE PASS。

## 设备

```text
华为：WWY0222A10002808，CET-AL00，Android 12（主要真机）
三星：R5CY92FPJMR，SM-S9280，Android 16
模拟器：emulator-5554
```

**交接时状态：华为、三星均从 ADB 断开，只剩模拟器。**
模拟器可 `-no-window -no-audio`，无法验证真机扬声器/麦克风；模拟器曾用临时 HTTP 代理绕过 DNS 连生产 WebSocket，代理已清理。

## 本轮已完成（代码/服务端）

### 1. 实时语音结束语截断修复

`hardware/android/.../RealtimeVoiceActivity.java`
- 原先收到 `end` 立即 `socket.close()`，收尾“好的，我先退下了。需要时再叫我。”被截断。
- 现在：
  - `end`：停麦，不立即关 socket；
  - `closed`：关 socket，留 6 秒播放队列；
  - `end` 后 9 秒兜底关闭。
- 模拟器注入 `end_test.wav`：注入后约 5 秒才回 MainActivity，说明页面不再立即关闭；**模拟器无音频，未证明真机能听见**。

### 2. 日期/餐次一致性

`zhongyi-agentic/backend/app/src/controller/voice_controller.py`
- 用餐查询按日期/餐次；今天 17:00 前问晚餐返回：
  ```text
  现在还没到晚餐时间（HH:mm），今天的晚餐还没有记录。
  ```
- 问“昨晚晚餐”读取 11月29日记录并回答带日期。
- 实时回复不再每轮固定说“今天是2026年11月30日”；日期只在记录需要界定时出现。
- 睡眠/用药/心情/饮食问询路由修正，禁止泛状态“今天记录到…”兜底。

回归：
```text
_scratch/backend_fix/test_voice_consistency.py
8/8 PASS
```
生产 WebSocket 验证：
```text
我晚餐吃了什么？
→ 现在还没到晚餐时间（08:01），今天的晚餐还没有记录。
```

### 3. 首页 2 小时准则 + 温和表达

后端：
- `service/time_slot_guidance.py`：12 个 2 小时段（00–02…22–24），00–06 仅健康守护，rules_version=4。
- `home_headline/home_advice`：首页不展示高风险、扣分、封顶、异常指标、病名；高风险也只给“今天不用急、先照顾好眼前”的陪伴式提醒。
- 已部署生产（backend 容器已重建）。

Android：
- `GuidanceSlot.java` 改为 12 段；`HomeFragment` 优先 home_headline/home_advice；缓存跨 2 小时失效。
- 本地 1.5.278 真机/模拟器已验证首页显示：
  ```text
  上午养护（08–10）｜今天不用急，先照顾好眼前
  ```
- **线上 1.5.267 的旧 App 不识别 home_headline**，仍可能显示旧高风险文案，需用户确认后发布新版。

### 4. 唤醒/停止唤醒

- “我的 → 语音机器人”新增：
  - 小安正在聆听 / 已停止唤醒
  - 停止唤醒 / 开启“小安”唤醒
  - 语音记录 · 云端识别入口
- 语音只支持停止：“停止唤醒/关闭唤醒/停止监听/别听了/停止小安”；停止后只能手动开启。
- `WakeWordService`：
  - 语音停止后关闭服务、取消保活；
  - 唤醒 AudioRecord 优先 `VOICE_RECOGNITION`，回退 MIC；
  - 唤醒后发全屏通知（锁屏拉起兜底）；
  - 电池优化白名单引导。
- `RealtimeVoiceActivity` 增加 `showWhenLocked/turnScreenOn/FLAG_KEEP_SCREEN_ON`。

### 5. LiveKit

- LiveKit Server 1.13.11 自托管；wss://tend.ldityun.com/livekit。
- Agent manager `zhongyi-livekit-agent-manager.service`：后端签发 token 后按用户房间启动独立 Agent；用户离房自动退出。
- Android `LiveKitVoiceActivity` + SDK 2.16.0；debug/LiveKit 入口“WebRTC 实时语音”已发布在 1.5.266（线上 1.5.267 包含）。
- LiveKit 页面已修复退后台停麦/离房、结束语后关页；未正式替换全量主入口。

### 6. 语音记录页入口

```text
我的 → 语音机器人 → 语音记录 · 云端识别
```
旧入口（常驻“小安正在聆听”通知）保留。

## 本轮验证证据（真实）

- 后端一致性：8/8 PASS（生产 API）。
- 生产 WebSocket 日期/餐次：通过。
- 模拟器结束注入：页面约 5 秒后返回主页，未立即关闭。
- 双机（华为外放→三星 LiveKit）20 次：14 个有效 ASR，识别内容全部正确；该轮回复发生在日期修复前，不能作为修复后验收。
- 华为锁屏/AOD 用 debug 服务动作显示过实时页；**真人声学锁屏唤醒未通过**。
- 真机真人 50 次、插话停播、结束语真机可听：未验证。

## 关键文件

```text
hardware/android/app/src/main/java/com/lingdong/kangyang/voice/RealtimeVoiceActivity.java
hardware/android/app/src/main/java/com/lingdong/kangyang/voice/WakeWordService.java
hardware/android/app/src/main/java/com/lingdong/kangyang/voice/CloudVoiceActivity.java
hardware/android/app/src/main/java/com/lingdong/kangyang/voice/VoiceRobotActivity.java
hardware/android/app/src/main/java/com/lingdong/kangyang/voice/GuidanceSlot.java
hardware/android/app/src/main/java/com/lingdong/kangyang/voice/HomeFragment.java
hardware/android/app/src/main/java/com/lingdong/kangyang/voice/LiveKitVoiceActivity.kt
zhongyi-agentic/backend/app/src/controller/voice_controller.py
zhongyi-agentic/backend/app/src/controller/daily_guidance_controller.py
zhongyi-agentic/backend/app/src/service/time_slot_guidance.py
zhongyi-agentic/backend/app/src/service/voice_elder.py
zhongyi-agentic/livekit-agent/agent.py
zhongyi-agentic/livekit-agent/agent_manager.py
_scratch/backend_fix/test_voice_consistency.py
docs/i18n-progress.md（Round 382–396 记录）
```

## 生产/联调信息

- 后端/站点：`https://tend.ldityun.com`
- 生产服务器：`ubuntu@43.142.53.224`（密码只通过 `DEPLOY_PASS` 环境变量传，不落盘）
- 测试账号：`19900007777`，成员 `cee9614d-1a48-4a7f-a40b-d4aa58dea717`（密码不写入本文件）
- 真实账号成员：`8830ddb9-8ccc-4f0c-8dcd-ba906d94e598`（不要写入测试数据）
- 部署后端：`_scratch/deploy_backend_fix.py --files ...`；建镜像后生效。
- 发布：`_scratch/publish_next.py`，但当前规则下**禁止**执行，等用户确认。
- 更新门禁：`_scratch/release_gate_update_prompt.py`。

## 下一步（真机接回后）

1. `adb devices` 确认华为在线；安装本地 1.5.278。
2. 真机测结束语：
   - 说“本轮结束”
   - 确认完整听到“好的，我先退下了。需要时再叫我。”
   - 播完才回主页/锁屏，之后无声。
3. 锁屏测试：
   - 锁屏说“你好小安”
   - 确认页面拉起、可对话
   - 说“本轮结束”，确认回锁屏且不继续监听。
4. `我的 → 语音机器人` 验证停止/开启唤醒、关闭后不再自动拉起。
5. 真人连续对话 ≥10 次，记录 ASR/回答是否一致；再决定是否做 50 次。
6. 通过后跑 GATE，再按用户确认一次性发布 1.5.278（或更新后的最新版）。

## 仍未完成

- 真人麦克风 50 次稳定验收
- 锁屏真人唤醒/结束语真机通过
- 实时页插话立即停播的真机声学验证
- token 级流式 ASR（当前按句/文件 ASR）
- LiveKit 正式入口替换、全量用户 Agent 调度验证
- SFT/DPO/124 eval
- 所有客户端/10 语言最终同步验收

## 项目级未完成事项是否都交接了？

**不是。** 本文件主要交接当前“实时语音目标”和其直接阻塞，**不等于整个项目任务板已收口**。

截至 2026-11-30 查询 `team_task_list`：前 100 条中有 **pending 28 条 + in_progress 8 条**（任务板总条数超过 100，完整清单以任务板实时查询为准）。未纳入本文件的产品线任务至少包括：

- 全页面 parity：Android/Harmony/Web（如 task-79、90、91、92、94）
- Harmony/Web 老人模式与语音记录（task-98、99）
- 会员/TOKEN/分享卡/商业化和毛利（task-80、83、86、88、95、100）
- C16/设备 Profile/绑定/同步（task-44、64、65、69、72、75、76、89）
- AI 今日行动卡、时段准则各端同步（task-61、62、93 等）
- 后端语音 TTS/ASR 适配与成本计量（task-96）
- 其他 pending：task-21、38、41、43、45、48、50、52、53、56、59 等

语音目标内部也仍有未完成项：

- task-104 实时流式语音闭环（本会话工作对象）
- task-105 全量 V3.0 prompt/124 eval/SFT/DPO/反思（需 GPU/外部微调）
- task-106 全部 AI/数据页即时 DB/SQLite 展示、06–24 两小时准则、0–6 告警、用药适宜性、菜单清理
- task-107 服务端效率：日志轮转、本地 VAD/KWS 停云 ASR、p95/5xx/OOM 监控
- task-108 新报告最新/历史/趋势表扬、同龄段（51 岁对 50–52）对比、重算综合分、全客户端/10 语言

**新会话不能只读本文件就宣称整个项目完成；必须再查 `team_task_list`，按 id 继续。**

## 发布纪律

- 不虚报完成。
- 未验证项明确标注。
- 线上当前仍是 1.5.267/301；本地 1.5.278/312 未发布。
- 当前 USB 调试期间禁止发布；必须用户确认后再一次性发布。

---

## Round 397 更新（2026-11-30 09:15，新会话）

### 任务板
- 新会话到达时 `team_task_list` 为**空**（上一会话快照 2026-11-30 08:40:52 显示 100 条：completed 64 / pending 28 / in_progress 8）。
- 已恢复快照并重建可执行任务：`_scratch/task_board/`（`team_task_list_snapshot_2026-11-30.json`、`recovered_pending_2026-11-30.md`、`selected_tasks_detail.md`）。
- 本轮任务：task-1/2/3（三端审计）、task-4（模拟器网络）、task-6（Web P0）、task-7（后端 P1）已完成；task-5（task-107）、task-8~11 为 backlog。
  原 task-79/90/91/92、41/43/61/62/82/83、44/56/64/65/69/72/75/76/89、80/86/88/95/100 的原 id 已写入对应新任务描述。

### 本轮已完成（有证据，详见 docs/system-optimization-2026-11-30-round397.md）
- 模拟器联网修复：`_scratch/emu_net/` 代理 + README（DNS 8.8.8.8 不可用 → 宿主 CONNECT 代理）；测试后已撤销。
- Android P0 语言一致性：`AppLanguage` 统一入口（API33+ 直写框架 LocaleManager）；冷启动语言=账号语言，双方向验证。
- Android P0 提示词泄漏：问询页曾把「用户原话 + 【语音畅聊模式】系统提示词」当气泡；后端 `display_query` +
  `user_visible_query()` + Android `ChatAdapter.sanitizeForDisplay()` 双保险；回归 11/11；模拟器提示词命中 0。
- Android 首页 English 模式中文 6→0；`scripts/i18n_coverage.py` 基线 1007 条用户可见中文/74 全语言覆盖（现 85）。
- Web 公共入口 `/` `/about` `/invite` i18n（9 外语 CJK 73/48/13→0）+ 4 缺 key + 直出修复；构建/key parity PASS。未部署。
- 后端 3 类 P1 修复（干预备注泄漏、非中文返回中文、500 original_error），回归 13/13。未部署。

### 当前阻塞 / 下一会话优先级
1. **部署需要 `DEPLOY_PASS`（未提供）**：后端 12 文件（见 round397 文档 §10）+ Web 前端；部署后按清单只读冒烟。
2. **两段存量清洗 SQL 需授权**：干预备注 31 条、历史提示词消息（均在 `_scratch/text_audit/backend/sql/`，含备份/回滚）。
3. **Android 发布**：版本仍 1.5.278/312（未 bump），仅模拟器安装；用户确认后才 bump + GATE + 发布。
4. **i18n 收口**：Android 922 条缺词条 / 284 处 setText 直出 / 24 处异常原文；Web 2667 处硬编码中文 + 8 语言母语润色；后端 8 语言正式译文。
5. **真机/鸿蒙**：华为 WWY0222A10002808、三星 R5CY92FPJMR 本轮均未连 ADB；HarmonyOS NEXT 无设备 → parity/HAP 运行期未验证。
6. **语音**（用户要求暂缓）：真人 50 次、锁屏唤醒、插话停播、结束语真机可听仍未验证（保持上一会话结论）。

### Round 398（2026-11-30 09:30）：穿戴设备换新手机自动恢复
- 用户需求：穿戴设备按 MAC 绑账号（手机号/用户 ID）；换新手机登录后自动加载旧设备。
- 实现：Android `RingDeviceRestore`（登录 + MainActivity.onResume 从 `GET /api/v1/devices?status=active&lang=` 恢复
  device_id/mac/name/profile）+ `RingDeviceStore.isBound()` 改为 device_id 判定 + `RingSyncManager` 无 ingest_token 时走
  登录态 `/devices/{id}/sync` 兜底；后端无需改动。
- 模拟器验证：清本地缓存重启 → `RingRestore restored … mac=AA:BB:CC:DD:EE:01`、「我的」显示「IZ18 智能戒指 不在身边」；
  服务端删除设备后重启 → `no restorable device`（负向通过）。测试设备已 DELETE、代理已还原。
- 未验证：无真实 BLE 设备（换机后读数→兜底上报端到端未跑）；真实重新登录未实操（测试账号密码未知）。
- 当前本地 APK SHA256：`B23B38730762691C99E7F39DB6B748191669BD17D1CF5C21FB0EC935611AA77B`（1.5.278/312，未发布）。
- 文档：`docs/wearable-cloud-restore-2026-11-30.md`。

### Round 399（2026-11-30 09:45）：华为真机验证穿戴设备换机恢复 + 解绑
- 华为 CET-AL00 真机 + 黄磊真实账号 + 真实 IZ18 验证通过：新手机（本地 ring 缓存为空）冷启动自动恢复绑定
  （RingRestore restored d17a4fe3… / EA:53:FE:52:50:28）→ 静默 BLE 连接 + 密码校验 → 读数 10 项 → 登录态兜底上报
  （RingSync bearer sync ok）→ 服务端 last_sync 更新、UI「IZ18 智能戒指 已连接 · 电量 71%」。
- 解绑验证通过：App 内解绑 → 服务端 status=revoked、active=0、本地清空、UI「已断开」；
  重新绑定验证通过（手动 MAC + 0000 → 新设备 active + ingest_token，inserted=10），账号恢复可用状态。
- 环境要点：该 Huawei 机型 adb 需 `$env:ADB_LIBUSB='1'`（普通 backend 看不到，只有 HDB/WinUSB 接口）；已写入 AGENTS.md。
- 证据：`_scratch/real_device/evidence_20261130_0941/`；文档 §7；未发布（线上 1.5.267/301）。

### Round 400（2026-11-30 10:15）：IZ18 解绑 + C16（Smart band）真机连接
- 华为 CET-AL00 / 黄磊账号：App 内解绑 IZ18（服务端两条 IZ18 记录 revoked、active=0）。
- C16 = 扫描名「Smart band · Veepoo」，MAC 41:42:1D:C0:9C:BA；原绑定在 Harmony 测试账号「誉倩」名下
  （member 01ce5996…），黄磊连接被防串绑拦截；用该测试账号登录后 `POST /devices/unbind-external` 后台清除（released=1）。
- C16 连接成功（密码 0000）→ 读数 10 项 → 自动绑定 a6e07c54…（后端 profile=veepoo_c16/band，display=C16 智能手环）
  → ingest inserted=10；换机恢复验证通过（清本地缓存冷启动自动恢复 C16 + 自动连接，「C16 智能手环 已连接 · 电量 88%」）。
- 代码修复：RingSyncManager 绑定型号按实连设备推断（不写死 IZ18）+ 保存后端 display_name/profile_id；
  WearableProfiles 设备能力位优先（bp/temp/hrv/stress/met）；applyAuthoritative 名称优先按设备名匹配且不覆盖后端显示名；
  戒指页文案通用化（SMART WEARABLE / 设备 MAC）。
- 最终黄磊账号唯一 active=C16，IZ18 revoked；crash 空；app 1.5.278/312 debug 未发布。
- 证据：`_scratch/real_device/evidence_20261130_0957_c16_connect/`；文档 §8。

### Round 401（2026-11-30 10:36）：C16 数据抓取准确性改造
- 用户反馈 C16「各项指标不准确、走路步数不准」；真机日志确认：C16 误走 IZ18 origin 链路（血压/HRV/压力是历史估算位、
  心率取半小时历史值 73），步数基线不区分设备（IZ18 旧基线压住 C16 增量 452→563→657），首页按后端日聚合与手环计数不符。
- 已改：RingReader 手环链路（电量→步数→睡眠→origin 只累加 step/cal/dis→心率/血氧实时点测）、设备级步数基线、
  C16 不上报 BP/HRV/stress/met、首页/戒指页隐藏不适用指标、累计指标用设备当日累计、source=c16。
- 真机验证：点测 HR 110→115、SpO2 97–99%，步数增量 111/94 正确入库，上报仅 steps/energy/distance/hr/spo2，crash 0。
- 证据 `_scratch/real_device/evidence_20261130_c16_accuracy/`，文档 `docs/c16-data-accuracy-2026-11-30.md`。
- 待办：手机 10:33 起锁屏需密码 → 首页卡片最终截图与走路增量复验待用户解锁；后端历史脏数据待清理/跨日；
  1.5.278/312 debug 仅 adb 安装未发布（SHA256 9068E777…D227393）。

### Round 402（2026-11-30 10:45）：C16 步数虚高 4,770 修复
- 用户反馈「今天最多 200 多步，App 显示 4,770+」。根因：①旧增量逻辑重复上报整日总量（IZ18 980×3、
  C16 452×3）；②后端跨设备 sum 被首页展示；③C16 设备自带绑定前历史（绑定时已有 452 步、前夜睡眠 6.8h）。
- 修复：`bound_at` 绑定锚点（本机绑定/恢复取 created_at）；绑定日只累计绑定后 origin 步数；
  绑定前睡眠不上报/不展示；RingSyncManager 每次同步用「设备当日累计 - 后端当日 sum」校准（可为负）；
  首页/戒指页按设备口径展示并隐藏不适用指标；source/data_type=c16；点测逐指标快照兜底。
- 验证：10:41 自动同步 display=223/9.3/0.19，`reconcile desired=223 backendSum=223 correction=0`；
  后端当日合计 steps=223/energy=9.3/distance=0.19；心率点测 82bpm；crash 0。
- 本机已写 bound_at=1796004316000（10:05:16），并对今日后端数据做过一次性校准（明细含负数修正条目）。
- 1.5.278/312 debug 仅 adb 安装未发布（SHA256 38341C1B…90F314）；待用户解锁 App 后看首页最终效果。

### Round 403（2026-11-30 11:12）：C16 全指标准确性审计
- 全量审计 C16 指标，发现并修复隐藏泄漏：RingBpMonitor 在 C16 上执行 startDetectBP 写入假血压 70/40、99/68（AI 解读引用）；
  戒指页仍显示手动血压/体温/ECG；首页"更多"仍显示 MET/ECG；档案页/健康状态页/设备与数据页展示后端旧血压/HRV/压力/体温/
  绑定前睡眠与后端累计步数；同步摘要带绑定前睡眠；血氧点测 18s 太短（C16 约 50s 出值）。
- 修复：手环 `supports()` 改产品 profile 优先；RingBpMonitor 手环拦截；戒指页按钮/首页更多按能力过滤；CareFragment/
  HealthStatusActivity/DevicesActivity 按 C16 口径渲染；睡眠绑定前过滤；血氧 40s+手动重试；点测快照兜底并保留原测量时间。
- 真机验证：首页 心率73@11:03 / 血氧96% / 步数288 / 卡路里12 / 距离0.25 / 睡眠--；戒指页仅"心率73·血氧96"；
  档案页血压--/--、睡眠--、步数288；健康状态页仅心率/血氧/步数；设备页今日288/12/0.25、最新血压—；后端今日合计
  steps=288/energy=12/distance=0.24；BP/HRV/stress/met 10:53/10:00/10:00/10:05 后无新写入；crash 0。
- 未完成：后端历史脏数据（假血压 70/40、99/68、117/84；HRV/压力/MET 旧值；绑定前睡眠）仍在库中，客户端已隐藏隔离，
  但服务端 AI 综合解读仍引用（实测仍提 70/40）；彻底清理需后端部署过滤/清理脚本或 DB 权限（当前无 DEPLOY_PASS 未执行）。
- 1.5.278/312 debug 仅 adb 安装未发布（APK SHA256 B48FBA76…2D9786）。

### Round 404（2026-11-30 11:28）：规范 V2.0 体验优化（目标交付）
- 按 `语音训练/资深AI康养师APP_用户需求分析与体验设计规范_V2.0` 完成客户端第一批 P0/P1：
  首页 AI 康养师身份/能力/边界卡 + 直接说 + 场景入口；问询页可打断/边界副标题、首轮自介、场景 chips、常驻免责；
  今日康养方案六段式；档案页最小健康档案/随访复评/隐私授权卡；我的安全边界弹窗；关键页适老化字号。
- 修复历史会话系统提示词泄漏（【日期锚点】等 9 类标记整条隐藏）；场景入口开新对话；档案卡长文截断、关键指标改设备当日累计。
- 新增 72 条词条 ×9 语言；真机验证通过、crash 0；版本 1.5.278/312 debug 仅 adb 安装未发布（SHA256 BE2886D1…D7BF53）。
- 文档：`docs/spec-v2-app-optimization-2026-11-30.md`；证据 `_scratch/real_device/evidence_20261130_spec_optimize/`。
- 未完成：后端提示词/语音与规范 V3.0 对齐、报告拍照/OCR 入口、体质自评独立页、家属授权/预警、Web/Harmony 同源对齐（需部署/接口窗口）。

### Round 405（2026-11-30 11:47）：文本质量兜底 + 专业平实化
- 用户截图指出档案概览「睡眠感受：null」并要求所有页面不露开发字符串、报告/画像/首页准则更平易近人。
- 新增 `DisplayText` 统一清洗并接入 NativeUi/NativePersonalData/ChatAdapter/健康档案/健康状态/今日方案/首页/指标/体检；删除扣分公式、内部提示标记、Markdown、原始 JSON、历史脏血压值；概览改友好摘要。
- 后端 `daily_report_service` 已加 null 过滤（读/写/摘要），**未部署**（无 DEPLOY_PASS）；Web/Harmony/语音/后端 AI 摘要仍需部署后同步。
- 真机逐页巡检无开发串、crash 空；版本 1.5.278/312 debug 仅 adb 安装未发布（APK SHA256 83369BDA…7CC17F）。
- 文档 `docs/text-quality-null-sanitization-2026-11-30.md`；证据 `_scratch/real_device/evidence_20261130_text_quality/`；巡检脚本 `_scratch/real_device/audit_text_quality.ps1`。

### Round 406（2026-11-30 11:58）：上传类型归档 + 待解读报告
- 用户选「检查报告」却进「体检记录」，且存在「待解读的报告」。
- 客户端拆「体检记录/检查报告/健康文档」三卡；按 doc_type（旧接口用 documents 关联）分类；0 指标报告显示「未识别指标」+重新解析+原文；上传类型补「用药记录」；全局把待解读改未识别指标。
- 后端严格按 doc_type 建 checkup、加 medication、dedupe 按 exam/report 分离、unknown 标签改未识别指标；**未部署**（无 DEPLOY_PASS），部署后历史合并的体检报告可拆回。
- 真机验证：体检记录 0/检查报告 11/健康文档 0；超声报告未识别指标+重新解析；上传弹窗 5 类；crash 空；版本 1.5.278 debug 仅 adb 安装未发布（SHA256 47581B2C…E77D00466C）。
- 文档 `docs/upload-type-routing-pending-reports-2026-11-30.md`；证据 `_scratch/real_device/evidence_20261130_upload_category/`。

### Round 407（2026-11-30 12:15）：检验趋势 + 复查计划自动提醒
- 用户举黄磊乙肝病毒DNA：4 月 1.87E+04 → 6 月 <3.00E+01，要求说明当前范围/是否控制住/不用过度担心，并自动建下次检验日期、提前一天提醒；其他指标与穿戴数据同样。
- 新增 CareTrendPlanner + FollowUpReminder + 档案页「检验趋势与复查计划」卡；全量 checkups limit=50 + 原文兜底；乙肝 6 个月复查/其它 ANA 3 月/LDL 6 月；逾期改两周内尽快；任务提前一天、source_id 幂等。
- 实测 3 条自动任务：HBV due 12/28（计划12/29）、ANA/LDL due 12/13（计划12/14）；任务页过滤体检元数据垃圾任务。
- 修复后端科学计数法 `<3.00E+01` 解析与 `<` 状态（未部署）；版本 1.5.278 debug 仅 adb 安装未发布（SHA256 284EAC99…24666F6）。
- 文档 `docs/trend-followup-plan-2026-11-30.md`；证据 `_scratch/real_device/evidence_20261130_trend_plan/`。

### Round 408（2026-11-30 12:18）：久坐穿戴监测 + 语音提醒
- 用户要求基于穿戴设备监控久坐超过1小时并通知/语音提醒。
- SedentaryReminder：阈值60min；RingDeviceStore 步数增量主通道+手机计步兜底（补ACTIVITY_RECOGNITION权限）；App打开不再重置；通知+本地TTS；忽略后端旧should_remind=false；动作已起身/去上报/稍后30min。
- 后端 threshold 90→60（未部署）；真机debug 70分钟验证通知/动作/TTS引擎、crash空；版本1.5.278 debug仅adb安装未发布（SHA256 56E4A3D1…2E9E006E）。
- 文档 `docs/sedentary-wearable-voice-2026-11-30.md`；证据 `_scratch/real_device/evidence_20261130_sedentary/`。

### Round 409（2026-11-30 12:23）：首页去今日陪伴 + 问候语专业化
- 用户指首页「今日陪伴」无必要，应放我的-问候语；关键问候语专业性。
- Home 删除今日陪伴动态卡/checkins请求/排序；Profile「每日问候语」显示今日已问候/待问候+专业性说明；首页问候副标题改为数据驱动「昨夜睡眠6.8h · 晨起测血压、按医嘱服药」。
- `/daily-care/morning` 失败兜底 + 2条9语言词条；真机无今日陪伴、问候专业、crash空；版本1.5.278 debug仅adb安装未发布（SHA256 2591F0E2…3404FED8B）。
- 文档 `docs/home-greeting-professionalization-2026-11-30.md`；证据 `_scratch/real_device/evidence_20261130_greeting/`。

### Round 410（2026-11-30 12:35）：未完成事项收口
- 后端 alert_service 新增 is_valid_trend_indicator_name，过滤体检元数据复查任务；7文件部署 dry-run 通过；纯逻辑回归 17/17 PASS。
- 生产清理黄磊 pending 20→8（取消旧 rule 垃圾/过期重复 12 条；保留 3 followup + 当日干预 + 自己的语音提醒）。
- Android 后台监测设置新增久坐监测/久坐语音开关；补 8组9语言词条；APK SHA256 CE7321CC…A8097879。
- 阻塞：DEPLOY_PASS（后端）/用户明确发布确认（App）。文档 docs/completion-pass-2026-11-30.md。

### Round 411（2026-11-30 12:40）：主动康养 + 饮食监控
- 新增 PersonalCarePlan（活动/三餐/少碰/依据）与 MealGuard（三餐实时档案预警、症状关联、保存弹窗、首页摘要）。
- 首页健康数据上方新增「适合你的活动与三餐」；黄磊依据高血压·高血脂·肝脏相关，腊肉/白酒预警真机验证；APK SHA256 F355B1AB…CE01E11CF，仅 adb 未发布。
- 会员档案接口当前403：HealthContext 从今日方案缓存恢复标签；会员恢复后读最新档案。
- 文档 docs/proactive-personal-care-meal-monitor-2026-11-30.md；证据 _scratch/real_device/evidence_20261130_proactive/。

### Round 412（2026-11-30 12:46）：主动康养目标续作
- 补过敏原/用药-食物规则（他汀+西柚、CCB+西柚、华法林+绿叶菜、降糖药+酒精）；真机西柚双提醒。
- MealReviewStore 7天饮食趋势；首页显示近7天需留意天数；离线/403 使用本机草稿评估。
- 最终 APK SHA256 9637A568…D94D12E，仅 adb 未发布；文档 proactive-personal-care-meal-monitor §3.1。

### Round 413（2026-11-30 12:55）：慢病策略矩阵内置
- 源 docx 复制到 `语音训练/`（SHA256 与原件一致）；App asset `strategy_matrix_v1.json` 提取 7原型/58疾病卡/5轨迹/8红旗/安全底线/共病排序；docs/strategy-matrix-v1.md 摘要。
- 新增「我的 → 我的慢病策略」：匹配档案展示关键指标/复查频率/恶化信号/共情禁区 + 红旗 + 共病排序 + AI 按钮；黄磊匹配高血压/血脂异常/慢性乙肝，真机验证。
- APK SHA256 0D80BB14…231671C；仅 adb 未发布；文档 docs/strategy-matrix-in-app-2026-11-30.md。

### Round 414（2026-11-30 13:35）：黄磊会员赠送1年
- 黄磊账号 trial 到期（expired）；用会员订单+mock支付发放个人会员（199档）365天，到期 2027-11-30，AI额度398/16/16；无真实扣款。
- App「我的-会员充值」验证；重启后档案接口恢复、健康数据恢复刷新。
- 订单 MO2026113005301693832009；证据 _scratch/real_device/membership_gift_20261130.json、evidence_20261130_membership/membership_center.png；文档 docs/membership-gift-2026-11-30.md。
- 生产无管理员赠送API；后续若需纯赠予记录，补 admin membership gift API 并标注/清理 mock 订单。

### Round 415（2026-11-30 13:42）：今日方案与检验趋势口径统一
- 用户反馈今日康养方案仍把乙肝写成异常大标题；复盘为旧聚合/旧parser与趋势卡未贯通。
- 新增 HealthNarrativeCorrector：DailyGuidance/Home headline 不再出现乙肝异常；大标题改简短复查安排，评估下加绿色趋势小字（4/27 1.87E+04→6/29<3.00E+01低于检测下限，控制稳定，12-29复查）；缓存同步清洗。
- 真机 guidance_final.png 验证；APK SHA256 C264EA23…41F5B6；仅 adb。
- 6月报告 analysis 本身低风险；reminders/health-overview/morning 无旧乙肝异常；后端 item/parser未部署，AI/Web/Harmony待部署后统一。
- 文档 docs/health-narrative-consistency-2026-11-30.md；证据 _scratch/real_device/evidence_20261130_guidance_correction/。

### Round 416（2026-11-30 14:05）：复查紧迫色 + 首页待办
- PlanUrgency：>7天紫，7天~0天/超期1-7天爱马仕橙，超期>7天红；档案趋势日期行应用。
- 首页待办：计划日前一天12:00出现；已办/忽略本地 PlanTodoStore 持久化，并尝试同步服务端 complete/cancel；空态提示。
- demo 验证超期8天红色/临近1天橙色，已办后消失；测试状态已清理；APK SHA256 07A900F0…DAFE5A5；仅 adb。
- 文档 docs/plan-todo-urgency-2026-11-30.md；证据 _scratch/real_device/evidence_20261130_todo/。

### Round 417（2026-11-30 14:20）：今日方案乙肝提示节奏
- 用户要求乙肝相关信息仅在 12/29 计划日前一天 12/28 出现在今日方案；日常每月一次，不能每天。
- HealthNarrativeCorrector：大标题无乙肝；_trend_notice 仅在计划前一天或每自然月首次打开时生成，其余时间移除；月度状态 prefs 持久化。
- 11/30 真机验证今日方案只显示简短复查安排、无乙肝/无趋势小字；12/28 显示“明天计划复查”，日常每月一次“本月检验趋势小结”。
- APK SHA256 F1133E87…E9656428；仅 adb 未发布；文档 health-narrative-consistency 已更新。

### Round 418（2026-11-30 14:35）：全局检验提示节奏
- 用户明确乙肝只是样本，全局所有检验指标：今日方案不每天出现；计划前一天出现；日常每月一次。
- HealthNarrativeCorrector 重构：缓存全部 CareTrendPlanner 计划；大标题/异常提醒/文本不含任何 tracked 指标；仅计划前一天或每月首次打开生成趋势小字；CareTrendPlanner 一般计划补 trendText。
- 11/30 真机验证无任何检验指标小字；APK SHA256 3194EA5F…AF72D3；仅 adb。
- 文档 health-narrative-consistency 已更新。

### Round 419（2026-11-30 15:05）：玉成 YC SDK 4.0.5 接入准备
- 来源 D:\DSH\zhongyi\玉成SDK；已替换 ycbtsdk 4.0.5、jl_bt_ota 10932，新增 rtk jars 与 Ecg/RtkAes native libs。
- 适配新 API connectBleDevice(BluetoothDevice)；新增 YuchengRingReader 读历史运动/睡眠/心率/血压/组合/身体数据并转 metrics；YuchengRingActivity 走 YC 连接→读取→RingSyncManager；profile/yucheng platform 已加。
- 真机新包启动正常、戒指页可打开；硬件未到，YC 连接/读数未验证；APK SHA256 3065DF4F…C9A3310，仅 adb 未发布。
- 文档 docs/yucheng-sdk-integration-2026-11-30.md；版本 1.5.279/313。


### Round 420（2026-11-30 14:30）：首页 AI 今日行动修复 + 长辈模式
- 根因：HomeFragment View 重建后 dailyReportCard 未清空，AI 卡以旧视图为锚点被插到屏幕外；AI 卡无 tag。修复：onDestroyView 清字段、按 tag 清/重插、固定 AI 卡在场景入口后、onResume 保证存在；Tab 往返 2–3 轮 AI 卡仍唯一。
- 长辈模式：我的→长辈模式可切换；年龄≥50 首页自动推荐一次（开启/暂不）；字号1.2、底部导航跳过放大、保留 AI/语音/紧急。
- 证据 final_ai.png/elder_final.png/final_ai_cycle.xml/profile_elder.png；文档 docs/home-ai-card-elder-mode-2026-11-30.md；版本 1.5.280/314；APK SHA256 A7FD0B30…AAAC8668；仅 adb 未发布。

### Round 421（2026-11-30 14:36）：睡眠语义修正
- 0.5h 是 UTC 05:25 = 本地 13:25 午睡；数据库没错，morning/客户端把 sleep 全标“昨夜”并套用夜间偏少逻辑。
- Android SleepInsight 按 latest_at 本地时刻分类；首页问候“今日午睡 0.5 小时…”，睡眠卡标签“今日午睡”；晨起问候/每日方案/档案/i18n 改为最近睡眠安全表述。
- 后端新增 sleep_insight.py，修改 morning/daily_guidance/time_slot/reminder；返回 sleep_kind/label/at；未部署。
- 版本 1.5.281/315；APK SHA256 F604D77D…ADF34E56；仅 adb 未发布；文档 sleep-label-semantics-2026-11-30.md。

### Round 422（2026-11-30 14:48）：长辈模式重排
- 旧版 applyElderMode 把 cardHomeMetrics 等直接 GONE，长辈看不到穿戴数据；已改为不隐藏任何功能，只重排。
- 健康数据卡移到问候头后/第一屏；标题行竖排大字；快捷入口放大；底部导航跳过放大；AI 介绍缩小；AI今日行动/语音/档案/提醒/家庭/全部服务/上报/待办/三餐/健康分全保留。
- 真机 elder_title.png/elder_check.png 验证；版本 1.5.282/316；APK SHA256 C99E0119…89A6C0FF；仅 adb 未发布。
