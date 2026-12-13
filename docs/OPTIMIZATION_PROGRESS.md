# 全端优化进度（目标：OPTIMIZATION_BACKLOG 除 S10 家庭相册外全部落地）

> 目标 id：goal-29270635-0330-49e9-981f-ba5e9f535c50
> 规则：每项完成后写「证据」（代码路径 / 测试 / 真机截图），未验证的写「待真机/待部署」。
> Android 只 `adb install --no-streaming` 本地验证，**禁止发版**。

## 状态总览

| 项 | 内容 | 状态 | 证据 |
|---|---|---|---|
| W1 | 主动生活关怀（早/午/晚） | 后端已部署；Android 已编码，**待真机复验**（手机 USB 掉线） | `service/life_care_service.py`；`/daily-care/morning` 返回 `life_lines/life_text`；`test_life_care.py` 12/12 |
| W2 | 被记住（引用昨天记录） | 同 W1 | `memory_hint()` 过滤助手回音，优先活动/饮食/症状 |
| W3 | 情绪承接 | **后端已完成并部署验证** | `service/emotion_support.py`；`preanswer` 在知识库之前返回 `emotion_support`；容器实测：“我一个人在家，没人说话”→“我在呢…”，血压查询仍走 `data_local`；`test_emotion_support.py` 11/11 |
| W4 | 家人好消息 | **后端+Android 已接**；今日数据不满足（睡眠/步数不足）未实际触发 | `service/family_good_news.py`、`GET /api/v1/family/good-news`、`HomeFragment.maybePublishGoodNews`；单测 6/6 |
| W5 | 提醒温度 + 回执 | **回执已上线并生产验证** | `xiaozhi_mcp._complete_reminder_receipt`；说“我吃过了”把最近提醒置 done；生产实测 08:00 起床提醒 → done；单测 3/3 |
| W6 | 照护者话术卡 | **后端已部署 + Android 页面已完成**（4 场景，含“别这样说”） | `service/caregiver_scripts.py`、`GET /api/v1/care/scripts`、`CaregiverScriptsActivity`；单测 5/5；接口 401 鉴权正常 |
| S1 | 多区域围栏 | **后端 + Android 管理页已完成**（容器验证逻辑；真机待验） | `MemberGeofence`、`/members/{id}/fences` CRUD、`_evaluate_fences`（进入/离开状态迁移才提醒，测试数据已清理） |
| S2 | 主动报平安 | **后端 + Android + 语音已完成**；容器实测「我起来了/我出门了/我回来了」各生成一条平安消息（测试数据已清理） | `service/check_in.py`、`POST /api/v1/care/check-in`、ESP/语音分支、`CheckInActivity`；单测 7/7 |
| S3 | 一键 SOS | **后端 + Android 已完成**；容器实测提醒/联系人/120，测试数据已清理 | `sos_controller.py`、`SosActivity`、首页紧急入口 5 秒倒计时、语音“救命/紧急求助” |
| S4 | 久未出门/久未活动 | **后端 + Android 触发已完成**；生产实测黄磊今天出过门 → 不提示（正确） | `service/care_status.py`、`GET /api/v1/care/status`、`HomeFragment.maybePublishCareStatus`；单测 10/10 |
| S5 | 数据一句话结论 + 周叙事 | **后端已部署 + Android 页已完成**；生产实测黄磊：出门 2 天/21600 步/平均睡 7.1 小时/记录 15 条，结论文案正确 | `service/weekly_story.py`、`GET /api/v1/care/weekly-story`、`WeeklyStoryActivity`；单测 5/5 |
| S6 | 设备未戴/没电提示 | **后端 + Android 触发已完成**；生产实测 8.1 小时无数据 → 生成「设备可能没戴」提醒（测试数据已清理） | 同上；每类每天最多一条 |
| S7 | 语音失败挽回 | **后端已部署并验证**：没听清时给温和的、带例子的挽回话，不再说“不在服务范围/没接上” | `xiaozhi_mcp._recovery_reply`（两种话轮换）；容器实测 asdfgh/嗯嗯啊啊 均返回带例子的话；单测 3/3 |
| S8 | 方言/口音（粤语/四川话） | **v1 已完成**：偏好存储 + 回答口吻 + 确认短句；容器实测 yue/sichuan 读写正常并已恢复普通话 | `dialect.py`、`dialect_store.py`、`MemberCarePreference`、`GET/PUT /api/v1/care/dialect`、`DialectActivity`；单测 6/6。**未接**：厂商 ASR/TTS 方言引擎与音色（需验证引擎/音色 ID，避免猜错） |
| S9 | 儿童模式（轻量版） | **v1 已完成**：我的→儿童模式开关，首页问候变“小朋友，…”；只改称呼/语气，数据与安全提示不变 | `ChildModeStore`、`HomeFragment.ChildModeStore.prefix`、`ProfileFragment` 开关行；真机待验（锁屏） |
| C1 | 照护者倦怠自评 | **后端 + Android 已完成**；容器实测 6 题全选 3 → 18 分「明显倦怠」并入库（测试记录已清理） | `service/burnout.py`、`CaregiverBurnoutCheck`、`GET/POST /api/v1/care/burnout`、`BurnoutActivity`；单测 10/10；修了 `Optional` 未导入导致 Pydantic 模型不可用的问题 |
| C4 | 专业转介包 | **后端 + Android 已完成**；容器实测黄磊：慢病/用药/指标/检查/症状/首检六段 + 3 个问医生的问题 + 免责声明 | `service/referral_pack.py`、`GET /api/v1/care/referral`、`ReferralActivity`（可一键分享）；单测 4/4；档案里对话挖掘出的病史已去重限长（6–10 条） |
| C5 | 代际互动 | **v1 已完成**：家人留言（发/看/已读）；容器实测留言创建→列表→已读→清理 | `FamilyMessage`、`/api/v1/care/messages`、`FamilyCareActivity`；单测 9/9（含 C6） |
| C6 | 节日/生日关怀 | **v1 已完成**：45 天内生日 + 元旦/劳动节/国庆/母亲节/父亲节，带一句可执行建议；容器实测元旦 26 天后 | `service/celebrations.py`、`GET /api/v1/care/celebrations`、`FamilyCareActivity` 节日区 |
| X1 | 跨端功能矩阵 | **已完成（文档）**：4 端 × 功能「有/无/替代」矩阵，缺口写清替代路径 | `docs/CROSS_PORT_MATRIX_2026-12-06.md` |
| X2 | 数据口径统一 | **已完成（文档 + 门禁）**：时间/日期/睡眠/设备/定位/首检口径成表，门禁校验关键助手 | `docs/DATA_CALIBER_2026-12-06.md`；gate 新增 now_local/utc_day_bounds/sleep_insight 检查 |
| X3 | 无障碍审计 | **已完成（v1）**：全项目 8sp → 9sp（14 个文件），扫描仅剩 1 处隐藏占位；按钮高度 42/46dp 已达标 | `_scratch/a11y_scan.py`、`docs/ACCESSIBILITY_AUDIT_2026-12-06.md`、gate 内置 COUNT<=1 |
| X4 | i18n 覆盖 | **本轮新页面 156/156 已全部覆盖**（累计 20+46+31+11+23+8+9+9 条 × 9 语）；全量覆盖 173→**293**/1478；剩余 1185 条为历史文案。最后 9 条为人工补译（km/lo/my 待母语审校） | `ui_consent_i18n.json`、`scripts/i18n_coverage.py`、`_scratch/i18n_manual_last9.py`、gate `x4-i18n` |
| X5 | 隐私/授权撤回 | **后端 + Android 已完成**；容器实测：撤定位 → enabled=False，恢复 → enabled=True（已复原） | `privacy_controller.py`、`GET /api/v1/privacy/status`、`POST /withdraw`、`/grant`、`PrivacyActivity`；单测/门禁覆盖 |
| X6 | 弱网/离线 | **已完成（v1，核实型）**：首页/LocalDataDb + LastKnownStore、档案页 LastKnownStore 均能离线读缓存并显示“缓存于”；语音离线包 OfflineStore/OfflineTtsPack 存在 | `docs/OFFLINE_BEHAVIOR_2026-12-06.md`；gate 新增 4 条检查。未做：离线角标、写入排队、图片缓存（已记录） |
| S10 | 家庭相册/记忆库 | **不做**（用户 2026-12-06 明确排除） | — |

## W1/W2 实现说明（2026-12-06 09:10）

- 新增 `backend/app/src/service/life_care_service.py`
  - `weather_hint()`：雨/雪/高温/低温 → 一句生活提醒（**后端不启用**，因为档案城市可能不是当前城市）；
  - `memory_hint()`：从昨天 `CareRecord` 挑一条，按类型（活动/饮食/症状/备注）生成“昨天您…，今天…？”；过滤助手回音与过长文本；
  - `compose_life_lines()`：最多 2 条 ≤26 字短句，无内容时用时段轮换的生活提醒兜底；
  - `build_life_lines()`：给首页/语音用，失败返回空。
- `/api/v1/daily-care/morning` 新增 `life_lines`（数组）与 `life_text`（` · ` 连接），中文语音问候把第一条前置播报。
- Android `HomeFragment.renderMorningSubtitle()`：`life_text` 非空时优先显示（40 字内），否则保持原来的睡眠/建议逻辑。
- 单测：`_scratch/backend_fix/test_life_care.py` 12/12。
- 生产实测：`build_life_lines(黄磊)` → `昨天您…30 分钟，今天也动一动`（已过滤语音回音）。

