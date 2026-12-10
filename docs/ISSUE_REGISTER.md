# 灵动康养云 · 问题登记册

> 单一事实来源：`docs/ISSUE_REGISTER.json`。任何会话修复问题前先查这里；修复后更新 JSON/MD，并运行 `_scratch/release_gate_known_issues.py`。`publish_next.py --execute` 已内置该门禁，不通过拒绝发布。

更新时间：2026-12-06 03:20

| ID | 问题 | 级别 | 状态 | 关键修复 |
|---|---|---|---|---|
| SLEEP-001 | 0.4h 午睡被写成“昨夜仅睡 0.4h” | P0 | fixed | 通知/语音/档案统一 `sleep_insight.summarize`；只有 night_hours 才叫昨夜 |
| SLEEP-002 | 睡眠 44 小时 | P0 | fixed | 不再 sum 多段；单段 0.05–24h 硬校验 |
| CHAT-001 | 对话出现 `[[p=400]]` | P0 | fixed | 后端+三端统一剥离；历史 8 条已清 |
| CHAT-002 | 健康/知识问询不落库 | P0 | fixed | 排除表只留天气/时间/操作/记录/澄清 |
| CHAT-003 | 每日档案漏最新问询 | P1 | fixed | limit 2000，问题+回答摘要，保留最后 6 轮 |
| CHAT-004 | 回答不专业/把今天写成明天 | P1 | fixed | 文字提示词强制引用 2 条今日数据+当前北京时间 |
| DATA-001 | 早餐已记录但语音说没有 | P1 | fixed | 补读 CareRecord，按时间推断餐次 |
| DATA-002 | 原始血压 70/43 被当有效值 | P1 | fixed | 入库/语音/档案过滤异常低值；校准口径另记 |
| DATA-003 | 首页 1684 vs 详情 1891 | P1 | fixed | 首页 limit=500，详情按 metric_type |
| WAKE-001 | 小安无法唤醒 | P0 | monitoring | 唤醒服务曾被关闭，已恢复；待真人复测 |
| CHAT-005 | ESP 已落库但 APP 问询页仍不显示/不续聊 | P0 | fixed | Android 1.5.454 进入问询页先拉 `/conversations/me`，选最新有消息的会话；旧本地 ID 不再优先 |
| CHAT-006 | 舌象纯数据查询进入问询对话框 | P1 | fixed | 排除 `local_tongue`；已有 2 条舌象 Q/A 已软删除 |
| CHAT-007 | TTS 回音被当成用户提问并自问自答 | P0 | fixed | xiaozhi_mcp 每账号保留最近 6 条助手答复，包含/相似度≥0.82 丢弃 |
| CHAT-008 | 简短/详细选择后流式请求失败，重试丢失上一轮上下文 | P0 | fixed | `dialog_choice` 新增 peek/clear；text-stream/companion 成功后才清 pending；生产 07:09 部署，详细请求 `query_type=voice_direct` 并保留原问题 |
| CHAT-009 | 智能分析失败时本地兜底堆砌指标，答非所问且含异常步数 | P0 | fixed | 症状 query 改安全分诊；过滤 steps<100、sleep 异常值；根因是 `provider=deepseek` 配聚合网关导致 401，已按 base_url 纠正为 OpenAI 兼容；生产容器实测通过 |
| ESP-001 | 脚踝肿大/受伤问题 0ms 返回、不查 KB 不落库 | P0 | fixed | 补脚踝/肿/受伤/关节/皮肤/痒等关键词；健康类进入公共 KB→个人档案→大模型→落库 |
| REM-002 | 所有提醒到点只通知不语音播报 | P0 | fixed | 新增 ReminderVoiceService：XXX主人，到点了，该…了。系统 TTS 连续 2 次；真机未连接，运行时未验证 |
| DATA-005 | ESP 官方 agent 未调用 MCP，历史饮食仍答查不到 | P0 | monitoring | 后端 MCP 已验证能返回 11/29；增强工具描述；设备需重启重连重拉工具；仍不调用则切自有网关/强制提示词 |
| DATA-004 | ESP 问“11月29日我吃了什么”回复没有数据 | P0 | fixed | 增加显式年月日解析；按目标日读 daily_reports+CareRecord；实测 11/29 早餐绿豆粥、晚餐臊子面凉面 |
| REM-001 | ESP 语音创建“明天8点叫我起床”提醒后 APP 今日提醒找不到 | P0 | fixed | MCP 增加 create_reminder；补建 2026-12-06 08:00 起床任务；APP tasks API 可见 |
| ESP-002 | 健康分析未先查公共知识库 | P1 | fixed | 先公共 KB，再 preanswer 个人档案；提示词明确先公共原则再个人记录 |
| LOC-001 | 老人外出定位已开启但没有移动记录 | P0 | fixed | 新增 `ElderLocationSync`：回前台按服务端设置自愈；`setAndAllowWhileIdle` 替代 `setInexactRepeating` |
| LOC-002 | 定位记录不进每日记录明细 | P0 | fixed | `location_insight.format_location_lines` + `build_daily_archive` 增加 `location` 段；Android 明细加「外出定位」 |
| LOC-003 | 老人离家后家人收不到通知 | P0 | fixed | 只在离家/回家状态迁移写 `FamilyAlert`；客户端首轮 poll 只吞 30 分钟前旧预警 |
| LOC-004 | 定位一天只有一条记录（recorded_at 时区错位） | P0 | fixed | `_parse_recorded_at` 转 UTC 裸时间；`utc_day_bounds` 按本地日取数；修正 1 条历史记录 |
| REM-003 | 问“还有多久到提醒”回答没有提醒记录 | P0 | fixed | 新增 `reminder_query`：先查再建；MCP 工具描述补提醒；preanswer 接同一链路 |
| REM-004 | 早上 8 点自定义提醒没排上 | P0 | fixed | `list_today_custom` 改用 `now_local()`；`matches_local_day` 按本地日过滤 |
| LOC-005 | 外出记录地址只显示道路名，像停在家里 | P0 | fixed | 后端 Photon 反查 POI（万民汇MO CITY/红星美凯龙），上报入库 + 旧记录展示补全 |
| TONGUE-001 | 舌象检查的照片没显示 | P1 | fixed | 两层根因：后端只存 local + nginx 图片正则劫持 `/api/v1/media/*.jpg`（404）。已落盘 + 返回 media URL + `location ^~ /api/v1/media/`；真机缩略图已显示 |
| LOC-006 | 外出记录出现 10976438 米距离 | P0 | fixed | 加州 mock 坐标被上报；后端拦截精度>3km/离家>300km/速度>200km/h，客户端跳过 mock 位置；脏数据已删 |

