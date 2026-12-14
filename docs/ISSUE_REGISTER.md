# 灵动康养云 · 问题登记册

> 单一事实来源：`docs/ISSUE_REGISTER.json`。任何会话修复问题前先查这里；修复后更新 JSON/MD，并运行 `_scratch/release_gate_known_issues.py`。`publish_next.py --execute` 已内置该门禁，不通过拒绝发布。

更新时间：2026-12-12 06:45

| ID | 问题 | 级别 | 状态 | 关键修复 |
|---|---|---|---|---|
| SLEEP-001 | 0.4 小时午睡被写成“昨夜仅睡 0.4 小时” | P0 | fixed | 统一 sleep_insight.summarize()：只有 night_hours 才叫昨夜；reminder_controller 只有 night_hours<6 才生成睡眠不足文案，nap 只写今日午睡。 |
| SLEEP-002 | 睡眠 44 小时（多段记录直接相加） | P0 | fixed | 改用 sleep_insight.summarize() 取单段整夜；backend device_service 单段硬校验 0.05–24h；分钟单位换算。 |
| CHAT-001 | 对话出现 [[p=400]] TTS 停顿标记 | P0 | fixed | 后端 _display_text/record_turn、Android DisplayText、Harmony cleanChatText、iOS displayText 统一剥离；历史 messages 清理 8 条。 |
| CHAT-002 | 健康/知识库问询有回答但未进入对话框历史 | P0 | fixed | 只排除天气/日期/操作提醒/记录确认/澄清；健康与知识类全部 record_turn。 |
| CHAT-003 | 每日健康档案漏掉最新问询/没有回答摘要 | P1 | fixed | limit 2000；问题+回答摘要；保留当天最后 6 轮。 |
| CHAT-004 | 症状分析不专业、把今天活动写成明天 | P1 | fixed | 文字提示词强制结构、引用 2 条今日数据、当前北京时间；今天已发生时间不得写成明天。 |
| DATA-001 | 早餐已记录但语音查询说没有 | P1 | fixed | 补读当天 diet/meal 记录，按时间/文本推断餐次。 |
| DATA-002 | 原始异常血压 70/43 被语音当有效值 | P1 | fixed | 后端拒绝收缩压<80/舒张压<50/高<=低；语音扫描最近有效血压；每日档案过滤异常值。 |
| DATA-003 | 首页步数 1684 与详情 1891 不一致 | P1 | fixed | 首页 limit=500；详情增加 metric_type 过滤。 |
| WAKE-001 | 黄磊账号小安无法唤醒 | P0 | monitoring | 通过定义唤醒词→重新锁定唤醒恢复 enabled=true/user_stopped=false；待真人复测。 |
| CHAT-005 | ESP 已落库但 APP 问询页仍不显示/不续聊 | P0 | fixed | Android 1.5.454 进入问询页先拉 /conversations/me，按 updated_at 选最新且有消息的会话；onResume 也节流刷新。 |
| CHAT-006 | 舌象纯数据查询进入问询对话框 | P1 | fixed | 保存白名单排除 local_tongue/天气/时间/数据/提醒；已有舌象 Q/A 软删除。 |
| CHAT-007 | TTS 回音被当成用户提问并自问自答 | P0 | fixed | xiaozhi_mcp 每个账号保留最近 6 条助手答复，归一化后包含/相似度≥0.82 直接丢弃。 |
| ESP-091 | I2C 总线竞争导致音频 codec 失联：TTS 有字幕但完全没声音（不报错、概率性） | P0 | fixed | 真机极隐蔽：TTS 文本正常、字幕正常、界面「回答中」，但**扬声器完全静音**，不崩溃不报错。日志 `E i2c.master: clear bus failed` + `W Application: speaking but no audio output for 10s`。根因：CX25601N/BQ27220/GT911 共用 I2C1，`i2c_device.cc`（公共读写通路）**没取全局锁** → 并发拉死总线 → codec 失联 → PCM 出不去。修复：三个底层方法全加 `metalio_i2c_lock`（50ms 超时）、去掉 `ESP_ERROR_CHECK`。**固化为铁律**：`_scratch/verify_esp_i2c_lock.py` 门禁（7 项），已挂进 release_gate，烧录前见 `I2C_LOCK_GATE PASS` 才继续。真机 600 秒 0 次报错、0 次无声。 |
| ESP-001 | 脚踝肿大/受伤问题 0ms 返回、不查知识库也不落库 | P0 | fixed | 补齐关键词；健康问题进入公共 KB→个人档案→大模型→落库。 |
| ESP-002 | 健康分析先个人知识库/大模型，未先公共知识库 | P1 | fixed | 健康问题先检索公共 KB，再 preanswer 个人档案；提示词要求先公共原则再个人记录。 |
| REM-001 | ESP 语音创建“明天8点叫我起床”提醒后 APP 今日提醒找不到 | P0 | fixed | MCP 增加提醒识别与 create_reminder_event 落库；补建 2026-12-06 08:00 起床提醒；APP 任务列表按 /records/members/{id}/tasks 读取。 |
| DATA-004 | ESP 问“11月29日我吃了什么”回复没有数据 | P0 | fixed | 增加 年月日/月日号/斜杠日期解析；按解析目标日读 daily_reports 与 CareRecord；今天/昨天/前天保持相对日期。 |
| REM-002 | 所有提醒到点只通知不语音播报 | P0 | fixed | 新增 ReminderVoiceService；到点统一生成“XXX主人，到点了，该…了。”，系统中文 TTS 连续播 2 次；所有来源共用 ReminderAlarmReceiver。 |
| LOC-001 | 老人外出定位已开启但没有任何移动记录 | P0 | fixed | 新增 ElderLocationSync：登录/回前台按服务端 setting 自愈，enabled 且成员一致才启动采样；ElderLocationService.schedule 改 setAndAllowWhileIdle 一次性闹钟逐次续排。 |
| LOC-002 | 外出移动记录没有进每日记录明细 | P0 | superseded | 已被 DAILY-001 取代：用户后来要求“外出定位移出每日记录”，daily_report_service.build_daily_archive 不再生成 sections["location"]，location_insight.format_location_lines 目前无调用点（孤儿函数）。外出定位改为独立入口（我的 → 外出定位 → 外出记录），不再进每日明细。 |
| LOC-003 | 老人离家后家庭成员收不到通知 | P0 | superseded | 已被 LOC-010 取代：离家提醒不再是“仅家内外状态迁移”，改为周期制——离家 100m 首次提醒、移动中按设置间隔、50m 内停留 10 分钟一次、到家一次后停止（location_controller.py:439-466 的 location_cycle_alert）。旧的状态迁移实现 location_alert / _has_leave_alert_today 已成死代码。 |
| LOC-004 | 外出定位一天只有一条记录：recorded_at 抹掉时区导致节流失效 | P0 | fixed | _parse_recorded_at() 把带时区时间转 UTC 裸时间再存；location_insight.utc_day_bounds() 按本地日换算查询窗口；展示时 _hhmm 把 UTC 换回 Asia/Shanghai；修正 1 条历史错位记录。 |
| REM-003 | 问“还有多久到提醒”回答没有提醒记录 | P0 | fixed | 新增 service/reminder_query.py（查询判定、倒计时、今日列表、已到点），xiaozhi_mcp 先查提醒再建提醒、工具描述补“已设置的提醒/闹钟”，chat_preanswer 接同一条链路。 |
| DATA-005 | ESP 官方 agent 未调用 MCP，导致历史饮食仍答查不到 | P0 | monitoring | 已增强 MCP 工具描述，明确任意历史日期饮食/个人数据必须调用 kangyang_qa；需设备重启/重连让官方 agent 重新拉取工具列表。若仍不调用，下一步把设备 OTA/WS 切到自有网关或在官方 agent 提示词强制调用。 |
| REM-004 | 早上 8 点自定义提醒没排上（“今天”按 UTC 算） | P0 | fixed | 改用 now_local()（Asia/Shanghai）+ 抽出 reminder_query.matches_local_day 按本地日判断日/周/月频率。 |
| LOC-005 | 外出记录的地址只显示道路名，看起来像“家”的位置 | P0 | fixed | 新增后端 location_reverse（OSM Photon）反查 POI：万民汇MO CITY / 红星美凯龙 / 木河迳工业区；上报前优先取后端地点名并入库，旧记录在记录页逐条补全；后端不可用时回退系统 Geocoder。 |
| TONGUE-001 | 舌象检查的照片没显示出来 | P1 | fixed | ① 照片落盘 /app/uploads/tongue/...，history 返回 /api/v1/media/...，Android 用带登录态的 MediaImageLoader 显示缩略图/大图；② nginx 增加 `location ^~ /api/v1/media/` 显式转发后端（^~ 优先于图片正则）。 |
| LOC-006 | 外出记录出现 10976438 米的离家距离 | P0 | fixed | ① 后端写入前拦截：精度>3km、离家>300km、与上一条平均速度>200km/h（teleport）→ 返回 skipped 且不落库；读取接口再过滤 >300km 脏数据；② Android 端跳过 mock 位置/精度>3km/离家>300km/速度>200km/h；③ 清理历史脏记录 2 条。 |
| DAILY-001 | 每日记录「今日上报」缺少真实上报时间（回归） | P1 | fixed | 「今日上报」加（上报时间 YYYY-MM-DD HH:MM:SS）；逐条记录补齐秒级时间（record_time 或 created_at 本地转换）；按用户要求把外出定位从每日记录移除（只在外出定位页查询）。 |
| FIRST-002 | 首检结论过于简单，缺少专业推理与康养方案 | P1 | fixed | 新增 service/tcm_care_advice.py：证型知识表（脾虚湿困/湿热/气阴不足/肝郁脾虚/阳虚/血瘀/平和）+ 推理链；首检输出改为“一、今天的情况 / 二、康养思路 / 三、今天的调养重点 / 四、复测与边界”，含饮食/茶饮/起居/运动/穴位与高血压控盐，保留模型提示与依据声明。 |
| HOME-REFRESH-001 | 穿戴设备已更新（08:48），首页仍显示 00:30 旧快照；指标详情页是最新 | P0 | fixed | 门禁改为 !force && dbSnapshot != null && now-lastFetch < FRONTEND_SYNC_MS；force 时直接拉 /wearables/summary?refresh=true 并重绘。 |
| BP-UNIFY-001 | 血压各页面口径不一致：首页用本机旧快照、设备页/健康状态/档案未走校准 | P1 | fixed | 首页不再覆盖后端档案最新血压；新增 BpDisplay 统一“档案最新 + 个人校准”；设备页、健康状态、档案中心、设备与数据、康养页全部接入 BpDisplay.calibrated。 |
| NAP-001 | 上午 11 点问今天中午午睡，回答“还没有记录到午睡” | P1 | fixed | now.hour<12 直接回答“现在才上午（HH:MM），还没到午睡时间，中午以后再看”，不再查昨天。 |
| MEAL-002 | 早餐查询今天没记录时直说没有；历史记录回退又选中“推荐/记录”等非食物文本 | P2 | fixed | 今天餐次缺失回退最近14天同类餐；过滤含推荐/帮我/记录/之前/什么等元数据的记录；回答改为“今天早餐还没记录；最近一次早餐是…”。 |
| CHOICE-001 | ESP 分析睡眠选“详细”说没查到，选“简短”却正常 | P0 | fixed | 先执行 selected = detect_choice(text)，再判断 pending；详细/简短均走 _answer_dialog_choice → dialog_voice_bridge。 |
| CHOICE-002 | ESP 说“帮忙分析睡眠”时直接答“7小时30分钟，还不错”，没进入对话框/没问简短详细 | P0 | fixed | _rt_on_user_text 命中分析类或待选择词时，取消 Qwen 输出、关闭实时桥，改走网关 answer() 对话链路（会问简短/详细并走对话框）。 |
| PARITY-001 | 三端穿戴指标详情/会话口径不一致（iOS summary 字段/时间、Harmony 睡眠 start_at/单位） | P0 | in_progress | iOS 统一 WearableFields、start_at 升序、metric_type、血压分级、睡眠整夜优先、会话持久化/删除；Harmony sleepStartIso(睡眠日期+wakeTime)、统一分钟、三天多段睡眠、首页整夜/午睡分区、会话持久化；Android 基线保持不变。 |
| NOTIFY-001 | 通知点击后未打开对应内容界面（回首页/空页） | P0 | in_progress | 新增 NotificationText 统一清洗；tips 按 JSONObject 解析并映射 metric:blood_pressure 等目标；久坐通知改 DailyGuidanceActivity；Harmony Notify 清洗+按 kind 路由 healthStatus/dailyCare；Android 内容通知统一 setContentIntent；iOS 新增 AppDele… |
| UX-001 | 首页/档案/我的信息架构混乱，SOS 与报告入口深或断链 | P0 | resolved | 三端 IA 审计 + 蓝图收口：iOS/Harmony 我的 5 组、Android 我的 4 张独立卡 + 账号主卡；三端首页 SOS/家人设备入口、iOS 睡眠摘要、Harmony 4 宫格；档案命名/点击/空错态；iOS 报告详情/上传、SOS 确认+120；Harmony 死 chip 修复；三端我的搜索。 |
| CHAT-008 | 简短/详细选择后流式请求失败，重试丢失上一轮上下文 | P0 | fixed | dialog_choice 新增 peek_pending/clear_pending；text-stream 与 companion 改为先 peek，成功产出后再 clear；失败保留上一轮问题供“详细/简短”重试；pending 过期时明确提示重新描述，不再重复追问。 |
| CHAT-009 | 智能分析失败时本地兜底堆砌指标，答非所问且含异常步数 | P0 | fixed | 症状/现象类 query 不再走指标模板，改为明确“分析服务未接上”+安全分诊追问+就医边界；过滤 steps<100、sleep<=0/>24 等异常值；模型 key/base 半配置时回退服务端 env；Android 重试延迟 1.2s。 |
| AI-001 | 分析/康养问询未全局强制知识库+个人档案/化验 | P0 | fixed | 新增 analysis_scope 全局判定；preanswer 对分析问询返回空走模型；_live_daily_context 增加公共/个人知识库、体检摘要、结构化异常项、档案/日常/舌象/穿戴；MASTER_ANSWER_SUFFIX 强制依据+建议+边界；各入口复用判定。 |
| SLEEP-003 | 华为手表与 IZ18 深睡/浅睡/REM 分期差异，HC 分期未导入 | P1 | in_progress | 新增 SleepStageStore；HealthConnectActivity 汇总 stages；MetricDetailActivity 优先 HC 分期并标注来源；YuchengRingActivity 补 REM；增加跨设备差异说明。 |
| WEAR-001 | 穿戴设备断连后自动同步被数据新鲜度跳过，需手动进设备页才连接 | P0 | in_progress | Android 仅 connected&&fresh 时跳过；断连每 5 分钟主动重连，且退避到期后不再被 5 分钟最小间隔二次挡住；K6/YC 分支同步修正；Harmony 5 分钟周期+MAC 重连；iOS 前台 5 分钟重连（未上传/未后台）。 |
| ESP-003 | ESP 唤醒后有唤醒提示但无声音，随后自动回到待命（近 10 次） | P0 | monitoring | 待实施：网关/设备增加 WSS 应用层保活（20–30s）并记录 tts_request/tts_first_byte/tts_done/tts_error；TTS 首包超时或异常时下发短兜底句并保持 listen，不得直接 idle；设备收到 tts stop 后保持 listening；发布前跑 esp_voice_preflight 再真人测试。 |
| I18N-001 | Android 387/389 条硬编码中文与 iOS 搜索条目未翻译 | P2 | in_progress | Android 389 条×9 语言补齐；32 条布局 XML 全部资源化并补 11 个 values 目录；iOS 新增 ProfileSearchL10n（28 条目标题/副标题+5 分类×10 语言）并接入 ProfileSearchView，最近使用改存 id。 |
| ESP-004 | ESP 重启后不自动联网，必须进设置-网络点一下才连上 | P0 | fixed | Metalio 板 DualNetworkBoard 默认网络类型改为 0（WiFi）；已重建并只写 app 分区 0x200000（esptool，32MB，hash verified）。冷启动串口出现 Found AP + Got IP，未触屏即自动联网。 |
| ESP-005 | ESP 重启后唤醒进入出厂聊天页（非全屏、待唤醒），不是康主界面 | P0 | monitoring | 移除 LVAdapterDisplay::SetupUI 里 2 秒后加载出厂 HomeScreen 的定时器；开机只保留 BootScreen，随后由 Application 加载 CareRingScreen。已重建并写 app 分区；启动日志已看到 CareRing 创建/加载，未见出厂 HomeScreen。 |
| ESP-006 | 移除出厂 HomeScreen 后，主页 WiFi/电量图标和设置-网络入口消失 | P0 | monitoring | CareRing 头部补回 Font Awesome WiFi/电量图标；WiFi 图标可点进入 NetworkScreen；SettingsScreen 新增「网络配置」Tab（打开 NetworkScreen）；NetworkScreen 返回改为 CareRing。 |
| ESP-007 | ESP 很难唤醒；唤醒后无响应、回聆听且没声音 | P0 | monitoring | 设备本地 WakeNet 命中后发送 listen/detect；网关旧逻辑只 cancel，不设 awake，导致设备已唤醒但服务端继续只聆听、无 TTS。网关新增：detect 文本含小安/钛灵时设置 awake_until=60s，并立即 speak_short('我在')；设备侧保留康环点击 StartListening 兜底，并禁止开机/空闲自动进入 listening。 |
| CHAT-010 | 同一会话重复询问简短/详细且丢失上文 | P0 | fixed | 后端已落地：dialog_choice 提供 peek/clear/set_reply_mode/get_reply_mode/touch_reply_mode（Redis 24h + 进程兜底），text-stream 与 companion 先 peek、成功后才 clear；recent_dialog_context(limit=6) 注入上文（voice_controller.py:108… |
| PROFILE-001 | 点击「我的」闪退：ScrollView 只能有一个直接子 View | P0 | fixed | regroupHealthRows/VoiceDeviceRows/SettingsRows/SafetyRows 改为取 menuCard/otherCard 的父级 LinearLayout 作为 contentRoot，再在 contentRoot 中插入分组卡，禁止直接向 NestedScrollView addView。 |
| LOC-007 | 老人离开家没有主动提醒（当天首条记录已在外面时） | P0 | in_progress | 后端增加当天首次离家兜底+本地日界去重；Android 增加在家 source=home_state 心跳，使后端有“在家→离家”基线；轨迹列表/每日地点过滤 home_state。 |
| CHAT-011 | 体检/化验报告未按日期排序且 AI 未引用最新西医指标 | P0 | fixed | API/全量档案/列表统一 nulls last + 报告日期新→旧，同日按创建时间；Android RecordsCenter 本地再按日期降序；AI live context 取最近 8 份报告并注入最多 40 项结构化指标（异常优先、含正常血常规/肝肾/血脂/尿/肿瘤标志物），提示词要求引用最新日期和 ≥3 项具体指标。 |
| CHAT-012 | 策略矩阵/康养分析请求被“停药/根治”安全话术截短 | P0 | fixed | 识别策略矩阵/只做康养解释/不给处方等分析提示；急症/自伤仍先判，其他通用安全话术跳过，交给分析直连；提示词补充按矩阵输出病种定位、监测指标、复查频率、安全红旗、今天可做。 |
| CHAT-013 | 新对话出现两条开场白且称呼未按年龄性别变化 | P1 | fixed | 只保留 chat_welcome 一个开场白；新增 MemberSalutation：中文按性别+年龄称呼（黄磊男51→黄叔叔，65+女→张奶奶），未知/非中文退回全名；ChatFragment 通过 /records/members/{id} 读取性别/出生日期并缓存到 SessionStore，异步原位替换开场白；ChatAdapter.updateAt 支持原位更新。 |
| CHAT-014 | 语音播报开关关闭仍自动播报 | P1 | fixed | 新增 speakIfAllowed()，所有问询页 TTS 统一检查右上角开关；关闭时同时 tts.stop。 |
| CHAT-015 | 睡眠具体问题被“全面分析”误判为全身综合评估 | P0 | fixed | 具体主诉优先；睡眠问询强制按夜醒模式/4条原因/3条今天可做/睡眠日记/红旗组织；文字 max_tokens 4096，残句<120字回退 Agent；提示词聚焦主诉。 |
| WEAR-003 | 问询 AI 未使用血压个人校准后的数据 | P0 | fixed | 后端已全局收敛：_live_daily_context 未传参时自动读服务端校准并改写文本（voice_controller.py:758-765/1005）、_query_health_data 统一套校准（:2337-2351）、metric_drilldown 按对校准、metric_analysis_context 按对渲染 + 只补说明、device_service.metrics_su… |
| CHAT-016 | 全局仍出现简短/详细选择，且详细回答偶发丢失最新化验 | P0 | fixed | 已固定 detailed：CHOICE_PROMPT 置空（dialog_choice.py:16）、resolve_reply_mode 未说即 detailed（:45-85）、text-stream reply_mode 固定 "detailed"（voice_controller.py:3628）、xiaozhi_mcp._reply_mode 同口径（:447-453）。“详细回答偶发丢… |
| CHAT-017 | 睡眠回答把无关乙肝/肿瘤化验硬塞到末尾 | P0 | fixed | 删除无条件追加；睡眠问询只使用睡眠相关化验（TSH/FT4、血红蛋白、血糖、肌酐、疼痛相关CRP/RF）；提示词按睡眠鉴别/CBT-I/红旗组织。 |
| CHAT-018 | 问询回答挤成一堆且睡眠回答混入无关化验 | P0 | fixed | 后端固定总体判断/关键依据/可能原因/今天可做/边界分段；睡眠只采用相关数据并删除无条件追加；Android 保留换行、逐行去重。 |
| LOC-008 | 外出设置/记录缺实时查询入口，地点只到道路且精度粗 | P1 | in_progress | 设置/记录页统一实时查询入口；后端 AMAP_WEB_KEY；AMap radius10、最近楼宇/POI+距离、1m缓存；LiveLocationReporter 强制新GPS并反查地址后上报。 |
| LOC-009 | 外出记录默认只保留一周 | P2 | fixed | records 默认 hours=168、上限 168；写入新位置后删除该成员 7 天前 MemberLocationRecord；Android 已请求 168。 |
| CHAT-019 | 就医转介单/检查资料显示 Python dict 原始字符串 | P0 | fixed | _plain_text 递归还原 dict/list/JSON 字符串；risk/conclusion/title/abnormal 全部走它；Android DisplayText 再兜底移除 risk_* Python dict。 |
| CHAT-020 | AI 回答仍直呼用户全名，未用黄叔叔等称呼 | P1 | fixed | _member_salutation 按性别/年龄生成称呼，_companion_profile_text 写入“称呼：黄叔叔（不要直呼全名）”；dialog bridge 注入档案；Android/iOS/Harmony 客户端再对开头 48 字做称呼替换。 |
| UI-001 | 我的菜单层级混乱：常用入口埋在别处、关于不在最后 | P1 | fixed | 常用工具卡 + OtherServicesActivity；康养服务移到关于前；关于卡置底；健康/语音下移；全部服务恢复原 52dp/淡紫底布局。 |
| REL-001 | Android 1.5.465 + HarmonyOS 1.2.55 发布（iOS 未发） | P1 | fixed | Android 1.5.465/498 + HarmonyOS 1.2.55/1002055 上传；服务器清单三端字段更新；iOS 为空。 |
| LOC-010 | 外出提醒未按100m/停留/间隔/到家周期 | P1 | fixed | 新增 location_cycle_alert：100m首次、移动按间隔、50m内10min只提醒一次、移动后继续、到家一次后停止；controller 查询最近提醒和30条轨迹执行。 |
| UI-002 | 管理端控制台仍是深色，与灵动康养云主题不一致 | P1 | fixed | 改 care 浅色 token：白卡/淡紫背景/紫色主色/薄荷状态；KPI/流量/日志重绘，子页同步换色。 |
| CARE-001 | 我的康养准则未按近3-5天记录滚动生成三版块 | P1 | superseded | 后端收集近5天DailyReport并新增health_forecast/care_blocks；Android careOnly改为三版块每日康养准则卡，缓存优先。 |
| CARE-002 | 我的康养页仍显示过多栏目，要求只保留AI今日行动 | P1 | superseded | careOnly 只插入 AI今日行动；隐藏 hero/chips/quick actions；跳过待办和个人护理刷新；缩短 subtitle/信任提示/disclaimer。 |
| CARE-003 | 我的康养最终只保留待办/AI行动/三餐/运动/其他 | P1 | fixed | careOnly 顺序：待办置顶→AI今日行动→daily-guidance三版块；隐藏 hero/chips/quick/health；chips tag移到scroll容器。 |
| UI-003 | 健康数据更多指标默认折叠且不在空白区 | P2 | fixed | 默认展开；插入点改为指标网格后、基线图前；状态胶囊tag移到外层滚动容器，避免重复叠加。 |
| UI-004 | 穿戴数据标题未改，额外指标仍在折叠区 | P2 | fixed | 标题全语言改穿戴数据；删除更多健康指标头；额外卡片填入主网格最后一行空位。 |
| CARE-004 | 我的康养三餐/运动/预测不专业、引用旧报告 | P1 | fixed | 三餐/运动按近5天记录+档案+睡眠/血压；预测仅近7天+档案+知识库；AI卡移到准则下方；待办置顶。 |
| CARE-005 | 康养建议不专业、出现记录拼接文本、无运动视频 | P1 | fixed | 三餐按星期轮换家常菜并保留风味；依据/预测只用近7天信号+知识库；新增exercise_videos与ExerciseVideoStore历史回看；全局scrollbars=none；客户端缓存版本门禁。 |
| UI-005 | 页面右侧出现小方框竖长条（滚动条） | P2 | fixed | settings put secure edge_enable 0 关闭侧屏幕面板；6 个布局 ScrollView 加 android:scrollbars="none"。 |
| DEV-001 | 换账号后仍显示上一账号的IZ18为当前设备 | P0 | fixed | 引入 install_id（手机安装标识）：binding_status 同账号内比对绑定时记录的 install_id，不一致返回 bound_to_other_phone；历史绑定由第一台手机认领；pair_device 校验并写入。三条绕过链路全部补齐：Android RingAutoSync 后台静默同步强制 RingOwnershipGuard（10 分钟缓存+防重入）；HarmonyO… |
| UI-006 | 参考依据出现模型/数据集等技术描述 | P2 | fixed | 删除知识库参考行；后端舌象提示去掉模型名/数据集名/概率，保留仅作客观参考；保留“仅作日常康养参考，不作为诊断，不替代医生”。 |
| CARE-006 | 今日首检后台完成仍弹通知 | P2 | fixed | finish 只撤前台通知并 stopSelf，不再 notify；渠道 IMPORTANCE_LOW 无声无震动无角标；文案不再承诺通知。 |
| CARE-007 | 跟练视频为B站版权流媒体，无法免费缓存 | P2 | fixed | 新增 exercise_video_catalog：仅 NHS/中国疾控/央视网等官方免费页；按运动建议+档案+睡眠自动挑最多5条；膝关节排除跑步进阶；客户端卡片显示来源与说明；forecast版本升5失效旧缓存。 |
| CARE-008 | 我的康养三餐挤成一段 | P3 | fixed | 改为

，每餐空一行。 |
| UI-007 | 长文本挤成一团，段落之间没有空行 | P2 | fixed | 新增 DisplayText.paragraphs（逐行trim、