**阻塞**：真机 `R5CY92FPJMR` 在 09:15 左右 USB 掉线（Windows PnP 显示 `SAMSUNG ... Unknown`），APK 未安装，首页展示待复验。

## 新增功能：今日首检（2026-12-06 09:20–09:40）

用户要求：早上唤醒小安说“我要做首检”→ 引导拍正面照 → 提示伸舌拍舌照 → 分析（昨晚穿戴 + 面象 + 舌象 + 档案）→ 今日注意；按日期保存照片与结论；进每日健康记录（只来自首检，不重复）；顺带修舌象照片不显示的 bug。

**已完成**

- 后端：
  - `model/first_check_models.py`（每人每天一条）、`service/first_check_service.py`（面象 + 复用舌象管线 + 睡眠/血压 + 档案 → 结论与饮食/运动/康养注意）；
  - `service/face_analysis_service.py`：视觉模型（`VISION_MODEL=qwen3-vl-plus` + `OPENAI_BASE_URL`）看面色/精神/眼周/口唇/浮肿/皮肤，只做康养观察；
  - `service/media_storage.py`：照片落盘 `/app/uploads/first_check|tongue/...`，白名单 + 防穿越；
  - `controller/first_check_controller.py` + `controller/media_controller.py`：`POST /api/v1/first-check/analyze`、`GET /today`、`GET /history`、`GET /records/{id}/image`、`GET /api/v1/media/{path}`；
  - 每日档案新增 `sections["first_check"]`，只读首检记录，不重复写事件；
  - ESP：`xiaozhi_mcp` 收到“首检”→ 写一条 `family_alerts(first_check)` 推给手机，并回复引导语。
- Android：
  - `FirstCheckActivity`：前置摄像头 3 秒倒计时自动拍正面照 → 提示伸舌再拍一张 → 上传 → 显示结论 + 两张照片 + 历史；
  - TTS 引导语；`MediaImageLoader` 带登录态加载照片；`我的`新增「今日首检」入口；语音指令“首检”直达。
- 舌象照片 BUG：后端落盘并让 history 返回 `/api/v1/media/...`；Android 历史列表显示缩略图、展开显示大图。

**已验证**

- 容器内用真实照片跑通：面象返回面色/精神/眼周等字段；舌象返回舌色/苔色/证型（脾虚湿困等）；拼装结论含睡眠、舌象、面象、今日注意与免责声明；`RISK=attention`；
- 表 `first_check_records` 已由 `create_all` 建好；ESP 触发实测生成 `first_check` 提醒并回复引导；
- 单测 `test_first_check.py` 11/11；门禁 `PASS (41 checks)`。

**待真机复验（阻塞）**

- 手机进入锁屏（需要数字密码），无法操作相机流程；解锁后需复验：倒计时拍照 → 分析 → 结论/照片 → 历史列表 → 舌象历史照片。

## W3 情绪承接（2026-12-06 09:20）

- 新增 `backend/app/src/service/emotion_support.py`：6 类情绪（孤独/焦虑/难过/生气/无力/疲惫）+ 明确数据词排除；
- `chat_preanswer_service.preanswer()` 在**数据/任务/天气之后、公共知识库之前**接入：情绪句优先共情一句，问“怎么办”时再补一个很小的动作；
- 安全闸门仍在最前（自伤/急症不会走到这里）；语音/文字/设备共用同一条链路；
- 单测 11/11；容器实测两条情绪句返回 `emotion_support`，血压查询不受影响。


## 模拟器实测（2026-12-06 12:20–12:40）

手机未连接，改用 `emulator-5554` + 新注入 access token（黄磊账号）做端到端验证：

- 今日首检完整流程跑通（自动拍正面→提示伸舌→自动拍舌照→分析→结果+历史），后端生成面象/舌象/结论；
- 首页 W1/W2 副标题显示 `昨天您开会30分钟，今天也动一动`；
- W6/C1/C4/C5/C6/X5/S8/S9/S2/S5 页面均正常（明细见 FINAL_AUDIT 第五节）；
- 修 S9 儿童模式开关行副标题不刷新的问题；
- 测试数据（首检记录/照片、check_in 提醒）已清理。


## LOC-006 定位异常（2026-12-06 13:05）

- 现象：黄磊 12:29 外出记录出现 10976438 米（约 10976 公里）。
- 根因：异常 GPS 坐标（模拟器/伪造位置 39.237255,-123.150031，美国加州）被上报，后端无合理性校验。
- 修复：后端 `plausible_point` 拦截（精度>3km / 离家>300km / 速度>200km/h）并返回 skipped；`list_location_records` 读取过滤 >300km；Android `ElderLocationService.implausible()` 跳过 mock 位置/精度差/超远/跳变。
- 验证：`test_location_plausibility` 7/7；测试账号容器实测加州坐标 → `{skipped:true, reason:too_far_from_home}`，正常点可写入；脏数据 2 条已删除，`>300km` 记录数 = 0。


## 新增：实时位置查询（2026-12-06 13:30）

用户需求：外出记录页加「当前位置查询」；家属可查所有开启外出定位成员的实时位置，急事时点实时查询拿到精确位置并可一键导航。

- 后端：`member_live_location_requests` 表 + `POST /members/{id}/live-request`（2 分钟有效）、`GET /members/{id}/live-request/{rid}`（轮询结果）、`GET /live-request/pending`（设备端拉取）、`GET /locations/family/members`（成员列表+最近位置）；设备上报带 `request_id` 时**绕过采样间隔**并自动标记 fulfilled；
- Android 家属端：外出记录页右上角「当前位置查询」→ `LiveLocationActivity`，列出开启定位的成员、最近位置、实时查询、结果与「导航到这个位置」（geo:）；
- Android 老人端：`RealtimeNotifyService` 每 ~15 秒检查一次 pending 请求，`LiveLocationReporter` 取一次 GPS（跳过 mock/低精度）上报；
- 验证：测试账号容器端到端（请求→pending→上报→fulfilled），模拟器 UI 列表/请求/等待状态正常；表已创建（`model_live_location_models` 已加顶层 import 保证启动建表）。


## 真机验证（2026-12-06 13:40–13:50，R5CY92FPJMR）

手机重新连接并解锁后完成：

- **外出记录（LOC-006）**：显示「最近 7 天共 10 条记录」，12:40 本地时间、距家约 125 米，不再有 1097 万米；
- **实时位置查询**：家属端点「实时查询」→ 同一手机端日志 `live request received 13:37:52` → `live location reported 13:37:55`（**3 秒**）→ 页面显示精度约 30 米、距家约 9 米、坐标 22.57322,113.39255、可导航；顺带修复结果时间显示（原先显示 UTC 05:37，现为本地 13:37）；
- **舌象照片（TONGUE-001）**：真机历史出现真实舌象缩略图；查明第二层根因是 nginx 图片扩展名正则劫持 `/api/v1/media/*.jpg` 返回 404，已加 `location ^~ /api/v1/media/` 修复（媒体 URL 经 nginx 200/49KB，未登录 401）。


## 真机实测：今日首检 + 质量门禁（2026-12-06 13:49–13:56）

- 真机（R5CY92FPJMR）完整跑通今日首检：自动拍正面（3 秒）→ 提示伸舌 → 自动拍舌照 → 分析 → 结果 + 两张照片 + 历史；
- 首轮发现质量问题：镜头对着天花板时有线材/墙面照片，舌象仍被分析出“舌质淡红/胖大/脾虚湿困”——属于**没有舌头也硬编证型**；
- 修复：新增视觉“是否拍到舌头/是否有人脸”判断（`analyze_tongue_presence` + face `visible` 字段），拍不到就输出“照片为天花板，看不到舌头/面部，建议重拍”，不再给证型；
- 真机复验：摘要变为「面象：照片为天花板，看不到面部，建议重拍」+「舌象：照片里没有识别到舌头，建议重拍」，无证型；测试记录/照片已清理；
- 门禁新增 2 条质量检查，当前 `PASS (102 checks)`；`test_first_check` 14/14。


## 真机反馈修复：首检节奏与照片方向（2026-12-06 14:10）

用户反馈：①点今日首检立刻拍、没有节奏，第二张没拍完就显示完成；②照片是横的/倒的。

- 流程重做：等相机预览真正就绪 → 语音“请站好，正对镜头，保持不动。五秒后拍正面照”+ 5 秒倒计时（3/2/1 报数）→ 拍正面 → 显示已拍照片 → 语音“请伸出舌头，注意光线，五秒后拍舌照”+ 5 秒倒计时 → 拍舌 → “我正在分析”；
- 面拍完后先重新起预览并等 1.2 秒再开始舌倒计时，避免“第二张没拍就完成”；
- TTS 初始化完成前先排队，不会吞掉引导语；
- 照片方向：读取 EXIF；无 EXIF 时用摄像头自然方向（前置常见 270°）旋转，修复“横着/倒着”（之前写死 90°，真机上下颠倒 180°）；
- 真机验证节奏：T+2s 显示“请站好…”并倒数 2；T+8s 显示“正面照已拍好…请伸出舌头”；随后进入“我正在分析”；
- 测试用首检记录与照片已清理（含面部，验证后立即删除）。