| ESP-003 | 唤醒后无声音并自动待命（近 10 次） | P0 | monitoring | 先抓 wake→tts_first_byte→tts_done；首包超时/异常必须有兜底，不得静默回待命 |

| ESP-004 | 重启后不自动联网，必须进设置-网络点一下 | P0 | monitoring | 默认网络类型改为 WiFi；开机自动扫描/连接并记录 Got IP |
| ESP-005 | 重启后唤醒进出厂聊天页而非康主界面 | P0 | monitoring | 移除 SetupUI 2 秒 HomeScreen 定时器；重启只保留 CareRing |

| ESP-006 | 删 HomeScreen 后主页 WiFi/电量/网络入口消失 | P0 | monitoring | CareRing 补 WiFi/电量图标；Settings 新增网络配置 Tab；网络返回 CareRing |

| ESP-007 | 很难唤醒；唤醒后无响应回聆听、没声音 | P0 | monitoring | 删除开机自动 listening，WakeNet 保持启用；由 VAD/gate ASR 唤醒 |

## 复现与防回归

### SLEEP-001（本次反复出现）

错误链路：

```text
sleep.latest_at = 今天午睡醒来时间
describe(types) → 只看最新一条，可能被当成昨夜
reminder_controller → “昨夜仅睡 0.4 小时”
```

正确链路：

```text
sleep_insight.summarize(types/rows)
→ night_hours = None（只有午睡）
→ nap_hours = 0.4
→ low_sleep = False
→ 文案只能写“今日午睡 0.4 小时”，不得写“昨夜”
```

门禁用例：

- `summarize` 对 0.4h 午睡必须 `night_hours is None`、`nap_hours == 0.4`
- `reminder_controller.py` 必须使用 `sleep_summarize` 和 `night_h`，不得用 `sleep_describe` 生成睡眠不足文案
- `voice_controller.py` 不得再出现 sleep 的 `total = sum(...)`
- `records_service.py` 不得再 `sum(sleep)/60`

### CHAT-001

所有端显示/落库前必须剥离：

```text
[[p=400]]
[p=400]
```