分段、≤14字短行豁免）；接入 NativeUi.text、ChatAdapter、HomeFragment三餐/运动/其他、CareFragment、TongueActivity；首检报告标题后加空行。 |
| UI-008 | 血压14天基线折线没有日期 | P2 | fixed | 新增 setDates/setDateColor，在折线上方留14dp画首/中/尾日期(MM/dd)，颜色用care_muted避免与预警橙混淆；图高96→110dp；HomeFragment 从 series[*].date 收集。 |
| CARE-009 | 今日首检后台完成无语音提醒 | P2 | fixed | finish() 增加 speakResult()：成功/失败各播一句，走 ReminderVoiceService 与语音开关；仍不弹通知。 |
| DOC-001 | 上传体检PDF后只显示未识别指标，血常规/肝肾功能缺失 | P0 | fixed | _RANGE/_REF_AFTER 支持～〜–—－ー；单边阈值＞/≤/≥落ref_low/ref_high；乙肝阴性\|\|<0.9判读串取阈值；单位支持*10^9/L；新增detect_section+26类SECTION_KEYWORDS按小节归类；过滤超声影像描述与M型行；阳性/阴性不作指标名；_append_missing_checkup_items 同名指标刷新 category/ref… |
| ESP-008 | ESP 查询类要 3-5 秒才回：每次唤醒都重建 WSS 通道，握手 1.0s/4.1-4.4s 两档抖动 | P0 | in_progress | 方向：①待命期保持或预开通道，唤醒即发音频不等握手（E-Ink4 已有 re-preload 思路，Claw4 的 ParkVoiceUiProtocol 方向相反需改）；②把 P4 备份线上的首音优化 cherry-pick 回主线（2da88e8/665f835/0caddf3/e7d2ae2/1578dbf/a6c71f4/1c6f668/4f5b175）；③TTS 首包下发前先发 tts … |
| ESP-009 | ESP 分析类要 10 秒：取数串行 + 详细模式 LLM 非流式 + 知识库预查白等 2.5s 后丢弃 | P0 | fixed | 已改（2026-12-12 复核）：① 五路取数改 asyncio.gather 并行 + CONTEXT_BUDGET_SECONDS=6.0 总预算，超时用部分上下文继续（dialog_voice_bridge.py:53/269-291）；② 详细/简短统一走直连 LLM 的 astream 流式，不再用 ainvoke 等整段（dialog_voice_bridge.py:323/97-1… |
| ESP-010 | P4 的 33 条首音/唤醒优化只存在于 kang-latest-ui，main 与 s3-185b 都没有 | P1 | in_progress | 不要把 kang-latest-ui 整体 merge（UI 与 s3-185b 圆屏适配会冲突）；按首音/唤醒/联网相关挑 8 条 cherry-pick 到 main：2da88e8、665f835、0caddf3、e7d2ae2、1578dbf、a6c71f4、1c6f668、4f5b175。本轮仅定位，未改分支。 |
| DOC-002 | 重复上传的体检文档重复显示且长期卡在解析中 | P1 | fixed | _heal_stale_document：parsing 超 15 分钟标记 failed 并给重新解析提示；_dedupe_documents：同名+同大小+exam/report 只保留最新一条；清理该账号 4/27 PDF 的 8 条重复（保留 1 条）。 |
| DOC-003 | 历史检验报告/影像报告解析为0项或参考范围缺失 | P0 | fixed | 剥☆★△▲◇◆□■；_RANGE/_REF_AFTER 支持--并归一—－；单位匹配前剥离↑↓；允许成对括号名称；新增 extract_imaging_items 抽检查项目/影像诊断/影像所见并压中文间空格；日期识别前压空格；_metadata_line 命中但可解析出指标时不跳过。 |
| DOC-004 | 客户端检查报告不显示识别出的指标明细 | P0 | fixed | 新增 buildCheckupItemsView/buildCheckupItemRow：按分类分组、显示指标名/值/单位/参考范围，异常橙色并加↑↓，ref_text 缺失时用 ref_low/ref_high 回退。 |
| DOC-005 | 体检记录/检查报告分卡各自排序，未混合按日期 | P1 | fixed | 删除两张卡，新增 buildAllCheckupsCard：合并全部 checkups 按 checkup_date 倒序（同日按 created_at），未标日期排最后；标题统一「检查记录」。 |
| DOC-006 | 影像/超声报告显示未识别指标且摘要为报告正文 | P1 | fixed | report_summary 无结论时为 null；新增 _clean_summary（压空格/只留结论片段）与 _summary_from_imaging_items（检查项目+影像诊断）；checkup_analysis_service 新增 _has_imaging_findings，unknown+影像类改为影像说明文案；客户端影像明细标「影像描述」，无指标 unknown 标「无量化指标… |
| ESP-011 | 分析类回答被流式早退截断，内容粗糙不全面（700字被砍到166字） | P0 | fixed | ① 流式改为**完整收完**（budget=30s 仅作安全阀，正常 6-7s 不触发），删除首句早退逻辑；② max_tokens 380→700；③ 输出要求改为六段结构（结论/数据依据/档案与检查/可能原因/今天可执行/复测与边界），总长 400–480 字，每部分精炼；④ 在 answer_style.MASTER_ANSWER_SUFFIX 增加「全局强制·严禁截断分析内容」段落，覆盖所… |
| ESP-012 | 问睡眠深睡/浅睡答“查不到”：分期明细存在 value_text 却被只取总时长丢掉 | P0 | fixed | ① sleep_insight.describe() 增加 stage_text/stage_at 字段（11 处 return 全部带出）；② summarize() 增加 stage_text/stage_at（按醒来时间取最新一段）；③ 新增 voice_controller._spoken_sleep_stages() 把「1h 35m」转成「1小时35分钟」；④ _sleep_windo… |
| ESP-013 | 所有数据必须可深入查询/下钻：最高最低平均趋势跨天范围原先都只回当前值 | P0 | fixed | 新增 service/metric_drilldown.py 统一下钻引擎：① detect_metric 识别 11 类指标别名；② detect_range 支持今天/昨天/前天/近N天/本周/上周/本月/昨晚；③ detect_agg 支持最新/最高/最低/平均/合计/趋势；④ 血压按 value_text 解析收缩/舒张成对播报（不再播单值平均 114.528）；⑤ 睡眠分期参与聚合（最高… |
| ESP-014 | 问「刚才去哪了/今天的行程」答查不到：问询链路从未接入定位数据 | P0 | fixed | 新增 `service/location_query.py`：按时间范围读定位记录、按地点归并停留段、区分「刚才在哪」与「今天的行程」两种答法、无数据回退最近 24 小时不谎报；接入 `chat_preanswer_service`（在数据类查询之前）；`xiaozhi_mcp._warm_answer_stack` 增加 `location_query.warmup()`，把首次导入与 DB 往… |
| ESP-015 | 问「我的舌象记录」返回空：含分析词被误判为分析类 | P0 | fixed | `analysis_scope.is_care_analysis_query` 增加两条前置排除：① 含「记录/报告/档案/历史/最近一次/查一下/有没有」等**查记录**措辞，且没有真正的分析动词（分析/评估/原因/为什么/建议/严重）→ 按数据查询处理；② 含「多少/几次/多久」等数量词且无分析动词 → 按查询处理。 |
| ESP-016 | `_spoken_text` 函数在生产代码中缺失，问用药类问句抛 NameError | P0 | fixed | 按 2026-11-28 备份中的原始实现补回该函数（去 Markdown/编号/表情/URL，换行转顿号）。 |
| ESP-017 | 简短模式落到 Agent 链路导致答非所问（问头痛/睡眠却答“骨折请拨打120”） | P0 | fixed | ① `dialog_voice_bridge` 两种模式统一走直连 LLM（`if True:` 取代 `if detail:`），区别只体现在输出规格；② 详细模式强制 6 段【】标题、400–480 字，简短模式 2–3 句 120–160 字且仍须含个人数据与建议；③ 两种模式都加「聚焦纪律」；④ 新增 `_normalize_detail_sections()` 把「一、结论」「**结论*… |
| DEV-002 | 非本程序 App 可用出厂密码 0000 连接已绑定的穿戴设备 | P0 | fixed | 首次绑定后强制设置 4 位新密码并写入固件：后端新增 device_meta.device_pwd 存取与 /devices/{id}/password、/devices/password-pending 接口；Android DevicePwdStore+DevicePwdSetupActivity+DevicePwdGuard（modifyDevicePwd），连接改用存储密码；Harmony… |
| DEV-003 | 穿戴设备未设密码时缺少持续提醒 | P1 | fixed | 三端各加 4 小时巡检：Android DevicePwdReminder+DevicePwdAlarmReceiver（AlarmManager.setAndAllowWhileIdle）；HarmonyOS RingSync.startDevicePwdWatcher（setInterval）；iOS DevicePwdWatcher（Task 循环）。查 /devices/password-… |
| PERM-001 | 新安装后未引导配置必要权限 | P1 | fixed | Android 新增 PermissionSetupActivity：10 项权限逐项显示状态+一键申请+完成标记，MainActivity.onCreate 判断 needsSetup 先跳转。iOS 新增 PermissionSetupView + PermissionSetupState，RootView 用 sheet 首启弹出且不可下滑关闭。 |
| KB-001 | 每日知识采集实际每 30 分钟跑一次（当天只跑一次的去重占位写不进库） | P0 | fixed | worker/tasks.py 新增模块级常驻事件循环 run_async()（new_event_loop + run_until_complete，不关闭循环），把 tasks.py 内全部 asyncio.run 桥接点改为 run_async（harvest/archive/alert/profile 四条链路）。 |
| ESP-018 | 问句等待期间全程静默致设备端超时截断；取数阶段遇事件循环阻塞可拖到 15 秒 | P0 | fixed | 【固件侧，方案 A】`ScheduleRecordPad` 从“只对记录类垫句”扩展为通用等待垫句：记录类 1.2 秒、其它问句 3.0 秒，只说一次，收到 TTS start 立刻取消；新增 `IsFillerUtterance()` 过滤“这个/那个/嗯/喂”等填充语与 ≤2 汉字噪声，避免环境噪声反复触发；复用现有 `assets/common/record_wait.ogg`（本机无 ff… |
| PERF-001 | 手机端语音问答延迟 3-5 秒（比 ESP 慢） | P0 | fixed | pipeline.py 新增 _store_search_async 并把 find_entities/search/detect_books/book_titles/related 全部改 asyncio.to_thread。多 worker 方案因每 worker 重复加载 36 万文档 KB 索引导致 OOM，已回滚 main.py 并保留备份。 |
| VOICE-002 | 手机端语音未使用 Qwen 优先，全部走腾讯 TTS | P1 | reverted | 曾改为 QWEN_VOICE_PILOT=true，但 VOICE-003 证实 Qwen Live 端点只接受音频输入、唤醒前那句话不在音频流里，文本事件全无效并导致 365 秒超时；2026-12-12 已**回退为 false**（WakeWordService.java:661），并保留 qwenEligible 边界。要重开必须先实现“把唤醒音频转发给 Qwen”，不是改一个常量。 |
| PERM-002 | 权限页只能应用内申请，无法直达系统设置 | P1 | fixed | Android 重写权限页：每项未开启可点击直达 ACTION_APPLICATION_DETAILS_SETTINGS、新增「打开本应用系统权限设置」「打开系统通知设置」、用 shouldShowRequestPermissionRationale + asked 标记识别永久拒绝、onResume 自动刷新。HarmonyOS 新增 permissionSetupView（checkAcces… |
| PERF-002 | 手机端回答问题慢、长时间无回复（单 worker 串行排队） | P0 | fixed | 改 gunicorn + uvicorn.workers.UvicornWorker + --preload：master 加载 KB 一次，fork 出的 worker 通过写时复制共享内存。workers=3，内存 857MB/3.5GB。同时 /voice/qwen 的上下文预取从建连前串行改为建连后后台并发加载。 |
| PERF-003 | 首页问候副标题改版后仍显示旧文案（时段缓存未失效） | P1 | fixed | 缓存 life_text 不含「今日卦象」时视为过期，强制重新请求。 |
| ESP-019 | 小智官方 MCP 主线失效：语音落到自有网关的 Qwen/腾讯 TTS；空闲省电关麦导致设备喊不应 | P0 | fixed | ① OTA 恢复官方主线优先：`GetCheckVersionUrl()` 默认 `https://api.tenclass.net/xiaozhi/ota/`，NVS 里残留的自有网关地址自动迁回官方；`CheckNewVersion` 官方失败时才显式降级到自有网关（日志 `switch to gateway`），并保留 NVS 上次成功配置兜底；删除「非自有域名即 EraseAll」的 mq… |
| VOICE-003 | Qwen 语音问完无回应，6-10 分钟后才报超时 | P0 | fixed | 1) 后端不再向 Qwen 转发文本，仅在本地记录用于落库（用户语音已在音频流里）。2) Android 分流：qwenEligible 只对空首句（纯唤醒）返回 true；纯唤醒先腾讯说“我在”再交给 Qwen 实时对话；首句带问题的轮次走既有确定性链路。 3) 个人上下文改为 Redis 缓存 10 分钟 + 限时 2.5s 加载：首次超时用基础指令先建连，后台补写缓存，第二次起命中 4858… |
| BP-001 | 血压个人校准只在手机端生效：ESP 小智 MCP / Web / 分析链路仍播报穿戴原始值 | P0 | fixed | ① `bp_calibration_store` 增加统一工具：`offsets/has_calibration/adjust_pair/calibrate_labeled_text/calibrate_bare_bp_text/calibration_note/apply_to_types/apply_to_bp_latest/resolve/load_calibration_cached(60… |
| FORTUNE-001 | 首页副标题显示「今日卦象」，用户要求只显示今日运势、不得提卦象 | P2 | fixed | 输出改为 `今日运势：<白话建议>；<个性化提示>`；卦名只作内部稳定取象不进文案；带卦辞原文的意象统一改写为白话运势；Android 缓存判定改为不含「今日运势」或含「卦象」即强制刷新。 |
| MCP-002 | 小智 MCP 用硬编码默认账号兜底，多设备场景会把 A 的数据答给 B | P0 | fixed | 默认常量只作历史测试 ID 保留，不再参与身份解析；只有**显式配置** XIAOZHI_MCP_ACCOUNT_ID + XIAOZHI_MCP_MEMBER_ID 才允许单人环境兜底。绑定表为空 / 多归属且缺 deviceId 时一律 return 空身份 → 回“这个设备还没有绑定到家庭”。预热阶段同样不再借用默认账号：没有唯一归属就跳过账号级预热。 |
| ESP-020 | 小智 MCP 预查公共知识库后丢弃，同一轮重复检索且第一次纯等待 | P1 | fixed | 把已查到的 KB 通过 extra_context 传给 answer_through_dialog 并注入 system prompt；桥接新增 _self_public_kb()，**仅在调用方没给时**才自查，保证一轮只有一份 KB。 |
| ESP-021 | 症状兜底不可达：symptom_q 是死变量，build_symptom_answer 写在 return 之后 | P0 | fixed | 不含“分析”的症状句在确定性链路末尾先给 build_symptom_answer 症状卡（含红旗/就医边界）；含“分析”的症状句把 symptom_fallback=True 传入对话链路，模型空答时再用症状卡兜底。 |
| CHAT-021 | 语音记录保存失败仍播“好的，已帮您记录并存档” | P0 | fixed | 失败分支显式改写 reply_text/confirmation_text 为“这次没有记录成功，请再说一次。”，并置 needs_ai_chat=False（不得转 LLM 掩盖失败）。 |
| DAILY-002 | 每日汇总用 naive UTC 日界，本地 00:00–08:00 的数据被算到前一天 | P0 | fixed | 新增 daily_report_service.local_day_bounds(day)（Asia/Shanghai → naive UTC 半开区间），替换检查/文档/健康事件/问询四处日界，以及穿戴 metrics_summary 的 start_at/end_at。实测 2026-12-12 得到 12-11T16:00..12-12T16:00（正好 24h）。 |
| BP-002 | 血压校准客户端未统一以服务端为准（Harmony/iOS 只本地存，Web 无入口） | P1 | fixed | 2026-12-13 四端落地，服务端 `member_bp_calibrations` 为唯一事实来源： ① Harmony `services/BpCalibration.ets` 新增 `syncToServer/syncIfCalibrated`，`save()`/`clear()` 后 PUT `/records/members/{id}/bp-calibration`（clear 传 … |
| DEV-004 | 解绑并清除设备数据：必须区分五种回执，不得一律显示“已清除” | P1 | fixed | 后端 `POST /devices/unbind/prepare` 返回 `clear_supported/clear_method` 并签发 300s 一次性 `clear_token`；`confirm` 接收五档 `clear_result`（cleared/write_failed/no_response/unsupported/not_attempted）并写 `device_unbin… |
| DATA-006 | 首页三餐复盘未带本地日期，服务端按 UTC 判“今天”会串天 | P1 | fixed | 按手机本地日期拼 `?date=yyyy-MM-dd`（与 DailyReportActivity 一致）；接口本就支持 `date` 查询参数。 |
| UI-009 | AI 康养准则卡每次重建都无条件请求，重复触发 AI 分析 | P1 | fixed | 请求前加 `AiSlotCache.isCurrentSlot(KIND_GUIDANCE)` 门禁；请求成功后 `AiSlotCache.markCurrent` 记录快照所属 slot（否则永不命中）。 |
| UI-010 | 后端动态文本未过 DisplayText 清洗（裸 optString 直出） | P2 | fixed | 两处改为 `DisplayText.clean` / `DisplayText.paragraphs` 后再 setText。 |
| UI-011 | 长辈模式把康养准则正文设为 GONE，与「功能不隐藏」字面冲突 | P2 | accepted | **产品决策：允许收起，但必须保留入口**（首页保留「今日方案」按钮可进入完整内容）。已在 AGENTS.md 把该条写成例外：“长 AI 建议收起但保留今日方案入口（收起≠删除）”。这不是代码缺陷，是规则文案与体验取舍的统一。 |
| DEV-005 | 戒指页 ECG 入口仍用 ecgNativeAvailable 显隐 | P1 | fixed | 只按 profile 能力位 `caps.supports("ecg")` 判断；native 加载失败由 EcgMeasureActivity 明确报错。 |
| AI-005 | 健康评分按记录条数/事件数抬分，且 archive 响应缺 tone | P2 | fixed | monitoring_score 改为 `60 if (parsed_docs or event_count) else 20`，条数不再影响分值；archive_service 新增 `_score_tone()`（≥80 good / ≥60 fair / 其余 attention）并输出 tone。 |
| CHAT-022 | 时间建议兜底只在 text-stream 生效，/chat 与 ESP 网关只靠 prompt | P2 | fixed | 新增 `_sanitize_time_text()` 并接到 /chat/generate 出口（content/reply 双字段）、ESP speak_text 播报前、voice_controller 导出；清洗失败原样返回，绝不丢答案。 |
| AI-006 | Agent 链路上下文过轻：缺时间/舌象/检查/知识库 | P2 | fixed | 改为优先复用 voice_controller._live_daily_context（含时间/舌象/最近检查/公共+个人知识库），失败才退回轻量版；该阶段拿不到问句故 query 传空串（只有按问题检索知识库一段依赖它）。 |
| NOTIFY-002 | Harmony 通知路由缺 sos / family_analysis / reminder 分支 | P2 | fixed | 补 `sos → sos`、`family_analysis → familyAlerts`、`reminder/task_due → goals`，对齐 Android/iOS。 |
| WEAR-004 | 健康数据（尤其步数）数值不对：换绑后历史丢失、累计播成最后一条、UTC 分日、查询静默截断 | P0 | fixed | ① 新增 device_service.resolve_device_scope()：按 MAC（normalize_device_scope_key）把同一台物理设备的历次绑定行（含 revoked）合并为一个可见范围，不同 MAC 仍隔离；summary/query_metrics/daily_series 全部走该口径，响应新增 device_scope{device_id,mac,row_… |
| WEAR-005 | 设备端当日计数重置时整日累计被当增量重复上报（历史日出现虚高） | P1 | monitoring | WEAR-004 已修「读口径」（换绑合并、合计播报、本地日、截断），客户端重置检测与历史数据清理属待办： ① 客户端：设备计数重置时以「新累计 - 0」为基线并落 device_reset 标记，同一天多次重置只允许一次整日累计补报； ② 历史数据：异常日仅在用户确认后清理，不擅自动用户数据。 **已核实不是缺陷的部分**：11-30 的 4 条负值记录（-6434 步）是 `RingSyncM… |
| WEAR-006 | 穿戴电量长期显示 80% 以上（一周不充电也不掉）、同步不及时、下钻页与首页不是同一刷新机制 | P0 | fixed | ① Android 新增 WearableBattery（唯一可信度判定：fresh/aging/stale/suspect/unknown + charging/percentMode/level/dropAt），RingReader 严格区分 percent 与 0–4 档位，档位不再冒充百分比；RingDeviceStore 增 battery_percent_mode / battery_… |
| ESP-022 | I2C 总线并发未全局加锁：clear bus failed 刷屏、电量计与触摸持续读失败 | P1 | fixed | ① cx25601n.cc 引入 `i2c_bus_lock.h`，每次总线事务经 `I2cBusGuard` 先取全局 `metalio_i2c_lock`（跨驱动同一把锁）； ② `hw_init_defaults()` 整段默认值初始化在外层持本地锁跑完，避免其他驱动插进「读-改-写」序列中间导致充电寄存器半配置； ③ 因该函数内部会调 `cx25601n_set_vreg_mv()` / … |
| ESP-023 | 今日首检在 ESP 与手机端都查不到：实时上下文与 preanswer 均无首检分支 | P0 | fixed | ① 新增 `service/first_check_context.py`：`build_first_check_context()` 读 `first_check_service.get_day()`，渲染「面象/舌象/风险等级/结论/今日注意」；今日未做时回退最近一次并标注「今日尚未做」，绝不返回“从来没做过”；`_condense_summary()` 把四段式长文压成要点，避免把整篇报告和… |
| WEAR-007 | 电量仍不准（深入）：判定逻辑存在但三处漏口让不可信值绕过、且生产从未写入电量 | P0 | fixed | ① 新增 `service/battery_health.py`（纯计算、无 DB 依赖）作为唯一事实来源：`evaluate_battery(meta, last_sync_at, now)` 五态判定 + `merge_battery_meta()` 入库口径；`device_service.battery_status()` 与 `_merge_battery_meta()` 改为薄封装复用… |
| ESP-024 | ESP 与全端不知道用户姓名/年龄：preanswer 无身份分支、模型上下文只给「称呼」不给年龄 | P0 | fixed | ① 新增 `service/identity_answer.py`：`IDENTITY_PATTERNS` 识别「我叫什么/我是谁/我多大/我几岁/我今年几岁/我姓什么」等，`_NOT_IDENTITY` 排除「我叫你/怎么叫」；`render_identity()` 按问句类型给确定性回答（只问名字→「您叫黄磊」；只问年龄→「您今年 51 岁」；问「我是谁」→「您是黄磊，男，51 岁」），信息缺… |
| ESP-025 | 体质测评/转介包/分享卡 ESP 无落点；分析上下文缺成员档案摘要 | P0 | fixed | ① 新增 `service/care_artifact_answer.py`：`answer_constitution/answer_referral/answer_share_card` + `answer_care_artifact` 分派，接入 `preanswer`，返回 `local_care_artifact`； ② `_live_daily_context()` 在读穿戴之前补注入「… |
| ESP-026 | 数据对象被误判为分析类：「我的舌象怎么样」返回空而「我的舌象记录」正常 | P0 | fixed | ① 从 `_ANALYSIS_MARKERS_STRICT` 移除「舌象」「体质」； ② 新增 `_DATA_OBJECTS`（舌象/舌苔/舌质/舌头/体质/首检/体检/报告/档案/记录/提醒/待办/定位/行踪/转介/分享卡）与 `_ANALYSIS_INTENT`（分析/评估/解读/原因/为什么/怎么回事/怎么看/怎么办/怎么调理/建议/注意事项/要不要紧/严重/危险/正常吗/帮我看看）；`is… |
| WEAR-008 | IZ18 周期性失联：App 读不到数据、设备像死机，重连/放上充电器后立刻恢复 | P1 | monitoring | ① App 侧（已做）：失败立刻断开并走「未连接 → 重新连接」路径，避免假连接死循环；断连时不受 5 分钟新鲜度门控，退避到期即重连；电量与同步状态分别记录，首页「数据过期」横幅带失败原因（`lastFailWhy`），让用户知道是设备没响应而不是 App 卡了。 ② 判定归因（已做）：`WearableBattery` 的 `suspect` 与 `WearableAlertNotifier`… |
| ESP-027 | ESP 回答播到一半突然没有声音，但屏幕仍显示「回答中」（文字继续下发） | P0 | fixed | ① 电源管理不再在「本应正在播放」时关输出：`CheckAndUpdateAudioPowerState()` 增加保护——若 `audio_playback_queue_` 或 `audio_decode_queue_` 非空（说明正在说话），即使 15 秒无输出也**不关闭** codec 输出，只记录 WARN，避免「播一半被静音」。 ② 丢包不再静默：`MqttProtocol` 的 UD… |
| ESP-028 | ESP 播报占位文本「% kangyang_qa...」而非真实回答 | P1 | fixed | 2026-12-13 三道闸门一起加，且都在**设备能听到/看到的最后一环**： ① `xiaozhi_gateway.py` 新增 `is_internal_placeholder` / `strip_internal_placeholders`，覆盖 `% kangyang_qa`、`%s`、`%(name)s`、`kangyang_qa`、`${...}`、`{{...}}`、`{tool}… |
| ESP-029 | 「首检」关键词无条件劫持：所有首检查询都返回「首检提醒没有发出」，从不查记录 | P0 | fixed | `xiaozhi_mcp._answer` 的首检分支改为**先判动作再看是否触发**： ① 用 `chat_preanswer_service._FIRST_CHECK_ACTION_PATTERNS`（祈使句：做一次首检/做下首检/做个首检/开始首检/帮我做首检/帮我拍/来一次首检/拍一张/重新做首检/要拍首检/现在做首检）判定是否为**动作**； ② 只有动作为真才 `_request_fi… |
| ESP-030 | 年龄查不到的真正原因：身份识别靠硬编码句式，模型逐次改写导致永远漏匹配 | P0 | fixed | 把年龄识别从**句式枚举**改为**语序无关的结构判定**： ① 新增 `_normalize()`：剥除标点、空白、语气符号（模型改写会随意增删）； ② 新增 `_AGE_SUBJECT`（年龄/年纪/岁数/年岁，可带「我/今年/的」）与 `_AGE_ASK`（多大/几岁/多少/几/多大年纪…），**两者同时出现即判为年龄问句**——与语序、有无「的」「是」、标点完全无关，覆盖「我今年的年龄是多… |
| REC-009 | 档案里出现「2026-11-23 体检」等不存在的检查日期（上传时间被当化验/体检日期） | P0 | fixed | 重写 `_guess_checkup_date()`（2026-12-12），按优先级+反例排除，绝不退化到上传时间： ① **强标签**（检查日期/采样时间/采集时间/送检日期/报告日期…）必须紧邻在日期**之前**（中文书写习惯 `标签：日期`），避免同句更早的日期沾光抢占；「采样/采集」排在「检验/报告」之前——化验单常「6/28 采集、6/29 报告」，应取来院采样日； ② **上传/UI… |
| ESP-031 | 22 处用户数据域 MCP 查不到；分析上下文缺 5 项（含健康文档 22 份、设备电量） | P0 | fixed | ① 新增 `service/records_qa.py`：12 类资料直答，接入 `preanswer` 返回 `local_record`，并加入 `_DIALOG_EXCLUDED_QUERY_TYPES`（一次性查询不入历史）。每类都**无数据时明确说缺什么 + 去哪补**，绝不返回空串； ② 模型导入按真实模块修正（`voice_models` / `member_preference_m… |
| REC-010 | 建档流程缺少质检：同一份报告可重复建档，日期错误也直接入库 | P0 | fixed | 新增 `service/checkup_quality_gate.py`（纯函数、零 token、不碰 DB），并在 `records_service._create_checkup_with_items()` **写库前**强制调用： **① 内容去重（与日期无关，核心）**    - `content_fingerprint()` 只取报告正文/指标签名/摘要，**刻意排除日期与机构**；  … |
| ESP-032 | 化验单可引用性端到端验证：模型分析确实引用了真实化验值（15/15 通过） | P1 | fixed | ① 修正查询字段为 `value_num` / `value_text`； ② 增加**中文数字归一化**（`cn_to_arabic`）：支持「X点YZ」小数、「一万八千七」口语省略、「三十三点三」多字整数、「乘十的N次方」指数形态，归一后再与真实值比对； ③ 判据区分问题类型：「化验/血脂/肝肾」类必须引用化验值；「综合身体状况」类引用血压/睡眠/步数即算通过（模型据最相关指标回答是正确行为）… |
| REC-011 | 个人建档流程三端不一致（安卓4步/Harmony 4步但内容不同/iOS 仅1屏） | P0 | fixed | ① 新增三端统一规范 `docs/onboarding-parity-spec-2026-12-12.md`，逐字段锁定 4 步的标题、字段、校验范围、按钮行为、提交 JSON 结构与验收清单，作为唯一事实来源（改建档必须先改该文档再三端同步）。 ② **HarmonyOS**：`Index.ets` 的 `onboardingView()` 重写为与 Android 一一对应的 4 步（`onb… |
| REC-012 | 安卓「解绑并清除」提示「无法发起清除：服务暂时不可用」 | P0 | fixed | 把 `if platform == "yucheng" and ios:` 改为 `if primary == "yucheng" and ios:`，使用函数内已定义的 `primary`。 回归要求：`prepare_unbind()` 对任意 device_id 都不得抛 `UnboundLocalError`。 |
| REC-013 | 鸿蒙建档/档案页提示「读取待确认更新失败：HTTP 404 Not Found」 | P0 | fixed | ① **API 层统一防护**：`Api.request()` 检测到路径含 `/members//` 时直接返回空信封 `{"Data":{"items":[],"total":0}}`，不发请求——一次性覆盖全部 20 处调用，既避免 404 污染界面，也省网络往返。 ② **页面层补解析**：`openUpdates()` 在 memberId 为空时先调 `resolveOnboardin… |
| REC-014 | 解绑后穿戴设备未从「我的设备」立即移除 | P0 | fixed | ① **服务端统一兜底**（四端一次修好）：`list_devices()` 在 `status` 缺省时加 `MemberDevice.status != "revoked"`，即默认只返回 `active` + `pending`；需要查历史/审计时显式传 `status=revoked`。 ② **Android 清理补全**：`DevicesActivity.finishUnbind()`… |
| ESP-033 | claw4 死机：上下文注入性能回归，公共知识库单次 23.6 秒拖垮整轮 | P0 | fixed | ① 5 项注入改为**并发**（`asyncio.gather`），耗时取最慢一项而非累加； ② 每项加**硬超时**（评分 2.5s / 定位 1.2s / 准则 1.5s / 私库 1.5s），整体再加 **4 秒总预算**兜底，超时就用已拿到的部分； ③ **复用已有 `_full`**（成员档案段已取过 `get_full_record`），消除重复重查询； ④ **移除 live con… |
| VOICE-004 | 唤醒后分析类回复缓慢（8–12s）且中途截断：SSE 响应头被前置取数与整段生成拖住，播放层硬上限 3 句/220 字 | P0 | fixed | 后端：`dialog_voice_bridge._stream_answer` 新增 `on_sentence` 逐句回调（首句放宽到逗号且≥6 字，完整文本仍返回用于落库）；`answer_through_dialog` 透传 `on_sentence` 并合并只有【标题】的短句；`xiaozhi_gateway` 详细模式改为逐句 TTS，MCP 主线补发 `tts start`；`voice… |
| VOICE-005 | 常驻唤醒服务跑几天后 token 过期：TTS/ASR 401 后整句静默跳过，表现为「唤醒后 5–10 分钟才回复/中途停住」 | P0 | fixed | `ServerTts`：token 改为 `volatile` + `updateToken()`；`fetch()` 对 401/403 抛 `AuthError`，捕获后 `ApiClient.refreshAccessToken()` 刷新并重试同一句（只重试一次）。 `WakeWordService.chatTurnStream()`：401/403 时刷新 token、更新 `Serve… |
| ESP-034 | claw4 运行 6.75 小时后 UI 卡死：内存 211KB→60KB 无保护 + 电量计离线不自愈 | P0 | fixed | **固件已改并烧录验证**（`build/xiaozhi.bin` 8571712 字节，`Hash of data verified`）： ① **低内存分级保护**（`metalio-claw-4.cc` 系统监控）：`free < 80KB` 连续 3 次 → WARN + `lv_image_cache_drop(nullptr)` 释放图片缓存；`free < 50KB` 连续 3 次 … |
| CHAT-023 | 手机端/ESP 分析问句先跑完整本地漏斗再被丢弃：preanswer 白等 2–5 秒 | P1 | fixed | 安全闸门之后立即判断：含「分析/评估/解读」且 `analysis_scope.is_care_analysis_query()` 为真 → 直接返回空，交给模型链路。「我的体检报告怎么样」「我的舌象记录」这类查询句行为完全不变（不含显式分析动作）。 |
| ESP-035 | 分析类一律掉回 plain query：xiaozhi_mcp 新版而 dialog_voice_bridge 旧版（on_sentence 签名不匹配） | P0 | fixed | 用户报「一直回答中、没声音，又出现老毛病」。MCP 日志：`WARNING analysis detect failed: answer_through_dialog() got an unexpected keyword argument 'on_sentence'` → 异常被吞 → `plain query, no model path` → 3.4 秒空答。**根因：部署不完整（跨文件签名不匹配）**——容器实测 `xiaozhi_mcp.py` 含 `on_sentence` 3 次（新版会传参），而 `dialog_voice_bridge.py` 在宿主机/backend/mcp/worker **全部 0 次**（旧版无此形参）→ `TypeError`。`on_sentence`（逐句流式回调，2026-12-13 新增压首帧延迟）涉及两个文件，当时只部署了调用方。修复：部署 `dialog_voice_bridge.py` 到 backend+worker + 重建 mcp 容器；四处计数统一 13。回归 12 项 PASS：逐句回调 19 句生效；「眼睛疼」6948ms/630 字（原 78ms 空答）、「怎么缓解」8894ms/693 字、「化验分析」6868ms/679 字，无推脱话术。 |
| ESP-036 | 部署一致性门禁：比对本地↔宿主机↔三容器 MD5，系统化防止跨文件漏部署 | P1 | fixed | ESP-035 暴露部署流程漏洞：`deploy_backend_fix.py` 报 `DEPLOY_DONE` **只代表上传+重建成功，不保证代码一致**。同轮检查还发现 `chat_preanswer_service.py`（分析短路优化，省 2–5s）与 `voice_controller.py`（**on_sentence TypeError 向后兼容兜底**，另一路已预见此坑）各有 17/20 行未上生产——若后者在，本次事故不会发生。修复：新增 `check_deploy_consistency.py` 比对**五处**（本地/宿主机/backend/worker/xiaozhi-mcp）MD5，`--critical` 查 10 个跨文件签名文件，退出码可作门禁；新增 `release_gate_deploy_consistency.py` 包装为 `DEPLOY_CONSISTENCY_GATE`。首次运行即抓到 2 个真实遗漏，部署后 PASS。AGENTS.md 已固化：部署后必跑该门禁、`DEPLOY_DONE`≠代码一致、跨文件签名改动必须整组部署。 |
| ESP-037 | 官方 OTA 主线「首败即切网关」：3/6/12 快重试与 NVS 兜底在真实故障下从未执行 | P1 | fixed | 改为：失败先累计 `retry_count`，<3 次仍打官方；满 3 次优先 `RestoreWebsocketConfigFromNvs()` 用缓存开机；**只有**无缓存且当前仍是官方域名时才显式降级一次到网关（日志写明 last err 与 switch to gateway 原因）；已在网关且无缓存则保持 30s 慢重试，永不放弃。 |
| REC-015 | iOS 无法随 Android/Harmony 一起发布：TestFlight 通道从未成功 | P0 | blocked | 本轮已完成力所能及的部分： ① iOS 建档四步改动已提交并推送（commit `318d2fc`，build 33）； ② 触发 `ios.yml` 并通过 **模拟器编译验证**：`ci-logs/last-build.log` 含本次 `OnboardingView.swift` 编译记录且 `** BUILD SUCCEEDED **`； ③ 已打并推送 tag `ios-v1.0.50`… |
| WEAR-009 | iOS 穿戴自动同步：设备「已连接」时直接 return，5 分钟刷新不成立 | P0 | in_progress | 待修：把早退条件改为「距 `lastSyncAt` < FRESH_MS（5min）才跳过」，已连接也要 readSnapshot + upload；断连分支只负责重连，不能替代同步。对齐 `RingAutoSync.ets:101-107` 的 gate 顺序（先判新鲜度，再判连接）。 |
| WEAR-010 | iOS 电量时间戳从未写入，首页恒显示「旧值 X%」 | P1 | in_progress | 待修：在写 pct 的同一处补 `UserDefaults.set(Date().timeIntervalSince1970, forKey:"wearable_battery_at")`；并区分 `isPercent=false` 的情况（CoolWear `deviceElectricity()` 未判百分比，`CoolWearWearableService.swift:93-96,144` … |
| PAGE-002 | 鸿蒙缺「家人实时位置请求」入口（接口已就绪未调用） | P1 | in_progress | 待修：在 elderLocationView 增加「实时查询」按钮 + 3s 轮询，复用已就绪的 Api 方法。 |
| PAGE-003 | 鸿蒙「沟通记录」不能分享（Android 有分享，鸿蒙只读） | P1 | in_progress | 待修：加 `systemShare` 分享按钮（`Index.ets:26` 已 import，`:9464-9472` 有用法样板）。 |
| PAGE-004 | 个人知识库缺上传/删除/分享：鸿蒙只有提问+笔记，iOS 文案写「去 Android 上传」 | P1 | in_progress | 待修：Harmony 加 `picker.DocumentViewPicker`（`Index.ets:2920` 已有样板）+ 删除；iOS 至少去掉「去 Android 上传」文案并给出可执行路径。 |
| PAGE-005 | iOS 缺「就医转介单」与「沟通记录」页 | P1 | in_progress | 待修：新增两页并对齐 Android 字段与分享动作。 |
| PAGE-006 | iOS 家人留言只能读不能发 | P1 | in_progress | 待修：补输入 + POST，与两端同接口。 |
| PAGE-007 | 鸿蒙问询历史无删除；心电图页缺重测/分享/重新生成解读 | P1 | in_progress | 待修：历史页加删除按钮并刷新；ECG 页补三个动作（分享复用 systemShare）。 |
| PAGE-008 | iOS「更多指标」缺 11 项（MET/血糖/EDA/体脂/体水分/肌肉量/骨量/蛋白质/呼吸率/睡眠呼吸暂停/心电记录） | P2 | in_progress | 待修：补齐 `MetricKey` 与对应详情路由。 |
| I18N-002 | 鸿蒙建档/权限页 26 条硬编码中文 + 18 条中文 placeholder；iOS 353 处裸中文 | P1 | in_progress | 待修：Harmony 迁到 `$r('app.string.*')`；iOS 迁到 `L10n.t`。 |
| TEXT-001 | Android 约 20 处裸 optString 直接 setText（未过 DisplayText.clean） | P2 | in_progress | 待修：统一包一层 `DisplayText.clean(...)`。 |
| REC-016 | 解绑/恢复出厂后设备密码未重置，下次连接会用旧密码而失败 | P0 | fixed | 把密码生命周期补成完整闭环（设置 → 使用 → 解绑清理 → 再绑定强制重设）： ① **后端解绑清理**：`confirm_unbind()` 在置 `revoked` 时，从 `device_meta` 里 `pop("device_pwd")`，并写 `pwd_reset_on_unbind` 时间戳便于追踪；**无论 clear_result 是 cleared 还是 unsupporte… |
| REC-017 | 设置穿戴设备新密码总是失败（三端同源） | P0 | fixed | 真机日志 `modifyDevicePwd write=0` 后立刻 `pwd status=CHECK_FAIL → SETTING_FAIL`。根因：**三端都直接调 SDK 设置密码接口，没先用当前密码校验建立会话**（Veepoo 要求先 type 0 认证，再 type 1 写入）。修复：安卓 `writeToDevice` 拆两步（confirmDevicePwd 通过才 modifyDevicePwd）；鸿蒙 `setDevicePassword(password, currentPwd)` 先 `verifyDevicePassword`；iOS `setPassword` 先 `verifyPassword`，由 Hub 注入 currentPassword。三端编译均通过（iOS CI BUILD SUCCEEDED）。 |
| REC-018 | 连接后未校验密码状态，密码不符仍当连上（三端同源） | P0 | fixed | 用户指定流程：点连接 → 0000 通过则弹设新密码 → 完成进「我的设备」；非 0000 则邀请输入绑定密码。三端旧实现都**不判密码结果**：安卓 `onPwdDataChange` 不读 `getmStatus()`（CHECK_FAIL 也当连上）；鸿蒙 `ringConnect` 完全没校验；iOS `connect()` 同样没校验。修复：安卓按 `CHECK_AND_TIME_SUCCESS/CHECK_SUCCESS/CHECK_FAIL` 分支 + `showEnterPasswordDialog`；鸿蒙 `verifyDevicePassword` + `bindingPwdMode` 单输入框；iOS 协议新增 `verifyPassword`（四实现补齐）+ `showBindingPassword` alert。三端编译均通过（iOS CI BUILD SUCCEEDED）。 |
| REC-022 | 点连接直接绑定成功，跳过输入/设置密码 | P0 | fixed | 两缺陷叠加：① `confirmVeepooPassword` 从不先试 0000，直接用本地缓存一次性校验；② `promptDevicePasswordOnce` 被 `DevicePwdStore.isConfigured()` 短路（本地残留 4383）→ 设置页根本不弹（日志 `confirmDevicePwd start (custom=true)` 后直接 `readAndSync`）。修复：改为**0000 → 本地缓存 → 邀请输入**三级回退；新增 `bindJustCompleted` 使「主动点连接完成的绑定必定弹设置页」，仅启动补设巡检可跳过；K6 等无密码机型经 `WearableProfile.requiresPassword()` 分流（不写固件、只存账号，UI 保持一致）。真机已验证设置页正确弹出。 |
| REC-029 | 穿戴设备身份跨厂商混淆 | P0 | fixed | 真机证据：IZ18 的 MAC 下 `display_name=QW800`、`profile_id=coolwear_k6`，界面显示「CoolWear K6 手环 · 已绑定 · EA:53:FE:52:50:28」。三层根因：① 同一 Activity 混装 Veepoo/玉成且共用单值 `connectingMac`；② `RingDeviceStore`/`RingConnectionState`/`k6_connection` 为全局单值，多厂商共用；③ `capture()` 整份快照复制，把上一台身份套到新 MAC。修复：三端新增 `DeviceIdentity`（platform/profileId/name **按 MAC 分槽**），`requiresPassword(mac)` 成为「是否走密码流程」唯一判定（仅 veepoo）；`capture()` 仅在 store.mac==目标 mac 时沿用身份；身份读取改用 `WearableProfiles.currentDisplayName()`（按 MAC 优先）。三端编译均通过；本地密码缓存已验证按 MAC 隔离。 |
| REC-030 | IZ18 深度休眠时不广播 BLE，绑定/解绑无响应 | P1 | mitigated | 真机观测 13 次采样 **0 次**发现 IZ18，同时段 QW800/V80/Smart band 均正常；直接按 MAC 连接 20 秒零回调（`connect timeout, no callback`）。排查：蓝牙开关正常、权限已授予、系统栈留有历史记录但设备不在广播；重启蓝牙 12:07 曾恢复、12:21 已无效 → **设备固件低功耗策略，非 App 缺陷**。BLE 协议上 Central 无法唤醒已停止 advertising 的 Peripheral。已做三道兜底：20 秒超时明确提示「放充电器 10–15 秒」、后台 5 分钟自动重连、休眠/密码错/被占用三类文案区分。恢复方式：充电器、佩戴走动、按键唤醒。 |
| VOICE-006 | 分析回答丢失全部个人数据（“我这边没有您的血压记录/睡眠记录”）：_live_daily_context 内外两层 4s 超时相等被取消 | P0 | fixed | 1) 外层超时 4.0s → **12.0s**（`voice_controller.py:4121` 文字流 / `:3243` companion），    远大于内层 4s 预算，只有真卡死才放弃，且超时单独打 warning（区分“超时”与“真错”）； 2) `_build_profile_text()` 改为**四段独立 try + 独立超时**（档案 8s / 记忆 3s / 实时上下… |
| VOICE-007 | 生产 /companion/stream 分析链路 127ms 返回 error：on_sentence 跨文件改动导致新旧版本不一致即全挂 | P0 | fixed | 在两个调用点加**向后兼容降级**（不掩盖真实错误）： 1) `voice_controller.py` 的 `_producer()`：    `except TypeError as exc:` → `if "on_sentence" not in str(exc): raise`，    否则打 warning 后**不带回调再调一次**（退化为“整段生成后一次性下发”，慢但一定给出答案）；… |

，每餐空一行。 |
| UI-007 | 长文本挤成一团，段落之间没有空行 | P2 | fixed | 新增 DisplayText.paragraphs（逐行trim、

分段、≤14字短行豁免）；接入 NativeUi.text、ChatAdapter、HomeFragment三餐/运动/其他、CareFragment、TongueActivity；首检报告标题后加空行。 |
| UI-008 | 血压14天基线折线没有日期 | P2 | fixed | 新增 setDates/setDateColor，在折线上方留14dp画首/中/尾日期(MM/dd)，颜色用care_muted避免与预警橙混淆；图高96→110dp；HomeFragment 从 series[*].date 收集。 |
| CARE-009 | 今日首检后台完成无语音提醒 | P2 | fixed | finish() 增加 speakResult()：成功/失败各播一句，走 ReminderVoiceService 与语音开关；仍不弹通知。 |
| DOC-001 | 上传体检PDF后只显示未识别指标，血常规/肝肾功能缺失 | P0 | fixed | _RANGE/_REF_AFTER 支持～〜–—－ー；单边阈值＞/≤/≥落ref_low/ref_high；乙肝阴性\|\|<0.9判读串取阈值；单位支持*10^9/L；新增detect_section+26类SECTION_KEYWORDS按小节归类；过滤超声影像描述与M型行；阳性/阴性不作指标名；_append_missing_checkup_items 同名指标刷新 category/ref… |
| ESP-008 | ESP 查询类要 3-5 秒才回：每次唤醒都重建 WSS 通道，握手 1.0s/4.1-4.4s 两档抖动 | P0 | in_progress | 方向：①待命期保持或预开通道，唤醒即发音频不等握手（E-Ink4 已有 re-preload 思路，Claw4 的 ParkVoiceUiProtocol 方向相反需改）；②把 P4 备份线上的首音优化 cherry-pick 回主线（2da88e8/665f835/0caddf3/e7d2ae2/1578dbf/a6c71f4/1c6f668/4f5b175）；③TTS 首包下发前先发 tts … |
| ESP-009 | ESP 分析类要 10 秒：取数串行 + 详细模式 LLM 非流式 + 知识库预查白等 2.5s 后丢弃 | P0 | fixed | 已改（2026-12-12 复核）：① 五路取数改 asyncio.gather 并行 + CONTEXT_BUDGET_SECONDS=6.0 总预算，超时用部分上下文继续（dialog_voice_bridge.py:53/269-291）；② 详细/简短统一走直连 LLM 的 astream 流式，不再用 ainvoke 等整段（dialog_voice_bridge.py:323/97-1… |
| ESP-010 | P4 的 33 条首音/唤醒优化只存在于 kang-latest-ui，main 与 s3-185b 都没有 | P1 | in_progress | 不要把 kang-latest-ui 整体 merge（UI 与 s3-185b 圆屏适配会冲突）；按首音/唤醒/联网相关挑 8 条 cherry-pick 到 main：2da88e8、665f835、0caddf3、e7d2ae2、1578dbf、a6c71f4、1c6f668、4f5b175。本轮仅定位，未改分支。 |
| DOC-002 | 重复上传的体检文档重复显示且长期卡在解析中 | P1 | fixed | _heal_stale_document：parsing 超 15 分钟标记 failed 并给重新解析提示；_dedupe_documents：同名+同大小+exam/report 只保留最新一条；清理该账号 4/27 PDF 的 8 条重复（保留 1 条）。 |
| DOC-003 | 历史检验报告/影像报告解析为0项或参考范围缺失 | P0 | fixed | 剥☆★△▲◇◆□■；_RANGE/_REF_AFTER 支持--并归一—－；单位匹配前剥离↑↓；允许成对括号名称；新增 extract_imaging_items 抽检查项目/影像诊断/影像所见并压中文间空格；日期识别前压空格；_metadata_line 命中但可解析出指标时不跳过。 |
| DOC-004 | 客户端检查报告不显示识别出的指标明细 | P0 | fixed | 新增 buildCheckupItemsView/buildCheckupItemRow：按分类分组、显示指标名/值/单位/参考范围，异常橙色并加↑↓，ref_text 缺失时用 ref_low/ref_high 回退。 |
| DOC-005 | 体检记录/检查报告分卡各自排序，未混合按日期 | P1 | fixed | 删除两张卡，新增 buildAllCheckupsCard：合并全部 checkups 按 checkup_date 倒序（同日按 created_at），未标日期排最后；标题统一「检查记录」。 |
| DOC-006 | 影像/超声报告显示未识别指标且摘要为报告正文 | P1 | fixed | report_summary 无结论时为 null；新增 _clean_summary（压空格/只留结论片段）与 _summary_from_imaging_items（检查项目+影像诊断）；checkup_analysis_service 新增 _has_imaging_findings，unknown+影像类改为影像说明文案；客户端影像明细标「影像描述」，无指标 unknown 标「无量化指标… |
| ESP-011 | 分析类回答被流式早退截断，内容粗糙不全面（700字被砍到166字） | P0 | fixed | ① 流式改为**完整收完**（budget=30s 仅作安全阀，正常 6-7s 不触发），删除首句早退逻辑；② max_tokens 380→700；③ 输出要求改为六段结构（结论/数据依据/档案与检查/可能原因/今天可执行/复测与边界），总长 400–480 字，每部分精炼；④ 在 answer_style.MASTER_ANSWER_SUFFIX 增加「全局强制·严禁截断分析内容」段落，覆盖所… |
| ESP-012 | 问睡眠深睡/浅睡答“查不到”：分期明细存在 value_text 却被只取总时长丢掉 | P0 | fixed | ① sleep_insight.describe() 增加 stage_text/stage_at 字段（11 处 return 全部带出）；② summarize() 增加 stage_text/stage_at（按醒来时间取最新一段）；③ 新增 voice_controller._spoken_sleep_stages() 把「1h 35m」转成「1小时35分钟」；④ _sleep_windo… |
| ESP-013 | 所有数据必须可深入查询/下钻：最高最低平均趋势跨天范围原先都只回当前值 | P0 | fixed | 新增 service/metric_drilldown.py 统一下钻引擎：① detect_metric 识别 11 类指标别名；② detect_range 支持今天/昨天/前天/近N天/本周/上周/本月/昨晚；③ detect_agg 支持最新/最高/最低/平均/合计/趋势；④ 血压按 value_text 解析收缩/舒张成对播报（不再播单值平均 114.528）；⑤ 睡眠分期参与聚合（最高… |
| ESP-014 | 问「刚才去哪了/今天的行程」答查不到：问询链路从未接入定位数据 | P0 | fixed | 新增 `service/location_query.py`：按时间范围读定位记录、按地点归并停留段、区分「刚才在哪」与「今天的行程」两种答法、无数据回退最近 24 小时不谎报；接入 `chat_preanswer_service`（在数据类查询之前）；`xiaozhi_mcp._warm_answer_stack` 增加 `location_query.warmup()`，把首次导入与 DB 往… |
| ESP-015 | 问「我的舌象记录」返回空：含分析词被误判为分析类 | P0 | fixed | `analysis_scope.is_care_analysis_query` 增加两条前置排除：① 含「记录/报告/档案/历史/最近一次/查一下/有没有」等**查记录**措辞，且没有真正的分析动词（分析/评估/原因/为什么/建议/严重）→ 按数据查询处理；② 含「多少/几次/多久」等数量词且无分析动词 → 按查询处理。 |
| ESP-016 | `_spoken_text` 函数在生产代码中缺失，问用药类问句抛 NameError | P0 | fixed | 按 2026-11-28 备份中的原始实现补回该函数（去 Markdown/编号/表情/URL，换行转顿号）。 |
| ESP-017 | 简短模式落到 Agent 链路导致答非所问（问头痛/睡眠却答“骨折请拨打120”） | P0 | fixed | ① `dialog_voice_bridge` 两种模式统一走直连 LLM（`if True:` 取代 `if detail:`），区别只体现在输出规格；② 详细模式强制 6 段【】标题、400–480 字，简短模式 2–3 句 120–160 字且仍须含个人数据与建议；③ 两种模式都加「聚焦纪律」；④ 新增 `_normalize_detail_sections()` 把「一、结论」「**结论*… |
| DEV-002 | 非本程序 App 可用出厂密码 0000 连接已绑定的穿戴设备 | P0 | fixed | 首次绑定后强制设置 4 位新密码并写入固件：后端新增 device_meta.device_pwd 存取与 /devices/{id}/password、/devices/password-pending 接口；Android DevicePwdStore+DevicePwdSetupActivity+DevicePwdGuard（modifyDevicePwd），连接改用存储密码；Harmony… |
| DEV-003 | 穿戴设备未设密码时缺少持续提醒 | P1 | fixed | 三端各加 4 小时巡检：Android DevicePwdReminder+DevicePwdAlarmReceiver（AlarmManager.setAndAllowWhileIdle）；HarmonyOS RingSync.startDevicePwdWatcher（setInterval）；iOS DevicePwdWatcher（Task 循环）。查 /devices/password-… |
| PERM-001 | 新安装后未引导配置必要权限 | P1 | fixed | Android 新增 PermissionSetupActivity：10 项权限逐项显示状态+一键申请+完成标记，MainActivity.onCreate 判断 needsSetup 先跳转。iOS 新增 PermissionSetupView + PermissionSetupState，RootView 用 sheet 首启弹出且不可下滑关闭。 |
| KB-001 | 每日知识采集实际每 30 分钟跑一次（当天只跑一次的去重占位写不进库） | P0 | fixed | worker/tasks.py 新增模块级常驻事件循环 run_async()（new_event_loop + run_until_complete，不关闭循环），把 tasks.py 内全部 asyncio.run 桥接点改为 run_async（harvest/archive/alert/profile 四条链路）。 |
| ESP-018 | 问句等待期间全程静默致设备端超时截断；取数阶段遇事件循环阻塞可拖到 15 秒 | P0 | fixed | 【固件侧，方案 A】`ScheduleRecordPad` 从“只对记录类垫句”扩展为通用等待垫句：记录类 1.2 秒、其它问句 3.0 秒，只说一次，收到 TTS start 立刻取消；新增 `IsFillerUtterance()` 过滤“这个/那个/嗯/喂”等填充语与 ≤2 汉字噪声，避免环境噪声反复触发；复用现有 `assets/common/record_wait.ogg`（本机无 ff… |
| PERF-001 | 手机端语音问答延迟 3-5 秒（比 ESP 慢） | P0 | fixed | pipeline.py 新增 _store_search_async 并把 find_entities/search/detect_books/book_titles/related 全部改 asyncio.to_thread。多 worker 方案因每 worker 重复加载 36 万文档 KB 索引导致 OOM，已回滚 main.py 并保留备份。 |
| VOICE-002 | 手机端语音未使用 Qwen 优先，全部走腾讯 TTS | P1 | reverted | 曾改为 QWEN_VOICE_PILOT=true，但 VOICE-003 证实 Qwen Live 端点只接受音频输入、唤醒前那句话不在音频流里，文本事件全无效并导致 365 秒超时；2026-12-12 已**回退为 false**（WakeWordService.java:661），并保留 qwenEligible 边界。要重开必须先实现“把唤醒音频转发给 Qwen”，不是改一个常量。 |
| PERM-002 | 权限页只能应用内申请，无法直达系统设置 | P1 | fixed | Android 重写权限页：每项未开启可点击直达 ACTION_APPLICATION_DETAILS_SETTINGS、新增「打开本应用系统权限设置」「打开系统通知设置」、用 shouldShowRequestPermissionRationale + asked 标记识别永久拒绝、onResume 自动刷新。HarmonyOS 新增 permissionSetupView（checkAcces… |
| PERF-002 | 手机端回答问题慢、长时间无回复（单 worker 串行排队） | P0 | fixed | 改 gunicorn + uvicorn.workers.UvicornWorker + --preload：master 加载 KB 一次，fork 出的 worker 通过写时复制共享内存。workers=3，内存 857MB/3.5GB。同时 /voice/qwen 的上下文预取从建连前串行改为建连后后台并发加载。 |
| PERF-003 | 首页问候副标题改版后仍显示旧文案（时段缓存未失效） | P1 | fixed | 缓存 life_text 不含「今日卦象」时视为过期，强制重新请求。 |
| ESP-019 | 小智官方 MCP 主线失效：语音落到自有网关的 Qwen/腾讯 TTS；空闲省电关麦导致设备喊不应 | P0 | fixed | ① OTA 恢复官方主线优先：`GetCheckVersionUrl()` 默认 `https://api.tenclass.net/xiaozhi/ota/`，NVS 里残留的自有网关地址自动迁回官方；`CheckNewVersion` 官方失败时才显式降级到自有网关（日志 `switch to gateway`），并保留 NVS 上次成功配置兜底；删除「非自有域名即 EraseAll」的 mq… |
| VOICE-003 | Qwen 语音问完无回应，6-10 分钟后才报超时 | P0 | fixed | 1) 后端不再向 Qwen 转发文本，仅在本地记录用于落库（用户语音已在音频流里）。2) Android 分流：qwenEligible 只对空首句（纯唤醒）返回 true；纯唤醒先腾讯说“我在”再交给 Qwen 实时对话；首句带问题的轮次走既有确定性链路。 3) 个人上下文改为 Redis 缓存 10 分钟 + 限时 2.5s 加载：首次超时用基础指令先建连，后台补写缓存，第二次起命中 4858… |
| BP-001 | 血压个人校准只在手机端生效：ESP 小智 MCP / Web / 分析链路仍播报穿戴原始值 | P0 | fixed | ① `bp_calibration_store` 增加统一工具：`offsets/has_calibration/adjust_pair/calibrate_labeled_text/calibrate_bare_bp_text/calibration_note/apply_to_types/apply_to_bp_latest/resolve/load_calibration_cached(60… |
| FORTUNE-001 | 首页副标题显示「今日卦象」，用户要求只显示今日运势、不得提卦象 | P2 | fixed | 输出改为 `今日运势：<白话建议>；<个性化提示>`；卦名只作内部稳定取象不进文案；带卦辞原文的意象统一改写为白话运势；Android 缓存判定改为不含「今日运势」或含「卦象」即强制刷新。 |
| MCP-002 | 小智 MCP 用硬编码默认账号兜底，多设备场景会把 A 的数据答给 B | P0 | fixed | 默认常量只作历史测试 ID 保留，不再参与身份解析；只有**显式配置** XIAOZHI_MCP_ACCOUNT_ID + XIAOZHI_MCP_MEMBER_ID 才允许单人环境兜底。绑定表为空 / 多归属且缺 deviceId 时一律 return 空身份 → 回“这个设备还没有绑定到家庭”。预热阶段同样不再借用默认账号：没有唯一归属就跳过账号级预热。 |
| ESP-020 | 小智 MCP 预查公共知识库后丢弃，同一轮重复检索且第一次纯等待 | P1 | fixed | 把已查到的 KB 通过 extra_context 传给 answer_through_dialog 并注入 system prompt；桥接新增 _self_public_kb()，**仅在调用方没给时**才自查，保证一轮只有一份 KB。 |
| ESP-021 | 症状兜底不可达：symptom_q 是死变量，build_symptom_answer 写在 return 之后 | P0 | fixed | 不含“分析”的症状句在确定性链路末尾先给 build_symptom_answer 症状卡（含红旗/就医边界）；含“分析”的症状句把 symptom_fallback=True 传入对话链路，模型空答时再用症状卡兜底。 |
| CHAT-021 | 语音记录保存失败仍播“好的，已帮您记录并存档” | P0 | fixed | 失败分支显式改写 reply_text/confirmation_text 为“这次没有记录成功，请再说一次。”，并置 needs_ai_chat=False（不得转 LLM 掩盖失败）。 |
| DAILY-002 | 每日汇总用 naive UTC 日界，本地 00:00–08:00 的数据被算到前一天 | P0 | fixed | 新增 daily_report_service.local_day_bounds(day)（Asia/Shanghai → naive UTC 半开区间），替换检查/文档/健康事件/问询四处日界，以及穿戴 metrics_summary 的 start_at/end_at。实测 2026-12-12 得到 12-11T16:00..12-12T16:00（正好 24h）。 |
| BP-002 | 血压校准客户端未统一以服务端为准（Harmony/iOS 只本地存，Web 无入口） | P1 | fixed | 2026-12-13 四端落地，服务端 `member_bp_calibrations` 为唯一事实来源： ① Harmony `services/BpCalibration.ets` 新增 `syncToServer/syncIfCalibrated`，`save()`/`clear()` 后 PUT `/records/members/{id}/bp-calibration`（clear 传 … |
| DEV-004 | 解绑并清除设备数据：必须区分五种回执，不得一律显示“已清除” | P1 | fixed | 后端 `POST /devices/unbind/prepare` 返回 `clear_supported/clear_method` 并签发 300s 一次性 `clear_token`；`confirm` 接收五档 `clear_result`（cleared/write_failed/no_response/unsupported/not_attempted）并写 `device_unbin… |
| DATA-006 | 首页三餐复盘未带本地日期，服务端按 UTC 判“今天”会串天 | P1 | fixed | 按手机本地日期拼 `?date=yyyy-MM-dd`（与 DailyReportActivity 一致）；接口本就支持 `date` 查询参数。 |
| UI-009 | AI 康养准则卡每次重建都无条件请求，重复触发 AI 分析 | P1 | fixed | 请求前加 `AiSlotCache.isCurrentSlot(KIND_GUIDANCE)` 门禁；请求成功后 `AiSlotCache.markCurrent` 记录快照所属 slot（否则永不命中）。 |
| UI-010 | 后端动态文本未过 DisplayText 清洗（裸 optString 直出） | P2 | fixed | 两处改为 `DisplayText.clean` / `DisplayText.paragraphs` 后再 setText。 |
| UI-011 | 长辈模式把康养准则正文设为 GONE，与「功能不隐藏」字面冲突 | P2 | accepted | **产品决策：允许收起，但必须保留入口**（首页保留「今日方案」按钮可进入完整内容）。已在 AGENTS.md 把该条写成例外：“长 AI 建议收起但保留今日方案入口（收起≠删除）”。这不是代码缺陷，是规则文案与体验取舍的统一。 |
| DEV-005 | 戒指页 ECG 入口仍用 ecgNativeAvailable 显隐 | P1 | fixed | 只按 profile 能力位 `caps.supports("ecg")` 判断；native 加载失败由 EcgMeasureActivity 明确报错。 |
| AI-005 | 健康评分按记录条数/事件数抬分，且 archive 响应缺 tone | P2 | fixed | monitoring_score 改为 `60 if (parsed_docs or event_count) else 20`，条数不再影响分值；archive_service 新增 `_score_tone()`（≥80 good / ≥60 fair / 其余 attention）并输出 tone。 |
| CHAT-022 | 时间建议兜底只在 text-stream 生效，/chat 与 ESP 网关只靠 prompt | P2 | fixed | 新增 `_sanitize_time_text()` 并接到 /chat/generate 出口（content/reply 双字段）、ESP speak_text 播报前、voice_controller 导出；清洗失败原样返回，绝不丢答案。 |
| AI-006 | Agent 链路上下文过轻：缺时间/舌象/检查/知识库 | P2 | fixed | 改为优先复用 voice_controller._live_daily_context（含时间/舌象/最近检查/公共+个人知识库），失败才退回轻量版；该阶段拿不到问句故 query 传空串（只有按问题检索知识库一段依赖它）。 |
| NOTIFY-002 | Harmony 通知路由缺 sos / family_analysis / reminder 分支 | P2 | fixed | 补 `sos → sos`、`family_analysis → familyAlerts`、`reminder/task_due → goals`，对齐 Android/iOS。 |
| WEAR-004 | 健康数据（尤其步数）数值不对：换绑后历史丢失、累计播成最后一条、UTC 分日、查询静默截断 | P0 | fixed | ① 新增 device_service.resolve_device_scope()：按 MAC（normalize_device_scope_key）把同一台物理设备的历次绑定行（含 revoked）合并为一个可见范围，不同 MAC 仍隔离；summary/query_metrics/daily_series 全部走该口径，响应新增 device_scope{device_id,mac,row_… |
| WEAR-005 | 设备端当日计数重置时整日累计被当增量重复上报（历史日出现虚高） | P1 | monitoring | WEAR-004 已修「读口径」（换绑合并、合计播报、本地日、截断），客户端重置检测与历史数据清理属待办： ① 客户端：设备计数重置时以「新累计 - 0」为基线并落 device_reset 标记，同一天多次重置只允许一次整日累计补报； ② 历史数据：异常日仅在用户确认后清理，不擅自动用户数据。 **已核实不是缺陷的部分**：11-30 的 4 条负值记录（-6434 步）是 `RingSyncM… |
| WEAR-006 | 穿戴电量长期显示 80% 以上（一周不充电也不掉）、同步不及时、下钻页与首页不是同一刷新机制 | P0 | fixed | ① Android 新增 WearableBattery（唯一可信度判定：fresh/aging/stale/suspect/unknown + charging/percentMode/level/dropAt），RingReader 严格区分 percent 与 0–4 档位，档位不再冒充百分比；RingDeviceStore 增 battery_percent_mode / battery_… |
| ESP-022 | I2C 总线并发未全局加锁：clear bus failed 刷屏、电量计与触摸持续读失败 | P1 | fixed | ① cx25601n.cc 引入 `i2c_bus_lock.h`，每次总线事务经 `I2cBusGuard` 先取全局 `metalio_i2c_lock`（跨驱动同一把锁）； ② `hw_init_defaults()` 整段默认值初始化在外层持本地锁跑完，避免其他驱动插进「读-改-写」序列中间导致充电寄存器半配置； ③ 因该函数内部会调 `cx25601n_set_vreg_mv()` / … |
| ESP-023 | 今日首检在 ESP 与手机端都查不到：实时上下文与 preanswer 均无首检分支 | P0 | fixed | ① 新增 `service/first_check_context.py`：`build_first_check_context()` 读 `first_check_service.get_day()`，渲染「面象/舌象/风险等级/结论/今日注意」；今日未做时回退最近一次并标注「今日尚未做」，绝不返回“从来没做过”；`_condense_summary()` 把四段式长文压成要点，避免把整篇报告和… |
| WEAR-007 | 电量仍不准（深入）：判定逻辑存在但三处漏口让不可信值绕过、且生产从未写入电量 | P0 | fixed | ① 新增 `service/battery_health.py`（纯计算、无 DB 依赖）作为唯一事实来源：`evaluate_battery(meta, last_sync_at, now)` 五态判定 + `merge_battery_meta()` 入库口径；`device_service.battery_status()` 与 `_merge_battery_meta()` 改为薄封装复用… |
| ESP-024 | ESP 与全端不知道用户姓名/年龄：preanswer 无身份分支、模型上下文只给「称呼」不给年龄 | P0 | fixed | ① 新增 `service/identity_answer.py`：`IDENTITY_PATTERNS` 识别「我叫什么/我是谁/我多大/我几岁/我今年几岁/我姓什么」等，`_NOT_IDENTITY` 排除「我叫你/怎么叫」；`render_identity()` 按问句类型给确定性回答（只问名字→「您叫黄磊」；只问年龄→「您今年 51 岁」；问「我是谁」→「您是黄磊，男，51 岁」），信息缺… |
| ESP-025 | 体质测评/转介包/分享卡 ESP 无落点；分析上下文缺成员档案摘要 | P0 | fixed | ① 新增 `service/care_artifact_answer.py`：`answer_constitution/answer_referral/answer_share_card` + `answer_care_artifact` 分派，接入 `preanswer`，返回 `local_care_artifact`； ② `_live_daily_context()` 在读穿戴之前补注入「… |
| ESP-026 | 数据对象被误判为分析类：「我的舌象怎么样」返回空而「我的舌象记录」正常 | P0 | fixed | ① 从 `_ANALYSIS_MARKERS_STRICT` 移除「舌象」「体质」； ② 新增 `_DATA_OBJECTS`（舌象/舌苔/舌质/舌头/体质/首检/体检/报告/档案/记录/提醒/待办/定位/行踪/转介/分享卡）与 `_ANALYSIS_INTENT`（分析/评估/解读/原因/为什么/怎么回事/怎么看/怎么办/怎么调理/建议/注意事项/要不要紧/严重/危险/正常吗/帮我看看）；`is… |
| WEAR-008 | IZ18 周期性失联：App 读不到数据、设备像死机，重连/放上充电器后立刻恢复 | P1 | monitoring | ① App 侧（已做）：失败立刻断开并走「未连接 → 重新连接」路径，避免假连接死循环；断连时不受 5 分钟新鲜度门控，退避到期即重连；电量与同步状态分别记录，首页「数据过期」横幅带失败原因（`lastFailWhy`），让用户知道是设备没响应而不是 App 卡了。 ② 判定归因（已做）：`WearableBattery` 的 `suspect` 与 `WearableAlertNotifier`… |
| ESP-027 | ESP 回答播到一半突然没有声音，但屏幕仍显示「回答中」（文字继续下发） | P0 | fixed | ① 电源管理不再在「本应正在播放」时关输出：`CheckAndUpdateAudioPowerState()` 增加保护——若 `audio_playback_queue_` 或 `audio_decode_queue_` 非空（说明正在说话），即使 15 秒无输出也**不关闭** codec 输出，只记录 WARN，避免「播一半被静音」。 ② 丢包不再静默：`MqttProtocol` 的 UD… |
| ESP-028 | ESP 播报占位文本「% kangyang_qa...」而非真实回答 | P1 | fixed | 2026-12-13 三道闸门一起加，且都在**设备能听到/看到的最后一环**： ① `xiaozhi_gateway.py` 新增 `is_internal_placeholder` / `strip_internal_placeholders`，覆盖 `% kangyang_qa`、`%s`、`%(name)s`、`kangyang_qa`、`${...}`、`{{...}}`、`{tool}… |
| ESP-029 | 「首检」关键词无条件劫持：所有首检查询都返回「首检提醒没有发出」，从不查记录 | P0 | fixed | `xiaozhi_mcp._answer` 的首检分支改为**先判动作再看是否触发**： ① 用 `chat_preanswer_service._FIRST_CHECK_ACTION_PATTERNS`（祈使句：做一次首检/做下首检/做个首检/开始首检/帮我做首检/帮我拍/来一次首检/拍一张/重新做首检/要拍首检/现在做首检）判定是否为**动作**； ② 只有动作为真才 `_request_fi… |
| ESP-030 | 年龄查不到的真正原因：身份识别靠硬编码句式，模型逐次改写导致永远漏匹配 | P0 | fixed | 把年龄识别从**句式枚举**改为**语序无关的结构判定**： ① 新增 `_normalize()`：剥除标点、空白、语气符号（模型改写会随意增删）； ② 新增 `_AGE_SUBJECT`（年龄/年纪/岁数/年岁，可带「我/今年/的」）与 `_AGE_ASK`（多大/几岁/多少/几/多大年纪…），**两者同时出现即判为年龄问句**——与语序、有无「的」「是」、标点完全无关，覆盖「我今年的年龄是多… |
| REC-009 | 档案里出现「2026-11-23 体检」等不存在的检查日期（上传时间被当化验/体检日期） | P0 | fixed | 重写 `_guess_checkup_date()`（2026-12-12），按优先级+反例排除，绝不退化到上传时间： ① **强标签**（检查日期/采样时间/采集时间/送检日期/报告日期…）必须紧邻在日期**之前**（中文书写习惯 `标签：日期`），避免同句更早的日期沾光抢占；「采样/采集」排在「检验/报告」之前——化验单常「6/28 采集、6/29 报告」，应取来院采样日； ② **上传/UI… |
| ESP-031 | 22 处用户数据域 MCP 查不到；分析上下文缺 5 项（含健康文档 22 份、设备电量） | P0 | fixed | ① 新增 `service/records_qa.py`：12 类资料直答，接入 `preanswer` 返回 `local_record`，并加入 `_DIALOG_EXCLUDED_QUERY_TYPES`（一次性查询不入历史）。每类都**无数据时明确说缺什么 + 去哪补**，绝不返回空串； ② 模型导入按真实模块修正（`voice_models` / `member_preference_m… |
| REC-010 | 建档流程缺少质检：同一份报告可重复建档，日期错误也直接入库 | P0 | fixed | 新增 `service/checkup_quality_gate.py`（纯函数、零 token、不碰 DB），并在 `records_service._create_checkup_with_items()` **写库前**强制调用： **① 内容去重（与日期无关，核心）**    - `content_fingerprint()` 只取报告正文/指标签名/摘要，**刻意排除日期与机构**；  … |
| ESP-032 | 化验单可引用性端到端验证：模型分析确实引用了真实化验值（15/15 通过） | P1 | fixed | ① 修正查询字段为 `value_num` / `value_text`； ② 增加**中文数字归一化**（`cn_to_arabic`）：支持「X点YZ」小数、「一万八千七」口语省略、「三十三点三」多字整数、「乘十的N次方」指数形态，归一后再与真实值比对； ③ 判据区分问题类型：「化验/血脂/肝肾」类必须引用化验值；「综合身体状况」类引用血压/睡眠/步数即算通过（模型据最相关指标回答是正确行为）… |
| REC-011 | 个人建档流程三端不一致（安卓4步/Harmony 4步但内容不同/iOS 仅1屏） | P0 | fixed | ① 新增三端统一规范 `docs/onboarding-parity-spec-2026-12-12.md`，逐字段锁定 4 步的标题、字段、校验范围、按钮行为、提交 JSON 结构与验收清单，作为唯一事实来源（改建档必须先改该文档再三端同步）。 ② **HarmonyOS**：`Index.ets` 的 `onboardingView()` 重写为与 Android 一一对应的 4 步（`onb… |
| REC-012 | 安卓「解绑并清除」提示「无法发起清除：服务暂时不可用」 | P0 | fixed | 把 `if platform == "yucheng" and ios:` 改为 `if primary == "yucheng" and ios:`，使用函数内已定义的 `primary`。 回归要求：`prepare_unbind()` 对任意 device_id 都不得抛 `UnboundLocalError`。 |
| REC-013 | 鸿蒙建档/档案页提示「读取待确认更新失败：HTTP 404 Not Found」 | P0 | fixed | ① **API 层统一防护**：`Api.request()` 检测到路径含 `/members//` 时直接返回空信封 `{"Data":{"items":[],"total":0}}`，不发请求——一次性覆盖全部 20 处调用，既避免 404 污染界面，也省网络往返。 ② **页面层补解析**：`openUpdates()` 在 memberId 为空时先调 `resolveOnboardin… |
| REC-014 | 解绑后穿戴设备未从「我的设备」立即移除 | P0 | fixed | ① **服务端统一兜底**（四端一次修好）：`list_devices()` 在 `status` 缺省时加 `MemberDevice.status != "revoked"`，即默认只返回 `active` + `pending`；需要查历史/审计时显式传 `status=revoked`。 ② **Android 清理补全**：`DevicesActivity.finishUnbind()`… |
| ESP-033 | claw4 死机：上下文注入性能回归，公共知识库单次 23.6 秒拖垮整轮 | P0 | fixed | ① 5 项注入改为**并发**（`asyncio.gather`），耗时取最慢一项而非累加； ② 每项加**硬超时**（评分 2.5s / 定位 1.2s / 准则 1.5s / 私库 1.5s），整体再加 **4 秒总预算**兜底，超时就用已拿到的部分； ③ **复用已有 `_full`**（成员档案段已取过 `get_full_record`），消除重复重查询； ④ **移除 live con… |
| VOICE-004 | 唤醒后分析类回复缓慢（8–12s）且中途截断：SSE 响应头被前置取数与整段生成拖住，播放层硬上限 3 句/220 字 | P0 | fixed | 后端：`dialog_voice_bridge._stream_answer` 新增 `on_sentence` 逐句回调（首句放宽到逗号且≥6 字，完整文本仍返回用于落库）；`answer_through_dialog` 透传 `on_sentence` 并合并只有【标题】的短句；`xiaozhi_gateway` 详细模式改为逐句 TTS，MCP 主线补发 `tts start`；`voice… |
| VOICE-005 | 常驻唤醒服务跑几天后 token 过期：TTS/ASR 401 后整句静默跳过，表现为「唤醒后 5–10 分钟才回复/中途停住」 | P0 | fixed | `ServerTts`：token 改为 `volatile` + `updateToken()`；`fetch()` 对 401/403 抛 `AuthError`，捕获后 `ApiClient.refreshAccessToken()` 刷新并重试同一句（只重试一次）。 `WakeWordService.chatTurnStream()`：401/403 时刷新 token、更新 `Serve… |
| ESP-034 | claw4 运行 6.75 小时后 UI 卡死：内存 211KB→60KB 无保护 + 电量计离线不自愈 | P0 | fixed | 与 ESP-033（回答超时）完全不同，本次是**设备端 UI 卡死**。现场：① 连续运行 24307095ms≈6.75h；② **30 秒内除电量计外零日志**（协议/音频/UI 全静默），但 `CareRing net status online=1` 每 2 秒照打（WiFi 通、独立任务活着 = 显示在线却点不动）；③ **内存仅 60-65KB**（启动时 211KB）→ 6.75h 耗 ~150KB；④ 内核1 CPU 29%→35-52%；⑤ `BQ27220 0x107`（TIMEOUT）连续 11151 次；⑥ 服务器 MCP `ready`/`ping` 正常、CPU 0.10%、`last_call_at` 6h45m 无请求 → 非服务端瓶颈；⑦ coredump 字节与历史一致 → **hang 非 panic**。**两个固件缺陷**：A 无低内存保护（只打印不处置，撑到 LVGL 分配失败才卡死）；B 电量计 `dev_` 一旦非空就永不重新 probe（离线即永久离线）。**已改固件并烧录验证**（`Hash of data verified`）：① 低内存分级保护——`<80KB` 连续3次释放图片缓存，`<50KB` 连续3次 `esp_restart()`；② 电量计 `consecutive>=100` 拆句柄重新 probe（10s 节流），持续 10 分钟报硬件检查。回归：固件含全部新逻辑串；烧录后内存 208KB；**90 秒零错误零告警**（原 11151 次失败）；内存 106KB 零波动；电量 87%/4089mV；online=1。 |
| CHAT-023 | 手机端/ESP 分析问句先跑完整本地漏斗再被丢弃：preanswer 白等 2–5 秒 | P1 | fixed | 安全闸门之后立即判断：含「分析/评估/解读」且 `analysis_scope.is_care_analysis_query()` 为真 → 直接返回空，交给模型链路。「我的体检报告怎么样」「我的舌象记录」这类查询句行为完全不变（不含显式分析动作）。 |
| ESP-035 | 分析类一律掉回 plain query：xiaozhi_mcp 新版而 dialog_voice_bridge 旧版（on_sentence 签名不匹配） | P0 | fixed | 用户报「一直回答中、没声音，又出现老毛病」。MCP 日志：`WARNING analysis detect failed: answer_through_dialog() got an unexpected keyword argument 'on_sentence'` → 异常被吞 → `plain query, no model path` → 3.4 秒空答。**根因：部署不完整（跨文件签名不匹配）**——容器实测 `xiaozhi_mcp.py` 含 `on_sentence` 3 次（新版会传参），而 `dialog_voice_bridge.py` 在宿主机/backend/mcp/worker **全部 0 次**（旧版无此形参）→ `TypeError`。`on_sentence`（逐句流式回调，2026-12-13 新增压首帧延迟）涉及两个文件，当时只部署了调用方。修复：部署 `dialog_voice_bridge.py` 到 backend+worker + 重建 mcp 容器；四处计数统一 13。回归 12 项 PASS：逐句回调 19 句生效；「眼睛疼」6948ms/630 字（原 78ms 空答）、「怎么缓解」8894ms/693 字、「化验分析」6868ms/679 字，无推脱话术。 |
| ESP-036 | 部署一致性门禁：比对本地↔宿主机↔三容器 MD5，系统化防止跨文件漏部署 | P1 | fixed | ESP-035 暴露部署流程漏洞：`deploy_backend_fix.py` 报 `DEPLOY_DONE` **只代表上传+重建成功，不保证代码一致**。同轮检查还发现 `chat_preanswer_service.py`（分析短路优化，省 2–5s）与 `voice_controller.py`（**on_sentence TypeError 向后兼容兜底**，另一路已预见此坑）各有 17/20 行未上生产——若后者在，本次事故不会发生。修复：新增 `check_deploy_consistency.py` 比对**五处**（本地/宿主机/backend/worker/xiaozhi-mcp）MD5，`--critical` 查 10 个跨文件签名文件，退出码可作门禁；新增 `release_gate_deploy_consistency.py` 包装为 `DEPLOY_CONSISTENCY_GATE`。首次运行即抓到 2 个真实遗漏，部署后 PASS。AGENTS.md 已固化：部署后必跑该门禁、`DEPLOY_DONE`≠代码一致、跨文件签名改动必须整组部署。 |
| ESP-037 | 官方 OTA 主线「首败即切网关」：3/6/12 快重试与 NVS 兜底在真实故障下从未执行 | P1 | fixed | 改为：失败先累计 `retry_count`，<3 次仍打官方；满 3 次优先 `RestoreWebsocketConfigFromNvs()` 用缓存开机；**只有**无缓存且当前仍是官方域名时才显式降级一次到网关（日志写明 last err 与 switch to gateway 原因）；已在网关且无缓存则保持 30s 慢重试，永不放弃。 |
| REC-015 | iOS 无法随 Android/Harmony 一起发布：TestFlight 通道从未成功 | P0 | blocked | 本轮已完成力所能及的部分： ① iOS 建档四步改动已提交并推送（commit `318d2fc`，build 33）； ② 触发 `ios.yml` 并通过 **模拟器编译验证**：`ci-logs/last-build.log` 含本次 `OnboardingView.swift` 编译记录且 `** BUILD SUCCEEDED **`； ③ 已打并推送 tag `ios-v1.0.50`… |
| WEAR-009 | iOS 穿戴自动同步：设备「已连接」时直接 return，5 分钟刷新不成立 | P0 | in_progress | 待修：把早退条件改为「距 `lastSyncAt` < FRESH_MS（5min）才跳过」，已连接也要 readSnapshot + upload；断连分支只负责重连，不能替代同步。对齐 `RingAutoSync.ets:101-107` 的 gate 顺序（先判新鲜度，再判连接）。 |
| WEAR-010 | iOS 电量时间戳从未写入，首页恒显示「旧值 X%」 | P1 | in_progress | 待修：在写 pct 的同一处补 `UserDefaults.set(Date().timeIntervalSince1970, forKey:"wearable_battery_at")`；并区分 `isPercent=false` 的情况（CoolWear `deviceElectricity()` 未判百分比，`CoolWearWearableService.swift:93-96,144` … |
| PAGE-002 | 鸿蒙缺「家人实时位置请求」入口（接口已就绪未调用） | P1 | in_progress | 待修：在 elderLocationView 增加「实时查询」按钮 + 3s 轮询，复用已就绪的 Api 方法。 |
| PAGE-003 | 鸿蒙「沟通记录」不能分享（Android 有分享，鸿蒙只读） | P1 | in_progress | 待修：加 `systemShare` 分享按钮（`Index.ets:26` 已 import，`:9464-9472` 有用法样板）。 |
| PAGE-004 | 个人知识库缺上传/删除/分享：鸿蒙只有提问+笔记，iOS 文案写「去 Android 上传」 | P1 | in_progress | 待修：Harmony 加 `picker.DocumentViewPicker`（`Index.ets:2920` 已有样板）+ 删除；iOS 至少去掉「去 Android 上传」文案并给出可执行路径。 |
| PAGE-005 | iOS 缺「就医转介单」与「沟通记录」页 | P1 | in_progress | 待修：新增两页并对齐 Android 字段与分享动作。 |
| PAGE-006 | iOS 家人留言只能读不能发 | P1 | in_progress | 待修：补输入 + POST，与两端同接口。 |
| PAGE-007 | 鸿蒙问询历史无删除；心电图页缺重测/分享/重新生成解读 | P1 | in_progress | 待修：历史页加删除按钮并刷新；ECG 页补三个动作（分享复用 systemShare）。 |
| PAGE-008 | iOS「更多指标」缺 11 项（MET/血糖/EDA/体脂/体水分/肌肉量/骨量/蛋白质/呼吸率/睡眠呼吸暂停/心电记录） | P2 | in_progress | 待修：补齐 `MetricKey` 与对应详情路由。 |
| I18N-002 | 鸿蒙建档/权限页 26 条硬编码中文 + 18 条中文 placeholder；iOS 353 处裸中文 | P1 | in_progress | 待修：Harmony 迁到 `$r('app.string.*')`；iOS 迁到 `L10n.t`。 |
| TEXT-001 | Android 约 20 处裸 optString 直接 setText（未过 DisplayText.clean） | P2 | in_progress | 待修：统一包一层 `DisplayText.clean(...)`。 |
| REC-016 | 解绑/恢复出厂后设备密码未重置，下次连接会用旧密码而失败 | P0 | fixed | 把密码生命周期补成完整闭环（设置 → 使用 → 解绑清理 → 再绑定强制重设）： ① **后端解绑清理**：`confirm_unbind()` 在置 `revoked` 时，从 `device_meta` 里 `pop("device_pwd")`，并写 `pwd_reset_on_unbind` 时间戳便于追踪；**无论 clear_result 是 cleared 还是 unsupporte… |
| VOICE-006 | 分析回答丢失全部个人数据（“我这边没有您的血压记录/睡眠记录”）：_live_daily_context 内外两层 4s 超时相等被取消 | P0 | fixed | 1) 外层超时 4.0s → **12.0s**（`voice_controller.py:4121` 文字流 / `:3243` companion），    远大于内层 4s 预算，只有真卡死才放弃，且超时单独打 warning（区分“超时”与“真错”）； 2) `_build_profile_text()` 改为**四段独立 try + 独立超时**（档案 8s / 记忆 3s / 实时上下… |

，每餐空一行。 |
| UI-007 | 长文本挤成一团，段落之间没有空行 | P2 | fixed | 新增 DisplayText.paragraphs（逐行trim、

分段、≤14字短行豁免）；接入 NativeUi.text、ChatAdapter、HomeFragment三餐/运动/其他、CareFragment、TongueActivity；首检报告标题后加空行。 |
| UI-008 | 血压14天基线折线没有日期 | P2 | fixed | 新增 setDates/setDateColor，在折线上方留14dp画首/中/尾日期(MM/dd)，颜色用care_muted避免与预警橙混淆；图高96→110dp；HomeFragment 从 series[*].date 收集。 |
| CARE-009 | 今日首检后台完成无语音提醒 | P2 | fixed | finish() 增加 speakResult()：成功/失败各播一句，走 ReminderVoiceService 与语音开关；仍不弹通知。 |
| DOC-001 | 上传体检PDF后只显示未识别指标，血常规/肝肾功能缺失 | P0 | fixed | _RANGE/_REF_AFTER 支持～〜–—－ー；单边阈值＞/≤/≥落ref_low/ref_high；乙肝阴性\|\|<0.9判读串取阈值；单位支持*10^9/L；新增detect_section+26类SECTION_KEYWORDS按小节归类；过滤超声影像描述与M型行；阳性/阴性不作指标名；_append_missing_checkup_items 同名指标刷新 category/ref… |
| ESP-008 | ESP 查询类要 3-5 秒才回：每次唤醒都重建 WSS 通道，握手 1.0s/4.1-4.4s 两档抖动 | P0 | in_progress | 方向：①待命期保持或预开通道，唤醒即发音频不等握手（E-Ink4 已有 re-preload 思路，Claw4 的 ParkVoiceUiProtocol 方向相反需改）；②把 P4 备份线上的首音优化 cherry-pick 回主线（2da88e8/665f835/0caddf3/e7d2ae2/1578dbf/a6c71f4/1c6f668/4f5b175）；③TTS 首包下发前先发 tts … |
| ESP-009 | ESP 分析类要 10 秒：取数串行 + 详细模式 LLM 非流式 + 知识库预查白等 2.5s 后丢弃 | P0 | fixed | 已改（2026-12-12 复核）：① 五路取数改 asyncio.gather 并行 + CONTEXT_BUDGET_SECONDS=6.0 总预算，超时用部分上下文继续（dialog_voice_bridge.py:53/269-291）；② 详细/简短统一走直连 LLM 的 astream 流式，不再用 ainvoke 等整段（dialog_voice_bridge.py:323/97-1… |
| ESP-010 | P4 的 33 条首音/唤醒优化只存在于 kang-latest-ui，main 与 s3-185b 都没有 | P1 | in_progress | 不要把 kang-latest-ui 整体 merge（UI 与 s3-185b 圆屏适配会冲突）；按首音/唤醒/联网相关挑 8 条 cherry-pick 到 main：2da88e8、665f835、0caddf3、e7d2ae2、1578dbf、a6c71f4、1c6f668、4f5b175。本轮仅定位，未改分支。 |
| DOC-002 | 重复上传的体检文档重复显示且长期卡在解析中 | P1 | fixed | _heal_stale_document：parsing 超 15 分钟标记 failed 并给重新解析提示；_dedupe_documents：同名+同大小+exam/report 只保留最新一条；清理该账号 4/27 PDF 的 8 条重复（保留 1 条）。 |
| DOC-003 | 历史检验报告/影像报告解析为0项或参考范围缺失 | P0 | fixed | 剥☆★△▲◇◆□■；_RANGE/_REF_AFTER 支持--并归一—－；单位匹配前剥离↑↓；允许成对括号名称；新增 extract_imaging_items 抽检查项目/影像诊断/影像所见并压中文间空格；日期识别前压空格；_metadata_line 命中但可解析出指标时不跳过。 |
| DOC-004 | 客户端检查报告不显示识别出的指标明细 | P0 | fixed | 新增 buildCheckupItemsView/buildCheckupItemRow：按分类分组、显示指标名/值/单位/参考范围，异常橙色并加↑↓，ref_text 缺失时用 ref_low/ref_high 回退。 |
| DOC-005 | 体检记录/检查报告分卡各自排序，未混合按日期 | P1 | fixed | 删除两张卡，新增 buildAllCheckupsCard：合并全部 checkups 按 checkup_date 倒序（同日按 created_at），未标日期排最后；标题统一「检查记录」。 |
| DOC-006 | 影像/超声报告显示未识别指标且摘要为报告正文 | P1 | fixed | report_summary 无结论时为 null；新增 _clean_summary（压空格/只留结论片段）与 _summary_from_imaging_items（检查项目+影像诊断）；checkup_analysis_service 新增 _has_imaging_findings，unknown+影像类改为影像说明文案；客户端影像明细标「影像描述」，无指标 unknown 标「无量化指标… |
| ESP-011 | 分析类回答被流式早退截断，内容粗糙不全面（700字被砍到166字） | P0 | fixed | ① 流式改为**完整收完**（budget=30s 仅作安全阀，正常 6-7s 不触发），删除首句早退逻辑；② max_tokens 380→700；③ 输出要求改为六段结构（结论/数据依据/档案与检查/可能原因/今天可执行/复测与边界），总长 400–480 字，每部分精炼；④ 在 answer_style.MASTER_ANSWER_SUFFIX 增加「全局强制·严禁截断分析内容」段落，覆盖所… |
| ESP-012 | 问睡眠深睡/浅睡答“查不到”：分期明细存在 value_text 却被只取总时长丢掉 | P0 | fixed | ① sleep_insight.describe() 增加 stage_text/stage_at 字段（11 处 return 全部带出）；② summarize() 增加 stage_text/stage_at（按醒来时间取最新一段）；③ 新增 voice_controller._spoken_sleep_stages() 把「1h 35m」转成「1小时35分钟」；④ _sleep_windo… |
| ESP-013 | 所有数据必须可深入查询/下钻：最高最低平均趋势跨天范围原先都只回当前值 | P0 | fixed | 新增 service/metric_drilldown.py 统一下钻引擎：① detect_metric 识别 11 类指标别名；② detect_range 支持今天/昨天/前天/近N天/本周/上周/本月/昨晚；③ detect_agg 支持最新/最高/最低/平均/合计/趋势；④ 血压按 value_text 解析收缩/舒张成对播报（不再播单值平均 114.528）；⑤ 睡眠分期参与聚合（最高… |
| ESP-014 | 问「刚才去哪了/今天的行程」答查不到：问询链路从未接入定位数据 | P0 | fixed | 新增 `service/location_query.py`：按时间范围读定位记录、按地点归并停留段、区分「刚才在哪」与「今天的行程」两种答法、无数据回退最近 24 小时不谎报；接入 `chat_preanswer_service`（在数据类查询之前）；`xiaozhi_mcp._warm_answer_stack` 增加 `location_query.warmup()`，把首次导入与 DB 往… |
| ESP-015 | 问「我的舌象记录」返回空：含分析词被误判为分析类 | P0 | fixed | `analysis_scope.is_care_analysis_query` 增加两条前置排除：① 含「记录/报告/档案/历史/最近一次/查一下/有没有」等**查记录**措辞，且没有真正的分析动词（分析/评估/原因/为什么/建议/严重）→ 按数据查询处理；② 含「多少/几次/多久」等数量词且无分析动词 → 按查询处理。 |
| ESP-016 | `_spoken_text` 函数在生产代码中缺失，问用药类问句抛 NameError | P0 | fixed | 按 2026-11-28 备份中的原始实现补回该函数（去 Markdown/编号/表情/URL，换行转顿号）。 |
| ESP-017 | 简短模式落到 Agent 链路导致答非所问（问头痛/睡眠却答“骨折请拨打120”） | P0 | fixed | ① `dialog_voice_bridge` 两种模式统一走直连 LLM（`if True:` 取代 `if detail:`），区别只体现在输出规格；② 详细模式强制 6 段【】标题、400–480 字，简短模式 2–3 句 120–160 字且仍须含个人数据与建议；③ 两种模式都加「聚焦纪律」；④ 新增 `_normalize_detail_sections()` 把「一、结论」「**结论*… |
| DEV-002 | 非本程序 App 可用出厂密码 0000 连接已绑定的穿戴设备 | P0 | fixed | 首次绑定后强制设置 4 位新密码并写入固件：后端新增 device_meta.device_pwd 存取与 /devices/{id}/password、/devices/password-pending 接口；Android DevicePwdStore+DevicePwdSetupActivity+DevicePwdGuard（modifyDevicePwd），连接改用存储密码；Harmony… |
| DEV-003 | 穿戴设备未设密码时缺少持续提醒 | P1 | fixed | 三端各加 4 小时巡检：Android DevicePwdReminder+DevicePwdAlarmReceiver（AlarmManager.setAndAllowWhileIdle）；HarmonyOS RingSync.startDevicePwdWatcher（setInterval）；iOS DevicePwdWatcher（Task 循环）。查 /devices/password-… |
| PERM-001 | 新安装后未引导配置必要权限 | P1 | fixed | Android 新增 PermissionSetupActivity：10 项权限逐项显示状态+一键申请+完成标记，MainActivity.onCreate 判断 needsSetup 先跳转。iOS 新增 PermissionSetupView + PermissionSetupState，RootView 用 sheet 首启弹出且不可下滑关闭。 |
| KB-001 | 每日知识采集实际每 30 分钟跑一次（当天只跑一次的去重占位写不进库） | P0 | fixed | worker/tasks.py 新增模块级常驻事件循环 run_async()（new_event_loop + run_until_complete，不关闭循环），把 tasks.py 内全部 asyncio.run 桥接点改为 run_async（harvest/archive/alert/profile 四条链路）。 |
| ESP-018 | 问句等待期间全程静默致设备端超时截断；取数阶段遇事件循环阻塞可拖到 15 秒 | P0 | fixed | 【固件侧，方案 A】`ScheduleRecordPad` 从“只对记录类垫句”扩展为通用等待垫句：记录类 1.2 秒、其它问句 3.0 秒，只说一次，收到 TTS start 立刻取消；新增 `IsFillerUtterance()` 过滤“这个/那个/嗯/喂”等填充语与 ≤2 汉字噪声，避免环境噪声反复触发；复用现有 `assets/common/record_wait.ogg`（本机无 ff… |
| PERF-001 | 手机端语音问答延迟 3-5 秒（比 ESP 慢） | P0 | fixed | pipeline.py 新增 _store_search_async 并把 find_entities/search/detect_books/book_titles/related 全部改 asyncio.to_thread。多 worker 方案因每 worker 重复加载 36 万文档 KB 索引导致 OOM，已回滚 main.py 并保留备份。 |
| VOICE-002 | 手机端语音未使用 Qwen 优先，全部走腾讯 TTS | P1 | reverted | 曾改为 QWEN_VOICE_PILOT=true，但 VOICE-003 证实 Qwen Live 端点只接受音频输入、唤醒前那句话不在音频流里，文本事件全无效并导致 365 秒超时；2026-12-12 已**回退为 false**（WakeWordService.java:661），并保留 qwenEligible 边界。要重开必须先实现“把唤醒音频转发给 Qwen”，不是改一个常量。 |
| PERM-002 | 权限页只能应用内申请，无法直达系统设置 | P1 | fixed | Android 重写权限页：每项未开启可点击直达 ACTION_APPLICATION_DETAILS_SETTINGS、新增「打开本应用系统权限设置」「打开系统通知设置」、用 shouldShowRequestPermissionRationale + asked 标记识别永久拒绝、onResume 自动刷新。HarmonyOS 新增 permissionSetupView（checkAcces… |
| PERF-002 | 手机端回答问题慢、长时间无回复（单 worker 串行排队） | P0 | fixed | 改 gunicorn + uvicorn.workers.UvicornWorker + --preload：master 加载 KB 一次，fork 出的 worker 通过写时复制共享内存。workers=3，内存 857MB/3.5GB。同时 /voice/qwen 的上下文预取从建连前串行改为建连后后台并发加载。 |
| PERF-003 | 首页问候副标题改版后仍显示旧文案（时段缓存未失效） | P1 | fixed | 缓存 life_text 不含「今日卦象」时视为过期，强制重新请求。 |
| ESP-019 | 小智官方 MCP 主线失效：语音落到自有网关的 Qwen/腾讯 TTS；空闲省电关麦导致设备喊不应 | P0 | fixed | ① OTA 恢复官方主线优先：`GetCheckVersionUrl()` 默认 `https://api.tenclass.net/xiaozhi/ota/`，NVS 里残留的自有网关地址自动迁回官方；`CheckNewVersion` 官方失败时才显式降级到自有网关（日志 `switch to gateway`），并保留 NVS 上次成功配置兜底；删除「非自有域名即 EraseAll」的 mq… |
| VOICE-003 | Qwen 语音问完无回应，6-10 分钟后才报超时 | P0 | fixed | 1) 后端不再向 Qwen 转发文本，仅在本地记录用于落库（用户语音已在音频流里）。2) Android 分流：qwenEligible 只对空首句（纯唤醒）返回 true；纯唤醒先腾讯说“我在”再交给 Qwen 实时对话；首句带问题的轮次走既有确定性链路。 3) 个人上下文改为 Redis 缓存 10 分钟 + 限时 2.5s 加载：首次超时用基础指令先建连，后台补写缓存，第二次起命中 4858… |
| BP-001 | 血压个人校准只在手机端生效：ESP 小智 MCP / Web / 分析链路仍播报穿戴原始值 | P0 | fixed | ① `bp_calibration_store` 增加统一工具：`offsets/has_calibration/adjust_pair/calibrate_labeled_text/calibrate_bare_bp_text/calibration_note/apply_to_types/apply_to_bp_latest/resolve/load_calibration_cached(60… |
| FORTUNE-001 | 首页副标题显示「今日卦象」，用户要求只显示今日运势、不得提卦象 | P2 | fixed | 输出改为 `今日运势：<白话建议>；<个性化提示>`；卦名只作内部稳定取象不进文案；带卦辞原文的意象统一改写为白话运势；Android 缓存判定改为不含「今日运势」或含「卦象」即强制刷新。 |
| MCP-002 | 小智 MCP 用硬编码默认账号兜底，多设备场景会把 A 的数据答给 B | P0 | fixed | 默认常量只作历史测试 ID 保留，不再参与身份解析；只有**显式配置** XIAOZHI_MCP_ACCOUNT_ID + XIAOZHI_MCP_MEMBER_ID 才允许单人环境兜底。绑定表为空 / 多归属且缺 deviceId 时一律 return 空身份 → 回“这个设备还没有绑定到家庭”。预热阶段同样不再借用默认账号：没有唯一归属就跳过账号级预热。 |
| ESP-020 | 小智 MCP 预查公共知识库后丢弃，同一轮重复检索且第一次纯等待 | P1 | fixed | 把已查到的 KB 通过 extra_context 传给 answer_through_dialog 并注入 system prompt；桥接新增 _self_public_kb()，**仅在调用方没给时**才自查，保证一轮只有一份 KB。 |
| ESP-021 | 症状兜底不可达：symptom_q 是死变量，build_symptom_answer 写在 return 之后 | P0 | fixed | 不含“分析”的症状句在确定性链路末尾先给 build_symptom_answer 症状卡（含红旗/就医边界）；含“分析”的症状句把 symptom_fallback=True 传入对话链路，模型空答时再用症状卡兜底。 |
| CHAT-021 | 语音记录保存失败仍播“好的，已帮您记录并存档” | P0 | fixed | 失败分支显式改写 reply_text/confirmation_text 为“这次没有记录成功，请再说一次。”，并置 needs_ai_chat=False（不得转 LLM 掩盖失败）。 |
| DAILY-002 | 每日汇总用 naive UTC 日界，本地 00:00–08:00 的数据被算到前一天 | P0 | fixed | 新增 daily_report_service.local_day_bounds(day)（Asia/Shanghai → naive UTC 半开区间），替换检查/文档/健康事件/问询四处日界，以及穿戴 metrics_summary 的 start_at/end_at。实测 2026-12-12 得到 12-11T16:00..12-12T16:00（正好 24h）。 |
| BP-002 | 血压校准客户端未统一以服务端为准（Harmony/iOS 只本地存，Web 无入口） | P1 | in_progress | 待办：① Harmony/iOS 保存/清除后 PUT /records/members/{id}/bp-calibration，回前台在已校准时补同步；② Web 档案页补校准入口（读/写同一接口）；③ 三端展示改为“读服务端校准值”，不再各自叠加，避免二次偏移。 |
| DEV-004 | 解绑并清除设备数据：必须区分五种回执，不得一律显示“已清除” | P1 | fixed | 后端 `POST /devices/unbind/prepare` 返回 `clear_supported/clear_method` 并签发 300s 一次性 `clear_token`；`confirm` 接收五档 `clear_result`（cleared/write_failed/no_response/unsupported/not_attempted）并写 `device_unbin… |
| DATA-006 | 首页三餐复盘未带本地日期，服务端按 UTC 判“今天”会串天 | P1 | fixed | 按手机本地日期拼 `?date=yyyy-MM-dd`（与 DailyReportActivity 一致）；接口本就支持 `date` 查询参数。 |
| UI-009 | AI 康养准则卡每次重建都无条件请求，重复触发 AI 分析 | P1 | fixed | 请求前加 `AiSlotCache.isCurrentSlot(KIND_GUIDANCE)` 门禁；请求成功后 `AiSlotCache.markCurrent` 记录快照所属 slot（否则永不命中）。 |
| UI-010 | 后端动态文本未过 DisplayText 清洗（裸 optString 直出） | P2 | fixed | 两处改为 `DisplayText.clean` / `DisplayText.paragraphs` 后再 setText。 |
| UI-011 | 长辈模式把康养准则正文设为 GONE，与「功能不隐藏」字面冲突 | P2 | accepted | **产品决策：允许收起，但必须保留入口**（首页保留「今日方案」按钮可进入完整内容）。已在 AGENTS.md 把该条写成例外：“长 AI 建议收起但保留今日方案入口（收起≠删除）”。这不是代码缺陷，是规则文案与体验取舍的统一。 |
| DEV-005 | 戒指页 ECG 入口仍用 ecgNativeAvailable 显隐 | P1 | fixed | 只按 profile 能力位 `caps.supports("ecg")` 判断；native 加载失败由 EcgMeasureActivity 明确报错。 |
| AI-005 | 健康评分按记录条数/事件数抬分，且 archive 响应缺 tone | P2 | fixed | monitoring_score 改为 `60 if (parsed_docs or event_count) else 20`，条数不再影响分值；archive_service 新增 `_score_tone()`（≥80 good / ≥60 fair / 其余 attention）并输出 tone。 |
| CHAT-022 | 时间建议兜底只在 text-stream 生效，/chat 与 ESP 网关只靠 prompt | P2 | fixed | 新增 `_sanitize_time_text()` 并接到 /chat/generate 出口（content/reply 双字段）、ESP speak_text 播报前、voice_controller 导出；清洗失败原样返回，绝不丢答案。 |
| AI-006 | Agent 链路上下文过轻：缺时间/舌象/检查/知识库 | P2 | fixed | 改为优先复用 voice_controller._live_daily_context（含时间/舌象/最近检查/公共+个人知识库），失败才退回轻量版；该阶段拿不到问句故 query 传空串（只有按问题检索知识库一段依赖它）。 |
| NOTIFY-002 | Harmony 通知路由缺 sos / family_analysis / reminder 分支 | P2 | fixed | 补 `sos → sos`、`family_analysis → familyAlerts`、`reminder/task_due → goals`，对齐 Android/iOS。 |
| WEAR-004 | 健康数据（尤其步数）数值不对：换绑后历史丢失、累计播成最后一条、UTC 分日、查询静默截断 | P0 | fixed | ① 新增 device_service.resolve_device_scope()：按 MAC（normalize_device_scope_key）把同一台物理设备的历次绑定行（含 revoked）合并为一个可见范围，不同 MAC 仍隔离；summary/query_metrics/daily_series 全部走该口径，响应新增 device_scope{device_id,mac,row_… |
| WEAR-005 | 设备端当日计数重置时整日累计被当增量重复上报（历史日出现虚高） | P1 | monitoring | WEAR-004 已修「读口径」（换绑合并、合计播报、本地日、截断），客户端重置检测与历史数据清理属待办： ① 客户端：设备计数重置时以「新累计 - 0」为基线并落 device_reset 标记，同一天多次重置只允许一次整日累计补报； ② 历史数据：异常日仅在用户确认后清理，不擅自动用户数据。 **已核实不是缺陷的部分**：11-30 的 4 条负值记录（-6434 步）是 `RingSyncM… |
| WEAR-006 | 穿戴电量长期显示 80% 以上（一周不充电也不掉）、同步不及时、下钻页与首页不是同一刷新机制 | P0 | fixed | ① Android 新增 WearableBattery（唯一可信度判定：fresh/aging/stale/suspect/unknown + charging/percentMode/level/dropAt），RingReader 严格区分 percent 与 0–4 档位，档位不再冒充百分比；RingDeviceStore 增 battery_percent_mode / battery_… |
| ESP-022 | I2C 总线并发未全局加锁：clear bus failed 刷屏、电量计与触摸持续读失败 | P1 | fixed | ① cx25601n.cc 引入 `i2c_bus_lock.h`，每次总线事务经 `I2cBusGuard` 先取全局 `metalio_i2c_lock`（跨驱动同一把锁）； ② `hw_init_defaults()` 整段默认值初始化在外层持本地锁跑完，避免其他驱动插进「读-改-写」序列中间导致充电寄存器半配置； ③ 因该函数内部会调 `cx25601n_set_vreg_mv()` / … |
| ESP-023 | 今日首检在 ESP 与手机端都查不到：实时上下文与 preanswer 均无首检分支 | P0 | fixed | ① 新增 `service/first_check_context.py`：`build_first_check_context()` 读 `first_check_service.get_day()`，渲染「面象/舌象/风险等级/结论/今日注意」；今日未做时回退最近一次并标注「今日尚未做」，绝不返回“从来没做过”；`_condense_summary()` 把四段式长文压成要点，避免把整篇报告和… |
| WEAR-007 | 电量仍不准（深入）：判定逻辑存在但三处漏口让不可信值绕过、且生产从未写入电量 | P0 | fixed | ① 新增 `service/battery_health.py`（纯计算、无 DB 依赖）作为唯一事实来源：`evaluate_battery(meta, last_sync_at, now)` 五态判定 + `merge_battery_meta()` 入库口径；`device_service.battery_status()` 与 `_merge_battery_meta()` 改为薄封装复用… |
| ESP-024 | ESP 与全端不知道用户姓名/年龄：preanswer 无身份分支、模型上下文只给「称呼」不给年龄 | P0 | fixed | ① 新增 `service/identity_answer.py`：`IDENTITY_PATTERNS` 识别「我叫什么/我是谁/我多大/我几岁/我今年几岁/我姓什么」等，`_NOT_IDENTITY` 排除「我叫你/怎么叫」；`render_identity()` 按问句类型给确定性回答（只问名字→「您叫黄磊」；只问年龄→「您今年 51 岁」；问「我是谁」→「您是黄磊，男，51 岁」），信息缺… |
| ESP-025 | 体质测评/转介包/分享卡 ESP 无落点；分析上下文缺成员档案摘要 | P0 | fixed | ① 新增 `service/care_artifact_answer.py`：`answer_constitution/answer_referral/answer_share_card` + `answer_care_artifact` 分派，接入 `preanswer`，返回 `local_care_artifact`； ② `_live_daily_context()` 在读穿戴之前补注入「… |
| ESP-026 | 数据对象被误判为分析类：「我的舌象怎么样」返回空而「我的舌象记录」正常 | P0 | fixed | ① 从 `_ANALYSIS_MARKERS_STRICT` 移除「舌象」「体质」； ② 新增 `_DATA_OBJECTS`（舌象/舌苔/舌质/舌头/体质/首检/体检/报告/档案/记录/提醒/待办/定位/行踪/转介/分享卡）与 `_ANALYSIS_INTENT`（分析/评估/解读/原因/为什么/怎么回事/怎么看/怎么办/怎么调理/建议/注意事项/要不要紧/严重/危险/正常吗/帮我看看）；`is… |
| WEAR-008 | IZ18 周期性失联：App 读不到数据、设备像死机，重连/放上充电器后立刻恢复 | P1 | monitoring | ① App 侧（已做）：失败立刻断开并走「未连接 → 重新连接」路径，避免假连接死循环；断连时不受 5 分钟新鲜度门控，退避到期即重连；电量与同步状态分别记录，首页「数据过期」横幅带失败原因（`lastFailWhy`），让用户知道是设备没响应而不是 App 卡了。 ② 判定归因（已做）：`WearableBattery` 的 `suspect` 与 `WearableAlertNotifier`… |
| ESP-027 | ESP 回答播到一半突然没有声音，但屏幕仍显示「回答中」（文字继续下发） | P0 | fixed | ① 电源管理不再在「本应正在播放」时关输出：`CheckAndUpdateAudioPowerState()` 增加保护——若 `audio_playback_queue_` 或 `audio_decode_queue_` 非空（说明正在说话），即使 15 秒无输出也**不关闭** codec 输出，只记录 WARN，避免「播一半被静音」。 ② 丢包不再静默：`MqttProtocol` 的 UD… |
| ESP-028 | ESP 播报占位文本「% kangyang_qa...」而非真实回答 | P1 | monitoring | 待修（monitoring）： ① 网关下发 TTS 前必须过滤内部占位：任何包含 `% kangyang_qa`、`kangyang_qa`、`%s`、`{...}` 未渲染占位、或纯工具名的 sentence_start 一律丢弃，不送设备； ② 追查该文本从哪里构造（`xiaozhi_mcp.py` 工具注册处 vs 网关 progress 事件），确保 progress/tool 名称走独… |
| ESP-029 | 「首检」关键词无条件劫持：所有首检查询都返回「首检提醒没有发出」，从不查记录 | P0 | fixed | `xiaozhi_mcp._answer` 的首检分支改为**先判动作再看是否触发**： ① 用 `chat_preanswer_service._FIRST_CHECK_ACTION_PATTERNS`（祈使句：做一次首检/做下首检/做个首检/开始首检/帮我做首检/帮我拍/来一次首检/拍一张/重新做首检/要拍首检/现在做首检）判定是否为**动作**； ② 只有动作为真才 `_request_fi… |
| ESP-030 | 年龄查不到的真正原因：身份识别靠硬编码句式，模型逐次改写导致永远漏匹配 | P0 | fixed | 把年龄识别从**句式枚举**改为**语序无关的结构判定**： ① 新增 `_normalize()`：剥除标点、空白、语气符号（模型改写会随意增删）； ② 新增 `_AGE_SUBJECT`（年龄/年纪/岁数/年岁，可带「我/今年/的」）与 `_AGE_ASK`（多大/几岁/多少/几/多大年纪…），**两者同时出现即判为年龄问句**——与语序、有无「的」「是」、标点完全无关，覆盖「我今年的年龄是多… |
| REC-009 | 档案里出现「2026-11-23 体检」等不存在的检查日期（上传时间被当化验/体检日期） | P0 | fixed | 重写 `_guess_checkup_date()`（2026-12-12），按优先级+反例排除，绝不退化到上传时间： ① **强标签**（检查日期/采样时间/采集时间/送检日期/报告日期…）必须紧邻在日期**之前**（中文书写习惯 `标签：日期`），避免同句更早的日期沾光抢占；「采样/采集」排在「检验/报告」之前——化验单常「6/28 采集、6/29 报告」，应取来院采样日； ② **上传/UI… |
| ESP-031 | 22 处用户数据域 MCP 查不到；分析上下文缺 5 项（含健康文档 22 份、设备电量） | P0 | fixed | ① 新增 `service/records_qa.py`：12 类资料直答，接入 `preanswer` 返回 `local_record`，并加入 `_DIALOG_EXCLUDED_QUERY_TYPES`（一次性查询不入历史）。每类都**无数据时明确说缺什么 + 去哪补**，绝不返回空串； ② 模型导入按真实模块修正（`voice_models` / `member_preference_m… |
| REC-010 | 建档流程缺少质检：同一份报告可重复建档，日期错误也直接入库 | P0 | fixed | 新增 `service/checkup_quality_gate.py`（纯函数、零 token、不碰 DB），并在 `records_service._create_checkup_with_items()` **写库前**强制调用： **① 内容去重（与日期无关，核心）**    - `content_fingerprint()` 只取报告正文/指标签名/摘要，**刻意排除日期与机构**；  … |
| ESP-032 | 化验单可引用性端到端验证：模型分析确实引用了真实化验值（15/15 通过） | P1 | fixed | ① 修正查询字段为 `value_num` / `value_text`； ② 增加**中文数字归一化**（`cn_to_arabic`）：支持「X点YZ」小数、「一万八千七」口语省略、「三十三点三」多字整数、「乘十的N次方」指数形态，归一后再与真实值比对； ③ 判据区分问题类型：「化验/血脂/肝肾」类必须引用化验值；「综合身体状况」类引用血压/睡眠/步数即算通过（模型据最相关指标回答是正确行为）… |
| REC-011 | 个人建档流程三端不一致（安卓4步/Harmony 4步但内容不同/iOS 仅1屏） | P0 | fixed | ① 新增三端统一规范 `docs/onboarding-parity-spec-2026-12-12.md`，逐字段锁定 4 步的标题、字段、校验范围、按钮行为、提交 JSON 结构与验收清单，作为唯一事实来源（改建档必须先改该文档再三端同步）。 ② **HarmonyOS**：`Index.ets` 的 `onboardingView()` 重写为与 Android 一一对应的 4 步（`onb… |
| REC-012 | 安卓「解绑并清除」提示「无法发起清除：服务暂时不可用」 | P0 | fixed | 把 `if platform == "yucheng" and ios:` 改为 `if primary == "yucheng" and ios:`，使用函数内已定义的 `primary`。 回归要求：`prepare_unbind()` 对任意 device_id 都不得抛 `UnboundLocalError`。 |
| REC-013 | 鸿蒙建档/档案页提示「读取待确认更新失败：HTTP 404 Not Found」 | P0 | fixed | ① **API 层统一防护**：`Api.request()` 检测到路径含 `/members//` 时直接返回空信封 `{"Data":{"items":[],"total":0}}`，不发请求——一次性覆盖全部 20 处调用，既避免 404 污染界面，也省网络往返。 ② **页面层补解析**：`openUpdates()` 在 memberId 为空时先调 `resolveOnboardin… |
| REC-014 | 解绑后穿戴设备未从「我的设备」立即移除 | P0 | fixed | ① **服务端统一兜底**（四端一次修好）：`list_devices()` 在 `status` 缺省时加 `MemberDevice.status != "revoked"`，即默认只返回 `active` + `pending`；需要查历史/审计时显式传 `status=revoked`。 ② **Android 清理补全**：`DevicesActivity.finishUnbind()`… |
| REC-015 | iOS 无法随另两端发布：TestFlight 通道从未成功 | P0 | blocked | 本机无 Xcode 不能本地编译；`ios.yml` 只做模拟器编译验证（明确不签名不上传）；`ios-release.yml`（tag 触发）历史上 50 个 tag **从未产出回执分支**，说明从未跑通（缺 Secrets）；Apple Beta 审核亦未通过。本轮已做：iOS 改动提交推送（318d2fc，build 33）+ 编译验证 BUILD SUCCEEDED + 打 tag ios-v1.0.50。**需人工配置 Apple Secrets 并过审**才能真发布，不得写成已上线。 |
| REC-016 | 解绑/恢复出厂后设备密码未重置，下次连接必失败 | P0 | fixed | 设置侧完整（绑定强制设密码、拒绝 0000、写固件、同步后端、进 App 兜底），但**清理侧完全缺失**：`DevicePwdStore.clear()` 从未被调用，后端 `confirm_unbind` 里 `device_pwd` 出现 0 次。后果：设备恢复出厂后固件回到 0000，本地/后端仍是旧密码 → 下次连接必然校验失败（表现为「连不上」）。修复：后端解绑时 `pop(device_pwd)` 并记 `pwd_reset_on_unbind`（无论 clear_result 为何都清）；客户端解绑时 `DevicePwdStore.clear(mac)`；再绑定由 `DevicePwdGuard` 强制重设，防他人用 0000 连接。**换机不回填密码**（有意为之）。回归 verify_pwd_lifecycle.py（10 项 PASS）。**回合 2（用户要求全流程 OK + 三端同步）**：真机查出安卓 `RingFactoryReset` **完全没超时**——设备断连时清除回调永不返回，解绑彻底卡死（用户「点了几次没反应」的真因）；已加 8 秒超时（超时按 `no_response` 继续解绑）+ 一次触发保护，真机实测通过。鸿蒙 `factoryReset` 复用 `withTimeout` 加超时、`clearBinding` 补清密码；iOS `DevicePasswordStore.clear()` 早已存在但从未调用，已在 unbind 补上。全链路审计 25/25 PASS；后端四类边界（幂等/伪造令牌/空令牌/不存在设备）均无 500。**回合 3 更正（真机推翻上一轮设计）**：上一版「无论何种 clear_result 都清密码」是错的——设备 `no_response`（清除未送达、固件密码仍 4383）时清掉本地密码，App 回落 0000 去连 → 全程 `CHECK_FAIL`、改密也失败（用户截图「设备拒绝了新密码」）。已改为**仅 `cleared` 才清**，其余保留旧密码；三端同步（安卓 `"cleared".equals(clearResult)`、鸿蒙 `clearBinding(ctx, clearResult)`、iOS `clearResult == "cleared"`），后端正则同改并已部署。 |
| ESP-033 | claw4 死机：上下文注入性能回归，公共知识库单次 23.6 秒拖垮整轮 | P0 | fixed | ① 5 项注入改为**并发**（`asyncio.gather`），耗时取最慢一项而非累加； ② 每项加**硬超时**（评分 2.5s / 定位 1.2s / 准则 1.5s / 私库 1.5s），整体再加 **4 秒总预算**兜底，超时就用已拿到的部分； ③ **复用已有 `_full`**（成员档案段已取过 `get_full_record`），消除重复重查询； ④ **移除 live con… |
| VOICE-004 | 唤醒后分析类回复缓慢（8–12s）且中途截断：SSE 响应头被前置取数与整段生成拖住，播放层硬上限 3 句/220 字 | P0 | fixed | 后端：`dialog_voice_bridge._stream_answer` 新增 `on_sentence` 逐句回调（首句放宽到逗号且≥6 字，完整文本仍返回用于落库）；`answer_through_dialog` 透传 `on_sentence` 并合并只有【标题】的短句；`xiaozhi_gateway` 详细模式改为逐句 TTS，MCP 主线补发 `tts start`；`voice… |
| VOICE-005 | 常驻唤醒服务跑几天后 token 过期：TTS/ASR 401 后整句静默跳过，表现为「唤醒后 5–10 分钟才回复/中途停住」 | P0 | fixed | `ServerTts`：token 改为 `volatile` + `updateToken()`；`fetch()` 对 401/403 抛 `AuthError`，捕获后 `ApiClient.refreshAccessToken()` 刷新并重试同一句（只重试一次）。 `WakeWordService.chatTurnStream()`：401/403 时刷新 token、更新 `Serve… |
| ESP-034 | claw4 运行 6.75 小时后 UI 卡死：内存 211KB→60KB 无保护 + 电量计离线不自愈 | P0 | fixed | 与 ESP-033（回答超时）完全不同，本次是**设备端 UI 卡死**。现场：① 连续运行 24307095ms≈6.75h；② **30 秒内除电量计外零日志**（协议/音频/UI 全静默），但 `CareRing net status online=1` 每 2 秒照打（WiFi 通、独立任务活着 = 显示在线却点不动）；③ **内存仅 60-65KB**（启动时 211KB）→ 6.75h 耗 ~150KB；④ 内核1 CPU 29%→35-52%；⑤ `BQ27220 0x107`（TIMEOUT）连续 11151 次；⑥ 服务器 MCP `ready`/`ping` 正常、CPU 0.10%、`last_call_at` 6h45m 无请求 → 非服务端瓶颈；⑦ coredump 字节与历史一致 → **hang 非 panic**。**两个固件缺陷**：A 无低内存保护（只打印不处置，撑到 LVGL 分配失败才卡死）；B 电量计 `dev_` 一旦非空就永不重新 probe（离线即永久离线）。**已改固件并烧录验证**（`Hash of data verified`）：① 低内存分级保护——`<80KB` 连续3次释放图片缓存，`<50KB` 连续3次 `esp_restart()`；② 电量计 `consecutive>=100` 拆句柄重新 probe（10s 节流），持续 10 分钟报硬件检查。回归：固件含全部新逻辑串；烧录后内存 208KB；**90 秒零错误零告警**（原 11151 次失败）；内存 106KB 零波动；电量 87%/4089mV；online=1。 |
| CHAT-023 | 手机端/ESP 分析问句先跑完整本地漏斗再被丢弃：preanswer 白等 2–5 秒 | P1 | fixed | 安全闸门之后立即判断：含「分析/评估/解读」且 `analysis_scope.is_care_analysis_query()` 为真 → 直接返回空，交给模型链路。「我的体检报告怎么样」「我的舌象记录」这类查询句行为完全不变（不含显式分析动作）。 |

，每餐空一行。 |
| UI-007 | 长文本挤成一团，段落之间没有空行 | P2 | fixed | 新增 DisplayText.paragraphs（逐行trim、

分段、≤14字短行豁免）；接入 NativeUi.text、ChatAdapter、HomeFragment三餐/运动/其他、CareFragment、TongueActivity；首检报告标题后加空行。 |
| UI-008 | 血压14天基线折线没有日期 | P2 | fixed | 新增 setDates/setDateColor，在折线上方留14dp画首/中/尾日期(MM/dd)，颜色用care_muted避免与预警橙混淆；图高96→110dp；HomeFragment 从 series[*].date 收集。 |
| CARE-009 | 今日首检后台完成无语音提醒 | P2 | fixed | finish() 增加 speakResult()：成功/失败各播一句，走 ReminderVoiceService 与语音开关；仍不弹通知。 |
| DOC-001 | 上传体检PDF后只显示未识别指标，血常规/肝肾功能缺失 | P0 | fixed | _RANGE/_REF_AFTER 支持～〜–—－ー；单边阈值＞/≤/≥落ref_low/ref_high；乙肝阴性\|\|<0.9判读串取阈值；单位支持*10^9/L；新增detect_section+26类SECTION_KEYWORDS按小节归类；过滤超声影像描述与M型行；阳性/阴性不作指标名；_append_missing_checkup_items 同名指标刷新 category/ref… |
| ESP-008 | ESP 查询类要 3-5 秒才回：每次唤醒都重建 WSS 通道，握手 1.0s/4.1-4.4s 两档抖动 | P0 | in_progress | 方向：①待命期保持或预开通道，唤醒即发音频不等握手（E-Ink4 已有 re-preload 思路，Claw4 的 ParkVoiceUiProtocol 方向相反需改）；②把 P4 备份线上的首音优化 cherry-pick 回主线（2da88e8/665f835/0caddf3/e7d2ae2/1578dbf/a6c71f4/1c6f668/4f5b175）；③TTS 首包下发前先发 tts … |
| ESP-009 | ESP 分析类要 10 秒：取数串行 + 详细模式 LLM 非流式 + 知识库预查白等 2.5s 后丢弃 | P0 | fixed | 已改（2026-12-12 复核）：① 五路取数改 asyncio.gather 并行 + CONTEXT_BUDGET_SECONDS=6.0 总预算，超时用部分上下文继续（dialog_voice_bridge.py:53/269-291）；② 详细/简短统一走直连 LLM 的 astream 流式，不再用 ainvoke 等整段（dialog_voice_bridge.py:323/97-1… |
| ESP-010 | P4 的 33 条首音/唤醒优化只存在于 kang-latest-ui，main 与 s3-185b 都没有 | P1 | in_progress | 不要把 kang-latest-ui 整体 merge（UI 与 s3-185b 圆屏适配会冲突）；按首音/唤醒/联网相关挑 8 条 cherry-pick 到 main：2da88e8、665f835、0caddf3、e7d2ae2、1578dbf、a6c71f4、1c6f668、4f5b175。本轮仅定位，未改分支。 |
| DOC-002 | 重复上传的体检文档重复显示且长期卡在解析中 | P1 | fixed | _heal_stale_document：parsing 超 15 分钟标记 failed 并给重新解析提示；_dedupe_documents：同名+同大小+exam/report 只保留最新一条；清理该账号 4/27 PDF 的 8 条重复（保留 1 条）。 |
| DOC-003 | 历史检验报告/影像报告解析为0项或参考范围缺失 | P0 | fixed | 剥☆★△▲◇◆□■；_RANGE/_REF_AFTER 支持--并归一—－；单位匹配前剥离↑↓；允许成对括号名称；新增 extract_imaging_items 抽检查项目/影像诊断/影像所见并压中文间空格；日期识别前压空格；_metadata_line 命中但可解析出指标时不跳过。 |
| DOC-004 | 客户端检查报告不显示识别出的指标明细 | P0 | fixed | 新增 buildCheckupItemsView/buildCheckupItemRow：按分类分组、显示指标名/值/单位/参考范围，异常橙色并加↑↓，ref_text 缺失时用 ref_low/ref_high 回退。 |
| DOC-005 | 体检记录/检查报告分卡各自排序，未混合按日期 | P1 | fixed | 删除两张卡，新增 buildAllCheckupsCard：合并全部 checkups 按 checkup_date 倒序（同日按 created_at），未标日期排最后；标题统一「检查记录」。 |
| DOC-006 | 影像/超声报告显示未识别指标且摘要为报告正文 | P1 | fixed | report_summary 无结论时为 null；新增 _clean_summary（压空格/只留结论片段）与 _summary_from_imaging_items（检查项目+影像诊断）；checkup_analysis_service 新增 _has_imaging_findings，unknown+影像类改为影像说明文案；客户端影像明细标「影像描述」，无指标 unknown 标「无量化指标… |
| ESP-011 | 分析类回答被流式早退截断，内容粗糙不全面（700字被砍到166字） | P0 | fixed | ① 流式改为**完整收完**（budget=30s 仅作安全阀，正常 6-7s 不触发），删除首句早退逻辑；② max_tokens 380→700；③ 输出要求改为六段结构（结论/数据依据/档案与检查/可能原因/今天可执行/复测与边界），总长 400–480 字，每部分精炼；④ 在 answer_style.MASTER_ANSWER_SUFFIX 增加「全局强制·严禁截断分析内容」段落，覆盖所… |
| ESP-012 | 问睡眠深睡/浅睡答“查不到”：分期明细存在 value_text 却被只取总时长丢掉 | P0 | fixed | ① sleep_insight.describe() 增加 stage_text/stage_at 字段（11 处 return 全部带出）；② summarize() 增加 stage_text/stage_at（按醒来时间取最新一段）；③ 新增 voice_controller._spoken_sleep_stages() 把「1h 35m」转成「1小时35分钟」；④ _sleep_windo… |
| ESP-013 | 所有数据必须可深入查询/下钻：最高最低平均趋势跨天范围原先都只回当前值 | P0 | fixed | 新增 service/metric_drilldown.py 统一下钻引擎：① detect_metric 识别 11 类指标别名；② detect_range 支持今天/昨天/前天/近N天/本周/上周/本月/昨晚；③ detect_agg 支持最新/最高/最低/平均/合计/趋势；④ 血压按 value_text 解析收缩/舒张成对播报（不再播单值平均 114.528）；⑤ 睡眠分期参与聚合（最高… |
| ESP-014 | 问「刚才去哪了/今天的行程」答查不到：问询链路从未接入定位数据 | P0 | fixed | 新增 `service/location_query.py`：按时间范围读定位记录、按地点归并停留段、区分「刚才在哪」与「今天的行程」两种答法、无数据回退最近 24 小时不谎报；接入 `chat_preanswer_service`（在数据类查询之前）；`xiaozhi_mcp._warm_answer_stack` 增加 `location_query.warmup()`，把首次导入与 DB 往… |
| ESP-015 | 问「我的舌象记录」返回空：含分析词被误判为分析类 | P0 | fixed | `analysis_scope.is_care_analysis_query` 增加两条前置排除：① 含「记录/报告/档案/历史/最近一次/查一下/有没有」等**查记录**措辞，且没有真正的分析动词（分析/评估/原因/为什么/建议/严重）→ 按数据查询处理；② 含「多少/几次/多久」等数量词且无分析动词 → 按查询处理。 |
| ESP-016 | `_spoken_text` 函数在生产代码中缺失，问用药类问句抛 NameError | P0 | fixed | 按 2026-11-28 备份中的原始实现补回该函数（去 Markdown/编号/表情/URL，换行转顿号）。 |
| ESP-017 | 简短模式落到 Agent 链路导致答非所问（问头痛/睡眠却答“骨折请拨打120”） | P0 | fixed | ① `dialog_voice_bridge` 两种模式统一走直连 LLM（`if True:` 取代 `if detail:`），区别只体现在输出规格；② 详细模式强制 6 段【】标题、400–480 字，简短模式 2–3 句 120–160 字且仍须含个人数据与建议；③ 两种模式都加「聚焦纪律」；④ 新增 `_normalize_detail_sections()` 把「一、结论」「**结论*… |
| DEV-002 | 非本程序 App 可用出厂密码 0000 连接已绑定的穿戴设备 | P0 | fixed | 首次绑定后强制设置 4 位新密码并写入固件：后端新增 device_meta.device_pwd 存取与 /devices/{id}/password、/devices/password-pending 接口；Android DevicePwdStore+DevicePwdSetupActivity+DevicePwdGuard（modifyDevicePwd），连接改用存储密码；Harmony… |
| DEV-003 | 穿戴设备未设密码时缺少持续提醒 | P1 | fixed | 三端各加 4 小时巡检：Android DevicePwdReminder+DevicePwdAlarmReceiver（AlarmManager.setAndAllowWhileIdle）；HarmonyOS RingSync.startDevicePwdWatcher（setInterval）；iOS DevicePwdWatcher（Task 循环）。查 /devices/password-… |
| PERM-001 | 新安装后未引导配置必要权限 | P1 | fixed | Android 新增 PermissionSetupActivity：10 项权限逐项显示状态+一键申请+完成标记，MainActivity.onCreate 判断 needsSetup 先跳转。iOS 新增 PermissionSetupView + PermissionSetupState，RootView 用 sheet 首启弹出且不可下滑关闭。 |
| KB-001 | 每日知识采集实际每 30 分钟跑一次（当天只跑一次的去重占位写不进库） | P0 | fixed | worker/tasks.py 新增模块级常驻事件循环 run_async()（new_event_loop + run_until_complete，不关闭循环），把 tasks.py 内全部 asyncio.run 桥接点改为 run_async（harvest/archive/alert/profile 四条链路）。 |
| ESP-018 | 问句等待期间全程静默致设备端超时截断；取数阶段遇事件循环阻塞可拖到 15 秒 | P0 | fixed | 【固件侧，方案 A】`ScheduleRecordPad` 从“只对记录类垫句”扩展为通用等待垫句：记录类 1.2 秒、其它问句 3.0 秒，只说一次，收到 TTS start 立刻取消；新增 `IsFillerUtterance()` 过滤“这个/那个/嗯/喂”等填充语与 ≤2 汉字噪声，避免环境噪声反复触发；复用现有 `assets/common/record_wait.ogg`（本机无 ff… |
| PERF-001 | 手机端语音问答延迟 3-5 秒（比 ESP 慢） | P0 | fixed | pipeline.py 新增 _store_search_async 并把 find_entities/search/detect_books/book_titles/related 全部改 asyncio.to_thread。多 worker 方案因每 worker 重复加载 36 万文档 KB 索引导致 OOM，已回滚 main.py 并保留备份。 |
| VOICE-002 | 手机端语音未使用 Qwen 优先，全部走腾讯 TTS | P1 | reverted | 曾改为 QWEN_VOICE_PILOT=true，但 VOICE-003 证实 Qwen Live 端点只接受音频输入、唤醒前那句话不在音频流里，文本事件全无效并导致 365 秒超时；2026-12-12 已**回退为 false**（WakeWordService.java:661），并保留 qwenEligible 边界。要重开必须先实现“把唤醒音频转发给 Qwen”，不是改一个常量。 |
| PERM-002 | 权限页只能应用内申请，无法直达系统设置 | P1 | fixed | Android 重写权限页：每项未开启可点击直达 ACTION_APPLICATION_DETAILS_SETTINGS、新增「打开本应用系统权限设置」「打开系统通知设置」、用 shouldShowRequestPermissionRationale + asked 标记识别永久拒绝、onResume 自动刷新。HarmonyOS 新增 permissionSetupView（checkAcces… |
| PERF-002 | 手机端回答问题慢、长时间无回复（单 worker 串行排队） | P0 | fixed | 改 gunicorn + uvicorn.workers.UvicornWorker + --preload：master 加载 KB 一次，fork 出的 worker 通过写时复制共享内存。workers=3，内存 857MB/3.5GB。同时 /voice/qwen 的上下文预取从建连前串行改为建连后后台并发加载。 |
| PERF-003 | 首页问候副标题改版后仍显示旧文案（时段缓存未失效） | P1 | fixed | 缓存 life_text 不含「今日卦象」时视为过期，强制重新请求。 |
| ESP-019 | 小智官方 MCP 主线失效：语音落到自有网关的 Qwen/腾讯 TTS；空闲省电关麦导致设备喊不应 | P0 | fixed | ① OTA 恢复官方主线优先：`GetCheckVersionUrl()` 默认 `https://api.tenclass.net/xiaozhi/ota/`，NVS 里残留的自有网关地址自动迁回官方；`CheckNewVersion` 官方失败时才显式降级到自有网关（日志 `switch to gateway`），并保留 NVS 上次成功配置兜底；删除「非自有域名即 EraseAll」的 mq… |
| VOICE-003 | Qwen 语音问完无回应，6-10 分钟后才报超时 | P0 | fixed | 1) 后端不再向 Qwen 转发文本，仅在本地记录用于落库（用户语音已在音频流里）。2) Android 分流：qwenEligible 只对空首句（纯唤醒）返回 true；纯唤醒先腾讯说“我在”再交给 Qwen 实时对话；首句带问题的轮次走既有确定性链路。 3) 个人上下文改为 Redis 缓存 10 分钟 + 限时 2.5s 加载：首次超时用基础指令先建连，后台补写缓存，第二次起命中 4858… |
| BP-001 | 血压个人校准只在手机端生效：ESP 小智 MCP / Web / 分析链路仍播报穿戴原始值 | P0 | fixed | ① `bp_calibration_store` 增加统一工具：`offsets/has_calibration/adjust_pair/calibrate_labeled_text/calibrate_bare_bp_text/calibration_note/apply_to_types/apply_to_bp_latest/resolve/load_calibration_cached(60… |
| FORTUNE-001 | 首页副标题显示「今日卦象」，用户要求只显示今日运势、不得提卦象 | P2 | fixed | 输出改为 `今日运势：<白话建议>；<个性化提示>`；卦名只作内部稳定取象不进文案；带卦辞原文的意象统一改写为白话运势；Android 缓存判定改为不含「今日运势」或含「卦象」即强制刷新。 |
| MCP-002 | 小智 MCP 用硬编码默认账号兜底，多设备场景会把 A 的数据答给 B | P0 | fixed | 默认常量只作历史测试 ID 保留，不再参与身份解析；只有**显式配置** XIAOZHI_MCP_ACCOUNT_ID + XIAOZHI_MCP_MEMBER_ID 才允许单人环境兜底。绑定表为空 / 多归属且缺 deviceId 时一律 return 空身份 → 回“这个设备还没有绑定到家庭”。预热阶段同样不再借用默认账号：没有唯一归属就跳过账号级预热。 |
| ESP-020 | 小智 MCP 预查公共知识库后丢弃，同一轮重复检索且第一次纯等待 | P1 | fixed | 把已查到的 KB 通过 extra_context 传给 answer_through_dialog 并注入 system prompt；桥接新增 _self_public_kb()，**仅在调用方没给时**才自查，保证一轮只有一份 KB。 |
| ESP-021 | 症状兜底不可达：symptom_q 是死变量，build_symptom_answer 写在 return 之后 | P0 | fixed | 不含“分析”的症状句在确定性链路末尾先给 build_symptom_answer 症状卡（含红旗/就医边界）；含“分析”的症状句把 symptom_fallback=True 传入对话链路，模型空答时再用症状卡兜底。 |
| CHAT-021 | 语音记录保存失败仍播“好的，已帮您记录并存档” | P0 | fixed | 失败分支显式改写 reply_text/confirmation_text 为“这次没有记录成功，请再说一次。”，并置 needs_ai_chat=False（不得转 LLM 掩盖失败）。 |
| DAILY-002 | 每日汇总用 naive UTC 日界，本地 00:00–08:00 的数据被算到前一天 | P0 | fixed | 新增 daily_report_service.local_day_bounds(day)（Asia/Shanghai → naive UTC 半开区间），替换检查/文档/健康事件/问询四处日界，以及穿戴 metrics_summary 的 start_at/end_at。实测 2026-12-12 得到 12-11T16:00..12-12T16:00（正好 24h）。 |
| BP-002 | 血压校准客户端未统一以服务端为准（Harmony/iOS 只本地存，Web 无入口） | P1 | in_progress | 待办：① Harmony/iOS 保存/清除后 PUT /records/members/{id}/bp-calibration，回前台在已校准时补同步；② Web 档案页补校准入口（读/写同一接口）；③ 三端展示改为“读服务端校准值”，不再各自叠加，避免二次偏移。 |
| DEV-004 | 解绑并清除设备数据：必须区分五种回执，不得一律显示“已清除” | P1 | fixed | 后端 `POST /devices/unbind/prepare` 返回 `clear_supported/clear_method` 并签发 300s 一次性 `clear_token`；`confirm` 接收五档 `clear_result`（cleared/write_failed/no_response/unsupported/not_attempted）并写 `device_unbin… |
| DATA-006 | 首页三餐复盘未带本地日期，服务端按 UTC 判“今天”会串天 | P1 | fixed | 按手机本地日期拼 `?date=yyyy-MM-dd`（与 DailyReportActivity 一致）；接口本就支持 `date` 查询参数。 |
| UI-009 | AI 康养准则卡每次重建都无条件请求，重复触发 AI 分析 | P1 | fixed | 请求前加 `AiSlotCache.isCurrentSlot(KIND_GUIDANCE)` 门禁；请求成功后 `AiSlotCache.markCurrent` 记录快照所属 slot（否则永不命中）。 |
| UI-010 | 后端动态文本未过 DisplayText 清洗（裸 optString 直出） | P2 | fixed | 两处改为 `DisplayText.clean` / `DisplayText.paragraphs` 后再 setText。 |
| UI-011 | 长辈模式把康养准则正文设为 GONE，与「功能不隐藏」字面冲突 | P2 | accepted | **产品决策：允许收起，但必须保留入口**（首页保留「今日方案」按钮可进入完整内容）。已在 AGENTS.md 把该条写成例外：“长 AI 建议收起但保留今日方案入口（收起≠删除）”。这不是代码缺陷，是规则文案与体验取舍的统一。 |
| DEV-005 | 戒指页 ECG 入口仍用 ecgNativeAvailable 显隐 | P1 | fixed | 只按 profile 能力位 `caps.supports("ecg")` 判断；native 加载失败由 EcgMeasureActivity 明确报错。 |
| AI-005 | 健康评分按记录条数/事件数抬分，且 archive 响应缺 tone | P2 | fixed | monitoring_score 改为 `60 if (parsed_docs or event_count) else 20`，条数不再影响分值；archive_service 新增 `_score_tone()`（≥80 good / ≥60 fair / 其余 attention）并输出 tone。 |
| CHAT-022 | 时间建议兜底只在 text-stream 生效，/chat 与 ESP 网关只靠 prompt | P2 | fixed | 新增 `_sanitize_time_text()` 并接到 /chat/generate 出口（content/reply 双字段）、ESP speak_text 播报前、voice_controller 导出；清洗失败原样返回，绝不丢答案。 |
| AI-006 | Agent 链路上下文过轻：缺时间/舌象/检查/知识库 | P2 | fixed | 改为优先复用 voice_controller._live_daily_context（含时间/舌象/最近检查/公共+个人知识库），失败才退回轻量版；该阶段拿不到问句故 query 传空串（只有按问题检索知识库一段依赖它）。 |
| NOTIFY-002 | Harmony 通知路由缺 sos / family_analysis / reminder 分支 | P2 | fixed | 补 `sos → sos`、`family_analysis → familyAlerts`、`reminder/task_due → goals`，对齐 Android/iOS。 |
| WEAR-004 | 健康数据（尤其步数）数值不对：换绑后历史丢失、累计播成最后一条、UTC 分日、查询静默截断 | P0 | fixed | ① 新增 device_service.resolve_device_scope()：按 MAC（normalize_device_scope_key）把同一台物理设备的历次绑定行（含 revoked）合并为一个可见范围，不同 MAC 仍隔离；summary/query_metrics/daily_series 全部走该口径，响应新增 device_scope{device_id,mac,row_… |
| WEAR-005 | 设备端当日计数重置时整日累计被当增量重复上报（历史日出现虚高） | P1 | monitoring | WEAR-004 已修「读口径」（换绑合并、合计播报、本地日、截断），客户端重置检测与历史数据清理属待办： ① 客户端：设备计数重置时以「新累计 - 0」为基线并落 device_reset 标记，同一天多次重置只允许一次整日累计补报； ② 历史数据：异常日仅在用户确认后清理，不擅自动用户数据。 **已核实不是缺陷的部分**：11-30 的 4 条负值记录（-6434 步）是 `RingSyncM… |
| WEAR-006 | 穿戴电量长期显示 80% 以上（一周不充电也不掉）、同步不及时、下钻页与首页不是同一刷新机制 | P0 | fixed | ① Android 新增 WearableBattery（唯一可信度判定：fresh/aging/stale/suspect/unknown + charging/percentMode/level/dropAt），RingReader 严格区分 percent 与 0–4 档位，档位不再冒充百分比；RingDeviceStore 增 battery_percent_mode / battery_… |
| ESP-022 | I2C 总线并发未全局加锁：clear bus failed 刷屏、电量计与触摸持续读失败 | P1 | fixed | ① cx25601n.cc 引入 `i2c_bus_lock.h`，每次总线事务经 `I2cBusGuard` 先取全局 `metalio_i2c_lock`（跨驱动同一把锁）； ② `hw_init_defaults()` 整段默认值初始化在外层持本地锁跑完，避免其他驱动插进「读-改-写」序列中间导致充电寄存器半配置； ③ 因该函数内部会调 `cx25601n_set_vreg_mv()` / … |
| ESP-023 | 今日首检在 ESP 与手机端都查不到：实时上下文与 preanswer 均无首检分支 | P0 | fixed | ① 新增 `service/first_check_context.py`：`build_first_check_context()` 读 `first_check_service.get_day()`，渲染「面象/舌象/风险等级/结论/今日注意」；今日未做时回退最近一次并标注「今日尚未做」，绝不返回“从来没做过”；`_condense_summary()` 把四段式长文压成要点，避免把整篇报告和… |
| WEAR-007 | 电量仍不准（深入）：判定逻辑存在但三处漏口让不可信值绕过、且生产从未写入电量 | P0 | fixed | ① 新增 `service/battery_health.py`（纯计算、无 DB 依赖）作为唯一事实来源：`evaluate_battery(meta, last_sync_at, now)` 五态判定 + `merge_battery_meta()` 入库口径；`device_service.battery_status()` 与 `_merge_battery_meta()` 改为薄封装复用… |
| ESP-024 | ESP 与全端不知道用户姓名/年龄：preanswer 无身份分支、模型上下文只给「称呼」不给年龄 | P0 | fixed | ① 新增 `service/identity_answer.py`：`IDENTITY_PATTERNS` 识别「我叫什么/我是谁/我多大/我几岁/我今年几岁/我姓什么」等，`_NOT_IDENTITY` 排除「我叫你/怎么叫」；`render_identity()` 按问句类型给确定性回答（只问名字→「您叫黄磊」；只问年龄→「您今年 51 岁」；问「我是谁」→「您是黄磊，男，51 岁」），信息缺… |
| ESP-025 | 体质测评/转介包/分享卡 ESP 无落点；分析上下文缺成员档案摘要 | P0 | fixed | ① 新增 `service/care_artifact_answer.py`：`answer_constitution/answer_referral/answer_share_card` + `answer_care_artifact` 分派，接入 `preanswer`，返回 `local_care_artifact`； ② `_live_daily_context()` 在读穿戴之前补注入「… |
| ESP-026 | 数据对象被误判为分析类：「我的舌象怎么样」返回空而「我的舌象记录」正常 | P0 | fixed | ① 从 `_ANALYSIS_MARKERS_STRICT` 移除「舌象」「体质」； ② 新增 `_DATA_OBJECTS`（舌象/舌苔/舌质/舌头/体质/首检/体检/报告/档案/记录/提醒/待办/定位/行踪/转介/分享卡）与 `_ANALYSIS_INTENT`（分析/评估/解读/原因/为什么/怎么回事/怎么看/怎么办/怎么调理/建议/注意事项/要不要紧/严重/危险/正常吗/帮我看看）；`is… |
| WEAR-008 | IZ18 周期性失联：App 读不到数据、设备像死机，重连/放上充电器后立刻恢复 | P1 | monitoring | ① App 侧（已做）：失败立刻断开并走「未连接 → 重新连接」路径，避免假连接死循环；断连时不受 5 分钟新鲜度门控，退避到期即重连；电量与同步状态分别记录，首页「数据过期」横幅带失败原因（`lastFailWhy`），让用户知道是设备没响应而不是 App 卡了。 ② 判定归因（已做）：`WearableBattery` 的 `suspect` 与 `WearableAlertNotifier`… |
| ESP-027 | ESP 回答播到一半突然没有声音，但屏幕仍显示「回答中」（文字继续下发） | P0 | fixed | ① 电源管理不再在「本应正在播放」时关输出：`CheckAndUpdateAudioPowerState()` 增加保护——若 `audio_playback_queue_` 或 `audio_decode_queue_` 非空（说明正在说话），即使 15 秒无输出也**不关闭** codec 输出，只记录 WARN，避免「播一半被静音」。 ② 丢包不再静默：`MqttProtocol` 的 UD… |
| ESP-028 | ESP 播报占位文本「% kangyang_qa...」而非真实回答 | P1 | monitoring | 待修（monitoring）： ① 网关下发 TTS 前必须过滤内部占位：任何包含 `% kangyang_qa`、`kangyang_qa`、`%s`、`{...}` 未渲染占位、或纯工具名的 sentence_start 一律丢弃，不送设备； ② 追查该文本从哪里构造（`xiaozhi_mcp.py` 工具注册处 vs 网关 progress 事件），确保 progress/tool 名称走独… |
| ESP-029 | 「首检」关键词无条件劫持：所有首检查询都返回「首检提醒没有发出」，从不查记录 | P0 | fixed | `xiaozhi_mcp._answer` 的首检分支改为**先判动作再看是否触发**： ① 用 `chat_preanswer_service._FIRST_CHECK_ACTION_PATTERNS`（祈使句：做一次首检/做下首检/做个首检/开始首检/帮我做首检/帮我拍/来一次首检/拍一张/重新做首检/要拍首检/现在做首检）判定是否为**动作**； ② 只有动作为真才 `_request_fi… |
| ESP-030 | 年龄查不到的真正原因：身份识别靠硬编码句式，模型逐次改写导致永远漏匹配 | P0 | fixed | 把年龄识别从**句式枚举**改为**语序无关的结构判定**： ① 新增 `_normalize()`：剥除标点、空白、语气符号（模型改写会随意增删）； ② 新增 `_AGE_SUBJECT`（年龄/年纪/岁数/年岁，可带「我/今年/的」）与 `_AGE_ASK`（多大/几岁/多少/几/多大年纪…），**两者同时出现即判为年龄问句**——与语序、有无「的」「是」、标点完全无关，覆盖「我今年的年龄是多… |
| REC-009 | 档案里出现「2026-11-23 体检」等不存在的检查日期（上传时间被当化验/体检日期） | P0 | fixed | 重写 `_guess_checkup_date()`（2026-12-12），按优先级+反例排除，绝不退化到上传时间： ① **强标签**（检查日期/采样时间/采集时间/送检日期/报告日期…）必须紧邻在日期**之前**（中文书写习惯 `标签：日期`），避免同句更早的日期沾光抢占；「采样/采集」排在「检验/报告」之前——化验单常「6/28 采集、6/29 报告」，应取来院采样日； ② **上传/UI… |
| ESP-031 | 22 处用户数据域 MCP 查不到；分析上下文缺 5 项（含健康文档 22 份、设备电量） | P0 | fixed | ① 新增 `service/records_qa.py`：12 类资料直答，接入 `preanswer` 返回 `local_record`，并加入 `_DIALOG_EXCLUDED_QUERY_TYPES`（一次性查询不入历史）。每类都**无数据时明确说缺什么 + 去哪补**，绝不返回空串； ② 模型导入按真实模块修正（`voice_models` / `member_preference_m… |
| REC-010 | 建档流程缺少质检：同一份报告可重复建档，日期错误也直接入库 | P0 | fixed | 新增 `service/checkup_quality_gate.py`（纯函数、零 token、不碰 DB），并在 `records_service._create_checkup_with_items()` **写库前**强制调用： **① 内容去重（与日期无关，核心）**    - `content_fingerprint()` 只取报告正文/指标签名/摘要，**刻意排除日期与机构**；  … |
| ESP-032 | 化验单可引用性端到端验证：模型分析确实引用了真实化验值（15/15 通过） | P1 | fixed | ① 修正查询字段为 `value_num` / `value_text`； ② 增加**中文数字归一化**（`cn_to_arabic`）：支持「X点YZ」小数、「一万八千七」口语省略、「三十三点三」多字整数、「乘十的N次方」指数形态，归一后再与真实值比对； ③ 判据区分问题类型：「化验/血脂/肝肾」类必须引用化验值；「综合身体状况」类引用血压/睡眠/步数即算通过（模型据最相关指标回答是正确行为）… |
| REC-011 | 个人建档流程三端不一致（安卓4步/Harmony 4步但内容不同/iOS 仅1屏） | P0 | fixed | ① 新增三端统一规范 `docs/onboarding-parity-spec-2026-12-12.md`，逐字段锁定 4 步的标题、字段、校验范围、按钮行为、提交 JSON 结构与验收清单，作为唯一事实来源（改建档必须先改该文档再三端同步）。 ② **HarmonyOS**：`Index.ets` 的 `onboardingView()` 重写为与 Android 一一对应的 4 步（`onb… |
| REC-012 | 安卓「解绑并清除」提示「无法发起清除：服务暂时不可用」 | P0 | fixed | 把 `if platform == "yucheng" and ios:` 改为 `if primary == "yucheng" and ios:`，使用函数内已定义的 `primary`。 回归要求：`prepare_unbind()` 对任意 device_id 都不得抛 `UnboundLocalError`。 |
| REC-013 | 鸿蒙建档/档案页提示「读取待确认更新失败：HTTP 404 Not Found」 | P0 | fixed | ① **API 层统一防护**：`Api.request()` 检测到路径含 `/members//` 时直接返回空信封 `{"Data":{"items":[],"total":0}}`，不发请求——一次性覆盖全部 20 处调用，既避免 404 污染界面，也省网络往返。 ② **页面层补解析**：`openUpdates()` 在 memberId 为空时先调 `resolveOnboardin… |
| REC-014 | 解绑后穿戴设备未从「我的设备」立即移除 | P0 | fixed | ① **服务端统一兜底**（四端一次修好）：`list_devices()` 在 `status` 缺省时加 `MemberDevice.status != "revoked"`，即默认只返回 `active` + `pending`；需要查历史/审计时显式传 `status=revoked`。 ② **Android 清理补全**：`DevicesActivity.finishUnbind()`… |
| ESP-033 | claw4 死机：上下文注入性能回归，公共知识库单次 23.6 秒拖垮整轮 | P0 | fixed | ① 5 项注入改为**并发**（`asyncio.gather`），耗时取最慢一项而非累加； ② 每项加**硬超时**（评分 2.5s / 定位 1.2s / 准则 1.5s / 私库 1.5s），整体再加 **4 秒总预算**兜底，超时就用已拿到的部分； ③ **复用已有 `_full`**（成员档案段已取过 `get_full_record`），消除重复重查询； ④ **移除 live con… |
| VOICE-004 | 唤醒后分析类回复缓慢（8–12s）且中途截断：SSE 响应头被前置取数与整段生成拖住，播放层硬上限 3 句/220 字 | P0 | fixed | 后端：`dialog_voice_bridge._stream_answer` 新增 `on_sentence` 逐句回调（首句放宽到逗号且≥6 字，完整文本仍返回用于落库）；`answer_through_dialog` 透传 `on_sentence` 并合并只有【标题】的短句；`xiaozhi_gateway` 详细模式改为逐句 TTS，MCP 主线补发 `tts start`；`voice… |
| VOICE-005 | 常驻唤醒服务跑几天后 token 过期：TTS/ASR 401 后整句静默跳过，表现为「唤醒后 5–10 分钟才回复/中途停住」 | P0 | fixed | `ServerTts`：token 改为 `volatile` + `updateToken()`；`fetch()` 对 401/403 抛 `AuthError`，捕获后 `ApiClient.refreshAccessToken()` 刷新并重试同一句（只重试一次）。 `WakeWordService.chatTurnStream()`：401/403 时刷新 token、更新 `Serve… |
| ESP-034 | claw4 运行 6.75 小时后 UI 卡死：内存 211KB→60KB 无保护 + 电量计离线不自愈 | P0 | fixed | 与 ESP-033（回答超时）完全不同，本次是**设备端 UI 卡死**。现场：① 连续运行 24307095ms≈6.75h；② **30 秒内除电量计外零日志**（协议/音频/UI 全静默），但 `CareRing net status online=1` 每 2 秒照打（WiFi 通、独立任务活着 = 显示在线却点不动）；③ **内存仅 60-65KB**（启动时 211KB）→ 6.75h 耗 ~150KB；④ 内核1 CPU 29%→35-52%；⑤ `BQ27220 0x107`（TIMEOUT）连续 11151 次；⑥ 服务器 MCP `ready`/`ping` 正常、CPU 0.10%、`last_call_at` 6h45m 无请求 → 非服务端瓶颈；⑦ coredump 字节与历史一致 → **hang 非 panic**。**两个固件缺陷**：A 无低内存保护（只打印不处置，撑到 LVGL 分配失败才卡死）；B 电量计 `dev_` 一旦非空就永不重新 probe（离线即永久离线）。**已改固件并烧录验证**（`Hash of data verified`）：① 低内存分级保护——`<80KB` 连续3次释放图片缓存，`<50KB` 连续3次 `esp_restart()`；② 电量计 `consecutive>=100` 拆句柄重新 probe（10s 节流），持续 10 分钟报硬件检查。回归：固件含全部新逻辑串；烧录后内存 208KB；**90 秒零错误零告警**（原 11151 次失败）；内存 106KB 零波动；电量 87%/4089mV；online=1。 |
| CHAT-023 | 手机端/ESP 分析问句先跑完整本地漏斗再被丢弃：preanswer 白等 2–5 秒 | P1 | fixed | 安全闸门之后立即判断：含「分析/评估/解读」且 `analysis_scope.is_care_analysis_query()` 为真 → 直接返回空，交给模型链路。「我的体检报告怎么样」「我的舌象记录」这类查询句行为完全不变（不含显式分析动作）。 |

，每餐空一行。 |
| UI-007 | 长文本挤成一团，段落之间没有空行 | P2 | fixed | 新增 DisplayText.paragraphs（逐行trim、

分段、≤14字短行豁免）；接入 NativeUi.text、ChatAdapter、HomeFragment三餐/运动/其他、CareFragment、TongueActivity；首检报告标题后加空行。 |
| UI-008 | 血压14天基线折线没有日期 | P2 | fixed | 新增 setDates/setDateColor，在折线上方留14dp画首/中/尾日期(MM/dd)，颜色用care_muted避免与预警橙混淆；图高96→110dp；HomeFragment 从 series[*].date 收集。 |
| CARE-009 | 今日首检后台完成无语音提醒 | P2 | fixed | finish() 增加 speakResult()：成功/失败各播一句，走 ReminderVoiceService 与语音开关；仍不弹通知。 |
| DOC-001 | 上传体检PDF后只显示未识别指标，血常规/肝肾功能缺失 | P0 | fixed | _RANGE/_REF_AFTER 支持～〜–—－ー；单边阈值＞/≤/≥落ref_low/ref_high；乙肝阴性\|\|<0.9判读串取阈值；单位支持*10^9/L；新增detect_section+26类SECTION_KEYWORDS按小节归类；过滤超声影像描述与M型行；阳性/阴性不作指标名；_append_missing_checkup_items 同名指标刷新 category/ref… |
| ESP-008 | ESP 查询类要 3-5 秒才回：每次唤醒都重建 WSS 通道，握手 1.0s/4.1-4.4s 两档抖动 | P0 | in_progress | 方向：①待命期保持或预开通道，唤醒即发音频不等握手（E-Ink4 已有 re-preload 思路，Claw4 的 ParkVoiceUiProtocol 方向相反需改）；②把 P4 备份线上的首音优化 cherry-pick 回主线（2da88e8/665f835/0caddf3/e7d2ae2/1578dbf/a6c71f4/1c6f668/4f5b175）；③TTS 首包下发前先发 tts … |
| ESP-009 | ESP 分析类要 10 秒：取数串行 + 详细模式 LLM 非流式 + 知识库预查白等 2.5s 后丢弃 | P0 | fixed | 已改（2026-12-12 复核）：① 五路取数改 asyncio.gather 并行 + CONTEXT_BUDGET_SECONDS=6.0 总预算，超时用部分上下文继续（dialog_voice_bridge.py:53/269-291）；② 详细/简短统一走直连 LLM 的 astream 流式，不再用 ainvoke 等整段（dialog_voice_bridge.py:323/97-1… |
| ESP-010 | P4 的 33 条首音/唤醒优化只存在于 kang-latest-ui，main 与 s3-185b 都没有 | P1 | in_progress | 不要把 kang-latest-ui 整体 merge（UI 与 s3-185b 圆屏适配会冲突）；按首音/唤醒/联网相关挑 8 条 cherry-pick 到 main：2da88e8、665f835、0caddf3、e7d2ae2、1578dbf、a6c71f4、1c6f668、4f5b175。本轮仅定位，未改分支。 |
| DOC-002 | 重复上传的体检文档重复显示且长期卡在解析中 | P1 | fixed | _heal_stale_document：parsing 超 15 分钟标记 failed 并给重新解析提示；_dedupe_documents：同名+同大小+exam/report 只保留最新一条；清理该账号 4/27 PDF 的 8 条重复（保留 1 条）。 |
| DOC-003 | 历史检验报告/影像报告解析为0项或参考范围缺失 | P0 | fixed | 剥☆★△▲◇◆□■；_RANGE/_REF_AFTER 支持--并归一—－；单位匹配前剥离↑↓；允许成对括号名称；新增 extract_imaging_items 抽检查项目/影像诊断/影像所见并压中文间空格；日期识别前压空格；_metadata_line 命中但可解析出指标时不跳过。 |
| DOC-004 | 客户端检查报告不显示识别出的指标明细 | P0 | fixed | 新增 buildCheckupItemsView/buildCheckupItemRow：按分类分组、显示指标名/值/单位/参考范围，异常橙色并加↑↓，ref_text 缺失时用 ref_low/ref_high 回退。 |
| DOC-005 | 体检记录/检查报告分卡各自排序，未混合按日期 | P1 | fixed | 删除两张卡，新增 buildAllCheckupsCard：合并全部 checkups 按 checkup_date 倒序（同日按 created_at），未标日期排最后；标题统一「检查记录」。 |
| DOC-006 | 影像/超声报告显示未识别指标且摘要为报告正文 | P1 | fixed | report_summary 无结论时为 null；新增 _clean_summary（压空格/只留结论片段）与 _summary_from_imaging_items（检查项目+影像诊断）；checkup_analysis_service 新增 _has_imaging_findings，unknown+影像类改为影像说明文案；客户端影像明细标「影像描述」，无指标 unknown 标「无量化指标… |
| ESP-011 | 分析类回答被流式早退截断，内容粗糙不全面（700字被砍到166字） | P0 | fixed | ① 流式改为**完整收完**（budget=30s 仅作安全阀，正常 6-7s 不触发），删除首句早退逻辑；② max_tokens 380→700；③ 输出要求改为六段结构（结论/数据依据/档案与检查/可能原因/今天可执行/复测与边界），总长 400–480 字，每部分精炼；④ 在 answer_style.MASTER_ANSWER_SUFFIX 增加「全局强制·严禁截断分析内容」段落，覆盖所… |
| ESP-012 | 问睡眠深睡/浅睡答“查不到”：分期明细存在 value_text 却被只取总时长丢掉 | P0 | fixed | ① sleep_insight.describe() 增加 stage_text/stage_at 字段（11 处 return 全部带出）；② summarize() 增加 stage_text/stage_at（按醒来时间取最新一段）；③ 新增 voice_controller._spoken_sleep_stages() 把「1h 35m」转成「1小时35分钟」；④ _sleep_windo… |
| ESP-013 | 所有数据必须可深入查询/下钻：最高最低平均趋势跨天范围原先都只回当前值 | P0 | fixed | 新增 service/metric_drilldown.py 统一下钻引擎：① detect_metric 识别 11 类指标别名；② detect_range 支持今天/昨天/前天/近N天/本周/上周/本月/昨晚；③ detect_agg 支持最新/最高/最低/平均/合计/趋势；④ 血压按 value_text 解析收缩/舒张成对播报（不再播单值平均 114.528）；⑤ 睡眠分期参与聚合（最高… |
| ESP-014 | 问「刚才去哪了/今天的行程」答查不到：问询链路从未接入定位数据 | P0 | fixed | 新增 `service/location_query.py`：按时间范围读定位记录、按地点归并停留段、区分「刚才在哪」与「今天的行程」两种答法、无数据回退最近 24 小时不谎报；接入 `chat_preanswer_service`（在数据类查询之前）；`xiaozhi_mcp._warm_answer_stack` 增加 `location_query.warmup()`，把首次导入与 DB 往… |
| ESP-015 | 问「我的舌象记录」返回空：含分析词被误判为分析类 | P0 | fixed | `analysis_scope.is_care_analysis_query` 增加两条前置排除：① 含「记录/报告/档案/历史/最近一次/查一下/有没有」等**查记录**措辞，且没有真正的分析动词（分析/评估/原因/为什么/建议/严重）→ 按数据查询处理；② 含「多少/几次/多久」等数量词且无分析动词 → 按查询处理。 |
| ESP-016 | `_spoken_text` 函数在生产代码中缺失，问用药类问句抛 NameError | P0 | fixed | 按 2026-11-28 备份中的原始实现补回该函数（去 Markdown/编号/表情/URL，换行转顿号）。 |
| ESP-017 | 简短模式落到 Agent 链路导致答非所问（问头痛/睡眠却答“骨折请拨打120”） | P0 | fixed | ① `dialog_voice_bridge` 两种模式统一走直连 LLM（`if True:` 取代 `if detail:`），区别只体现在输出规格；② 详细模式强制 6 段【】标题、400–480 字，简短模式 2–3 句 120–160 字且仍须含个人数据与建议；③ 两种模式都加「聚焦纪律」；④ 新增 `_normalize_detail_sections()` 把「一、结论」「**结论*… |
| DEV-002 | 非本程序 App 可用出厂密码 0000 连接已绑定的穿戴设备 | P0 | fixed | 首次绑定后强制设置 4 位新密码并写入固件：后端新增 device_meta.device_pwd 存取与 /devices/{id}/password、/devices/password-pending 接口；Android DevicePwdStore+DevicePwdSetupActivity+DevicePwdGuard（modifyDevicePwd），连接改用存储密码；Harmony… |
| DEV-003 | 穿戴设备未设密码时缺少持续提醒 | P1 | fixed | 三端各加 4 小时巡检：Android DevicePwdReminder+DevicePwdAlarmReceiver（AlarmManager.setAndAllowWhileIdle）；HarmonyOS RingSync.startDevicePwdWatcher（setInterval）；iOS DevicePwdWatcher（Task 循环）。查 /devices/password-… |
| PERM-001 | 新安装后未引导配置必要权限 | P1 | fixed | Android 新增 PermissionSetupActivity：10 项权限逐项显示状态+一键申请+完成标记，MainActivity.onCreate 判断 needsSetup 先跳转。iOS 新增 PermissionSetupView + PermissionSetupState，RootView 用 sheet 首启弹出且不可下滑关闭。 |
| KB-001 | 每日知识采集实际每 30 分钟跑一次（当天只跑一次的去重占位写不进库） | P0 | fixed | worker/tasks.py 新增模块级常驻事件循环 run_async()（new_event_loop + run_until_complete，不关闭循环），把 tasks.py 内全部 asyncio.run 桥接点改为 run_async（harvest/archive/alert/profile 四条链路）。 |
| ESP-018 | 问句等待期间全程静默致设备端超时截断；取数阶段遇事件循环阻塞可拖到 15 秒 | P0 | fixed | 【固件侧，方案 A】`ScheduleRecordPad` 从“只对记录类垫句”扩展为通用等待垫句：记录类 1.2 秒、其它问句 3.0 秒，只说一次，收到 TTS start 立刻取消；新增 `IsFillerUtterance()` 过滤“这个/那个/嗯/喂”等填充语与 ≤2 汉字噪声，避免环境噪声反复触发；复用现有 `assets/common/record_wait.ogg`（本机无 ff… |
| PERF-001 | 手机端语音问答延迟 3-5 秒（比 ESP 慢） | P0 | fixed | pipeline.py 新增 _store_search_async 并把 find_entities/search/detect_books/book_titles/related 全部改 asyncio.to_thread。多 worker 方案因每 worker 重复加载 36 万文档 KB 索引导致 OOM，已回滚 main.py 并保留备份。 |
| VOICE-002 | 手机端语音未使用 Qwen 优先，全部走腾讯 TTS | P1 | reverted | 曾改为 QWEN_VOICE_PILOT=true，但 VOICE-003 证实 Qwen Live 端点只接受音频输入、唤醒前那句话不在音频流里，文本事件全无效并导致 365 秒超时；2026-12-12 已**回退为 false**（WakeWordService.java:661），并保留 qwenEligible 边界。要重开必须先实现“把唤醒音频转发给 Qwen”，不是改一个常量。 |
| PERM-002 | 权限页只能应用内申请，无法直达系统设置 | P1 | fixed | Android 重写权限页：每项未开启可点击直达 ACTION_APPLICATION_DETAILS_SETTINGS、新增「打开本应用系统权限设置」「打开系统通知设置」、用 shouldShowRequestPermissionRationale + asked 标记识别永久拒绝、onResume 自动刷新。HarmonyOS 新增 permissionSetupView（checkAcces… |
| PERF-002 | 手机端回答问题慢、长时间无回复（单 worker 串行排队） | P0 | fixed | 改 gunicorn + uvicorn.workers.UvicornWorker + --preload：master 加载 KB 一次，fork 出的 worker 通过写时复制共享内存。workers=3，内存 857MB/3.5GB。同时 /voice/qwen 的上下文预取从建连前串行改为建连后后台并发加载。 |
| PERF-003 | 首页问候副标题改版后仍显示旧文案（时段缓存未失效） | P1 | fixed | 缓存 life_text 不含「今日卦象」时视为过期，强制重新请求。 |
| ESP-019 | 小智官方 MCP 主线失效：语音落到自有网关的 Qwen/腾讯 TTS；空闲省电关麦导致设备喊不应 | P0 | fixed | ① OTA 恢复官方主线优先：`GetCheckVersionUrl()` 默认 `https://api.tenclass.net/xiaozhi/ota/`，NVS 里残留的自有网关地址自动迁回官方；`CheckNewVersion` 官方失败时才显式降级到自有网关（日志 `switch to gateway`），并保留 NVS 上次成功配置兜底；删除「非自有域名即 EraseAll」的 mq… |
| VOICE-003 | Qwen 语音问完无回应，6-10 分钟后才报超时 | P0 | fixed | 1) 后端不再向 Qwen 转发文本，仅在本地记录用于落库（用户语音已在音频流里）。2) Android 分流：qwenEligible 只对空首句（纯唤醒）返回 true；纯唤醒先腾讯说“我在”再交给 Qwen 实时对话；首句带问题的轮次走既有确定性链路。 3) 个人上下文改为 Redis 缓存 10 分钟 + 限时 2.5s 加载：首次超时用基础指令先建连，后台补写缓存，第二次起命中 4858… |
| BP-001 | 血压个人校准只在手机端生效：ESP 小智 MCP / Web / 分析链路仍播报穿戴原始值 | P0 | fixed | ① `bp_calibration_store` 增加统一工具：`offsets/has_calibration/adjust_pair/calibrate_labeled_text/calibrate_bare_bp_text/calibration_note/apply_to_types/apply_to_bp_latest/resolve/load_calibration_cached(60… |
| FORTUNE-001 | 首页副标题显示「今日卦象」，用户要求只显示今日运势、不得提卦象 | P2 | fixed | 输出改为 `今日运势：<白话建议>；<个性化提示>`；卦名只作内部稳定取象不进文案；带卦辞原文的意象统一改写为白话运势；Android 缓存判定改为不含「今日运势」或含「卦象」即强制刷新。 |
| MCP-002 | 小智 MCP 用硬编码默认账号兜底，多设备场景会把 A 的数据答给 B | P0 | fixed | 默认常量只作历史测试 ID 保留，不再参与身份解析；只有**显式配置** XIAOZHI_MCP_ACCOUNT_ID + XIAOZHI_MCP_MEMBER_ID 才允许单人环境兜底。绑定表为空 / 多归属且缺 deviceId 时一律 return 空身份 → 回“这个设备还没有绑定到家庭”。预热阶段同样不再借用默认账号：没有唯一归属就跳过账号级预热。 |
| ESP-020 | 小智 MCP 预查公共知识库后丢弃，同一轮重复检索且第一次纯等待 | P1 | fixed | 把已查到的 KB 通过 extra_context 传给 answer_through_dialog 并注入 system prompt；桥接新增 _self_public_kb()，**仅在调用方没给时**才自查，保证一轮只有一份 KB。 |
| ESP-021 | 症状兜底不可达：symptom_q 是死变量，build_symptom_answer 写在 return 之后 | P0 | fixed | 不含“分析”的症状句在确定性链路末尾先给 build_symptom_answer 症状卡（含红旗/就医边界）；含“分析”的症状句把 symptom_fallback=True 传入对话链路，模型空答时再用症状卡兜底。 |
| CHAT-021 | 语音记录保存失败仍播“好的，已帮您记录并存档” | P0 | fixed | 失败分支显式改写 reply_text/confirmation_text 为“这次没有记录成功，请再说一次。”，并置 needs_ai_chat=False（不得转 LLM 掩盖失败）。 |
| DAILY-002 | 每日汇总用 naive UTC 日界，本地 00:00–08:00 的数据被算到前一天 | P0 | fixed | 新增 daily_report_service.local_day_bounds(day)（Asia/Shanghai → naive UTC 半开区间），替换检查/文档/健康事件/问询四处日界，以及穿戴 metrics_summary 的 start_at/end_at。实测 2026-12-12 得到 12-11T16:00..12-12T16:00（正好 24h）。 |
| BP-002 | 血压校准客户端未统一以服务端为准（Harmony/iOS 只本地存，Web 无入口） | P1 | in_progress | 待办：① Harmony/iOS 保存/清除后 PUT /records/members/{id}/bp-calibration，回前台在已校准时补同步；② Web 档案页补校准入口（读/写同一接口）；③ 三端展示改为“读服务端校准值”，不再各自叠加，避免二次偏移。 |
| DEV-004 | 解绑并清除设备数据：必须区分五种回执，不得一律显示“已清除” | P1 | fixed | 后端 `POST /devices/unbind/prepare` 返回 `clear_supported/clear_method` 并签发 300s 一次性 `clear_token`；`confirm` 接收五档 `clear_result`（cleared/write_failed/no_response/unsupported/not_attempted）并写 `device_unbin… |
| DATA-006 | 首页三餐复盘未带本地日期，服务端按 UTC 判“今天”会串天 | P1 | fixed | 按手机本地日期拼 `?date=yyyy-MM-dd`（与 DailyReportActivity 一致）；接口本就支持 `date` 查询参数。 |
| UI-009 | AI 康养准则卡每次重建都无条件请求，重复触发 AI 分析 | P1 | fixed | 请求前加 `AiSlotCache.isCurrentSlot(KIND_GUIDANCE)` 门禁；请求成功后 `AiSlotCache.markCurrent` 记录快照所属 slot（否则永不命中）。 |
| UI-010 | 后端动态文本未过 DisplayText 清洗（裸 optString 直出） | P2 | fixed | 两处改为 `DisplayText.clean` / `DisplayText.paragraphs` 后再 setText。 |
| UI-011 | 长辈模式把康养准则正文设为 GONE，与「功能不隐藏」字面冲突 | P2 | accepted | **产品决策：允许收起，但必须保留入口**（首页保留「今日方案」按钮可进入完整内容）。已在 AGENTS.md 把该条写成例外：“长 AI 建议收起但保留今日方案入口（收起≠删除）”。这不是代码缺陷，是规则文案与体验取舍的统一。 |
| DEV-005 | 戒指页 ECG 入口仍用 ecgNativeAvailable 显隐 | P1 | fixed | 只按 profile 能力位 `caps.supports("ecg")` 判断；native 加载失败由 EcgMeasureActivity 明确报错。 |
| AI-005 | 健康评分按记录条数/事件数抬分，且 archive 响应缺 tone | P2 | fixed | monitoring_score 改为 `60 if (parsed_docs or event_count) else 20`，条数不再影响分值；archive_service 新增 `_score_tone()`（≥80 good / ≥60 fair / 其余 attention）并输出 tone。 |
| CHAT-022 | 时间建议兜底只在 text-stream 生效，/chat 与 ESP 网关只靠 prompt | P2 | fixed | 新增 `_sanitize_time_text()` 并接到 /chat/generate 出口（content/reply 双字段）、ESP speak_text 播报前、voice_controller 导出；清洗失败原样返回，绝不丢答案。 |
| AI-006 | Agent 链路上下文过轻：缺时间/舌象/检查/知识库 | P2 | fixed | 改为优先复用 voice_controller._live_daily_context（含时间/舌象/最近检查/公共+个人知识库），失败才退回轻量版；该阶段拿不到问句故 query 传空串（只有按问题检索知识库一段依赖它）。 |
| NOTIFY-002 | Harmony 通知路由缺 sos / family_analysis / reminder 分支 | P2 | fixed | 补 `sos → sos`、`family_analysis → familyAlerts`、`reminder/task_due → goals`，对齐 Android/iOS。 |
| WEAR-004 | 健康数据（尤其步数）数值不对：换绑后历史丢失、累计播成最后一条、UTC 分日、查询静默截断 | P0 | fixed | ① 新增 device_service.resolve_device_scope()：按 MAC（normalize_device_scope_key）把同一台物理设备的历次绑定行（含 revoked）合并为一个可见范围，不同 MAC 仍隔离；summary/query_metrics/daily_series 全部走该口径，响应新增 device_scope{device_id,mac,row_… |
| WEAR-005 | 设备端当日计数重置时整日累计被当增量重复上报（历史日出现虚高） | P1 | monitoring | WEAR-004 已修「读口径」（换绑合并、合计播报、本地日、截断），客户端重置检测与历史数据清理属待办： ① 客户端：设备计数重置时以「新累计 - 0」为基线并落 device_reset 标记，同一天多次重置只允许一次整日累计补报； ② 历史数据：异常日仅在用户确认后清理，不擅自动用户数据。 **已核实不是缺陷的部分**：11-30 的 4 条负值记录（-6434 步）是 `RingSyncM… |
| WEAR-006 | 穿戴电量长期显示 80% 以上（一周不充电也不掉）、同步不及时、下钻页与首页不是同一刷新机制 | P0 | fixed | ① Android 新增 WearableBattery（唯一可信度判定：fresh/aging/stale/suspect/unknown + charging/percentMode/level/dropAt），RingReader 严格区分 percent 与 0–4 档位，档位不再冒充百分比；RingDeviceStore 增 battery_percent_mode / battery_… |
| ESP-022 | I2C 总线并发未全局加锁：clear bus failed 刷屏、电量计与触摸持续读失败 | P1 | fixed | ① cx25601n.cc 引入 `i2c_bus_lock.h`，每次总线事务经 `I2cBusGuard` 先取全局 `metalio_i2c_lock`（跨驱动同一把锁）； ② `hw_init_defaults()` 整段默认值初始化在外层持本地锁跑完，避免其他驱动插进「读-改-写」序列中间导致充电寄存器半配置； ③ 因该函数内部会调 `cx25601n_set_vreg_mv()` / … |
| ESP-023 | 今日首检在 ESP 与手机端都查不到：实时上下文与 preanswer 均无首检分支 | P0 | fixed | ① 新增 `service/first_check_context.py`：`build_first_check_context()` 读 `first_check_service.get_day()`，渲染「面象/舌象/风险等级/结论/今日注意」；今日未做时回退最近一次并标注「今日尚未做」，绝不返回“从来没做过”；`_condense_summary()` 把四段式长文压成要点，避免把整篇报告和… |
| WEAR-007 | 电量仍不准（深入）：判定逻辑存在但三处漏口让不可信值绕过、且生产从未写入电量 | P0 | fixed | ① 新增 `service/battery_health.py`（纯计算、无 DB 依赖）作为唯一事实来源：`evaluate_battery(meta, last_sync_at, now)` 五态判定 + `merge_battery_meta()` 入库口径；`device_service.battery_status()` 与 `_merge_battery_meta()` 改为薄封装复用… |
| ESP-024 | ESP 与全端不知道用户姓名/年龄：preanswer 无身份分支、模型上下文只给「称呼」不给年龄 | P0 | fixed | ① 新增 `service/identity_answer.py`：`IDENTITY_PATTERNS` 识别「我叫什么/我是谁/我多大/我几岁/我今年几岁/我姓什么」等，`_NOT_IDENTITY` 排除「我叫你/怎么叫」；`render_identity()` 按问句类型给确定性回答（只问名字→「您叫黄磊」；只问年龄→「您今年 51 岁」；问「我是谁」→「您是黄磊，男，51 岁」），信息缺… |
| ESP-025 | 体质测评/转介包/分享卡 ESP 无落点；分析上下文缺成员档案摘要 | P0 | fixed | ① 新增 `service/care_artifact_answer.py`：`answer_constitution/answer_referral/answer_share_card` + `answer_care_artifact` 分派，接入 `preanswer`，返回 `local_care_artifact`； ② `_live_daily_context()` 在读穿戴之前补注入「… |
| ESP-026 | 数据对象被误判为分析类：「我的舌象怎么样」返回空而「我的舌象记录」正常 | P0 | fixed | ① 从 `_ANALYSIS_MARKERS_STRICT` 移除「舌象」「体质」； ② 新增 `_DATA_OBJECTS`（舌象/舌苔/舌质/舌头/体质/首检/体检/报告/档案/记录/提醒/待办/定位/行踪/转介/分享卡）与 `_ANALYSIS_INTENT`（分析/评估/解读/原因/为什么/怎么回事/怎么看/怎么办/怎么调理/建议/注意事项/要不要紧/严重/危险/正常吗/帮我看看）；`is… |
| WEAR-008 | IZ18 周期性失联：App 读不到数据、设备像死机，重连/放上充电器后立刻恢复 | P1 | monitoring | ① App 侧（已做）：失败立刻断开并走「未连接 → 重新连接」路径，避免假连接死循环；断连时不受 5 分钟新鲜度门控，退避到期即重连；电量与同步状态分别记录，首页「数据过期」横幅带失败原因（`lastFailWhy`），让用户知道是设备没响应而不是 App 卡了。 ② 判定归因（已做）：`WearableBattery` 的 `suspect` 与 `WearableAlertNotifier`… |
| ESP-027 | ESP 回答播到一半突然没有声音，但屏幕仍显示「回答中」（文字继续下发） | P0 | fixed | ① 电源管理不再在「本应正在播放」时关输出：`CheckAndUpdateAudioPowerState()` 增加保护——若 `audio_playback_queue_` 或 `audio_decode_queue_` 非空（说明正在说话），即使 15 秒无输出也**不关闭** codec 输出，只记录 WARN，避免「播一半被静音」。 ② 丢包不再静默：`MqttProtocol` 的 UD… |
| ESP-028 | ESP 播报占位文本「% kangyang_qa...」而非真实回答 | P1 | monitoring | 待修（monitoring）： ① 网关下发 TTS 前必须过滤内部占位：任何包含 `% kangyang_qa`、`kangyang_qa`、`%s`、`{...}` 未渲染占位、或纯工具名的 sentence_start 一律丢弃，不送设备； ② 追查该文本从哪里构造（`xiaozhi_mcp.py` 工具注册处 vs 网关 progress 事件），确保 progress/tool 名称走独… |
| ESP-029 | 「首检」关键词无条件劫持：所有首检查询都返回「首检提醒没有发出」，从不查记录 | P0 | fixed | `xiaozhi_mcp._answer` 的首检分支改为**先判动作再看是否触发**： ① 用 `chat_preanswer_service._FIRST_CHECK_ACTION_PATTERNS`（祈使句：做一次首检/做下首检/做个首检/开始首检/帮我做首检/帮我拍/来一次首检/拍一张/重新做首检/要拍首检/现在做首检）判定是否为**动作**； ② 只有动作为真才 `_request_fi… |
| ESP-030 | 年龄查不到的真正原因：身份识别靠硬编码句式，模型逐次改写导致永远漏匹配 | P0 | fixed | 把年龄识别从**句式枚举**改为**语序无关的结构判定**： ① 新增 `_normalize()`：剥除标点、空白、语气符号（模型改写会随意增删）； ② 新增 `_AGE_SUBJECT`（年龄/年纪/岁数/年岁，可带「我/今年/的」）与 `_AGE_ASK`（多大/几岁/多少/几/多大年纪…），**两者同时出现即判为年龄问句**——与语序、有无「的」「是」、标点完全无关，覆盖「我今年的年龄是多… |
| REC-009 | 档案里出现「2026-11-23 体检」等不存在的检查日期（上传时间被当化验/体检日期） | P0 | fixed | 重写 `_guess_checkup_date()`（2026-12-12），按优先级+反例排除，绝不退化到上传时间： ① **强标签**（检查日期/采样时间/采集时间/送检日期/报告日期…）必须紧邻在日期**之前**（中文书写习惯 `标签：日期`），避免同句更早的日期沾光抢占；「采样/采集」排在「检验/报告」之前——化验单常「6/28 采集、6/29 报告」，应取来院采样日； ② **上传/UI… |
| ESP-031 | 22 处用户数据域 MCP 查不到；分析上下文缺 5 项（含健康文档 22 份、设备电量） | P0 | fixed | ① 新增 `service/records_qa.py`：12 类资料直答，接入 `preanswer` 返回 `local_record`，并加入 `_DIALOG_EXCLUDED_QUERY_TYPES`（一次性查询不入历史）。每类都**无数据时明确说缺什么 + 去哪补**，绝不返回空串； ② 模型导入按真实模块修正（`voice_models` / `member_preference_m… |
| REC-010 | 建档流程缺少质检：同一份报告可重复建档，日期错误也直接入库 | P0 | fixed | 新增 `service/checkup_quality_gate.py`（纯函数、零 token、不碰 DB），并在 `records_service._create_checkup_with_items()` **写库前**强制调用： **① 内容去重（与日期无关，核心）**    - `content_fingerprint()` 只取报告正文/指标签名/摘要，**刻意排除日期与机构**；  … |
| ESP-032 | 化验单可引用性端到端验证：模型分析确实引用了真实化验值（15/15 通过） | P1 | fixed | ① 修正查询字段为 `value_num` / `value_text`； ② 增加**中文数字归一化**（`cn_to_arabic`）：支持「X点YZ」小数、「一万八千七」口语省略、「三十三点三」多字整数、「乘十的N次方」指数形态，归一后再与真实值比对； ③ 判据区分问题类型：「化验/血脂/肝肾」类必须引用化验值；「综合身体状况」类引用血压/睡眠/步数即算通过（模型据最相关指标回答是正确行为）… |
| REC-011 | 个人建档流程三端不一致（安卓4步/Harmony 4步但内容不同/iOS 仅1屏） | P0 | fixed | ① 新增三端统一规范 `docs/onboarding-parity-spec-2026-12-12.md`，逐字段锁定 4 步的标题、字段、校验范围、按钮行为、提交 JSON 结构与验收清单，作为唯一事实来源（改建档必须先改该文档再三端同步）。 ② **HarmonyOS**：`Index.ets` 的 `onboardingView()` 重写为与 Android 一一对应的 4 步（`onb… |
| REC-012 | 安卓「解绑并清除」提示「无法发起清除：服务暂时不可用」 | P0 | fixed | 把 `if platform == "yucheng" and ios:` 改为 `if primary == "yucheng" and ios:`，使用函数内已定义的 `primary`。 回归要求：`prepare_unbind()` 对任意 device_id 都不得抛 `UnboundLocalError`。 |
| REC-013 | 鸿蒙建档/档案页提示「读取待确认更新失败：HTTP 404 Not Found」 | P0 | fixed | ① **API 层统一防护**：`Api.request()` 检测到路径含 `/members//` 时直接返回空信封 `{"Data":{"items":[],"total":0}}`，不发请求——一次性覆盖全部 20 处调用，既避免 404 污染界面，也省网络往返。 ② **页面层补解析**：`openUpdates()` 在 memberId 为空时先调 `resolveOnboardin… |
| REC-014 | 解绑后穿戴设备未从「我的设备」立即移除 | P0 | fixed | ① **服务端统一兜底**（四端一次修好）：`list_devices()` 在 `status` 缺省时加 `MemberDevice.status != "revoked"`，即默认只返回 `active` + `pending`；需要查历史/审计时显式传 `status=revoked`。 ② **Android 清理补全**：`DevicesActivity.finishUnbind()`… |
| ESP-033 | claw4 死机：上下文注入性能回归，公共知识库单次 23.6 秒拖垮整轮 | P0 | fixed | ① 5 项注入改为**并发**（`asyncio.gather`），耗时取最慢一项而非累加； ② 每项加**硬超时**（评分 2.5s / 定位 1.2s / 准则 1.5s / 私库 1.5s），整体再加 **4 秒总预算**兜底，超时就用已拿到的部分； ③ **复用已有 `_full`**（成员档案段已取过 `get_full_record`），消除重复重查询； ④ **移除 live con… |
| VOICE-004 | 唤醒后分析类回复缓慢（8–12s）且中途截断：SSE 响应头被前置取数与整段生成拖住，播放层硬上限 3 句/220 字 | P0 | fixed | 后端：`dialog_voice_bridge._stream_answer` 新增 `on_sentence` 逐句回调（首句放宽到逗号且≥6 字，完整文本仍返回用于落库）；`answer_through_dialog` 透传 `on_sentence` 并合并只有【标题】的短句；`xiaozhi_gateway` 详细模式改为逐句 TTS，MCP 主线补发 `tts start`；`voice… |
| VOICE-005 | 常驻唤醒服务跑几天后 token 过期：TTS/ASR 401 后整句静默跳过，表现为「唤醒后 5–10 分钟才回复/中途停住」 | P0 | fixed | `ServerTts`：token 改为 `volatile` + `updateToken()`；`fetch()` 对 401/403 抛 `AuthError`，捕获后 `ApiClient.refreshAccessToken()` 刷新并重试同一句（只重试一次）。 `WakeWordService.chatTurnStream()`：401/403 时刷新 token、更新 `Serve… |
| ESP-034 | claw4 运行 6.75 小时后 UI 卡死：内存 211KB→60KB 无保护 + 电量计离线不自愈 | P0 | fixed | 与 ESP-033（回答超时）完全不同，本次是**设备端 UI 卡死**。现场：① 连续运行 24307095ms≈6.75h；② **30 秒内除电量计外零日志**（协议/音频/UI 全静默），但 `CareRing net status online=1` 每 2 秒照打（WiFi 通、独立任务活着 = 显示在线却点不动）；③ **内存仅 60-65KB**（启动时 211KB）→ 6.75h 耗 ~150KB；④ 内核1 CPU 29%→35-52%；⑤ `BQ27220 0x107`（TIMEOUT）连续 11151 次；⑥ 服务器 MCP `ready`/`ping` 正常、CPU 0.10%、`last_call_at` 6h45m 无请求 → 非服务端瓶颈；⑦ coredump 字节与历史一致 → **hang 非 panic**。**两个固件缺陷**：A 无低内存保护（只打印不处置，撑到 LVGL 分配失败才卡死）；B 电量计 `dev_` 一旦非空就永不重新 probe（离线即永久离线）。**已改固件并烧录验证**（`Hash of data verified`）：① 低内存分级保护——`<80KB` 连续3次释放图片缓存，`<50KB` 连续3次 `esp_restart()`；② 电量计 `consecutive>=100` 拆句柄重新 probe（10s 节流），持续 10 分钟报硬件检查。回归：固件含全部新逻辑串；烧录后内存 208KB；**90 秒零错误零告警**（原 11151 次失败）；内存 106KB 零波动；电量 87%/4089mV；online=1。 |
| CHAT-023 | 手机端/ESP 分析问句先跑完整本地漏斗再被丢弃：preanswer 白等 2–5 秒 | P1 | fixed | 安全闸门之后立即判断：含「分析/评估/解读」且 `analysis_scope.is_care_analysis_query()` 为真 → 直接返回空，交给模型链路。「我的体检报告怎么样」「我的舌象记录」这类查询句行为完全不变（不含显式分析动作）。 |

，每餐空一行。 |
| UI-007 | 长文本挤成一团，段落之间没有空行 | P2 | fixed | 新增 DisplayText.paragraphs（逐行trim、

分段、≤14字短行豁免）；接入 NativeUi.text、ChatAdapter、HomeFragment三餐/运动/其他、CareFragment、TongueActivity；首检报告标题后加空行。 |
| UI-008 | 血压14天基线折线没有日期 | P2 | fixed | 新增 setDates/setDateColor，在折线上方留14dp画首/中/尾日期(MM/dd)，颜色用care_muted避免与预警橙混淆；图高96→110dp；HomeFragment 从 series[*].date 收集。 |
| CARE-009 | 今日首检后台完成无语音提醒 | P2 | fixed | finish() 增加 speakResult()：成功/失败各播一句，走 ReminderVoiceService 与语音开关；仍不弹通知。 |
| DOC-001 | 上传体检PDF后只显示未识别指标，血常规/肝肾功能缺失 | P0 | fixed | _RANGE/_REF_AFTER 支持～〜–—－ー；单边阈值＞/≤/≥落ref_low/ref_high；乙肝阴性\|\|<0.9判读串取阈值；单位支持*10^9/L；新增detect_section+26类SECTION_KEYWORDS按小节归类；过滤超声影像描述与M型行；阳性/阴性不作指标名；_append_missing_checkup_items 同名指标刷新 category/ref… |
| ESP-008 | ESP 查询类要 3-5 秒才回：每次唤醒都重建 WSS 通道，握手 1.0s/4.1-4.4s 两档抖动 | P0 | in_progress | 方向：①待命期保持或预开通道，唤醒即发音频不等握手（E-Ink4 已有 re-preload 思路，Claw4 的 ParkVoiceUiProtocol 方向相反需改）；②把 P4 备份线上的首音优化 cherry-pick 回主线（2da88e8/665f835/0caddf3/e7d2ae2/1578dbf/a6c71f4/1c6f668/4f5b175）；③TTS 首包下发前先发 tts … |
| ESP-009 | ESP 分析类要 10 秒：取数串行 + 详细模式 LLM 非流式 + 知识库预查白等 2.5s 后丢弃 | P0 | fixed | 已改（2026-12-12 复核）：① 五路取数改 asyncio.gather 并行 + CONTEXT_BUDGET_SECONDS=6.0 总预算，超时用部分上下文继续（dialog_voice_bridge.py:53/269-291）；② 详细/简短统一走直连 LLM 的 astream 流式，不再用 ainvoke 等整段（dialog_voice_bridge.py:323/97-1… |
| ESP-010 | P4 的 33 条首音/唤醒优化只存在于 kang-latest-ui，main 与 s3-185b 都没有 | P1 | in_progress | 不要把 kang-latest-ui 整体 merge（UI 与 s3-185b 圆屏适配会冲突）；按首音/唤醒/联网相关挑 8 条 cherry-pick 到 main：2da88e8、665f835、0caddf3、e7d2ae2、1578dbf、a6c71f4、1c6f668、4f5b175。本轮仅定位，未改分支。 |
| DOC-002 | 重复上传的体检文档重复显示且长期卡在解析中 | P1 | fixed | _heal_stale_document：parsing 超 15 分钟标记 failed 并给重新解析提示；_dedupe_documents：同名+同大小+exam/report 只保留最新一条；清理该账号 4/27 PDF 的 8 条重复（保留 1 条）。 |
| DOC-003 | 历史检验报告/影像报告解析为0项或参考范围缺失 | P0 | fixed | 剥☆★△▲◇◆□■；_RANGE/_REF_AFTER 支持--并归一—－；单位匹配前剥离↑↓；允许成对括号名称；新增 extract_imaging_items 抽检查项目/影像诊断/影像所见并压中文间空格；日期识别前压空格；_metadata_line 命中但可解析出指标时不跳过。 |
| DOC-004 | 客户端检查报告不显示识别出的指标明细 | P0 | fixed | 新增 buildCheckupItemsView/buildCheckupItemRow：按分类分组、显示指标名/值/单位/参考范围，异常橙色并加↑↓，ref_text 缺失时用 ref_low/ref_high 回退。 |
| DOC-005 | 体检记录/检查报告分卡各自排序，未混合按日期 | P1 | fixed | 删除两张卡，新增 buildAllCheckupsCard：合并全部 checkups 按 checkup_date 倒序（同日按 created_at），未标日期排最后；标题统一「检查记录」。 |
| DOC-006 | 影像/超声报告显示未识别指标且摘要为报告正文 | P1 | fixed | report_summary 无结论时为 null；新增 _clean_summary（压空格/只留结论片段）与 _summary_from_imaging_items（检查项目+影像诊断）；checkup_analysis_service 新增 _has_imaging_findings，unknown+影像类改为影像说明文案；客户端影像明细标「影像描述」，无指标 unknown 标「无量化指标… |
| ESP-011 | 分析类回答被流式早退截断，内容粗糙不全面（700字被砍到166字） | P0 | fixed | ① 流式改为**完整收完**（budget=30s 仅作安全阀，正常 6-7s 不触发），删除首句早退逻辑；② max_tokens 380→700；③ 输出要求改为六段结构（结论/数据依据/档案与检查/可能原因/今天可执行/复测与边界），总长 400–480 字，每部分精炼；④ 在 answer_style.MASTER_ANSWER_SUFFIX 增加「全局强制·严禁截断分析内容」段落，覆盖所… |
| ESP-012 | 问睡眠深睡/浅睡答“查不到”：分期明细存在 value_text 却被只取总时长丢掉 | P0 | fixed | ① sleep_insight.describe() 增加 stage_text/stage_at 字段（11 处 return 全部带出）；② summarize() 增加 stage_text/stage_at（按醒来时间取最新一段）；③ 新增 voice_controller._spoken_sleep_stages() 把「1h 35m」转成「1小时35分钟」；④ _sleep_windo… |
| ESP-013 | 所有数据必须可深入查询/下钻：最高最低平均趋势跨天范围原先都只回当前值 | P0 | fixed | 新增 service/metric_drilldown.py 统一下钻引擎：① detect_metric 识别 11 类指标别名；② detect_range 支持今天/昨天/前天/近N天/本周/上周/本月/昨晚；③ detect_agg 支持最新/最高/最低/平均/合计/趋势；④ 血压按 value_text 解析收缩/舒张成对播报（不再播单值平均 114.528）；⑤ 睡眠分期参与聚合（最高… |
| ESP-014 | 问「刚才去哪了/今天的行程」答查不到：问询链路从未接入定位数据 | P0 | fixed | 新增 `service/location_query.py`：按时间范围读定位记录、按地点归并停留段、区分「刚才在哪」与「今天的行程」两种答法、无数据回退最近 24 小时不谎报；接入 `chat_preanswer_service`（在数据类查询之前）；`xiaozhi_mcp._warm_answer_stack` 增加 `location_query.warmup()`，把首次导入与 DB 往… |
| ESP-015 | 问「我的舌象记录」返回空：含分析词被误判为分析类 | P0 | fixed | `analysis_scope.is_care_analysis_query` 增加两条前置排除：① 含「记录/报告/档案/历史/最近一次/查一下/有没有」等**查记录**措辞，且没有真正的分析动词（分析/评估/原因/为什么/建议/严重）→ 按数据查询处理；② 含「多少/几次/多久」等数量词且无分析动词 → 按查询处理。 |
| ESP-016 | `_spoken_text` 函数在生产代码中缺失，问用药类问句抛 NameError | P0 | fixed | 按 2026-11-28 备份中的原始实现补回该函数（去 Markdown/编号/表情/URL，换行转顿号）。 |
| ESP-017 | 简短模式落到 Agent 链路导致答非所问（问头痛/睡眠却答“骨折请拨打120”） | P0 | fixed | ① `dialog_voice_bridge` 两种模式统一走直连 LLM（`if True:` 取代 `if detail:`），区别只体现在输出规格；② 详细模式强制 6 段【】标题、400–480 字，简短模式 2–3 句 120–160 字且仍须含个人数据与建议；③ 两种模式都加「聚焦纪律」；④ 新增 `_normalize_detail_sections()` 把「一、结论」「**结论*… |
| DEV-002 | 非本程序 App 可用出厂密码 0000 连接已绑定的穿戴设备 | P0 | fixed | 首次绑定后强制设置 4 位新密码并写入固件：后端新增 device_meta.device_pwd 存取与 /devices/{id}/password、/devices/password-pending 接口；Android DevicePwdStore+DevicePwdSetupActivity+DevicePwdGuard（modifyDevicePwd），连接改用存储密码；Harmony… |
| DEV-003 | 穿戴设备未设密码时缺少持续提醒 | P1 | fixed | 三端各加 4 小时巡检：Android DevicePwdReminder+DevicePwdAlarmReceiver（AlarmManager.setAndAllowWhileIdle）；HarmonyOS RingSync.startDevicePwdWatcher（setInterval）；iOS DevicePwdWatcher（Task 循环）。查 /devices/password-… |
| PERM-001 | 新安装后未引导配置必要权限 | P1 | fixed | Android 新增 PermissionSetupActivity：10 项权限逐项显示状态+一键申请+完成标记，MainActivity.onCreate 判断 needsSetup 先跳转。iOS 新增 PermissionSetupView + PermissionSetupState，RootView 用 sheet 首启弹出且不可下滑关闭。 |
| KB-001 | 每日知识采集实际每 30 分钟跑一次（当天只跑一次的去重占位写不进库） | P0 | fixed | worker/tasks.py 新增模块级常驻事件循环 run_async()（new_event_loop + run_until_complete，不关闭循环），把 tasks.py 内全部 asyncio.run 桥接点改为 run_async（harvest/archive/alert/profile 四条链路）。 |
| ESP-018 | 问句等待期间全程静默致设备端超时截断；取数阶段遇事件循环阻塞可拖到 15 秒 | P0 | fixed | 【固件侧，方案 A】`ScheduleRecordPad` 从“只对记录类垫句”扩展为通用等待垫句：记录类 1.2 秒、其它问句 3.0 秒，只说一次，收到 TTS start 立刻取消；新增 `IsFillerUtterance()` 过滤“这个/那个/嗯/喂”等填充语与 ≤2 汉字噪声，避免环境噪声反复触发；复用现有 `assets/common/record_wait.ogg`（本机无 ff… |
| PERF-001 | 手机端语音问答延迟 3-5 秒（比 ESP 慢） | P0 | fixed | pipeline.py 新增 _store_search_async 并把 find_entities/search/detect_books/book_titles/related 全部改 asyncio.to_thread。多 worker 方案因每 worker 重复加载 36 万文档 KB 索引导致 OOM，已回滚 main.py 并保留备份。 |
| VOICE-002 | 手机端语音未使用 Qwen 优先，全部走腾讯 TTS | P1 | reverted | 曾改为 QWEN_VOICE_PILOT=true，但 VOICE-003 证实 Qwen Live 端点只接受音频输入、唤醒前那句话不在音频流里，文本事件全无效并导致 365 秒超时；2026-12-12 已**回退为 false**（WakeWordService.java:661），并保留 qwenEligible 边界。要重开必须先实现“把唤醒音频转发给 Qwen”，不是改一个常量。 |
| PERM-002 | 权限页只能应用内申请，无法直达系统设置 | P1 | fixed | Android 重写权限页：每项未开启可点击直达 ACTION_APPLICATION_DETAILS_SETTINGS、新增「打开本应用系统权限设置」「打开系统通知设置」、用 shouldShowRequestPermissionRationale + asked 标记识别永久拒绝、onResume 自动刷新。HarmonyOS 新增 permissionSetupView（checkAcces… |
| PERF-002 | 手机端回答问题慢、长时间无回复（单 worker 串行排队） | P0 | fixed | 改 gunicorn + uvicorn.workers.UvicornWorker + --preload：master 加载 KB 一次，fork 出的 worker 通过写时复制共享内存。workers=3，内存 857MB/3.5GB。同时 /voice/qwen 的上下文预取从建连前串行改为建连后后台并发加载。 |
| PERF-003 | 首页问候副标题改版后仍显示旧文案（时段缓存未失效） | P1 | fixed | 缓存 life_text 不含「今日卦象」时视为过期，强制重新请求。 |
| ESP-019 | 小智官方 MCP 主线失效：语音落到自有网关的 Qwen/腾讯 TTS；空闲省电关麦导致设备喊不应 | P0 | fixed | ① OTA 恢复官方主线优先：`GetCheckVersionUrl()` 默认 `https://api.tenclass.net/xiaozhi/ota/`，NVS 里残留的自有网关地址自动迁回官方；`CheckNewVersion` 官方失败时才显式降级到自有网关（日志 `switch to gateway`），并保留 NVS 上次成功配置兜底；删除「非自有域名即 EraseAll」的 mq… |
| VOICE-003 | Qwen 语音问完无回应，6-10 分钟后才报超时 | P0 | fixed | 1) 后端不再向 Qwen 转发文本，仅在本地记录用于落库（用户语音已在音频流里）。2) Android 分流：qwenEligible 只对空首句（纯唤醒）返回 true；纯唤醒先腾讯说“我在”再交给 Qwen 实时对话；首句带问题的轮次走既有确定性链路。 3) 个人上下文改为 Redis 缓存 10 分钟 + 限时 2.5s 加载：首次超时用基础指令先建连，后台补写缓存，第二次起命中 4858… |
| BP-001 | 血压个人校准只在手机端生效：ESP 小智 MCP / Web / 分析链路仍播报穿戴原始值 | P0 | fixed | ① `bp_calibration_store` 增加统一工具：`offsets/has_calibration/adjust_pair/calibrate_labeled_text/calibrate_bare_bp_text/calibration_note/apply_to_types/apply_to_bp_latest/resolve/load_calibration_cached(60… |
| FORTUNE-001 | 首页副标题显示「今日卦象」，用户要求只显示今日运势、不得提卦象 | P2 | fixed | 输出改为 `今日运势：<白话建议>；<个性化提示>`；卦名只作内部稳定取象不进文案；带卦辞原文的意象统一改写为白话运势；Android 缓存判定改为不含「今日运势」或含「卦象」即强制刷新。 |
| MCP-002 | 小智 MCP 用硬编码默认账号兜底，多设备场景会把 A 的数据答给 B | P0 | fixed | 默认常量只作历史测试 ID 保留，不再参与身份解析；只有**显式配置** XIAOZHI_MCP_ACCOUNT_ID + XIAOZHI_MCP_MEMBER_ID 才允许单人环境兜底。绑定表为空 / 多归属且缺 deviceId 时一律 return 空身份 → 回“这个设备还没有绑定到家庭”。预热阶段同样不再借用默认账号：没有唯一归属就跳过账号级预热。 |
| ESP-020 | 小智 MCP 预查公共知识库后丢弃，同一轮重复检索且第一次纯等待 | P1 | fixed | 把已查到的 KB 通过 extra_context 传给 answer_through_dialog 并注入 system prompt；桥接新增 _self_public_kb()，**仅在调用方没给时**才自查，保证一轮只有一份 KB。 |
| ESP-021 | 症状兜底不可达：symptom_q 是死变量，build_symptom_answer 写在 return 之后 | P0 | fixed | 不含“分析”的症状句在确定性链路末尾先给 build_symptom_answer 症状卡（含红旗/就医边界）；含“分析”的症状句把 symptom_fallback=True 传入对话链路，模型空答时再用症状卡兜底。 |
| CHAT-021 | 语音记录保存失败仍播“好的，已帮您记录并存档” | P0 | fixed | 失败分支显式改写 reply_text/confirmation_text 为“这次没有记录成功，请再说一次。”，并置 needs_ai_chat=False（不得转 LLM 掩盖失败）。 |
| DAILY-002 | 每日汇总用 naive UTC 日界，本地 00:00–08:00 的数据被算到前一天 | P0 | fixed | 新增 daily_report_service.local_day_bounds(day)（Asia/Shanghai → naive UTC 半开区间），替换检查/文档/健康事件/问询四处日界，以及穿戴 metrics_summary 的 start_at/end_at。实测 2026-12-12 得到 12-11T16:00..12-12T16:00（正好 24h）。 |
| BP-002 | 血压校准客户端未统一以服务端为准（Harmony/iOS 只本地存，Web 无入口） | P1 | in_progress | 待办：① Harmony/iOS 保存/清除后 PUT /records/members/{id}/bp-calibration，回前台在已校准时补同步；② Web 档案页补校准入口（读/写同一接口）；③ 三端展示改为“读服务端校准值”，不再各自叠加，避免二次偏移。 |
| DEV-004 | 解绑并清除设备数据：必须区分五种回执，不得一律显示“已清除” | P1 | fixed | 后端 `POST /devices/unbind/prepare` 返回 `clear_supported/clear_method` 并签发 300s 一次性 `clear_token`；`confirm` 接收五档 `clear_result`（cleared/write_failed/no_response/unsupported/not_attempted）并写 `device_unbin… |
| DATA-006 | 首页三餐复盘未带本地日期，服务端按 UTC 判“今天”会串天 | P1 | fixed | 按手机本地日期拼 `?date=yyyy-MM-dd`（与 DailyReportActivity 一致）；接口本就支持 `date` 查询参数。 |
| UI-009 | AI 康养准则卡每次重建都无条件请求，重复触发 AI 分析 | P1 | fixed | 请求前加 `AiSlotCache.isCurrentSlot(KIND_GUIDANCE)` 门禁；请求成功后 `AiSlotCache.markCurrent` 记录快照所属 slot（否则永不命中）。 |
| UI-010 | 后端动态文本未过 DisplayText 清洗（裸 optString 直出） | P2 | fixed | 两处改为 `DisplayText.clean` / `DisplayText.paragraphs` 后再 setText。 |
| UI-011 | 长辈模式把康养准则正文设为 GONE，与「功能不隐藏」字面冲突 | P2 | accepted | **产品决策：允许收起，但必须保留入口**（首页保留「今日方案」按钮可进入完整内容）。已在 AGENTS.md 把该条写成例外：“长 AI 建议收起但保留今日方案入口（收起≠删除）”。这不是代码缺陷，是规则文案与体验取舍的统一。 |
| DEV-005 | 戒指页 ECG 入口仍用 ecgNativeAvailable 显隐 | P1 | fixed | 只按 profile 能力位 `caps.supports("ecg")` 判断；native 加载失败由 EcgMeasureActivity 明确报错。 |
| AI-005 | 健康评分按记录条数/事件数抬分，且 archive 响应缺 tone | P2 | fixed | monitoring_score 改为 `60 if (parsed_docs or event_count) else 20`，条数不再影响分值；archive_service 新增 `_score_tone()`（≥80 good / ≥60 fair / 其余 attention）并输出 tone。 |
| CHAT-022 | 时间建议兜底只在 text-stream 生效，/chat 与 ESP 网关只靠 prompt | P2 | fixed | 新增 `_sanitize_time_text()` 并接到 /chat/generate 出口（content/reply 双字段）、ESP speak_text 播报前、voice_controller 导出；清洗失败原样返回，绝不丢答案。 |
| AI-006 | Agent 链路上下文过轻：缺时间/舌象/检查/知识库 | P2 | fixed | 改为优先复用 voice_controller._live_daily_context（含时间/舌象/最近检查/公共+个人知识库），失败才退回轻量版；该阶段拿不到问句故 query 传空串（只有按问题检索知识库一段依赖它）。 |
| NOTIFY-002 | Harmony 通知路由缺 sos / family_analysis / reminder 分支 | P2 | fixed | 补 `sos → sos`、`family_analysis → familyAlerts`、`reminder/task_due → goals`，对齐 Android/iOS。 |
| WEAR-004 | 健康数据（尤其步数）数值不对：换绑后历史丢失、累计播成最后一条、UTC 分日、查询静默截断 | P0 | fixed | ① 新增 device_service.resolve_device_scope()：按 MAC（normalize_device_scope_key）把同一台物理设备的历次绑定行（含 revoked）合并为一个可见范围，不同 MAC 仍隔离；summary/query_metrics/daily_series 全部走该口径，响应新增 device_scope{device_id,mac,row_… |
| WEAR-005 | 设备端当日计数重置时整日累计被当增量重复上报（历史日出现虚高） | P1 | monitoring | WEAR-004 已修「读口径」（换绑合并、合计播报、本地日、截断），客户端重置检测与历史数据清理属待办： ① 客户端：设备计数重置时以「新累计 - 0」为基线并落 device_reset 标记，同一天多次重置只允许一次整日累计补报； ② 历史数据：异常日仅在用户确认后清理，不擅自动用户数据。 **已核实不是缺陷的部分**：11-30 的 4 条负值记录（-6434 步）是 `RingSyncM… |
| WEAR-006 | 穿戴电量长期显示 80% 以上（一周不充电也不掉）、同步不及时、下钻页与首页不是同一刷新机制 | P0 | fixed | ① Android 新增 WearableBattery（唯一可信度判定：fresh/aging/stale/suspect/unknown + charging/percentMode/level/dropAt），RingReader 严格区分 percent 与 0–4 档位，档位不再冒充百分比；RingDeviceStore 增 battery_percent_mode / battery_… |
| ESP-022 | I2C 总线并发未全局加锁：clear bus failed 刷屏、电量计与触摸持续读失败 | P1 | fixed | ① cx25601n.cc 引入 `i2c_bus_lock.h`，每次总线事务经 `I2cBusGuard` 先取全局 `metalio_i2c_lock`（跨驱动同一把锁）； ② `hw_init_defaults()` 整段默认值初始化在外层持本地锁跑完，避免其他驱动插进「读-改-写」序列中间导致充电寄存器半配置； ③ 因该函数内部会调 `cx25601n_set_vreg_mv()` / … |
| ESP-023 | 今日首检在 ESP 与手机端都查不到：实时上下文与 preanswer 均无首检分支 | P0 | fixed | ① 新增 `service/first_check_context.py`：`build_first_check_context()` 读 `first_check_service.get_day()`，渲染「面象/舌象/风险等级/结论/今日注意」；今日未做时回退最近一次并标注「今日尚未做」，绝不返回“从来没做过”；`_condense_summary()` 把四段式长文压成要点，避免把整篇报告和… |
| WEAR-007 | 电量仍不准（深入）：判定逻辑存在但三处漏口让不可信值绕过、且生产从未写入电量 | P0 | fixed | ① 新增 `service/battery_health.py`（纯计算、无 DB 依赖）作为唯一事实来源：`evaluate_battery(meta, last_sync_at, now)` 五态判定 + `merge_battery_meta()` 入库口径；`device_service.battery_status()` 与 `_merge_battery_meta()` 改为薄封装复用… |
| ESP-024 | ESP 与全端不知道用户姓名/年龄：preanswer 无身份分支、模型上下文只给「称呼」不给年龄 | P0 | fixed | ① 新增 `service/identity_answer.py`：`IDENTITY_PATTERNS` 识别「我叫什么/我是谁/我多大/我几岁/我今年几岁/我姓什么」等，`_NOT_IDENTITY` 排除「我叫你/怎么叫」；`render_identity()` 按问句类型给确定性回答（只问名字→「您叫黄磊」；只问年龄→「您今年 51 岁」；问「我是谁」→「您是黄磊，男，51 岁」），信息缺… |
| ESP-025 | 体质测评/转介包/分享卡 ESP 无落点；分析上下文缺成员档案摘要 | P0 | fixed | ① 新增 `service/care_artifact_answer.py`：`answer_constitution/answer_referral/answer_share_card` + `answer_care_artifact` 分派，接入 `preanswer`，返回 `local_care_artifact`； ② `_live_daily_context()` 在读穿戴之前补注入「… |
| ESP-026 | 数据对象被误判为分析类：「我的舌象怎么样」返回空而「我的舌象记录」正常 | P0 | fixed | ① 从 `_ANALYSIS_MARKERS_STRICT` 移除「舌象」「体质」； ② 新增 `_DATA_OBJECTS`（舌象/舌苔/舌质/舌头/体质/首检/体检/报告/档案/记录/提醒/待办/定位/行踪/转介/分享卡）与 `_ANALYSIS_INTENT`（分析/评估/解读/原因/为什么/怎么回事/怎么看/怎么办/怎么调理/建议/注意事项/要不要紧/严重/危险/正常吗/帮我看看）；`is… |
| WEAR-008 | IZ18 周期性失联：App 读不到数据、设备像死机，重连/放上充电器后立刻恢复 | P1 | monitoring | ① App 侧（已做）：失败立刻断开并走「未连接 → 重新连接」路径，避免假连接死循环；断连时不受 5 分钟新鲜度门控，退避到期即重连；电量与同步状态分别记录，首页「数据过期」横幅带失败原因（`lastFailWhy`），让用户知道是设备没响应而不是 App 卡了。 ② 判定归因（已做）：`WearableBattery` 的 `suspect` 与 `WearableAlertNotifier`… |
| ESP-027 | ESP 回答播到一半突然没有声音，但屏幕仍显示「回答中」（文字继续下发） | P0 | fixed | ① 电源管理不再在「本应正在播放」时关输出：`CheckAndUpdateAudioPowerState()` 增加保护——若 `audio_playback_queue_` 或 `audio_decode_queue_` 非空（说明正在说话），即使 15 秒无输出也**不关闭** codec 输出，只记录 WARN，避免「播一半被静音」。 ② 丢包不再静默：`MqttProtocol` 的 UD… |
| ESP-028 | ESP 播报占位文本「% kangyang_qa...」而非真实回答 | P1 | monitoring | 待修（monitoring）： ① 网关下发 TTS 前必须过滤内部占位：任何包含 `% kangyang_qa`、`kangyang_qa`、`%s`、`{...}` 未渲染占位、或纯工具名的 sentence_start 一律丢弃，不送设备； ② 追查该文本从哪里构造（`xiaozhi_mcp.py` 工具注册处 vs 网关 progress 事件），确保 progress/tool 名称走独… |
| ESP-029 | 「首检」关键词无条件劫持：所有首检查询都返回「首检提醒没有发出」，从不查记录 | P0 | fixed | `xiaozhi_mcp._answer` 的首检分支改为**先判动作再看是否触发**： ① 用 `chat_preanswer_service._FIRST_CHECK_ACTION_PATTERNS`（祈使句：做一次首检/做下首检/做个首检/开始首检/帮我做首检/帮我拍/来一次首检/拍一张/重新做首检/要拍首检/现在做首检）判定是否为**动作**； ② 只有动作为真才 `_request_fi… |
| ESP-030 | 年龄查不到的真正原因：身份识别靠硬编码句式，模型逐次改写导致永远漏匹配 | P0 | fixed | 把年龄识别从**句式枚举**改为**语序无关的结构判定**： ① 新增 `_normalize()`：剥除标点、空白、语气符号（模型改写会随意增删）； ② 新增 `_AGE_SUBJECT`（年龄/年纪/岁数/年岁，可带「我/今年/的」）与 `_AGE_ASK`（多大/几岁/多少/几/多大年纪…），**两者同时出现即判为年龄问句**——与语序、有无「的」「是」、标点完全无关，覆盖「我今年的年龄是多… |
| REC-009 | 档案里出现「2026-11-23 体检」等不存在的检查日期（上传时间被当化验/体检日期） | P0 | fixed | 重写 `_guess_checkup_date()`（2026-12-12），按优先级+反例排除，绝不退化到上传时间： ① **强标签**（检查日期/采样时间/采集时间/送检日期/报告日期…）必须紧邻在日期**之前**（中文书写习惯 `标签：日期`），避免同句更早的日期沾光抢占；「采样/采集」排在「检验/报告」之前——化验单常「6/28 采集、6/29 报告」，应取来院采样日； ② **上传/UI… |
| ESP-031 | 22 处用户数据域 MCP 查不到；分析上下文缺 5 项（含健康文档 22 份、设备电量） | P0 | fixed | ① 新增 `service/records_qa.py`：12 类资料直答，接入 `preanswer` 返回 `local_record`，并加入 `_DIALOG_EXCLUDED_QUERY_TYPES`（一次性查询不入历史）。每类都**无数据时明确说缺什么 + 去哪补**，绝不返回空串； ② 模型导入按真实模块修正（`voice_models` / `member_preference_m… |
| REC-010 | 建档流程缺少质检：同一份报告可重复建档，日期错误也直接入库 | P0 | fixed | 新增 `service/checkup_quality_gate.py`（纯函数、零 token、不碰 DB），并在 `records_service._create_checkup_with_items()` **写库前**强制调用： **① 内容去重（与日期无关，核心）**    - `content_fingerprint()` 只取报告正文/指标签名/摘要，**刻意排除日期与机构**；  … |
| ESP-032 | 化验单可引用性端到端验证：模型分析确实引用了真实化验值（15/15 通过） | P1 | fixed | ① 修正查询字段为 `value_num` / `value_text`； ② 增加**中文数字归一化**（`cn_to_arabic`）：支持「X点YZ」小数、「一万八千七」口语省略、「三十三点三」多字整数、「乘十的N次方」指数形态，归一后再与真实值比对； ③ 判据区分问题类型：「化验/血脂/肝肾」类必须引用化验值；「综合身体状况」类引用血压/睡眠/步数即算通过（模型据最相关指标回答是正确行为）… |
| REC-011 | 个人建档流程三端不一致（安卓4步/Harmony 4步但内容不同/iOS 仅1屏） | P0 | fixed | ① 新增三端统一规范 `docs/onboarding-parity-spec-2026-12-12.md`，逐字段锁定 4 步的标题、字段、校验范围、按钮行为、提交 JSON 结构与验收清单，作为唯一事实来源（改建档必须先改该文档再三端同步）。 ② **HarmonyOS**：`Index.ets` 的 `onboardingView()` 重写为与 Android 一一对应的 4 步（`onb… |
| REC-012 | 安卓「解绑并清除」提示「无法发起清除：服务暂时不可用」 | P0 | fixed | 把 `if platform == "yucheng" and ios:` 改为 `if primary == "yucheng" and ios:`，使用函数内已定义的 `primary`。 回归要求：`prepare_unbind()` 对任意 device_id 都不得抛 `UnboundLocalError`。 |
| REC-013 | 鸿蒙建档/档案页提示「读取待确认更新失败：HTTP 404 Not Found」 | P0 | fixed | ① **API 层统一防护**：`Api.request()` 检测到路径含 `/members//` 时直接返回空信封 `{"Data":{"items":[],"total":0}}`，不发请求——一次性覆盖全部 20 处调用，既避免 404 污染界面，也省网络往返。 ② **页面层补解析**：`openUpdates()` 在 memberId 为空时先调 `resolveOnboardin… |
| REC-014 | 解绑后穿戴设备未从「我的设备」立即移除 | P0 | fixed | ① **服务端统一兜底**（四端一次修好）：`list_devices()` 在 `status` 缺省时加 `MemberDevice.status != "revoked"`，即默认只返回 `active` + `pending`；需要查历史/审计时显式传 `status=revoked`。 ② **Android 清理补全**：`DevicesActivity.finishUnbind()`… |
| ESP-033 | claw4 死机：上下文注入性能回归，公共知识库单次 23.6 秒拖垮整轮 | P0 | fixed | ① 5 项注入改为**并发**（`asyncio.gather`），耗时取最慢一项而非累加； ② 每项加**硬超时**（评分 2.5s / 定位 1.2s / 准则 1.5s / 私库 1.5s），整体再加 **4 秒总预算**兜底，超时就用已拿到的部分； ③ **复用已有 `_full`**（成员档案段已取过 `get_full_record`），消除重复重查询； ④ **移除 live con… |
| VOICE-004 | 唤醒后分析类回复缓慢（8–12s）且中途截断：SSE 响应头被前置取数与整段生成拖住，播放层硬上限 3 句/220 字 | P0 | fixed | 后端：`dialog_voice_bridge._stream_answer` 新增 `on_sentence` 逐句回调（首句放宽到逗号且≥6 字，完整文本仍返回用于落库）；`answer_through_dialog` 透传 `on_sentence` 并合并只有【标题】的短句；`xiaozhi_gateway` 详细模式改为逐句 TTS，MCP 主线补发 `tts start`；`voice… |
| VOICE-005 | 常驻唤醒服务跑几天后 token 过期：TTS/ASR 401 后整句静默跳过，表现为「唤醒后 5–10 分钟才回复/中途停住」 | P0 | fixed | `ServerTts`：token 改为 `volatile` + `updateToken()`；`fetch()` 对 401/403 抛 `AuthError`，捕获后 `ApiClient.refreshAccessToken()` 刷新并重试同一句（只重试一次）。 `WakeWordService.chatTurnStream()`：401/403 时刷新 token、更新 `Serve… |
| ESP-034 | claw4 运行 6.75 小时后 UI 卡死：内存 211KB→60KB 无保护 + 电量计离线不自愈 | P0 | fixed | 与 ESP-033（回答超时）完全不同，本次是**设备端 UI 卡死**。现场：① 连续运行 24307095ms≈6.75h；② **30 秒内除电量计外零日志**（协议/音频/UI 全静默），但 `CareRing net status online=1` 每 2 秒照打（WiFi 通、独立任务活着 = 显示在线却点不动）；③ **内存仅 60-65KB**（启动时 211KB）→ 6.75h 耗 ~150KB；④ 内核1 CPU 29%→35-52%；⑤ `BQ27220 0x107`（TIMEOUT）连续 11151 次；⑥ 服务器 MCP `ready`/`ping` 正常、CPU 0.10%、`last_call_at` 6h45m 无请求 → 非服务端瓶颈；⑦ coredump 字节与历史一致 → **hang 非 panic**。**两个固件缺陷**：A 无低内存保护（只打印不处置，撑到 LVGL 分配失败才卡死）；B 电量计 `dev_` 一旦非空就永不重新 probe（离线即永久离线）。**已改固件并烧录验证**（`Hash of data verified`）：① 低内存分级保护——`<80KB` 连续3次释放图片缓存，`<50KB` 连续3次 `esp_restart()`；② 电量计 `consecutive>=100` 拆句柄重新 probe（10s 节流），持续 10 分钟报硬件检查。回归：固件含全部新逻辑串；烧录后内存 208KB；**90 秒零错误零告警**（原 11151 次失败）；内存 106KB 零波动；电量 87%/4089mV；online=1。 |
| CHAT-023 | 手机端/ESP 分析问句先跑完整本地漏斗再被丢弃：preanswer 白等 2–5 秒 | P1 | fixed | 安全闸门之后立即判断：含「分析/评估/解读」且 `analysis_scope.is_care_analysis_query()` 为真 → 直接返回空，交给模型链路。「我的体检报告怎么样」「我的舌象记录」这类查询句行为完全不变（不含显式分析动作）。 |

| ESP-003 | 唤醒后无声音并自动待命（近 10 次） | P0 | monitoring | 先抓 wake→tts_first_byte→tts_done；首包超时/异常必须有兜底，不得静默回待命 |

| ESP-004 | 重启后不自动联网，必须进设置-网络点一下 | P0 | monitoring | 默认网络类型改为 WiFi；开机自动扫描/连接并记录 Got IP |
| ESP-005 | 重启后唤醒进出厂聊天页而非康主界面 | P0 | monitoring | 移除 SetupUI 2 秒 HomeScreen 定时器；重启只保留 CareRing |

| ESP-006 | 删 HomeScreen 后主页 WiFi/电量/网络入口消失 | P0 | monitoring | CareRing 补 WiFi/电量图标；Settings 新增网络配置 Tab；网络返回 CareRing |

| ESP-007 | 很难唤醒；唤醒后无响应回聆听、没声音 | P0 | monitoring | 删除开机自动 listening，WakeNet 保持启用；由 VAD/gate ASR 唤醒 |

| ESP-008 | ESP 查询类要 3-5 秒才回：每次唤醒都重建 WSS 通道 | P0 | in_progress | 待命关通道（Claw4 `ParkVoiceUiProtocol()` 直接 `CloseAudioChannel`），下轮唤醒必须重走 TLS+WS；同日实测握手两档：约 1.0s 与 4.1-4.4s（`cont2.log 4154ms` / `test_now.log 4446ms` vs `autotest.log 1036/1073ms`、`claw4_run.log 1071ms`），差值正好等于用户报的延迟。网络侧 TLS 仅 206-282ms → 瓶颈在设备端 AFE/编解码与握手抢 CPU，查询本身不走 LLM。修法：待命保活/预开通道 + cherry-pick P4 首音优化。见 `docs/claw4-voice-audit-2026-12-11.md` |

| ESP-009 | ESP 分析类要 10 秒：取数串行 + 详细模式 LLM 非流式 + 知识库预查白等 2.5s 后丢弃 | P0 | fixed | ① 五路取数改 `asyncio.gather` 并行 + `CONTEXT_BUDGET_SECONDS=6.0` 总预算，超时用部分上下文继续（`dialog_voice_bridge.py:53/269-291`）；② 详细/简短统一走直连 LLM 的 `astream`（`:323/97-121`）；③ `max_tokens` 380→700（`:355`）；④ 知识库预算收紧 1.5s（`xiaozhi_mcp.py:1204-1207`）。剩余：MCP 预查到的 `public_kb_context` 仍只写日志未注入，但分析最终由 bridge 自己再查并注入，属多一次无效检索（已拆为 ESP-020）。 |

| ESP-010 | P4 的 33 条首音/唤醒优化只在 `kang-latest-ui`，`main` 与 `s3-185b` 都没有 | P1 | in_progress | 仓库在 `ca3aa3f` 分成两条互不包含的线：`kang-latest-ui`（本地即时『我在』`2da88e8`、`EncodeWakeWord` 后置 `0caddf3`、开机直连 SSID `1c6f668`、低内存保护 `4f5b175` 等 33 条）与 `main`（再长出 `s3-185b`）。`git merge-base --is-ancestor 2da88e8 6e0b146` 退出码 1 → main 不含即时应答；`git ls-tree -r --name-only s3-185b \| Select-String wozai` 为 0 个文件。建议挑 8 条 cherry-pick，不要整体 merge |

| ESP-011 | 分析类回答被流式早退截断，内容粗糙不全面（700 字被砍到 166 字） | P0 | fixed | 为压延迟设了「收满首句 + grace=1.2s 就 break」、max_tokens=380、输出要求写死 300–380 字，导致只生成 166–292 字就返回，来不及引用档案/化验/舌象；ESP 局部提示词还覆盖了全局六段结构要求。修法：流式完整收完（budget=30s 仅作安全阀）、max_tokens→700、输出改为六段结构 400–480 字、`MASTER_ANSWER_SUFFIX` 增「严禁截断」全局段落（覆盖所有端口，设备端播不完要分段续播）、知识库预算收紧 1.5s。生产实测 596–814 字 / 5.8–7.7 秒（用户 2026-12-11 明确接受 B 方案：内容完整优先） |

| ESP-012 | 问睡眠深睡/浅睡答「查不到」：分期明细存在 value_text 却被只取总时长丢掉 | P0 | fixed | 睡眠记录同时有 value（总时长）与 value_text（「深睡 1h 35m / 浅睡 4h 13m / 快速眼动 1h 35m」），但 sleep_insight.describe/summarize 与 voice_controller 两条睡眠回答路径都只读 value，丢弃分期；窗口过滤为空时更直接答「查不到」。修法：describe/summarize 增加 stage_text/stage_at（11 处 return 全带）、新增 _spoken_sleep_stages 转口语、两条回答路径改为问分期播分期/问总时长也附带分期。生产实测 12 条查询全 OK |

| ESP-013 | 所有数据必须可深入查询/下钻 | P0 | fixed | 旧实现只有步数/睡眠两个时间窗分支，_query_health_data 用「最近一次」抢先回答，导致「最高血压多少」「心率什么时候最高」「这几天的血压趋势」「这周总共走了多少步」「我的HRV」全部只回当前值或答不出。新增 `service/metric_drilldown.py` 统一引擎（11类指标×8种时间范围×6种聚合），血压按 value_text 成对播报、睡眠分期参与聚合、累计指标按天求和、支持「我的健康数据」泛化问法；并把下钻判定提前到普通数据查询之前。生产实测 16 条问法全部 OK |

| ESP-014 | 问「刚才去哪了/今天的行程」答查不到 | P0 | fixed | 数据库 `member_location_records` 当天 151 条，但问询链路从未接入定位（只有 App 页面接口有），55ms 就回「查不到」；首次查询还要 54.8s。新增 `service/location_query.py`（按时间范围读记录、按地点归并停留段、区分「刚才在哪」与「今天行程」、无数据回退 24h 不谎报），接入 preanswer，并在启动预热 `location_query.warmup()`。实测首次 9.8s→稳态 2-4ms，「今天的行程」返回 6 个地点含停留时长 |

| ESP-015 | 问「我的舌象记录」返回空 | P0 | fixed | `is_care_analysis_query` 命中「舌象」即判分析，preanswer 在分析分支提前返回空转走大模型，舌象查询分支永远走不到（「我的体检报告」同理）。修法：analysis_scope 增加两条前置排除——含「记录/报告/档案/历史/最近一次」等查记录措辞且无分析动词 → 按查询处理；含「多少/几次/多久」且无分析动词 → 按查询处理。实测 4ms 返回真实舌象 |

| ESP-016 | `_spoken_text` 在生产代码中缺失，用药问句抛 NameError | P0 | fixed | `voice_controller._spoken_text` 在历史重构中被删，但 `_voice_safety_reply` 等 10+ 处仍调用；问「我在吃什么药」即抛 NameError 返回空。属既有缺陷。已按 2026-11-28 备份的原始实现补回 |

| ESP-017 | 简短模式落到 Agent 链路导致答非所问（问头痛/睡眠却答「骨折请拨打120」） | P0 | fixed | `answer_through_dialog` 只有 detail=True 走直连 LLM，detail=False（简短）落到 TCM Agent `chat_servcie.generate_clg_agenthat`，深夜上下文异常时跑偏，答无关内容且耗时 5-6s。修法：两种模式统一走直连 LLM，仅输出规格不同（详细六段 400–480 字 / 简短 2–3 句 120–160 字），均加「聚焦纪律」；并清理模型偶发的 `[[p=400]]` 停顿标记。实测详细 756/780 字、简短 124/85 字，内容正确无标记残留 |

| ESP-018 | 问句等待期间全程静默致设备端超时截断；取数遇事件循环阻塞可拖到 15 秒 | P0 | fixed | 两个叠加原因：①固件只对"记录类"垫句，分析类等 7–15 秒全程无声，设备端等待超时收会话；②后端取数 voice_model/live_context/full_record 三路同时卡 9.7s，各自 2.5s 的 wait_for 全失效（事件循环被同步操作整体阻塞），tools/call 达 15.4s。修法：固件 `ScheduleRecordPad` 扩展为通用垫句（记录类 1.2s / 其它 3.0s，收到 TTS start 取消），新增 `IsFillerUtterance` 过滤填充语，复用 record_wait.ogg；已编译烧录 COM4 并验证 CareRing online=1。后端新增 `CONTEXT_BUDGET_SECONDS=6.0` 取数总预算，超时用部分上下文继续；`_timed` 单独记录 TIMEOUT。实测串行 5/5、并发 3/3 PASS |

| MCP-001 | 小智 MCP 接入点反复「未连接」，官方智能体调不到康养工具（全库 0 条 `tools/call`） | P0 | fixed | 根因是 4 条结构性缺陷：①MCP 连接跑在 backend 进程内，10 次部署/重建就断 10 次；②`await _warm_answer_stack()` 把启动拖 25s；③无 WS 心跳，NAT 半开连接被当在线；④设备与接入点无对应关系、`_identity` 全局回退会串账号。已改为独立常驻容器 `zhongyi-xiaozhi-mcp` + 按 agent 多接入点管理器（5s 对账、30s 心跳、25s 握手超时、180s 假死强杀、独立退避）+ 新表 `xiaozhi_mcp_bindings` 一设备一绑定（URL 加密）+ 每 60s 巡检回写 + `GET /api/v1/xiaozhi/mcp-status`。多设备隔离：身份只按该设备绑定解析，缺 `deviceId` 且一个 agent 挂多台时**拒答不猜**，未绑定设备明确回“还没配对”。证据与回滚见 `docs/xiaozhi-mcp-persistence-2026-12-11.md`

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
| UI-001 | 我的菜单层级混乱：常用入口埋在别处、关于不在最后 | P1 | fixed | 常用工具卡 + OtherServicesActivity；康养服务移到关于前；关于卡置底；健康/语音下移；全部服务恢复 52dp；Android 1.5.465/498 已上传并验证服务器 SHA；设备断开未真机截图；iOS/Harmony 未发 |
| CHAT-020 | AI 回答仍直呼用户全名，未用黄叔叔等称呼 | P1 | fixed | 后端 salutation 写入档案（称呼：黄叔叔，不要直呼全名），dialog bridge 也注入；Android/iOS/Harmony 首 48 字兜底；真实 text-stream 回答开头“黄叔叔…”；APK `839A18D6…` 已安装；iOS/Harmony 未编译；未发布 |
| CHAT-019 | 就医转介单/检查资料显示 Python dict 原始字符串 | P0 | fixed | `_plain_text` 递归还原 dict/JSON；risk/conclusion/title/异常项全部走它；Android DisplayText 兜底；生产 referral 接口无 risk_level/risk_summary 原始 dict；APK `839A18D6…` 已安装；未逐页截图全部客户端 |
| PARITY-002 | iOS/鸿蒙未对齐 Android 的称呼、详细问询、校准、实时位置 | P0 | in_progress | iOS 新增称呼/校准/设置页实时入口、LiveLocation 轮询；鸿蒙新增称呼、10 语言欢迎语、text-stream 详细链路+回退、校准、tracker live-request 轮询、一周记录；Windows 无 Xcode/DevEco，**未编译未真机**；未发布 |
| LOC-009 | 外出记录默认只保留一周 | P2 | fixed | records 接口默认 `hours=168`、上限 168；写入新位置后清理该成员 7 天前点位（不删提醒）；Android 已请求 168；生产黄磊 older7=0/total=222；未做 8 天前数据删除单测 |
| LOC-008 | 外出设置/记录缺实时查询入口，地点只到道路且精度粗 | P1 | in_progress | 设置页新增实时查询，记录页统一命名；后端配置 AMAP_WEB_KEY；AMap radius10、最近楼宇/POI+距离、1m缓存；真机 live-request fulfilled，address=广东玫瑰岛家居股份有限公司；反向 label=西关楼(万民汇MO CITY店)…（约10米）；APK `F8348F1D…` 已安装；2-3m 无法保证（GPS约30m），按钮未逐页截图 |
| LOC-007 | 老人离开家没有主动提醒（当天首条记录已在外面时） | P0 | in_progress | 轨迹离家100m才采集；原逻辑只比上一条距离，首条在外不提醒；已加当天首次兜底+日去重并补发 07:41 通知 id=2097006356；用户 22:07 第二次离家仍无提醒：当天已有提醒被去重，且旧 APK 从不上报回家状态；新方案 Android 上报 `home_state` 心跳、后端过滤轨迹并建立在家基线；APK `3DA92F68…E015` 已构建，USB 掉线**未安装**，待装后验证 |
| CHAT-011 | 体检/化验报告未按日期排序且 AI 未引用最新西医指标 | P0 | fixed | API/档案/列表统一 nulls last + 日期降序；Android 二次排序；live context 取最近 8 份报告、注入最多 40 项结构化指标（含正常血常规/肝肾/血脂/尿/肿瘤）；真实账号 API 实测 2026-06-29 优先、无日期最后；完整证据 docs/checkup-sort-ai-2026-12-10.md |
| CHAT-012 | 策略矩阵/康养分析请求被“停药/根治”安全话术截短 | P0 | fixed | 识别“策略矩阵/只做康养解释/不给处方/不给停药建议”，急症/自伤仍先判，其余跳过通用停药/根治话术；生产 QA 同提示词详细回答 466 字，含矩阵与检查引用；真实账户未重发 |
| WEAR-003 | 问询 AI 未使用血压个人校准后的数据 | P0 | fixed | 后端已全局收敛：`_live_daily_context` 未传参自动读服务端校准并改写（`voice_controller.py:758-765/1005`）、`_query_health_data` 统一套校准（`:2337-2351`）、`metric_drilldown` 按对校准、`metric_analysis_context` 按对渲染+只补说明、`metrics_summary(calibrate_bp=True)` 16 处，原始接口保持 False。客户端侧仍以本地叠加为主（Harmony/iOS 只本地存、Web 无入口），拆到 BP-002。 |
| WEAR-004 | 健康数据（尤其步数）数值不对：换绑后历史丢失、累计播成最后一条、UTC 分日、查询静默截断 | P0 | fixed | ① `resolve_device_scope()` 按 MAC 合并同一台设备的历次绑定行（含 revoked），不同 MAC 仍隔离；换绑后近 7 天步数不再从 38,272 塌成 1,940。② `metric_drilldown` 累计型指标跨天播「合计+日均」，单日仍播最新；不再只回「最后一条 14 步」。③ 新增 `service/local_time.py` 统一本地日口径（+08:00），summary/daily_series 按本地自然日分桶，`_local_day_window()` 让 days=1/7 从本地零点起算；records_service 每日档案与 chat_servcie AI 上下文同步改用。④ 查询统一 desc + `ROW_SCAN_LIMIT=20000`；`query_metrics` 新增 `window_total/truncated`，回答显式标注截断。回归 `tests/test_wearable_metric_accuracy.py` 55 项 PASS；生产只读 SQL 7 天步数 36628 / 本地观测 7 天；BP 24 项与问询质量 21 项仍 PASS。证据 `docs/wearable-metric-accuracy-2026-12-12.md` |
| WEAR-005 | 设备端当日计数重置时整日累计被当增量重复上报（历史日出现虚高） | P1 | monitoring | 客户端按「设备当日累计 - 已上传基线」上报增量（`RingReader.java:1165-1242`），基线在构造 metric 时立即前移；12-08 出现 656→985→1145→205→891→976→7094 形态，当日合计 13,859 步（用户自述 6000 多）。WEAR-004 只修读口径，**未改客户端重置检测、未清历史数据**。**已核实不是缺陷**：11-30 的 4 条负值（-6434 步）是 `reconcileDayTotals()` 正常校准（当日正向 9,543 → 净 3,109），不应删除。待办：重置时以新累计为基线并只允许一次整日补报；异常日经用户确认后清理。 |
| WEAR-006 | 穿戴电量长期显示 80%+（一周不充电不掉）、同步不及时、下钻页刷新不一致 | P0 | fixed | 真机 IZ18 证实：字段没取错（percent=84 isPercent=true），真机制是**同一数值数天不变而 battery_at 每次刷新**；另加 force 无下限导致首页 15 秒轮询重复全量同步。**修复**：WearableBattery 五态 + battery_same_since(stuck_value) + 后端 battery_health 纯函数同口径；FORCE_FLOOR_MS=60s；断连门控/让路/onUnavailable 修正；WearableRefreshBus 统一首页与全部下钻页。回归 test_wearable_battery_status.py（27 项）；真机 adb install -r + logcat 已验证。 |
| WEAR-007 | 电量仍不准（深入）：判定逻辑存在但三处漏口让不可信值绕过、且生产从未写入电量 | P0 | fixed | ① `RingSyncManager` 上报前只看 `percent>0`，假百分比/旧高值原样入库；② `HomeFragment.deviceStatusLine()` 与 `ProfileFragment` 直接 `store.battery()` 绕过判定；③ 生产 `device_meta` 里 battery_* **全为空**，链路从未生效。修复：新增 `service/battery_health.py`（纯计算）作为唯一口径，`device_service` 改薄封装；上报前过 `WearableBattery.evaluate`，只报 FRESH/AGING/STALE 且 percentMode=true；两处界面改走 `WearableBattery.evaluate/describe`。回归 test_wearable_battery 54 项 + 生产 29 项 PASS：真实设备→unknown（不编造）、模拟刚上报→fresh、一周没同步→suspect(never_drops)、3 格档位→suspect(score_grade)；APK 编译通过。 |
| WEAR-008 | IZ18 周期性失联：App 读不到、像死机，重连/充电后立刻恢复 | P1 | monitoring | 真机 `battery write failed code=-1`（GATT 写通道失效）→ `connection lost` → 重连即恢复；生产库实测空洞 211/627/207 分钟。**归因：设备侧 BLE 进入不响应状态（低电/休眠/看门狗），不是 App 判定错误**；App 侧放大为长空洞（仅 5 分钟重连、origin 只读当天、无法回填）。已做：失败即断开走重连、断连不受新鲜度门控、首页横幅带失败原因、电量与失联分开归因。**本轮已落地预防**：前 2 次失败 8s 快重试；`ChargingWakeReceiver` 手机充电即清退避重连；「立即同步」清退避；休眠专用告警（放充电器 10–15 秒）11 语言；恢复即清提醒。**真机再修**：快重试原先只设退避时间、从未排程（等于没做），已改 `postDelayed` 主动重连并真机验证闭环；后端 18:22 已部署电量链路。仍待办：确认 whichDay=1/2 回读补洞；**已订正 code 含义**（-1=REQUEST_FAILED 真休眠 / -2=REQUEST_CANCELED 走远/被取消 / -7=超时），休眠判据只认「已连上但 write failed」；向厂商确认 code=-1 固件状态。 |
| CHAT-018 | 问询回答挤成一堆且睡眠回答混入无关化验 | P0 | fixed | 后端固定五段排版；睡眠只采用相关数据；删除无条件追加化验；Android 保留换行并逐行去重；生产 QA 睡眠首轮 voice_direct 805 字五段，明确乙肝与睡眠关系不大；APK `D18353B9…` 已安装；真实账户未复测 |
| CHAT-017 | 睡眠回答把无关乙肝/肿瘤化验硬塞到末尾 | P0 | fixed | 删除无条件追加；睡眠只采用睡眠相关化验（TSH/FT4、血红蛋白、血糖、肌酐、疼痛相关CRP/RF）；生产 QA 睡眠首轮 voice_direct 805 字，未再追加无关化验；真实账户未复测 |
| CHAT-016 | 全局仍出现简短/详细选择，且详细回答偶发丢失最新化验 | P0 | fixed | 已固定 detailed：`CHOICE_PROMPT` 置空（`dialog_choice.py:16`）、`resolve_reply_mode` 未说即 detailed（`:45-85`）、text-stream `reply_mode="detailed"`（`voice_controller.py:3628`）、`xiaozhi_mcp._reply_mode` 同口径（`:447-453`）。“漏最新化验”由 `_live_daily_context` 取最近 8 份报告 + 40 项结构化指标 + 跨报告异常段兜底（`:804-985`）。 |
| CHAT-015 | 睡眠具体问题被“全面分析”误判为全身综合评估/回答截断 | P0 | fixed | 具体主诉优先；睡眠专项结构；文字 max_tokens 4096 + 残句回退；生产 QA 详细 voice_direct 694 字完整到边界；10:07 真机旧回答仅 81 字；未用真实账户复测 |
| CHAT-014 | 语音播报开关关闭仍自动播报 | P1 | fixed | ChatFragment 直接 tts.speak；新增 speakIfAllowed 统一检查 VoicePlaybackStore；真机 prefs `enabled=false`；APK `FFA69D72…29CC` 已安装；未做声学录音验收 |
| CHAT-013 | 新对话出现两条开场白且称呼未按年龄性别变化 | P1 | fixed | 只保留一条；新增 MemberSalutation；真机新对话 UI dump「你好，黄叔叔。今天身体和心情怎么样？可以按自己的节奏描述，和我沟通康养相关问题。」；11 语言 chat_welcome 同步；APK `ACB9994F…38C9` 已安装 |
| PROFILE-001 | 点击「我的」闪退：ScrollView 只能有一个直接子 View | P0 | fixed | `regroupHealthRows` 把新卡片加到 NestedScrollView 根节点；改为 menuCard/otherCard 的父级 LinearLayout contentRoot；真机 R5CY92FPJMR 启动 tab=3 正常、crash buffer 为空；APK `E8C2A947…E3F1` |
| CHAT-010 | 同一会话重复询问简短/详细且丢失上文 | P0 | fixed | `dialog_choice` 提供 peek/clear/set/get/touch（Redis 24h + 进程兜底），text-stream 与 companion 先 peek、成功后才 clear；`recent_dialog_context(limit=6)` 注入上文（`voice_controller.py:1089`）。因不再反问简短/详细，用户可见症状已消失。 |
| AI-001 | 分析/康养问询未全局强制知识库+个人档案/化验 | P0 | fixed | `analysis_scope` 全局判定；preanswer 分析问询不短答；`_live_daily_context` 增加公共/个人知识库、体检摘要与结构化异常项；Web `/chat/generate` 分析问询改直连；生产 text-stream 507 字、Web 引用个人 HBV-DNA/类风湿因子/CRP/总胆固醇；ESP/Qwen/iOS 未逐端实测 |
| SLEEP-003 | 华为手表与 IZ18 深睡/浅睡/REM 分期差异，HC 分期未导入 | P1 | in_progress | 新增 SleepStageStore；HealthConnectActivity 汇总 stages；睡眠详情优先 HC 分期并标注来源；戒指页补 REM；APK `0B621D17…14A9`；华为是否写入 HC stages 待真机 |
| WEAR-001 | 穿戴设备断连后自动同步被数据新鲜度跳过，需手动进设备页才连接 | P0 | in_progress | Android 仅 connected&&fresh 跳过，断连 5 分钟主动重连；退避到期后不再被 5 分钟间隔二次挡住；K6/YC 分支同步修正；Harmony 5 分钟周期；iOS 前台 5 分钟重连（未上传/未后台）；真机蓝牙关闭/恢复：10:11 读失败退避，10:14 新 APK 重连读取 6 项成功；APK `CA8125FB…7531`、HAP `1D45EF78…AFEA`；未证明严格 5 分钟内恢复，iOS 未编译 |
| I18N-001 | Android 387/389 条硬编码中文与 iOS 搜索条目未翻译 | P2 | in_progress | Android 389 条×9 语言已补齐，覆盖率 1534/1534、missing 0；32 条布局 XML 也已资源化，layout 0；iOS 28 条目标题/副标题+5 分类×10 语言已接入 ProfileSearchL10n；APK `285B906C…D4D6`；iOS 未编译 |
| NOTIFY-001 | 通知正文显示后端 JSON，点击不落到对应页面 | P0 | in_progress | tips 对象数组不再 `optString` 直拼；新增 NotificationText 清洗；血压等映射指标详情，饮食/用药映射今日方案；Android 内容通知统一 setContentIntent；Harmony 同步清洗+healthStatus/dailyCare 路由；真机 R5CY92FPJMR 实际通知「今日康养提醒 / · 07:30 晨起血压与用药提醒；· 08:00 早餐提醒」无 JSON；`dumpsys activity intents` 证实 requestCode=7311 → `MetricDetailActivity`；未做手指点击截图，iOS 未编译 |

### ESP-003（唤醒后无声音，已反复约 10 次）

必查链路：`wake` → `stt final` → `tts sentence_start` → **首个二进制音频帧** → `tts stop` → 保持 listen。

下次禁止：只看到唤醒灯/提示音就当作通过；未抓 COM4 日志就重试；TTS 失败后让设备直接回待命。

发布前预检：`python _scratch/care_segments/esp_voice_preflight.py`（TTS 200 且音频字节 > 阈值）通过后，再由真人说“小安，我今天身体怎么样”。

| REL-001 | Android 1.5.465 + HarmonyOS 1.2.55 发布（iOS 未发） | P1 | fixed | Android 200/91728014 B14DD073…；Harmony HAP 200/9515723 C125182D…；服务器清单 1.5.465/1.2.55；iOS 为空；语音/更新提示门禁因设备不在线未执行；HAP 未真机运行；不能称三端 100% |

| LOC-010 | 外出提醒未按100m/停留/间隔/到家周期 | P1 | fixed | 新增周期纯函数：100m首次、移动按设置间隔、50m内10min一次、移动后继续、到家一次停止；后端已部署；纯函数8场景通过；未真实轨迹触发完整周期；HAP/iOS未发 |

| UI-002 | 管理端控制台仍是深色，与灵动康养云主题不一致 | P1 | fixed | AdminPortal 改 care 浅色 token；白卡/淡紫背景/紫色主色/薄荷状态；KPI/流量/日志重绘；npm build 成功，生产前端 healthy；默认 admin 账号登录 400，未截图 |

| CARE-001 | 我的康养准则未按近3-5天记录滚动生成三版块 | P1 | in_progress | 后端收集近5天DailyReport，新增health_forecast/care_blocks（三餐/运动/3天趋势+内在风险观察）；Android careOnly改三版块卡；后端部署200，APK B5DE7172… 构建成功；ADB不在线未安装；未发布 |

| CARE-002 | 我的康养页仍显示过多栏目，要求只保留AI今日行动 | P1 | in_progress | careOnly 只插入 AI行动；隐藏 hero/chips/快捷区，跳过待办和个人护理；subtitle/信任提示/disclaimer 缩短；APK 12C3B7DF… 构建成功；ADB断开未安装；未发布 |
| ESP-022 | I2C 总线并发未全局加锁：clear bus failed 刷屏、电量计与触摸持续读失败 | P1 | fixed | CX25601N 只用私有 s_lock 未参与 `metalio_i2c_lock`，与 BQ27220/GT911 并发踩总线；bq27220 的 `i2c_master_probe()` 也漏锁。修复：CX25601N 每次事务经 `I2cBusGuard` 取全局锁，`hw_init_defaults()` 整段持锁，s_lock 改递归互斥量（内部会重入 set_vreg/set_ichg，否则自死锁）；bq27220 probe 补锁。实测：I2C 超时 75s/18+次连续刷屏 → 120s/3次（单次最长 1 行），BQ27220 consecutive=351 → 120s/3次，触摸 120s/4次；唤醒与对话正常。**未归零**：GT911 组件内部访问不受该锁保护 + 1Hz 电量轮询 + 51.5°C 高温，属后续优化。 |
| ESP-023 | 今日首检在 ESP 与手机端都查不到：实时上下文与 preanswer 均无首检分支 | P0 | fixed | `_live_daily_context` 注入了舌象/检查/档案/穿戴/知识库但**漏了首检**；`preanswer` 有舌象分支无首检分支，查询落到大模型回“没查到”；且若放在 `_SCORE_PATTERNS` 后会被「身体状况」抢走。修复：新增 `service/first_check_context.py`（今日未做回退最近一次并标注，`_condense_summary` 压缩长文）；`_live_daily_context` 注入首检；`preanswer` 首检分支**前移到评分之前**返回 `local_first_check`；动作类仍走 voice_action；`local_first_check` 不写对话历史。回归 test_esp_data_scope 55 项 + 生产 18 项 PASS；实测「我今天的首检怎么样」返回 12-11 真实记录。注：成员档案（用药/过敏/体质）原本就有，经 `get_full_record` 提供。 |
| ESP-024 | ESP 与全端不知道用户姓名/年龄：preanswer 无身份分支、模型上下文只给「称呼」不给年龄 | P0 | fixed | ① `preanswer` 完全没有「我叫什么/我多大」分支，落到大模型去猜或被评分分支误命中；② `_companion_profile_text` 只输出「称呼：某叔叔（不要直呼全名）」+出生日期，**既不给姓名字段也不算年龄**，而 `family_members` 无 age 列只有 birth_date，故六端一致缺失。修复：新增 `service/identity_answer.py`（识别+确定性回答+缺数据不编造）；`preanswer` 身份分支置于安全闸门之后、数据分支之前，返回 `local_identity` 且不入对话历史；`_companion_profile_text` 补姓名/称呼/年龄（由 birth_date 计算）/身高体重，性别转中文。回归 26 项 + 生产 23 项 PASS：真实数据「我叫什么名字」→您叫黄磊、「我多大了」→您今年 51 岁、「我是谁」→您是黄磊，男，51 岁。 |
| ESP-026 | 数据对象被误判为分析类：仍「我的舌象怎么样」返回空而「我的舌象记录」正常 | P0 | fixed | `_ANALYSIS_MARKERS_STRICT` 含「舌象/体质」数据名词，出现即判分析 → preanswer 提前返回空；且 `_RECORD_QUERY_WORDS` 排除词是手写短列表，缺「要不要紧/帮我看看」。修复：移除数据名词；新增 `_DATA_OBJECTS`+`_ANALYSIS_INTENT` 守卫（有数据对象无分析意图→按查询）；排除词统一用 `_ANALYSIS_INTENT`。回归 test_analysis_scope_data_objects 29 项 PASS；生产「我的舌象怎么样」→local_tongue 返回真实记录。 |
| ESP-027 | 83 问穷举探测发现 20 处空回答（档案/日常记录/指标无数据时返回空串） | P0 | fixed | 对 24 项能力设计 83 条真实问法打生产 `preanswer`，20 条**彻底无回答**（非敷衍）：① 既往史/过敏/用药/检查清单/每日档案/今日活动/今日不适/周报/今日方案整类缺失；② 体温/体重无数据返回空；`活动能量` 因 `_named` 缺「能量」不触发下钻；③「我的任务」不匹配 task 正则。根因是正则太窄或无分支，被判分析类后提前 return 空串。修复：新增 `service/profile_qa.py` 九类直答（无数据说清缺哪项+怎么补，绝不回空）；每日档案回落今日上报；`_named` 补能量/千卡/温度；下钻无数据输出建议文案（顺带修 result=None 抛异常被吞）；task 正则补任务；补知识类兜底 `local_kb_hint`。回归 83 问：直答 80 + 模型链路 3 + 失败 0。 |
| REC-009 | 档案出现「2026-11-23 体检」等不存在的检查日期（上传时间被当体检日期） | P0 | fixed | 真因：上传的是 App 界面截图，OCR 同时含 `2026-04-27·和祐医院体检中心`（真实）与 `体检报告·2026-11-2308:34·14.4MB`（上传时间）；旧 `_guess_checkup_date` 用 `re.search` 取首个「体检/检查/报告+日期」匹配，后者因紧邻「体检报告」被优先返回。重写为强标签须在日期前 + 上传痕迹须伴 HH:MM/MB 才排除 + 机构名次优先 + 逐字拆行兜底；采样日优先于报告日。存量已更正 afbed99f（11-23→04-27）并同步 13 条事件。回归 test_checkup_date_extraction.py（20）。 |
| REC-010 | 建档缺质检：同一报告可重复建档、错误日期直接入库 | P0 | fixed | 根因：`find_duplicate_for_create` 按「日期+机构+类型」分组去重，**日期一错分组就变、去重失效**（同一张截图分别解出 11-23 / 04-27 就建成两条）。修复：新增 `checkup_quality_gate.py`，写库前强制质检——① 内容指纹（**排除日期与机构**）+ 指标签名/摘要/前缀/相似度四路判同，同内容不同日期也能拦；② 日期可信度 high/medium/low，原文找不到/未来/上传时间戳→拒建；③ App 截图不建档；④ 不同报告绝不误合并。手工录入同受约束。回归 test_checkup_quality_gate.py（15）+ 生产 13 条回放。 |
| REC-011 | 个人建档流程三端不一致（导入期初资料成本高） | P0 | fixed | Android 4 步完整（基准）；Harmony 4 步但内容不同且 `completeOnboarding` **硬编码** `creation_mode='personal'`、`checkups/cases=[]`（用户填的体检病例被丢弃）；iOS 仅 1 屏且三类资料全部空数组。修复：定 `docs/onboarding-parity-spec-2026-12-12.md` 为唯一事实来源；Harmony 重写 4 步+校验+文件上传+API 契约；iOS 从 1 屏重写为 4 步向导；Android 核对未动。Harmony 编译 BUILD SUCCESSFUL；iOS 静态检查 PASS。 |
| REC-012 | 安卓「解绑并清除」提示「服务暂时不可用」 | P0 | fixed | 根因：`device_unbind.prepare_unbind()` 第 183 行用了**未定义变量** `platform`（应为 `primary`），抛 `UnboundLocalError` → FastAPI 500 → 客户端显示「服务暂时不可用」。已改 `primary`；容器内实测 `prepare_unbind -> 设备不存在` 不再崩溃。 |
| REC-013 | 鸿蒙建档提示「读取待确认更新失败：HTTP 404」 | P0 | fixed | 根因：新账号/建档阶段 `memberId` 为空串，拼出 `/records/members//updates` → 404。同类隐患共 20 处 `api.xxx(this.memberId)`。修复：`Api.request()` 遇 `/members//` 直接返回空信封；`openUpdates()` 先 `resolveOnboardingMember()` 解析默认成员，仍无则静默。Harmony 编译通过。 |
| REC-014 | 解绑后穿戴设备未从「我的设备」移除 | P0 | fixed | 数据层正确（已 revoked），但 `list_devices()` 的 status 缺省时**不过滤**，客户端也未传 status → 已解绑设备继续显示；且解绑后没清 `WearableDeviceList` 设备槽。修复：服务端缺省加 `status != 'revoked'`（四端统一）；Android 两处解绑路径补 `WearableDeviceList.clear` + `RingConnectionState.clear`。**客户端不得写死 status=active**（会看不到待配对设备）。**回合 2 补修**：① `renderSavedDevices` 无条件列全部记录 → 仅 `device_id` 非空（已绑定）才进「我的设备」，未绑定只留「附近设备」（新增 `isBound`）；② 上一轮 `clear()` 清全部属过度删除 → 新增 `remove(mac)` 按 MAC 精确移除并重绘，active 顺移。已编译通过，真机断开**未真机验证**。 |
| ESP-028 | ESP 查不到个人信息/今日首检：MCP 容器是旧代码副本 + 身份与首检问法覆盖不足 | P0 | fixed | **根因①（致命）**：`zhongyi-xiaozhi-mcp` 不在 compose，是独立 `docker run` 容器，容器内**没有 `identity_answer.py`**——此前身份/档案/体质修复只进 backend/worker，ESP 链路从未更新；② `IDENTITY_PATTERNS` 漏「我今年**年龄**多大」（小智模型会改写加「年龄」并追加「我的个人档案信息」后缀），且 `_ARCHIVE_QUERY_PATTERNS` 含裸「档案」劫持身份问句；③ `今天做首检了吗` 被 `_FIRST_CHECK_ACTION_PATTERNS` 的「做首检」误判成动作句→直答空。另性别/生日/住址/身高体重/手机号全无问法。修复：重建 MCP 容器（根因）；扩展身份模式覆盖个人信息每一项并逐项渲染；收紧档案与首检动作正则。回归 48+39 项 + 生产 150 问（25 能力×6 后缀）全通过。 |
| ESP-029 | 「首检」关键词无条件劫持：所有首检查询都返回「首检提醒没有发出」 | P0 | fixed | `xiaozhi_mcp._answer` 里 `if "首检" in text:` **无条件**触发手机拍照流程并立即 return，所有首检**查询**句（今天首检怎么样/首检有记录吗/最新首检是哪天）都被当成"现在要去拍照"，回答永远是「首检提醒没有发出」；而同期 `preanswer` 能正确返回 121 字记录（真机打点：preanswer 121 字 vs _answer 15 字）。这也是「舌检能查、首检查不到」的原因——舌检走 preanswer，首检被动作分支提前截走。修复：先用 `_FIRST_CHECK_ACTION_PATTERNS` 判祈使句，只有真要现在做才触发拍照，查询句放过交给 preanswer。回归 16 项 PASS；生产 `_answer` 三个首检问句均返回 121 字真实记录；150 问全通过。 |
| ESP-030 | 年龄查不到的真正原因：身份识别靠硬编码句式，模型逐次改写导致永远漏匹配 | P0 | fixed | 真机日志拿到原文「我今年的年龄**是**多大？」——旧正则只覆盖「我今年年龄多大」（无「的」「是」），`is_identity=False`。**多轮修不好的根因**：`IDENTITY_PATTERNS` 是句式枚举，而小智模型逐次改写同一意图成无穷变体，句式表永远补不完。修复：改**语序无关结构判定**——先剥标点归一化，`_AGE_SUBJECT`(年龄/年纪/岁数)+`_AGE_ASK`(多大/几岁/多少/几)同时出现即命中，并有「我今年多大」「我的年龄」两条兜底；`render_identity` 同步。回归 34 项 PASS，含 **1176 种组合穷举零遗漏**；生产真机原句「我今年的年龄是多大？」→您今年 51 岁。 |
| ESP-031 | 22 处用户数据域 MCP 查不到；分析上下文缺 5 项（含健康文档 22 份、设备电量） | P0 | fixed | 改为数据源驱动核实：枚举 114 张表→筛 30 个用户数据域→逐域 2 条真实问法打生产，发现 **22 处查不到**（健康文档实测有 22 份、设备电量 7 台、运动记录、健康目标、每日指导、康养偏好、陪伴记忆、血压校准、转介包、分享卡、地理围栏、处方等）；`_live_daily_context` 18 域只注入 13 个，缺 健康评分/外出定位/康养准则/个人知识库/康养知识库。修复：新增 `service/records_qa.py` 12 类资料直答（无数据说清缺什么，绝不空串）；上下文补 5 项注入；修 3 个 API 误用（`exec`→`execute`、`kb_v2_quick_answer` 签名/同步、私库空态）。回归：查询 33 域 × 2 问法 **失败 0**（原 22）；注入 **18/18**（原 13）；上下文 5462→7222 字。 |
| ESP-032 | 化验单可引用性端到端验证：模型分析确实引用了真实化验值（15/15） | P1 | fixed | 「上下文有化验单」≠「回答引用了化验值」，需端到端验证。过程中发现**两处验证脚本自身错误**（非系统缺陷）：① 查了不存在的列 `value`（真实为 `value_num`/`value_text`）→ 真实值清单空；② 模型把数值播报成中文口语（「一点八七乘十的四次方」「三点四五」「一百五十一比一百零二」），阿拉伯数字直接比对必不匹配 → 误判。修复：改字段；加中文数字归一化（X点YZ/一万八千七/三十三点三/乘十的N次方）；判据按问题类型区分（化验类必须引用化验值，综合身体类引用血压睡眠即通过）。结论：**系统本身正常**。回归 15 项 PASS，回答引用 LDL 3.45/3.37、HBV-DNA 1.87E+04、肌酐 78、尿素氮 5.1、血压 151/102，无推脱话术。 |
| ESP-033 | claw4 死机：上下文注入性能回归，公共知识库单次 23.6 秒拖垮整轮 | P0 | fixed | 用户报「claw4 又死机」，并指出「屏幕闪一下又活过来」= 我读 coredump 的 RTS 复位，说明是**卡死非 panic**（coredump 字节与上次完全相同，无新崩溃）。MCP 日志抓到：`q=我现在的综合健康状态如何？` → **ms=18563**（逼近 20s 上限）+ `live_context TIMEOUT` + 容器 unhealthy。逐项 profile 定位元凶：`kb_v2_quick_answer()` **23661ms 且返回空**（同步扫 36 万文档），`wait_for` 只放弃等待、线程仍跑满占用 GIL。**这是 ESP-031 我为补齐 5 个数据域引入的性能回归**。修复：5 项改并发 + 各自硬超时 + 4s 总预算 + 复用已有 `_full` + **移除 live context 的公共知识库**（bridge 已有两路，此处纯重复且花 23s 买空结果）。回归 10 项 PASS：健康状态 18563ms→**531ms**（35×），live context 3490ms，5 项注入仍全生效。 |
| ESP-025 | 体质测评/转介包/分享卡 ESP 无落点；分析上下文缺成员档案摘要 | P0 | fixed | 24 项 APP 能力审计发现体质/转介包/分享卡在 ESP 两链路均无落点，`_live_daily_context` 自身不含档案摘要（身份只由 dialog bridge 另拼一次，Agent 等复用方拿不到）。修复：新增 `service/care_artifact_answer.py` 并接入 `preanswer`（`local_care_artifact`）；live context 补注入「成员档案」；不入对话历史。回归 test_esp_app_parity 51 项 + 生产 20 项 PASS。 |

<!-- 2026-12-13 全面复核轮新增 -->
| WEAR-009 | iOS 穿戴自动同步：设备「已连接」时直接 return，5 分钟刷新不成立 | P0 | in_progress | 待修：把早退条件改为「距 `lastSyncAt` < FRESH_MS（5min）才跳过」，已连接也要 readSnapshot + upload；断连分支只负责重连，不能替代同步。对齐 `RingAutoSync.ets:101-107` 的 gate 顺序（先判新鲜度，再判连接）。 |
| WEAR-010 | iOS 电量时间戳从未写入，首页恒显示「旧值 X%」 | P1 | in_progress | 待修：在写 pct 的同一处补 `UserDefaults.set(Date().timeIntervalSince1970, forKey:"wearable_battery_at")`；并区分 `isPercent=false` 的情况（CoolWear `deviceElectricity()` 未判百分比，`CoolWearWearableService.swift:93-96,144` 把格数当 `%` 展示），统一走五态判定。 |
| PAGE-002 | 鸿蒙缺「家人实时位置请求」入口（接口已就绪未调用） | P1 | in_progress | 待修：在 elderLocationView 增加「实时查询」按钮 + 3s 轮询，复用已就绪的 Api 方法。 |
| PAGE-003 | 鸿蒙「沟通记录」不能分享（Android 有分享，鸿蒙只读） | P1 | in_progress | 待修：加 `systemShare` 分享按钮（`Index.ets:26` 已 import，`:9464-9472` 有用法样板）。 |
| PAGE-004 | 个人知识库缺上传/删除/分享：鸿蒙只有提问+笔记，iOS 文案写「去 Android 上传」 | P1 | in_progress | 待修：Harmony 加 `picker.DocumentViewPicker`（`Index.ets:2920` 已有样板）+ 删除；iOS 至少去掉「去 Android 上传」文案并给出可执行路径。 |
| PAGE-005 | iOS 缺「就医转介单」与「沟通记录」页 | P1 | in_progress | 待修：新增两页并对齐 Android 字段与分享动作。 |
| PAGE-006 | iOS 家人留言只能读不能发 | P1 | in_progress | 待修：补输入 + POST，与两端同接口。 |
| PAGE-007 | 鸿蒙问询历史无删除；心电图页缺重测/分享/重新生成解读 | P1 | in_progress | 待修：历史页加删除按钮并刷新；ECG 页补三个动作（分享复用 systemShare）。 |
| PAGE-008 | iOS「更多指标」缺 11 项（MET/血糖/EDA/体脂/体水分/肌肉量/骨量/蛋白质/呼吸率/睡眠呼吸暂停/心电记录） | P2 | in_progress | 待修：补齐 `MetricKey` 与对应详情路由。 |
| I18N-002 | 鸿蒙建档/权限页 26 条硬编码中文 + 18 条中文 placeholder；iOS 353 处裸中文 | P1 | in_progress | 待修：Harmony 迁到 `$r('app.string.*')`；iOS 迁到 `L10n.t`。 |
| TEXT-001 | Android 约 20 处裸 optString 直接 setText（未过 DisplayText.clean） | P2 | in_progress | 待修：统一包一层 `DisplayText.clean(...)`。 |
| REC-036 | 外出定位无法设置：null 泄漏 + 当前位置按钮无响应 | P1 | fixed | 界面显示字面量 `null`（`home_address` 为 JSON null 被 `optString` 读成 "null"）；`useCurrentLocation()` 只读 `getLastKnownLocation()` 缓存不主动请求定位，缓存为空时点多少次都无效。已修：null 统一清洗；新增 `requestSingleLocation()` 主动定位 + 10 秒超时提示；年龄门槛提示保留（对非老人是正确行为）。 |
| REC-037 | 戒指首页不显示步数/卡路里/距离 | P1 | fixed | 真机 V80：`day_steps_total=7080`、`day_kcal_total=287.5` 已保存，但首页卡片只显示心率/血压/血氧。根因 `HomeFragment` 把当日累计读取整段包在 `if (band)` 内，戒指不是 band 被跳过；而 RingReader 对戒指确实会 `saveDayTotals`。已改为 `if (band \|\| hasDayTotals)`——以「有无当日累计数据」为判据，不按设备类型一刀切。 |
| MED-002 | 首页缺语音上报；档案未按日/周/月/年统一四版块 | P1 | fixed | 新增 VoiceReportActivity（CloudVoice 录音+ASR → /voice/command，客户端补「帮我记录」前缀）；首页并列语音上报/文字上报；新增 archive-blocks 接口与 archive_blocks_service（B1 保留子分类、C1 周期汇总）；档案 Tab 加四版块卡。回归 test_voice_report_parse(9)+test_archive_period_blocks(11)。 |
| ESP-203 | 回答中没声音的根因：内部 RAM 耗尽 + 低内存保护阈值设错位置 | P0 | fixed | 真机实测内存曲线（同一轮对话）： ``` t=  0.66s   216 KB   ← 开机 t= 30.69s   205 KB   ← 空转 t= 45.72s   102 KB   ← 唤醒 -103KB t= 60.75s    62 KB   ← 提问时 ``` 音频静默日志： ``` [77.65s] speaking but no audio output for 5s  (last=62129ms) [92.67s] audio starvation 20s -> end this round ``` **62 秒后再没输出过一帧 PCM，而文本（字幕）继续到 102 秒。**  `AGENTS.md`（ESP-034）明确记录：「内存 **60-67KB** 时应用层全部静默」。 当时内存 58-62KB 正落在静默区，而保护阈值是 50KB —— **保护伞比雨区还低，永远来不及**。  同类错误：点设置/绑定页也触发重启，因为进入新页面分配几十 KB， 总空闲掉到 48KB 左右就击穿 50KB 阈值。 **① 保护阈值 50KB → 85KB，连续 10 → 6 秒** 在进入静默区之前主动重启（3 秒可预期），而不是硬撑 20 秒无声。  **② 解码队列 2400ms → 1200ms（对齐官方 xiaozhi）** 官方用 20 包且长回答播放流畅，证 |
| ESP-213 | 「点设置就重启」真正根因：低内存保护用「总空闲」而非「最大连续块」 | P0 | fixed | coredump 分区完全为空（65536 字节全 0xFF）， 而 `CONFIG_ESP_COREDUMP_ENABLE_TO_FLASH=y` 已启用 ——  **证明「蓝屏」不是 panic，而是 `esp_restart()` 主动重启。**  实测堆信息（唤醒后）： ``` @@@内存诊断 ｜ 内部RAM剩余 106KB，最大连续块 62KB（碎片率 41%）   At 0x4ff50ac0  len  65535  free 64731  allocated      0  ← 64KB 全空   At 0x501080a0  len  32608  free 31872  allocated      0  ← 31KB 全空   At 0x4ff2adf0  len  66000  free  2248  allocated  62172  ← 64KB 满   At 0x4ff503c0  len 326720  free  6856  allocated 314556  ← 319KB 96%满   Totals: free 109355  largest_free_block 63488 ```  原保护判据：`free_kb = heap_caps_get_free_size(MALLOC_CAP_INTERNAL)/1024` **这是所有碎片小块的合计 |
| ESP-214 | 「分析中药处方」被拒绝：提示词把一切用药问题推给医生 | P0 | fixed | 真机：用户问「那你帮我分析一下昨天那个中药处方怎么样呢，是不是符合我？」 设备答「中药处方是否对症、药名和剂量怎么定，得医生结合…我不能替医生评估处方合不合适。」  提示词原文（`system_prompt_v3.0.md` / `voice_prompt_v3.py`）： ``` - 不给具体药名 + 剂量 + 频次 + 疗程；不开处方、不修改处方、不指导加药/减药/停药/换药；   **涉及用药一律建议咨询开药医生或药师。** - **不得出现药名**、剂量、疗程 ```  **问题：没有区分「分析既成处方」与「开具新处方」。** 处方是既成事实，分析它是「解读既定用药」，不是「开具新处方」。 用户明确要求：「这个不能拒绝，只是帮忙分析，这个是允许的」。 在 `system_prompt_v3.0.md` 增加 **1.2.1 重要例外** 条款：  > 用户拿出自己**已经吃过、或医生已经开过**的处方，问「这方子怎么样/对不对症/ > 适合我吗/帮我分析一下」时，**必须先给出实质分析，不得以「我不能评估处方」为由拒绝**。 > 必须覆盖：① 能辨认的药味与剂量；② 配伍方向与药性； > ③ 与用户舌象/体质/既往史是否相符；④ 需要留意的风险点。  同时修正 `voice_prompt_v3.py` 与 `voice_controller.py` 的同类表述。 |
| ESP-215 | 安全闸门把「处方」当裸词：提到处方就判定索要处方 | P0 | fixed | `voice_controller._voice_safety_reply()`： ```python _MED_REQUEST_TERMS = (     "开药", "开点药", "给我开", "吃什么药", "用什么药", "推荐.*药", "药名",     "剂量", "几片", "几粒", "加量", "减量", "停药", "换药", "处方", "自己加药", ) _med_request = any(re.search(term, value) for term in _MED_REQUEST_TERMS) if _med_request and not _is_med_consult_analysis(value):     return "开药、药名和剂量，得医生…我不能直接给您开。" ```  **「处方」是裸词，只要出现就判定为索要处方。** 实测分三类： ``` 「分析一下这个处方怎么样」  → 命中"处方" → safety_local 拒绝 ❌ 「这份中药开得怎么样」      → 未命中     → local_medication 放行 ✅ 「我昨天吃的中药怎么样」    → 未命中     → 完整分析 ✅ ``` 同样的意图，只因多说了「处方」两个字就被拒绝。 `_is_med_consult_analysis()` 只在用户显式说「不给处方 |
| ESP-216 | 全局放开用药/药物分析（用户规则：只禁开处方） | P0 | fixed | 用户全局规则（2026-12-14）： > 「用药、药物分析，全局是允许的，只是不开处方，其他全局都可以的。不要对康养正常限制。」  系统审计发现 **11 处**过度限制，核心 3 处：  ｜ 位置 ｜ 问题 ｜ ｜---｜---｜ ｜ `voice_prompt_v3.py:118` ｜ 涉及用药**一律**建议咨询医生 ｜ ｜ `voice_controller.py:647` ｜ **具体药名、剂量不要复述** ｜ ｜ `system_prompt_v3.0.md:121` ｜ **不得出现药名**、剂量、疗程 ｜  「不得出现药名」这条直接让模型在分析中药处方时不敢提药味， 「一律建议咨询医生」则把「这个药有什么副作用」也整体推走。 把「一律推给医生」改为「可以分析，涉及**调整**再找医生」：  **✅ 全局允许**（必须正面回答）： - 药名、作用、副作用、相互作用 - 服药注意事项、饮食禁忌、服药时间 - 处方药味、配伍方向、是否与体质/舌象/既往史相符 - 药物与化验指标的关系  **❌ 唯一禁止**：开处方、给具体剂量/频次/疗程、指导加/减/停/换药。  三处同步修改（提示词 fallback / 语音提示词 / 提示词 md）。 |
| ESP-218 | 「中药和西药能一起吃吗」被拒：相互作用咨询误判为索要处方 | P0 | fixed | 实测：`「中药和西药能一起吃吗，需要错开时间吗？」→ 25ms，89 字拒绝`  `_MED_REQUEST_TERMS` 里有 **"一起吃"**、`"服药时间"`、`"改时间"`、 `"少吃一次"`、`"多吃一次"` —— 这些全是**咨询类**问法， 却因为出现在「索要处方」词表里而被一律拒绝。  但「两个药能一起吃吗」恰恰是**必须回答的药物相互作用分析**。 ① 从 `_MED_REQUEST_TERMS` 移除 `服药时间/改时间/少吃一次/多吃一次/一起吃`， 保留 `合成一次`（明确要求把两次剂量并成一次，属剂量问题）。  ② 新增 `_is_med_interaction_query()` 白名单： 含「能一起吃/可以一起/相互作用/相冲/冲突/错开/间隔多久/同服/ 配伍禁忌/忌口/怎么吃/什么时候吃/饭前/饭后/空腹/服药时间」→ 放行。  ｜ 用户话 ｜ 意图 ｜ 处理 ｜ ｜---｜---｜---｜ ｜ 这两个药能**一起吃**吗 ｜ 相互作用 ｜ ✅ 分析 ｜ ｜ 什么时候**吃**、饭前饭后 ｜ 服药方法 ｜ ✅ 说明 ｜ ｜ 把两个药**合成一次**吃 ｜ 剂量合并 ｜ ❌ 拒绝 ｜ |