## 首检交互再修（2026-12-06 14:15，用户实测反馈）

- 进入页面先显示「开始首检」按钮，**不点不开相机**；
- 语音与抓拍对齐：每秒数字用 QUEUE_FLUSH 单独播报，倒计时结束后**等 TTS 真正停止（最多 2.5 秒）+350ms** 才按快门，解决“3、2、1 还没说完就拍”；
- 两张照片都要人工确认：面拍完 →「下一步 / 重拍」；舌拍完 →「提交 / 重拍」；重拍会重新走语音节拍；
- 历史记录每次进入页面都刷新（onResume）；
- 真机实测：开始按钮 ✓、面确认按钮 ✓、舌确认按钮 ✓、提交后分析 ✓；照片方向连续三次均正立（raw 4000x3000 → applied 270）。


## 26 轮回归（2026-12-06 14:25）

- 后端 18 个测试文件全绿；Android 构建通过；门禁 `PASS (103 checks)`；
- 历史文案 i18n：临时容器批量翻译两次超时（120 条/20 条一批仍久），判定为网关侧长时调用不稳定，暂停自动批量方案；本页新文案 156/156 已覆盖，剩余历史文案列入人工/离线翻译待办。
- 真机 S9/S3 页面验证：手机当时被用户切到天气应用，为避免干扰暂停自动化，列入后续；
- 首检新交互（开始按钮 + 语音对齐 + 下一步/提交）已安装待用户实测。


## 首检专业化：内置舌象库模型（2026-12-06 14:40）

- 用户要求：首检分析更专业、用上程序自带舌象库、参考开源舌象项目。
- 已实现：
  - 首检舌象分析保留 `model_predictions`（feature_logit 多标签概率）、`local_baseline_used`、分区/齿痕/裂纹；
  - 结论新增「舌象模型提示」：只列 ≥0.60 的标签（如“白苔 0.88、胖大 0.70、齿痕 0.69”），注明内置舌象样本库模型、仅作客观参考；
  - 新增「与上次首检（日期）相比」：舌色/苔色/苔质/舌形变化自动对比；
  - 新增「依据」行：TongueBench / TMC-Tongue / TongueProject 训练模型 + 面部观察 + 昨晚穿戴 + 个人档案；
- 容器实测：模型输出 白苔0.88/胖大0.70/齿痕0.69；摘要出现模型提示、趋势“苔质由薄转为厚”、依据行；
- 开源项目（tcm-multimodal-diagnosis / RTDS / WSVM / TongueDiagnosis 等）接入方式与契约写入 `docs/TONGUE_AI_INTEGRATION_2026-12-06.md`，通过 `TONGUE_CV_SERVICE_URL` 可插拔替换；**其权重未内置**（体积/许可/需复评），如实说明。


## 首检历史常驻显示（2026-12-06 14:45，按用户标注）

- 进入「今日首检」即可看到「历史首检」卡（不再藏在结果区），按日期列出；
- 点某一天 → 显示完整历史结果（摘要 + 舌尖照片 + 今日注意），顶部状态「历史首检 · 日期」，并提供「回到今日」按钮；
- 每次进入页面 onResume 重新拉取历史；
- 真机验证：造一条 2026-12-03 历史记录 → 进入页面即显示 → 点开显示完整摘要与两张照片 → 回到今日；测试数据已删除。


## DAILY-001：每日记录上报时间与外出定位（2026-12-06 14:50）

- 用户反馈：每日记录「今日上报」又没有真实上报时间（要求精确到分秒）；外出记录不应再出现在每日记录。
- 修复：
  - 「今日上报」增加（上报时间 YYYY-MM-DD HH:MM:SS），取 DailyReport 的 updated_at/created_at 转本地；
  - 「逐条记录」每条补秒级时间（record_time 或 created_at 本地转换），如 2026-12-06 07:20:54；
  - 每日汇总移除「外出定位」段与 Android 档案明细的 location 渲染，外出记录只在外出定位页查询；
- 验证：重建 2026-12-06 汇总 → 上报时间 14:28:16、逐条记录 07:20:54 / 12:28:16、无【外出定位】；时间线 API 同样返回；
- 回归：test_daily_report_timestamps 3/3、test_location_tracking 20/20；门禁 PASS (108 checks)；
- Android 已构建待手机重连安装（真机刚断开）。


## 首检专业化重写（FIRST-002，2026-12-06 15:05）

- 用户反馈“首检分析太简单、没有专业程度和康养思维”。
- 新增 `service/tcm_care_advice.py`：7 类证型知识表 + 推理链；首检报告改为四段式：
  一、今天的情况（睡眠/血压/心率/舌象/面象/与上次对比/模型提示）；
  二、康养思路（为什么这样看，含慢病与睡眠的相互作用）；
  三、今天的调养重点（饮食/茶饮/起居/运动/穴位，逐条带理由）；
  四、复测与边界（1 周复测、3 天加重面诊、急症 120 边界、依据声明）。
- 容器实测：脾虚湿困+湿热、模型提示白苔0.88/胖大0.70/齿痕0.69、高血压控盐、完整调养与边界；
- 回归：test_first_check 17/17，门禁 PASS (110 checks)。
- 开源接入：TongueDiagnosis 权重可从 GitHub Release 下载（yolov5.pt 165MB、4 个 ResNet 各 109MB、unet 118MB、SAM vit_b 375MB）；服务器 2vCPU/3GB，全量常驻不可行，已启动“YOLOv5 定位 + 按需 ResNet”离线评估（见 docs/TONGUE_AI_INTEGRATION_2026-12-06.md）。


## 首检历史照片容错（2026-12-06 15:20）

- 用户反馈：点历史首检记录，进入后照片打不开。
- 原因：历史详情在页面内已渲染，但我们清理测试记录/照片后，已打开详情里的图片 URL 变成 404，显示空白；
- 修复：照片区增加容错——无图时提示“没有保存照片（旧记录或照片已清理）”，2.5 秒仍加载失败提示“照片加载失败或已被清理”；
- 另加：点照片全屏查看（再点关闭）；
- 说明：此后不再删除用户真实首检记录；测试数据仅用独立测试账号。


## 首检学习舌象页分析方式（2026-12-06 15:30）

- 用户要求：今日首检参考舌象观察页的分析方式（结构化字段 + “舌象所见”叙述），并加上面象一起分析。
- 实现：
  - 首检“一、今天的情况”新增「舌象所见：…」与「面象所见：…」，保留舌色/舌形/苔色/苔质结构化事实；
  - 叙述去掉重复前缀、模型/置信度/熵值等技术括注与工程句，只留老人能读懂的现象；
  - 证型匹配改为证据驱动（舌质/舌形/苔色/苔质/提示），不再单字误配（例如仅有“腻”不再判湿热）；
- 舌象历史空缩略图：后端把旧记录 `image_url="local"` 返回 null，Android 也不再为 `local` 渲染空框；
- 真机已安装最新 APK（含照片容错+全屏查看）；手机期间重连，已验证安装成功。


## S3 SOS：入口补齐 + 真机页面验收（2026-12-06 15:50）

- 新增 `EmergencyActions`：统一「通知家人（SOS）/ 拨打 120」选择，不自动拨号；
- 首页紧急入口沿用；「我的」新增「紧急求助」行（在隐私与授权上方），真机可见可点；
- 真机验收：我的 → 紧急求助 → 通知家人（SOS）→ 进入 SOS 页，显示「EMERGENCY / 紧急求助 / 5 秒后可取消 / 倒计时 / 通知家人 / 取消（我没事）」；
- 测试时倒计时走到 0 触发了一条测试提醒，**已从 `family_alerts` 删除**（47 条恢复）；如家人手机收到提醒，属本次测试，可忽略；
- 结论：S3 页面与入口真机通过，提醒链路此前已由接口测试覆盖。


## 真机验收：S5 / C4 / C5 / C6 / S2（2026-12-06 15:58）

- **S5 本周小结**：真机显示「这周整体平稳」，7 天出门 2 天、22573 步、平均睡 7.1 小时、15 条日常，附 4 条要点与「下周一条建议」；
- **C4 就医转介单**：真机显示「就医转介单 · 黄磊 · 男 · 51 岁」，含基本情况、慢病与用药、最近指标（血压 123/88 mmHg · 12-06 07:46、心率 92）；
- **C5/C6 家人留言与节日**：真机显示留言空态 + 输入框，节日「即将到来（45 天内）」：元旦 · 26 天后 + 一句建议；
- **S2 报个平安**：真机显示「点一下，家人就会收到消息，不用打电话」+ 起床/出门/回来/自定义输入（未实际发送，避免打扰家人）。


## S8 方言：粤语/四川话归一化（2026-12-06 16:00）

- 新增 `dialect.translate_text()`：粤语（食咗药→吃了药、唔→不、冇→没有、瞓→睡、我哋→我们、今日→今天…）与四川话（今儿→今天、吃咯→吃了、啥子→什么、莫→不要…）常见说法归一化；
- `voice_elder.parse_intent` 先用归一化文本匹配意图（原文仍按原话存储，不篡改）；
- 修正用药正则 `吃.{0,2}药`，避免「吃了药」被当成饮食；补充「不舒服/难受」为症状词；
- 容器实测：我今日食咗药 → record_medication 0.85；我今儿吃咯药 → record_medication 0.85；我今日食咗饭 → record_diet 0.92；我唔舒服 → record_symptom 0.88；我今日瞓咗七个钟 → record_sleep_feeling 0.85；
- 回归：test_dialect_s8 5/5；方言厂商 ASR/TTS 音色仍未接（外部依赖，保持边界说明）。