### CHAT-002

排除表不得重新加入：

```text
health_daily, health_med, health_archive, health_tasks,
data_local, local_data, voice_query
```

### LOC-001/002/003（老人外出定位）

链路必须保持：

```text
服务端 family_location_settings.enabled
→ Android ElderLocationSync（回前台）→ ElderLocationService 采样（setAndAllowWhileIdle）
→ POST /locations/members/{id}/records
→ member_location_records
→ 每日档案 sections["location"]（Android「查看明细 → 外出定位」）
→ 离家/回家状态迁移 → family_alerts → FamilyAlertNotifier 本地通知
```

禁止：

- 只在设置页保存那一刻启动采样（创建者给老人设置时，老人手机永远不开始）；
- `setInexactRepeating`（Doze 下推迟到几乎不触发）；
- 每 30 分钟写一条“正在移动”提醒；
- 客户端首轮 poll 把所有预警都记为已读。

## 发布前固定动作

```powershell
python _scratch\release_gate_known_issues.py
python _scratch\release_gate_update_prompt.py
python _scratch\release_gate_voice.py
python _scratch\publish_next.py --harmony-version <ver> --harmony-code <code> --execute
```

`publish_next.py --execute` 会先跑问题登记册门禁；失败直接中止。

## 本轮验证记录