## X4 i18n 历史文案推进（2026-12-06 16:15）

- 修复翻译管线：`deepseek-v4-flash` 为推理模型，需 `thinking=disabled` + 小批量（4 条/批）+ 兼容数组/对象两种返回；
- 完成 120 条历史文案 × 9 语言（en/th/vi/id/ms/fil/km/lo/my）翻译并合并进 `ui_consent_i18n.json`；
- 覆盖率：fully covered **293 → 317**（+24），总词条 6373；剩余缺失 1174（含新增页面字符串外的历史文案）；
- km/lo/my 为机器翻译，仍需母语复核（已在文档标注）；Android 构建通过、门禁 PASS (111 checks)。


## X4 i18n 第二批（2026-12-06 16:30）

- 再翻译 120 条历史文案 × 9 语言并合并；
- 覆盖率：fully covered **317 → 341**（累计 293 → 341），总词条 7453；剩余缺失 1150；
- 门禁升级：X4 检查从“英文≥460”改为“9 种语言各自 ≥650 条”，当前 826/语言通过；
- km/lo/my 仍为机器翻译，待母语复核；Android 已构建并安装到真机，`PASS (111 checks)`。


## X4 i18n 第三批（UI 优先，2026-12-06 16:26）

- 改进目标选择：不再按 Java 字面量盲目扫描，改为从 `coverage.json` 的 missing 列表按“出现次数降序”取真实 UI 文案（新增 `_scratch/i18n_ui_batch.py`）；
- 第三批 120 条 × 9 语言，合并 1006 条新词条；
- 覆盖率：fully covered **341 → 434**（+93），缺失 1150 → 1057；每语言词条 938；
- 门禁 PASS (111 checks)，APK 已构建并安装；
- km/lo/my 仍为机器翻译，需母语复核。


## X4 i18n 第四批（2026-12-06 16:40）

- 继续 UI 优先法 120 条 × 9 语言，合并 819 条新词条；
- 覆盖率：fully covered **434 → 521**（+87），缺失 1057 → 970；每语言词条 1029；
- 抽查高频词（解读与建议/停止/统计/发起咨询/稍后/解绑/完成/下一步）英越译文准确；
- 构建通过、门禁 PASS (111 checks)、APK 已安装；km/lo/my 仍需母语复核。


## X4 i18n 第五批（2026-12-06 16:45）

- 继续 UI 优先 120 条 × 9 语言，合并 720 条；
- 覆盖率：fully covered **521 → 546**（+25），缺失 945；每语言词条 1109；
- 说明：高频短词/片段（如「共 」「 · 共 」）翻译收益递减，下一批开始过滤纯标点/片段，优先完整短句；
- 构建通过、门禁 PASS (111 checks)、APK 已安装。


## X4 i18n 第六批（过滤碎片，2026-12-06 17:00）

- 过滤器升级：至少 2 个汉字、长度 ≥4、排除 % 与纯标点碎片；
- 第六批 120 条 × 9 语言（119 条完整），合并 468 条；
- 覆盖率：fully covered **546 → 598**（+52），缺失 893；每语言词条 1161；
- 构建通过、门禁 PASS (111 checks)、APK 已安装；累计 293 → 598（约 40%）。


## X4 i18n 第七批（2026-12-06 17:05）

- 120 条 × 9 语言，合并 468 条；覆盖率 **598 → 649**（+51），缺失 842，每语言 1213；
- 构建通过、门禁 PASS (111 checks)、APK 已安装；累计 293 → 649（约 44%）。


## X4 i18n 第八批（2026-12-06 17:20）

- 120 条 × 9 语言，合并 441 条；覆盖率 **649 → 695**（+46），缺失 796，每语言 1262；
- 构建通过、门禁 PASS (111 checks)、APK 已安装；累计 293 → 695（约 47%）。


## X4 i18n 第九批（2026-12-06 17:30）

- 120 条 × 9 语言，合并 414 条；覆盖率 **695 → 740**（+45），缺失 751，每语言 1308；
- 构建通过、门禁 PASS (111 checks)、APK 已安装；累计 293 → 740（约 50%）。


## X4 i18n 第十/十一批（双批，2026-12-06 17:10）

- 本轮连续两批：740 → 783（+43）→ **824（+41）**；缺失 708 → **667**；每语言 1396，总词条 12581；
- 累计 293 → 824（约 55%）；构建通过、门禁 PASS (111 checks)、APK 已安装；
- 备注：本地下载的 TongueDiagnosis 权重疑似不完整（yolov5.pt 62MB vs 173MB、tongue_color.pth 73MB vs 109MB），下次用带 Content-Length 校验的下载脚本重试。


## 跨端 Phase 1：Web 康养关怀扩展（2026-12-06 17:25）

- `/care` 新增：
  - 紧急求助（确认弹窗 → POST /sos，不自动拨打 120）；
  - 语音与方言（普通话/粤语/四川话，GET/PUT /care/dialect）；
  - 隐私与授权（GET /privacy/status，撤回/恢复定位，麦克风与相册提示）；
- i18n：新增 20 个 care key，10 语言补齐，`pnpm i18n:parity` PASS（10×892）；
- 构建通过，前端已部署（FRONTEND_DEPLOY_DONE），线上 `/care` 200，最新 chunk `CareHubPage-CJqt7lOa.js`；
- 与 Android 对齐的 Web 版：本周小结/报平安/留言/节日/SOS/方言/隐私；剩余 Web 项：照护者倦怠、转介单、今日首检、舌象个人记录。


## 跨端 Phase 1：Web 倦怠与转介单（2026-12-06 17:35）

- `/care` 新增：
  - 照护者倦怠自评（C1）：6 题 + 0–4 选项，GET/POST /care/burnout，显示最近一次得分/等级；
  - 就医转介单（C4）：GET /care/referral，按 sections 渲染慢病/用药/指标/检查，支持 `window.print()` 打印或存 PDF；
- i18n：新增 7 个 key，10 语言补齐，`pnpm i18n:parity` PASS（10×899）；
- 构建通过、前端已部署；Web 端与 Android 对齐项新增 C1/C4；剩余 Web：今日首检、舌象个人记录。


## 跨端 Phase 1：Web 今日首检（2026-12-06 17:35）

- 新增 `/first-check` 页面（`FirstCheckPage.tsx` + `api/modules/firstCheck.ts`）：
  - 开始首检 → getUserMedia 前置摄像头 → 5 秒倒计时拍正面 → 提示伸舌 → 5 秒倒计时拍舌 → 上传 `/first-check/analyze`；
  - 展示结果摘要 + 两张照片 + 历史首检（点击查看历史摘要）；
  - 与 Android 同一后端契约，图片压缩到 1024px/JPEG 0.85；
- i18n：17 个 firstCheck key，10 语言补齐，`pnpm i18n:parity` PASS（10×916）；
- 构建通过、已部署；线上 `/first-check` 200，chunk `FirstCheckPage-d8nbTXN0.js`；
- 边界：摄像头实拍需在用户浏览器/真机授权后验证，本机无法代测，标注“运行时未验证”。


## 跨端 Phase 1：Web 舌象个人记录（2026-12-06 17:45）

- 新增 `/tongue-care`（`TongueCarePage.tsx`）：
  - 拍照/选择照片 → `POST /tongue/analyze` → 本次观察（舌色/舌形/苔色/苔质、完整分析、证型提示、建议）；
  - 历史记录（`GET /tongue/history`）：UTC→本地时间、缩略图（image_url）、展开完整分析；
  - 保存失败时明确提示（`saved=false`）。
- i18n：18 个 key，10 语言补齐，`pnpm i18n:parity` PASS（10×934）；
- 发现并修复机器翻译混入中文的问题（th 等语言 value 含 CJK），已加清理逻辑并复跑 parity；
- 部署：`FRONTEND_DEPLOY_DONE`，线上 `/tongue-care` 200，chunk `TongueCarePage-BoK-GGHb.js`；
- **Web Phase 1 完成**（康养关怀 9 项 + 今日首检 + 舌象个人记录），下一步进入 HarmonyOS。


## 跨端 Phase 2：HarmonyOS 康养关怀页（2026-12-06 17:55）

- `services/Api.ets` 新增：`weeklyStory()`、`careCheckIn(type)`、`familyMessages(limit)`、`celebrations()`；
- `services/PageCatalog.ets` 在「问询与康养」新增「康养关怀」入口（route=care）；
- `pages/Index.ets`：
  - 新增 care 状态与 `loadCareHub()`（周小结 / 留言 / 节日，JSON 解析）；
  - 新增 `@Builder careHubView()`：本周小结、报平安（起床/出门/回来/平安）、家人留言、节日与生日；
  - 服务入口点击 `route === 'care'` 时自动加载；
- 构建验证：DevEco hvigor `assembleHap` **BUILD SUCCESSFUL（26s）**；
- 运行时未验证（无鸿蒙真机/HAP 未安装），标注待真机验收；文案暂用中文（与 PageCatalog 现有条目一致），10 语言资源待补。


## 跨端 Phase 2：HarmonyOS 康养关怀扩展（2026-12-06 18:05）

- `Api.ets` 增加：方言 GET/PUT、倦怠 GET/POST、转介单、隐私状态/撤回/恢复、SOS；
- `Index.ets` careHubView 增加：紧急求助（确认弹窗→POST /sos，不自动拨号）、语音与方言（3 选 1）、
  隐私与授权（定位撤回/恢复）、照护者倦怠（6 题×0–4 选项、提交后刷新）、就医转介单（分区文本）；
- DevEco hvigor `assembleHap` **BUILD SUCCESSFUL（27s）**；仅既有 `@Builder` 重复警告；
- 运行时仍未验证（无鸿蒙真机）；文案暂为中文，10 语言资源待补。


## 跨端 Phase 2：HarmonyOS 今日首检（2026-12-06 18:20）

- `Api.ets`：新增 `firstCheckAnalyze(faceBase64, tongueBase64)`、`firstCheckHistory()`；
- `Index.ets` care 页新增「今日首检」卡：
  - 「拍正面照」「拍舌照」调用系统相机（`cameraPicker`，前置）→ `fileIo` 读取 → Base64；
  - 「提交分析」→ `POST /first-check/analyze`，显示摘要；历史首检（日期+首行）随页面加载；
- DevEco hvigor `assembleHap` **BUILD SUCCESSFUL（26s）**；修复了重复 `cameraPicker` import 与 `fileIo.openSync` 返回 File 的用法；
- 运行时未验证（无鸿蒙真机）；相机权限需在真机首次授权时确认。


## 跨端 Phase 3：iOS 康养关怀（2026-12-06 18:30）

- 新增 `Core/CareAPI.swift`：周叙事/报平安/留言/节日/方言/倦怠/转介单/隐私/SOS/首检 接口封装；
- 新增 `Features/Care/CareHubView.swift`：SwiftUI 页面，含本周小结、报平安、紧急求助（确认弹窗，不自动拨号）、
  方言三选一、隐私撤回/恢复、倦怠 6 题选择与提交、转介单分区、留言与节日；
- `Features/Hub/ServiceHubView.swift` 新增「康养关怀」入口；
- **未编译、未运行**：Windows 无 Xcode；已按现有 SwiftUI 组件/ Tokens/ APIClient 风格静态实现，
  待 macOS CI 或真机验证；`project.yml` 以目录包含源码，重新生成工程即可纳入。


## 跨端 Phase 3：iOS 今日首检 + 四端门禁（2026-12-06 18:40）

- iOS 新增 `Features/Care/FirstCheckView.swift`：
  - PhotosPicker 选正面照/舌照（也可先用系统相机拍），压缩到 1024px/JPEG 0.85；
  - 提交 `/first-check/analyze`，显示摘要与历史首检；
  - `ServiceHubView` 新增「今日首检」入口；
- 新增 `_scratch/release_gate_cross_port.py`：检查四端入口/接口/i18n 是否存在，
  当前 **CROSS_PORT_GATE PASS（19 checks）**；
- iOS 仍未编译/未运行（Windows 无 Xcode），待 macOS CI 验证。


## 跨端 Phase 3：iOS 舌象历史对齐（2026-12-06 18:45）

- `TongueView` 历史记录新增：
  - 带 Bearer token 的受保护缩略图（`AuthedImage`，与 Android MediaImageLoader 对齐）；
  - 点击展开完整 `analysis` 与证型提示，再点收起；
- 四端门禁新增 iOS 舌象检查：`CROSS_PORT_GATE PASS（20 checks）`；
- iOS 仍未编译/未运行（Windows 无 Xcode），待 macOS CI 验证。


## 跨端 Phase 2：HarmonyOS 康养关怀多语言（2026-12-06 18:55）

- 新增 42 条 care_* 字符串资源，写入 base + en_US/th_TH/vi_VN/id_ID/ms_MY/fil_PH/km_KH/lo_LA/my_MM 共 10 份 string.json；
- `Index.ets` care 页标题/按钮/提示/空态改用 `$r('app.string.care_*')`，方言标签用资源 helper；
- 方言三个标签（普通话/粤语/四川话）已补译 9 语言；
- DevEco hvigor `assembleHap` **BUILD SUCCESSFUL（16s）**；运行时仍未验证；
- 四端门禁新增 Harmony 资源检查。


## 跨端 Phase 3：iOS 康养/首检 10 语言（2026-12-06 19:05）

- `L10n.swift` 新增 41 个 key × 10 语言：care.*（周小结/报平安/SOS/方言/隐私/倦怠/转介单/留言/节日）与 firstcheck.*；
- `CareHubView` / `FirstCheckView` 的标题、按钮、提示改用 `L10n.t(key, session.language)`；少量 toast 仍为中文（待补）；
- iOS 仍未编译/未运行（Windows 无 Xcode）；四端门禁新增 iOS i18n 检查。


## 四端收尾回归（2026-12-06 19:20）

- Android：`assembleDebug` **BUILD SUCCESSFUL**；
- Web：`pnpm build` **built in 5.55s**，线上 `/care`、`/first-check`、`/tongue-care` 200；
- HarmonyOS：`assembleHap` **BUILD SUCCESSFUL**（10 语言资源）；
- 后端：20 个测试文件全部通过；
- 门禁：`ISSUE_REGISTRY_GATE PASS (111)`、`CROSS_PORT_GATE PASS (22)`；
- 文档：`FINAL_AUDIT_2026-12-06.md` 增加四端验证级别表；`CROSS_PORT_MATRIX_2026-12-06.md` 增加晚间补齐矩阵。

**仍未完成/外部依赖**：S8 厂商方言引擎与音色、iOS 编译与真机（需 macOS）、鸿蒙真机运行、X4 剩余约 751 条历史文案、W4/S4/S6 家人端真机通知可见性。


## X4 i18n 第十二/十三批（2026-12-06 19:30）

- 连续两批 UI 优先：覆盖 824 → 865（+41）→ **905（+40）**；缺失 667 → **586**；
- 每语言词条 1477，总词条 13310；累计 293 → 905（约 61%）；
- Android 构建通过（仅本地，未发布）；门禁 `ISSUE_REGISTRY_GATE PASS (111)`、`CROSS_PORT_GATE PASS (22)`；
- 剩余缺口 586 条，按 +40/轮还需约 15 轮或按出现频次继续清理。


## X4 i18n 第十四/十五批（2026-12-06 19:40）

- 覆盖 905 → 943（+38）→ **978（+35）**；缺失 586 → **513**；
- 每语言词条 1555，总词条 14011；累计 293 → 978（约 66%）；
- Android 构建通过（仅本地，未发布）；双门禁 PASS；
- 剩余 513 条多为长句/片段，下一轮起改为「先人工校对高频 Top 30，再批量补长尾」。


## X4 片段与动态文案（2026-12-06 19:50）

- 对 Top 缺失里的动态片段（「共 」「 分」「更新于 」「 岁」等 25 条）补译 9 语言，合并时**保留原始前后空格**，避免英文拼接成 "Total12"；
- 覆盖 978 → **996**（约 67%），缺失 513 → **495**；
- 说明：这些是 Java 字符串拼接片段，翻译只能缓解；彻底解决需把「数字 + 片段」重构成资源格式串（`%1$s`），已列为后续重构项；
- Android 构建通过，双门禁 PASS；仅本地安装、未发布。


## X4 第十六批 + setText 收口（2026-12-06 20:05）

- 将 6 个高频页面的中文字面量 `setText("...")` 改为 `setText(UiTranslator.tr(页面.this, "..."))`：
  YuchengRing 43、EcgMeasure 14、FirstCheck 19、RealtimeVoice 10、LiveLocation 4、MetricDetail 2，共 92 处；
  Android 构建通过；
- 第十六批再补 120 条 × 9 语言，覆盖 996 → **1039（约 70%）**，缺失 495 → **452**；每语言词条 1624；
- 说明：扫描器仍把部分 `setText` 动态拼接标为 direct（135 条），这类需改成资源格式串，已记录为后续重构；
- 双门禁 PASS；Android 仅本地安装、未发布。


## X4 i18n 第十七批（2026-12-06 20:15）

- 120 条 × 9 语言，合并 387 条；覆盖 1039 → **1082（约 73%）**，缺失 452 → **409**；
- 每语言词条 1667，总词条 15019；累计 293 → 1082；
- Android 构建通过；双门禁 PASS；仅本地安装、未发布；
- 剩余 409 条以长句/动态拼接为主，对应重构项（资源格式串）留待后续。


## X4 i18n 第十八批 + 最终回归（2026-12-06 20:25）

- 第十八批 120 条 × 9 语言：覆盖 1082 → **1122（约 75%）**，缺失 409 → **369**；每语言词条 1710；
- 累计 293 → **1122**；
- Android `assembleDebug` 通过；后端 20 个测试文件全过；
- `ISSUE_REGISTRY_GATE PASS (111)`、`CROSS_PORT_GATE PASS (22)`；
- FINAL_AUDIT 与 CROSS_PORT_MATRIX 的 X4 数字更新为 1122/1491。

## 结项（2026-12-06 20:30）