- 睡眠 API：`昨晚整夜睡眠 7小时6分钟`（不再 44h）
- 早餐 API：返回两个馒头、一个鸡蛋、一碗粥
- 血压 API：返回最近一次有效血压 117/85，跳过 70/43
- 文字问询：会话 `7ebc4f59…` 用户/助手两条落库，`marker_present=false`
- 每日档案：`【康养问询】5 轮：…｜答：…`，含最新问答
- 真机步数：首页/详情均 1,891
- 线上：Android 1.5.453 / HarmonyOS 1.2.49
| DAILY-001 | 每日记录「今日上报」缺少上报时间 | P1 | fixed | 汇总补「上报时间 YYYY-MM-DD HH:MM:SS」；逐条记录秒级；外出定位移出每日记录 |
| PARITY-001 | 三端穿戴指标详情/会话口径不一致 | P0 | in_progress | iOS 统一 summary 字段/start_at/血压/睡眠/会话持久化；Harmony 修睡眠 start_at、分钟单位、三天多段、整夜/午睡分区、会话持久化；证据见 `docs/three-client-parity-2026-12-08.md`；iOS 未编译、真机待验 |
| NOTIFY-001 | 通知点击未打开对应内容界面 | P0 | in_progress | Android 新增 NotificationRouter + MainActivity target 兜底；Harmony 家庭预警按 alert_type 映射页面；iOS AlertsView 卡片改 NavigationLink；证据见 `docs/notification-routing-2026-12-09.md`；真机点按待设备 |
| UX-001 | 首页/档案/我的信息架构混乱，SOS 与报告入口深或断链 | P0 | resolved | 三端 IA 审计 + 蓝图收口：iOS/Harmony 我的 5 组、Android 我的 4 张独立卡；三端首页 SOS/家人设备入口、iOS 睡眠摘要、Harmony 4 宫格；档案命名/点击/空错态；iOS 报告详情/上传、SOS 确认+120；Harmony 死 chip 修复。证据见 `docs/mobile-ia-blueprint-2026-12-09.md`；iOS 未编译、真机未验证 |
| LOC-007 | 老人离开家没有主动提醒（当天首条记录已在外面时） | P0 | in_progress | 轨迹离家100m才采集；原逻辑只比上一条距离，首条在外不提醒；已加当天首次兜底+日去重并补发 07:41 通知 id=2097006356；用户 22:07 第二次离家仍无提醒：当天已有提醒被去重，且旧 APK 从不上报回家状态；新方案 Android 上报 `home_state` 心跳、后端过滤轨迹并建立在家基线；APK `3DA92F68…E015` 已构建，USB 掉线**未安装**，待装后验证 |
| CHAT-011 | 体检/化验报告未按日期排序且 AI 未引用最新西医指标 | P0 | fixed | API/档案/列表统一 nulls last + 日期降序；Android 二次排序；live context 取最近 8 份报告、注入最多 40 项结构化指标（含正常血常规/肝肾/血脂/尿/肿瘤）；真实账号 API 实测 2026-06-29 优先、无日期最后；完整证据 docs/checkup-sort-ai-2026-12-10.md |
| CHAT-012 | 策略矩阵/康养分析请求被“停药/根治”安全话术截短 | P0 | fixed | 识别“策略矩阵/只做康养解释/不给处方/不给停药建议”，急症/自伤仍先判，其余跳过通用停药/根治话术；生产 QA 同提示词详细回答 466 字，含矩阵与检查引用；真实账户未重发 |
| PROFILE-001 | 点击「我的」闪退：ScrollView 只能有一个直接子 View | P0 | fixed | `regroupHealthRows` 把新卡片加到 NestedScrollView 根节点；改为 menuCard/otherCard 的父级 LinearLayout contentRoot；真机 R5CY92FPJMR 启动 tab=3 正常、crash buffer 为空；APK `E8C2A947…E3F1` |
| CHAT-010 | 同一会话重复询问简短/详细且丢失上文 | P0 | in_progress | `dialog_choice` 按 conversation 持久化（Redis 24h）；`recent_dialog_context` 注入最近 6 条；text-stream/Web/ESP 传 conversation_id；QA 同会话 641→773 字、Web 527→597、ESP 453→520 均承接上文；黄磊会话第一次回填未真正写入 Redis，已直接 SET 并验证；用户 11:24 复测仍询问，待按新 `text-stream cid` 日志复核真实 conversation_id |
| AI-001 | 分析/康养问询未全局强制知识库+个人档案/化验 | P0 | fixed | `analysis_scope` 全局判定；preanswer 分析问询不短答；`_live_daily_context` 增加公共/个人知识库、体检摘要与结构化异常项；Web `/chat/generate` 分析问询改直连；生产 text-stream 507 字、Web 引用个人 HBV-DNA/类风湿因子/CRP/总胆固醇；ESP/Qwen/iOS 未逐端实测 |
| SLEEP-003 | 华为手表与 IZ18 深睡/浅睡/REM 分期差异，HC 分期未导入 | P1 | in_progress | 新增 SleepStageStore；HealthConnectActivity 汇总 stages；睡眠详情优先 HC 分期并标注来源；戒指页补 REM；APK `0B621D17…14A9`；华为是否写入 HC stages 待真机 |
| WEAR-001 | 穿戴设备断连后自动同步被数据新鲜度跳过，需手动进设备页才连接 | P0 | in_progress | Android 仅 connected&&fresh 跳过，断连 5 分钟主动重连；退避到期后不再被 5 分钟间隔二次挡住；K6/YC 分支同步修正；Harmony 5 分钟周期；iOS 前台 5 分钟重连（未上传/未后台）；真机蓝牙关闭/恢复：10:11 读失败退避，10:14 新 APK 重连读取 6 项成功；APK `CA8125FB…7531`、HAP `1D45EF78…AFEA`；未证明严格 5 分钟内恢复，iOS 未编译 |
| I18N-001 | Android 387/389 条硬编码中文与 iOS 搜索条目未翻译 | P2 | in_progress | Android 389 条×9 语言已补齐，覆盖率 1534/1534、missing 0；32 条布局 XML 也已资源化，layout 0；iOS 28 条目标题/副标题+5 分类×10 语言已接入 ProfileSearchL10n；APK `285B906C…D4D6`；iOS 未编译 |
| NOTIFY-001 | 通知正文显示后端 JSON，点击不落到对应页面 | P0 | in_progress | tips 对象数组不再 `optString` 直拼；新增 NotificationText 清洗；血压等映射指标详情，饮食/用药映射今日方案；Android 内容通知统一 setContentIntent；Harmony 同步清洗+healthStatus/dailyCare 路由；真机 R5CY92FPJMR 实际通知「今日康养提醒 / · 07:30 晨起血压与用药提醒；· 08:00 早餐提醒」无 JSON；`dumpsys activity intents` 证实 requestCode=7311 → `MetricDetailActivity`；未做手指点击截图，iOS 未编译 |

### ESP-003（唤醒后无声音，已反复约 10 次）

必查链路：`wake` → `stt final` → `tts sentence_start` → **首个二进制音频帧** → `tts stop` → 保持 listen。

下次禁止：只看到唤醒灯/提示音就当作通过；未抓 COM4 日志就重试；TTS 失败后让设备直接回待命。

发布前预检：`python _scratch/care_segments/esp_voice_preflight.py`（TTS 200 且音频字节 > 阈值）通过后，再由真人说“小安，我今天身体怎么样”。