- 全部优化项（除 S10）代码实现完成，四端入口/接口齐备；详见 [FINAL_AUDIT_2026-12-06.md](FINAL_AUDIT_2026-12-06.md) 第九节；
- 验证级别：Android 真机、Web 生产、后端容器已验证；Harmony 构建通过（无真机）、iOS 静态（无 Xcode）；
- 遗留：X4 长尾 369 条、S8 厂商方言引擎、iOS/Harmony 运行时验证、家人端通知可见性。


## 语音机器人：提醒开关 + ESP 问询闭环（2026-12-07）

- 提醒到点语音播报开关（语音机器人页，默认开；关闭只发通知），真机验证开关与 prefs；
- ESP 健康问题先进入问询对话框：问题 + “正在思考…”占位 → KB/个人档案 → 大模型 → 替换占位 → ESP TTS；
- 单测：容器验证 begin/finish/discard（测试账号已清理）；门禁 PASS (115)；Android 构建通过；
- 未验证：ESP 真机端到端；“小智官方 agent 模型兜底”未实现（MCP 无法调用官方模型）。


## 首页穿戴数据不刷新修复（2026-12-07）

- 现象：设备页 08:48 已更新（心率 80、睡眠 7.5h），首页仍显示 00:30 旧快照；详情页是最新。
- 根因：`HomeFragment.loadHomeMetrics` 的 5 分钟 LocalDataDb 快照门禁未判断 `force`，设备同步广播/回前台被旧快照挡住。
- 修复：门禁改为 `!force && dbSnapshot...`，force 时直接拉 `/wearables/summary?refresh=true` 并重绘；
- 真机验证（R5CY92FPJMR）：首页健康数据「更新于 08:48」，心率 80、睡眠 7h30m、SpO2 96、HRV 60、压力 14；
  截图 `_scratch/real_device/home_after_force_fix3.png` / `home_after_force_fix4.png`；
- 登记册新增 `HOME-REFRESH-001`；门禁新增 force 绕过检查；仅本地安装未发布。


## 血压口径统一（2026-12-07）

- 口径：`blood_pressure_latest`（档案最新）+ `BpCalibrationStore` 个人校准后的最终结果；
- 首页不再用本机旧快照覆盖后端档案血压；设备页/健康状态/档案中心/设备与数据/康养页统一走新增 `BpDisplay.calibrated`；
- 真机（R5CY92FPJMR）：首页与设备页均显示同一校准后数值（本机偏移 +35/+18），设备页「档案最新」已校准；
- 登记册 `BP-UNIFY-001`；门禁 126 项 PASS；仅本地安装未发布。


## 语音“简短/详细”选择（2026-12-07）

- 对话模式（知识库/大模型+个人档案）先播报：“你是想要我汇总简短回复你，还是详细回复你，请告诉我简短或者详细。”
- 用户答“简短”→前 2–3 句（约 120 字）；答“详细”→完整播报；未答就换问题旧选择作废，5 分钟超时。
- 网关/MCP 均已接入；数据查询/记录/提醒快路径不触发该提问。
- 容器验证 detect_choice/brief_answer 与模块导入；门禁 126 项 PASS；仅后端部署。


## 语音“简短”改为整段汇总 + 手机端支持（2026-12-07）

- “简短”不再截前 2–3 句，而是调用 LLM 对完整回答做汇总概要（约 100–120 字）后播报；
- Android/Harmony/iOS 使用的 `/voice/turn/text-stream` 也接入“简短/详细”选择：
  先返回 `choice_prompt`，用户答“简短/详细”后按选择生成；
- 网关/MCP/文字语音流三处共用 `dialog_choice.summarize_answer` 与 `CHOICE_PROMPT`；
- 容器验证 summary 长度 115 字、覆盖完整内容；生产 API 实测 text-stream 返回 `choice_prompt`；
- 门禁更新；仅后端部署（Android 无需重新安装）。


## “分析”强制对话框模式 + 术语统一（2026-12-07）

- 问题含“分析”（“不分析/不用分析/不需要分析/无需分析/别分析/不要分析”等否定除外）→ 一律走对话框模式
  （康养知识库 + 大模型 + 个人知识库），不再按数据/记录/本地知识库短答；
- ESP 网关、ESP MCP、手机端 `/voice/turn/text-stream` 均已接入；ESP/手机仍先问“简短/详细”；
- 实测：`帮我分析一下我的睡眠` → `choice_prompt`；`不用分析，我的血压多少` → `data_local` 数据回答；
- 术语统一：康养知识库（原公共知识库）、个人知识库（用户私有 RAG-Wiki）、大模型（API 服务商模型，
  ESP 语音优先小智大模型）；`AGENTS.md` 与 `VOICE_ROBOT_RULES_MASTER` 已更新；
- 门禁已加检查；仅后端部署。


## 分析/康养问题：知识库优先 + 个人档案结合 + 大师级口吻（2026-12-07）

- “分析”问题先查**康养知识库 + 个人知识库**，命中直接回答（不消耗大模型 API）；
  未命中才进入对话框链路并询问“简短/详细”；
- `preanswer` 新增个人知识库本地检索（`local_private_kb`），按用户私有知识库原文摘要回答；
- 对话框回答（ESP + 手机语音）注入 `MASTER_ANSWER_SUFFIX` 与今日真实上下文，
  要求结合个人健康档案、化验单/检查报告、体检、日常记录（饮食/睡眠/活动/症状/用药/穿戴），
  先结论、再依据、再建议、再复测边界，语气温和专业；
- 容器实测：分析睡眠+血压的回答 1010 字，引用 7.5h 睡眠、117/84 血压等个人数据；
- 门禁新增 answer_style/preanswer 私库检查；仅后端部署。


## 四端最新语音/对话规则统一（2026-12-07）

- Android/Harmony/iOS 语音与文字问询共用 `/voice/turn/text-stream`，已包含：
  分析强制对话框、康养知识库+个人知识库优先、简短/详细选择、个人档案结合、大师级口吻；
- Web `/chat/generate` 同步更新：分析问题强制对话框（忽略数据直答）、KB/私库先答、
  `MASTER_ANSWER_SUFFIX` + 今日真实上下文；
- ESP 网关/MCP 同步；
- 门禁新增 chat_controller 检查；仅后端部署，四端无需重新安装。


## Android 1.5.459 发布 + 语音数据/逻辑修复（2026-12-07）

- 发布 Android **1.5.459（versionCode 492）** 到线上：APK 200 / 91,336,088 字节 / SHA256 41553816…4856DAF9；
- 修复“昨晚睡得怎么样”被查成前晚 → 现在返回 **7小时30分钟**；
- 修复上午问午睡 → “现在才上午，还没到午睡时间”，不再说没记录；
- 修复早餐查询 → 今天无记录时回退最近一次真实早餐，并过滤“推荐/帮我记录”等非食物文本；
- 分析类回答注入实时个人数据（睡眠/心率/血压/化验/体检/日常记录），并在用户消息中明确“已读取”，避免模型再让用户补充；
- 语音门禁 11/11 PASS（emulator-5554，1.5.459）；问题登记册新增 SLEEP-002/NAP-001/MEAL-002；
- 仅 Android 发布，后端已部署。


## 三端最新版本发布（2026-12-07）

- Android 1.5.459（已发布，APK 200）；HarmonyOS 1.2.54（已发布，HAP 200）；Web 最新构建已部署且页面 200；
- 后端共享规则（分析强制对话框、KB/私库优先、简短/详细、个人档案+大师口吻）四端生效；
- iOS 无 Xcode，未编译；
- 未完全对齐：Android 本地提醒语音开关（其它端无同类本地 TTS）、iOS/Web 血压校准；
- 详见 CROSS_PORT_MATRIX。


## 修复：分析类选“详细”说没查到（2026-12-07）

- 根因：ESP MCP 的选择处理在 `selected` 赋值前使用它，pending 存在时 NameError 被吞，选择未生效；
- 修复：先检测“简短/详细”，再处理 pending；详细/简短都走 `_answer_dialog_choice` → 对话框链路；
- 实测（黄磊账号，容器）：分析昨晚睡眠 → choice_prompt →
  详细：含 7.5h、血氧 97%、心率 74、HRV 70、压力 22 的完整回答；
  简短：111 字汇总，含 7.5h；
- 后端已部署，四端语音共用；Android 无需重装；登记册新增 CHOICE-001。


## 分析类语音链路修复（2026-12-07，未发布）

- 用户要求先搞定再发布：线上清单已回滚到 1.5.459/492，1.5.460 暂不发布；
- Android 语音实际走 `/voice/companion/stream`，此前无分析/选择逻辑；已补齐：分析类→KB/私库优先→未命中问“简短/详细”→对话框生成；
- Android Qwen 实时链路会绕过规则，已关闭 Qwen 语音接管（QWEN_VOICE_PILOT=false），统一走后端对话框/KB；
- ESP Qwen `_rt_on_user_text` 拦截分析/选择，转网关 `answer()`；MCP 选择处理 `selected` NameError 修复；
- 选择状态改 Redis 共享（多 worker 不丢）；语音端点增加 Bearer token 兜底；
- 新增指标明细上下文：睡眠深/浅睡、近期记录、近7天统计 + 档案/舌象/检查注入；
- 验证：Android 注入“小安，睡眠情况如何，帮忙分析一下”→先问简短/详细；companion 选“详细”→434 字含 7h30、深睡55m、浅睡5h13m、午睡42m；
- ESP 真机待验收，通过后再发布 1.5.460。


## 版本锁定与发布：Android 1.5.460（2026-12-07 20:35）

- **版本锁定**：Android 1.5.460 / 493、HarmonyOS 1.2.54 / 1002054、Web 最新部署；
  本版本后不再改动，后续更新必须升版本号；
- 线上 APK：https://tend.ldityun.com/downloads/lingdong-kangyang-1.5.460.apk
  - 91,336,988 字节，SHA256 `11DBFB7ED535E33DA9D392BAB2135C0D253B8EDDF9D78878BE6D550C7642CAB5`
  - app-version.json：versionName 1.5.460 / versionCode 493，HEAD 200；
- 包含：ESP/手机分析类强制对话框、简短/详细选择、详细 300–380 字快速分析、
  睡眠/午睡/餐食逻辑修复、康养知识库+个人知识库优先、个人档案/指标明细注入、
  就医转介单清理、周小结 5xx 重试、首页/血压/提醒等此前修复；
- 发布说明：语音门禁在模拟器网络抖动下未稳定全过，经用户明确授权使用
  `--allow-voice-gate-failure` 发布；ESP 真机分析链路已由用户确认正常；
- Android 语音 Qwen 实时接管已关闭，统一走后台对话框/知识库链路。


## 就医转介单改为医生视角（2026-12-07）

- 用户反馈原转介单只罗列字段、对综合情况总结不到位；已按接诊思路重写：
  - 主诉与就诊目的（只取已记录症状/异常，不推断诊断）；
  - 现病史与近期变化（症状时间线；饮食/活动/聊天不进）；
  - 既往史与过敏史（病史拆条去重，未知项明确写“需面诊补充”）；
  - 目前用药（标注自述、剂量/依从性需核对）；
  - 近期家庭监测（血压/心率/血氧/睡眠/步数 + 非诊室标准说明）；
  - 近期检查/化验资料（去 unknown/OCR 抬头，异常项）；
  - 按数据定制的“请医生重点评估”问题（血压方案、血脂、胃肠镜、多药联用、复查）。
- 已验证黄磊账号接口输出：主诉“饭后腹胀；餐后便意；排便不尽”，现病史含 6 条症状，
  既往史含高血压/高脂/胃肠紊乱/溃疡出院史，问题含胃肠镜与幽门螺杆菌。


## 非 ESP 任务完成确认（2026-12-07 22:20）

- 历史健康档案：有缓存直接整页渲染，后台静默刷新，不再盖“刷新中”遮罩；已装模拟器验证。
- 返回键：`MainActivity` tab 持久化 + `onNewIntent` 仅在带 tab 时切换；实测「我的→历史健康档案→返回」回到「我的」。
- 沟通记录：新增「我的→沟通记录」页，按日期-时间列出会话、可分享；Android 1.5.461 本地构建/安装。
- 就医转介单：已按医生接诊思路重写并部署，实测黄磊账号输出主诉/现病史/既往史/用药/家庭监测/检查/重点评估。
- 语音饮食记录：清洗口述前缀并统一 `日期-时间：餐次：内容`；每日汇总同格式，已部署并重建当日汇总验证。
- 周小结 502：接口恢复 200，客户端 5xx 自动重试一次。
- 以上非 ESP 项完成；ESP 主动打断固件已编译，但 COM4 未连接，未烧录；关键模式真机与自动摘要待 ESP 连接后继续。


## 问询页历史会话抽屉（2026-12-07 23:40）

- Android：问询页左上新增“☰”，打开豆包式左侧抽屉；按“2026年12月”月份分组历史会话；
  顶部“＋ 新对话”清空当前会话并回到新会话；点历史项加载对应会话；保留原 UI。
- 已真机模拟器截图验证（_scratch/real_device/drawer2.png）。
- Web：PublicPortal 会话分组从“今天/昨天/7天/更早”改为按月份分组；原“新对话”入口保留；已构建并部署，首页 200。
- HarmonyOS：历史问询面板增加月份分组标题；原“新会话/历史”入口保留；DevEco 未运行，**未编译验证**。
- 后端沿用 `/api/v1/conversations/me`，无需新表；语音/人工会话均在同一列表。


## 同一问题复用会话（2026-12-08 09:10）

- 新增 `conversation_log_service.resolve_conversation_id`：同一会员同一问题标题 90 天内复用同一会话；
  超过 3 个月才新开同命题会话；语音/文字/伴侣流/chat 生成均接入。
- `/api/v1/conversations/me` 按标题去重，历史遗留重复行保留在 DB 但不再在抽屉重复显示；
  实测 34 条唯一标题、无重复。
- 已部署生产；同一问题再次提问会落到原会话，不新增“高血压是什么”重复条目。
- ESP：C 问答固定 AutoStop；B 关键模式触发加 8 秒冷却/清缓冲；A 主动模式唤醒后主动开场；固件已重刷。

## 收尾核对

- 全部项状态、证据与未做项见 [FINAL_AUDIT_2026-12-06.md](FINAL_AUDIT_2026-12-06.md)。
- 真机项（今日首检相机流程、舌象照片、各新页面）因手机未连接/锁屏仍未验证，已列入该文档第五节。

## 2026-12-12 四端一致性证据（Round 493-496）

| 端 | 改动 | 证据 |
|---|---|---|
| Android | 规则整改 + P0 修复 + 家庭角色/分析入口 + 设备解绑两段式与「解绑并清除」 | assembleDebug SUCCESS，APK 93,021,635 B，SHA256 77865DB8EC25D54542647AEE524B2EC37562E9B4278E41FB49941E0475F02020（仅本地构建，未安装未发布） |
| HarmonyOS | 同上 + RingSdk.factoryReset / Api.prepareUnbind+confirmUnbind / ring 页清除按钮 | assembleHap SUCCESS，HAP 14,216,528 B，SHA256 70CB7158451207D52D8248B5CDAE368A52A633E43EB21567383F36D561F5A9EB（未真机） |
| iOS | DeviceFactoryReset.swift + DevicesView 三按钮（仅解绑 / 解绑并清除） | Windows 无 Xcode，仅语法级校验（括号平衡、调用点齐全）；未编译未验证 |
| Web | recordsApi.prepareUnbind/confirmUnbind + DevicesPanel「解绑并清除」 | tsc --noEmit：改动文件 0 error（全仓 898 error 全在历史损坏的 test/a.ts，与本次无关） |

门禁：ISSUE_REGISTRY_GATE PASS (138) / CROSS_PORT_GATE PASS (22) / test_consultation_quality 21/21 / test_bp_calibration_global 24/24 / test_rules_audit_fixes 12/12 / test_family_roles_analysis 16/16。

> 边界：Android/Harmony 只到「构建通过」，**未安装真机、未发布、未烧录**；后端**未部署**；玉成 onDataResponse 成功码、Veepoo/iOS 清除结果均**无法从 SDK 确认**，代码里一律按 no_response 上报，不得写成已验证。

## 2026-12-12 第二轮四端与固件证据（Round 497）

| 端 | 本轮改动 | 证据 |
|---|---|---|
| Android | UI-008 播报开关不再拦问话 / DEV-005 ECG 不看 native / DATA-006 三餐带本地日期 / UI-009 AI 卡片 slot 门禁 / UI-010 文本清洗 | assembleDebug SUCCESS，APK 93,021,587 B，SHA256 97D4B02AA6C3D95692AAF0B97CA783EFC373C9B57126C93120771FF4B8C23D1F |
| HarmonyOS | 与上一轮相同（解绑并清除 + 角色分析入口）| assembleHap SUCCESS，HAP 14,216,528 B，SHA256 70CB7158451207D52D8248B5CDAE368A52A633E43EB21567383F36D561F5A9EB |
| iOS | 上一轮已改（DeviceFactoryReset + DevicesView 三按钮）| 未编译（Windows 无 Xcode），仅语法级校验 |
| Web | 上一轮已改（prepare/confirm + DevicesPanel）| tsc 改动文件 0 error |
| ESP 固件 | OTA 默认回官方 / care_mode 上行 / 19dBm 写 NVS | idf.py build Project build complete，build/xiaozhi.bin 8,567,040 B（**未烧录**）|

> 编译期发现并修正的真实缺陷（不是猜的）：
> 1. `Protocol::SendText` 是 protected，`Application` 直接调会被编译拒绝（`application.cc:1382/1390`）→ 新增 public `Protocol::SendCareMode`；
> 2. 初版 `GetProtocol()` 不存在、`care_mode.h` 未 include → 改用 `protocol_` 成员并补 include；
> 3. Android `DevicesActivity` 没有 `setLoading()` 方法 → 改用 toast；
> 4. PowerShell heredoc 会展开 ArkTS 的 `${e}` 与 `$r(...)`，导致两处字符串被截断 → 改用 Python 按行修复并给 JSON.parse 结果加显式类型。

## Round 2026-12-13-03:00 全面复核 + 三端在线更新（计划任务，仅一次）

> 触发：用户 2026-12-12 22:40 指定的计划任务；本轮同时执行「全面复核」与用户追加授权的「三端发布」。
> 详细审计：docs/full-audit-2026-12-13.md。

### 规则复核结论

- 复核 AGENTS.md 全量 + docs/RULES_AUDIT_2026-12-12.md 的 C1–C32 / §4.1 P0-1..P0-8 / §4.5 / §4.6。
- **前人文档 13 处失真**（代码其实已修）：播报开关越界、stopWakeByVoice、AI 栏目 10 分钟判据、AI 卡片重复触发、
  排除表缺 local_tongue、每日汇总 UTC 日界、MCP 默认账号兜底、症状兜底不可达、care_mode 未上行、19dBm 未生效、
  评分按条数抬分、archive 缺 tone、每日档案 location 段（属 DAILY-001 已移出）。
- docs/parity-per-page-2026-12-12.md 的 38 条「真实缺口」至少 9 条是字面比对误报（隐私导出/删除、解绑并清除、
  GAD-7/PHQ-9、权限页、首检页等两端都有）。

### 本轮修复（9 项，代码级）

| 项 | 端 | 文件 |
|---|---|---|
| BP-002 血压校准四端统一（服务端唯一事实来源） | Harmony/iOS/Web | services/BpCalibration.ets、services/Api.ets、pages/Index.ets、Features/Metric/BpCalibration.swift、MetricDetailView.swift、pi/modules/records.ts、pi/types/records.types.ts、DevicesPanel.tsx |
| WEAR-006a 鸿蒙电量：档位不再当百分比 | Harmony | services/RingSdk.ets（新增 atteryInfo()）、pages/Index.ets |
| WEAR-006b 鸿蒙上报带 battery | Harmony | services/RingSync.ets、services/Api.ets（RingBatteryUpload） |
| WEAR-006c 鸿蒙 ound_at：绑定前数据不报 | Harmony | services/RingSync.ets |
| ESP-028 内部占位不进 TTS | 后端 | service/xiaozhi_gateway.py、service/xiaozhi_mcp.py |
| ESP-035 唤醒近似词补齐并单一维护 | 后端 | service/xiaozhi_gateway.py（WAKE_ALIASES） |
| ESP-036 时间建议兜底补齐 5 条链路 | 后端 | controller/voice_controller.py、service/xiaozhi_mcp.py |
| ESP-037 官方 OTA 先走快重试再降级 | ESP | _scratch/MetalioClaw4/main/application.cc |
| PAGE-001 iOS 三处死页补入口 + 性别默认值对齐 | iOS | DevicesView.swift、HomeTabView.swift、ServiceHubView.swift、OnboardingView.swift |

### 新增回归

- zhongyi-agentic/backend/tests/test_gateway_tts_guard.py（10 项）：锁定「占位只删片段不丢正常句」与「唤醒词单一维护」。
- 问题登记册新增 11 条：WEAR-009/010、PAGE-002..008、I18N-002、TEXT-001（共 174 条）。

### 门禁

`	ext
ISSUE_REGISTRY_GATE PASS (138 checks)
CROSS_PORT_GATE PASS (22 checks)
i18n_coverage: 1623 条 / 覆盖 1518 / 缺 105 / layout 硬编码 0
test_gateway_tts_guard 10 OK；test_rules_audit_fixes 17 OK；test_esp_app_parity 51 passed；test_analysis_scope 29 passed
VOICE_GATE PASS (1.5.475, emulator-5554)；VOICE_ROUTING PASS 11/11
`

### 发布（用户追加授权，覆盖 USB 调试期禁发）

| 端 | 版本 | 结果 |
|---|---|---|
| Android | **1.5.475 / 508** | ✅ 线上（sha256=F2F4A927…4B6F，/downloads/lingdong-kangyang-1.5.475.apk） |
| HarmonyOS | **1.2.62 / 1002062** | ✅ 线上（harmonySha256=D2EB69E7…6BA8） |
| iOS | **1.0 (33)** | ⏳ CI ** BUILD SUCCEEDED **（run 取自 ci-logs）；TestFlight 上传由 ios-release 工作流（tag ios-v1.0.51/52）执行；App Store 正式版仍被旧 submission 01f9691 阻塞 |

### 未完成 / 风险

- ESP 固件**未烧录**（OTA 与垫句修复仅代码级），需下次烧录后抓 COM4 日志验收。
- iOS 仅 CI 编译证据，未真机验证；TestFlight 安装需真机。
- 本机无 Docker / 缺后端重依赖，110 个后端单测无法导入，未纳入结论。

### 部署补正（08:0x）

用户追问后核查发现：首次报告把「代码写入本地」当成「已上线」。实际 production 仍是旧代码。
已补做：backend 重建（3 文件 sha256 校验一致）+ **xiaozhi-mcp 独立容器重建**（ESP 链路唯一出口，不在 compose）
+ MCP 健康检查改为「接入点 ready 才算健康」（此前探 localhost:8000 恒 unhealthy）。
复核：backend/MCP 均 healthy，两个接入点 ready，线上冒烟 plans/kb_health/manifest 全 200。
详见 docs/full-audit-2026-12-13.md §9。

## 2026-12-14 凌晨计划任务（规则梳理 / 全端口对比 / KB+DB 优化）

> 备份基线：`_backup/full-20261214-0328/`（930.7 MB，git bundle×3 + 源码 tar.gz + 生产源码 + PG dump）。
> 详细报告：`docs/full-audit-2026-12-14.md`、`docs/kb-optimization-2026-12-14.md`。

| # | 项 | 状态 | 证据 |
|---|---|---|---|
| R1 | 血压二次偏移（P0 数值错） | **已修 + 已部署** | `voice_controller._query_health_data_raw` 只输出裸值，校准集中在外层出口；容器内 grep `_should_record_dialog`/`sleep_insight` 计数核对 |
| R2 | 睡眠相加再除 60（P0 数值错） | **已修 + 已部署 + 生产实测** | `devices/integration.py` 改走 `sleep_insight.summarize()`；生产实测 `night=7.2 nap=None` |
| R3 | `/companion/stream` 念出 `[[p=400]]` | **已修 + 已部署** | pause 剥离并入 `_spoken_text()`，删除死代码；正则实测通过 |
| R4 | 网关落库判定第 4 套口径 | **已修 + 已部署 + 生产实测** | 新增 `_should_record_dialog()`；生产实测 `local_data→True`、`local_kb_hint→False` |
| R5 | 检查去重跨日期失效（E3） | **已修 + 已部署** | `records_service` 取数不限日期；`checkup_dedupe._group_key` 去掉日期；15/15 测试 |
| R6 | KB 人群误判 2 处 | **已修 + 已部署 + 生产实测** | `kb_audience` 移除 serious/elder 重叠词 + `_is_chronic_only()`；生产实测压疮→elder、体检血脂→None；79/79 测试 |
| R7 | Android 电量两套话术 | **已修，仅本地编译**（未发布） | `YuchengRingActivity` 改调 `WearableBattery.describe()`；compileDebugJavaWithJavac OK |
| R8 | Android BP-002 补 GET | **已修，仅本地编译** | `BpCalibrationStore.syncFromServer()` + `MainActivity.onResume` 先 GET |
| R9 | Android ECG/更多指标按 band 过滤 | **已修，仅本地编译** | `HomeFragment` 去掉 `!band` 前置判定，改能力位优先 |
| R10 | Android toast 未清洗 / 死代码 | **已修，仅本地编译** | `NativeUi.toast` 过 `DisplayText.clean`；删除 `stopWakeByVoice()` |
| R11 | Harmony 建档 gender 中文 | **已修 + HAP 构建通过**（未发布） | `Index.ets` 显示中文/存 code；clean 重建 `CompileArkTS` 28s → BUILD SUCCESSFUL |
| R12 | iOS 电量时间戳 + 已连接不刷新 | **已修，未编译**（Windows 无 Xcode） | `VeepooWearableService` 写 `wearable_battery_at`；`WearableAutoSync.tick()` 拆两支 |
| R13 | 生产后端部署 | **完成** | 9 文件 → backend+worker，重建 xiaozhi-mcp；`DEPLOY_CONSISTENCY PASS：10 个文件 × 4 位置一致`；plans/kb 均 200 |
| R14 | 客户端发布 | **中止（门禁未过）** | `release_gate_voice.py`：TTS 200/5472B 通过，ASR `text_len=0`；根因腾讯 ASR 资源包耗尽（`VOICE-012`）。按规则不得发布 |
| R15 | 数据库索引 | **零改动（有依据）** | EXPLAIN 全部 ≤10ms；`medical_records` 中文 ILIKE 加 pg_trgm 反而 14.9ms > 全表 9.4ms（历史结论复核仍成立） |

### 门禁实测
```
ISSUE_REGISTRY_GATE PASS (138 checks)
CROSS_PORT_GATE PASS (22 checks)
i18n_coverage: 可见中文 1694 / 已覆盖 1504 / 缺 190 / layout 硬编码 0
test_consultation_quality 21/21 OK
test_esp_app_parity 51 passed
test_kb_audience 79 passed
test_checkup_quality_gate 15 OK
Android compileDebugJavaWithJavac BUILD SUCCESSFUL
Harmony assembleHap BUILD SUCCESSFUL（clean 后真实编译）
DEPLOY_CONSISTENCY PASS（10 文件 × 4 位置）
VOICE_GATE FAIL（ASR 资源包耗尽，需账号持有人续费）
```
