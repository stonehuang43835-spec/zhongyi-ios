# 用户康养陪伴分层（2026-12-09）

> 目标：同一套 App，对不同健康状况的用户给出**不同主线、不同语气、不同提及边界**的康养内容。
> 分层是“沟通与内容策略”，**不是临床诊断**；内部标签不向用户展示，急症红旗永远直说。

## 1. 三类主要人群（+ 待完善）

| 内部分层 | 面向谁 | 用户可见“陪伴方式” | 主线 |
|---|---|---|---|
| `long_term_condition` | 有长期/重大健康问题：糖尿病、乙肝、慢性肾病/透析、肿瘤、心衰、慢阻肺、卒中后、风湿免疫病、严重精神心理疾病等 | 温和陪伴 · 日常调护 | 对应病症的日常调护 + 情绪支持；不反复提病名/分期/预后 |
| `rebalance` | 没有明确重病，但总觉得身体不好、睡不好、累、压力大、各种小不适 | 舒缓调养 · 重建节奏 | 先接住感受，从睡眠/活动/饮食/压力记录入手，1–2 周再看变化 |
| `maintain` | 身体和心态都较好，档案平稳 | 稳态守护 · 及时提醒 | 简洁、严谨、及时提醒筛查/疫苗/风险因素，不制造焦虑 |
| `unknown` | 档案/近期记录不足，无法判断 | 日常康养 · 逐步了解 | 邀请补充信息，不假设健康或生病 |

用户可见只出现“陪伴方式”标签，不出现“绝症/重症/亚健康/病人”等内部词。

## 2. 自动定位规则

代码：`backend/app/src/service/care_segment_service.py::classify`

优先级（从高到低）：

1. **手动调整**：`member_profiles.basic_info.care_segment_override`（`auto` 或内部 segment）；
2. **明确长期疾病**：`past_history`/`notes` 命中疾病词（癌、白血病、糖尿病、乙肝、肝硬化、尿毒症/透析、心衰、慢阻肺、卒中、帕金森、红斑狼疮、精神分裂等）；
3. **高风险检查/事件**：`health_overview.risk_cap.level=high` 或“高风险”标签（置信度 0.6，不当作确诊）；
4. **近期不适**：今日上报症状/情绪，或档案备注中的乏力、失眠、疼痛、焦虑等 → `rebalance`；
5. **自评健康分 <70**（且不是“数据不足”）→ `rebalance`；
6. **数据不足** → `unknown`；
7. 其余平稳 → `maintain`。

注意：

- 单纯高血压、高血脂、脂肪肝、甲状腺结节**不直接**归入第一类，避免把大量普通慢病用户过度医疗化；
- “否认肿瘤/无肿瘤/negative for cancer”等否定语境不命中；
- 手动调整后立即失效当天已生成的首页准则，下一次打开按新方式生成。

## 3. 分层准则（代码化）

代码：`care_segment_service.build_guidance()`、`prompt_block()`、`public_view()`。

### 3.1 第一类：长期健康问题

- **语气**：温和、具体、留有余地；先回应感受，再给 1–2 件今天能做的小事；不喊口号、不制造紧迫感。
- **疾病提及**：`minimal`。不主动重复病名、分期、预后；必须提及时用“身体调理/日常照护/按医嘱”代替；禁止“绝症、晚期、恶化、治愈率、生存期、没救了”。
- **数字**：`on_request`。不主动报化验/影像数字；用户问到再解释，并说明不是诊断。
- **主线**：按具体病症给日常调护（糖尿病：主食定量/足部检查/低血糖识别；肿瘤：复查、体力分配、疼痛睡眠情绪；肾病：控盐、避免肾毒性药物、体重尿量；肝病：戒酒、复查、避免乱用药；心衰/慢阻肺/卒中/风湿等各有模块）。
- **红旗**：胸痛、呼吸困难、意识改变、大出血、低血糖意识模糊、酮症、咯血、新发面歪/肢体无力等，**直接说立即就医/120**，不能为了委婉而弱化。

### 3.2 第二类：亚健康/压力大

- **语气**：先共情、再解释；不说“你没事/想开点/别想太多/检查都正常/心理作用”；不轻易下结论。
- **主线**：睡眠、活动、饮食、压力记录；1–2 周后再看变化；不主动安排大量检查。
- **红旗**：胸痛、呼吸困难、晕厥、意识改变；持续两周以上情绪低落/失眠/不想活 → 尽快就医/心理援助热线。

### 3.3 第三类：稳态

- **语气**：简洁、严谨、及时；不制造焦虑。
- **主线**：该做的筛查/疫苗/风险因素提醒；不推荐不必要检查或补剂；个别指标波动不直接当疾病。
- **红旗**：同样保留急症边界。

### 3.4 待完善

- 先邀请补充档案/记录，不假设健康或生病；不急贴标签。

## 4. 代码接入点

| 链路 | 文件 | 变化 |
|---|---|---|
| 首页康养准则（规则 + AI） | `service/time_slot_guidance.py`、`controller/daily_guidance_controller.py` | `ctx["care_segment"]`；AI system prompt 追加策略段；规则首页标题/建议按分层改写；`rules_version=6` |
| 首页返回 | `/api/v1/daily-guidance/members/{id}` | 新增 `care_mode`/`care_mode_label`；`home_headline`/`home_advice` 按分层生成 |
| 晨起问候 | `controller/daily_care_controller.py` | 第一类不再写“慢病调护：档案记录糖尿病…”；改为“日常调护…”，并加温和开场 |
| 问询/Agent + 语音 | `service/chat_servcie.py`、`agent/tcm_service.py` | `user_profile.care_segment_context` 注入对话/语音 Agent 上下文 |
| 语音直连 `/companion/stream`、`/voice/companion/stream` | `controller/voice_controller.py` | `_care_segment_context_from_record(full)` 追加到 `profile_text`/system prompt |
| ESP/对话语音 | `service/dialog_voice_bridge.py` | 详细快速模式注入 `prompt_block_from_record(full)`；短模式走 ChatService 画像 |
| 综合评估 | `service/consultation_assessment.py` | `facts["care_segment"]`；`build_assessment_context` 注入策略段；中英文确定性评估增加温和开场/收尾 |
| 健康概览 AI 解读 | `service/records_service.get_health_overview_ai` | 档案 + 检查 + 事件判层；system prompt 注入策略段；响应带 `care_mode/care_mode_label`；快照版本含 care mode |
| 每日健康档案 | `service/daily_report_service.build_daily_archive` | 当日汇总末尾追加“【今日陪伴】”温和提示，写入 `sections.care`；历史日期重建不回填当前分层 |
| 首检/舌象建议 | `service/tcm_care_advice.py` | 返回 `care_mode/care_mode_label/care_note`，并把陪伴提示插入 `cautions.care` |
| 档案 API | `controller/records_controller.py` | `GET/PUT /api/v1/records/members/{member_id}/care-mode` |
| 缓存失效 | `controller/daily_guidance_controller.py` | `invalidate_member_guidance()`，手动调整后删除当天已生成准则 |

### API

`GET /api/v1/records/members/{member_id}/care-mode`

```json
{
  "care_mode": "gentle_condition_care",
  "care_mode_label": "温和陪伴 · 日常调护",
  "options": [
    {"mode": "auto", "label": "自动匹配"},
    {"mode": "gentle_condition_care", "label": "温和陪伴 · 日常调护"},
    {"mode": "rebalance_care", "label": "舒缓调养 · 重建节奏"},
    {"mode": "steady_maintenance", "label": "稳态守护 · 及时提醒"},
    {"mode": "daily_wellness", "label": "日常康养 · 逐步了解"}
  ],
  "confidence": 0.9,
  "source": "档案有明确长期健康问题",
  "override": false,
  "focus": ["按医嘱把日常调护做好", "把今天能做的事缩小到 1–2 件"],
  "daily_actions": ["今天只安排 1–2 件重要的事，中间留出休息"],
  "avoid": ["不自行停药、换药或加量，先咨询医生或药师"],
  "red_flags": ["胸痛、呼吸困难、意识改变、大出血等，立即就医/呼叫 120"],
  "disclaimer": "以上是日常康养参考，不构成诊断或处方；用药、检查与诊断请以医生意见为准。",
  "member_id": "...",
  "mode": "auto"
}
```

`GET/PUT` 均可带 `?lang=`（默认 zh-CN）；`care_mode_label` 与 `options[].label` 由后端按 10 语言返回，客户端不需要再硬编码模式文案。

不返回内部 `segment`、病名清单或提示词。

`PUT /api/v1/records/members/{member_id}/care-mode`

```json
{"mode": "auto"}
{"mode": "gentle_condition_care"}
{"mode": "rebalance_care"}
{"mode": "steady_maintenance"}
{"mode": "daily_wellness"}
```

写入 `member_profiles.basic_info.care_segment_override`（`auto` 或内部 segment），并清掉当天已生成准则；可逆、无表结构变更。

## 5. 安全与合规边界

1. **红旗不弱化**：任何分层都必须保留急症直说；委婉只用于日常叙述，不用于急症。
2. **不贴诊断标签**：内部 segment 不进 API/UI；用户可见只有“陪伴方式”。
3. **不预测预后**：第一类禁止生存期/治愈率/恶化等词；不主动追问病名。
4. **不替代医生**：不诊断、不处方、不替用户停药；用药/检查以医生意见为准。
5. **隐私**：分层只读取档案/检查/今日上报；不新增外部数据采集；`public_view` 不返回病名清单。
6. **可逆**：手动调整写 `basic_info`，可恢复 `auto`；首页准则缓存可失效重生成。

## 6. 测试

`backend/tests/test_care_segments.py`（31 项，容器内 `python -m unittest tests.test_care_segments -v`）：

- 分类：糖尿病/乳腺癌/肾病/乙肝 → 第一类；仅鼻炎+失眠 → 第二类；平稳档案 → 第三类；无数据/数据不足 → 待完善；手动调整优先；否定语境不命中；
- 文案：第一类 prompt 含“不要主动重复病名”，四类均保留 120 红旗；第二类不出现“你没事”；第三类含筛查提醒；
- 隐私：`public_view` 不返回 `segment/conditions/prompt`；10 语言标签与 5 个选项由后端返回，`options` 的 mode 是公开值（auto/gentle_condition_care/...）。
- 标题：第一类首页标题不含“糖尿病/癌”；
- 集成：`time_slot_guidance` 规则/AI prompt 生效；`chat_servcie` 对话/语音上下文注入；`tcm_service._prepare_profile` 追加 `care_segment_context`；`consultation_assessment` 评估上下文注入；`records_controller` 路由注册；语音直连 helper 与 ChatService 使用同一 `classify_record`。
- 语音一致性：同一测试成员，`voice_controller._care_segment_context_from_record(full)` 与 `ChatService._build_user_profile(full)` 返回的 `care_segment_context` **完全一致**（同为 533 字符，均含“不要主动重复病名/120 红旗”）。
- 每日档案：真实测试成员 `build_daily_archive` 返回 `sections.care=[“今天不赶进度，按自己的节奏把日常调护做好；累了就休息，不用硬撑。”]`，文本末尾含“【今日陪伴】…”。
- 首检：`tcm_care_advice.build_advice` 对糖尿病档案返回 `care_mode=gentle_condition_care`，`cautions.care[0]` 为同一陪伴提示。

另做了真实测试成员（演示账号 王小明）的只读 GET + PUT/恢复验证：`auto → steady_maintenance → auto` 正常，未影响默认体验。部署后再次用真实测试成员验证：首页准则返回 `care_mode=gentle_condition_care`、标题“今天按自己的节奏，把日常调护做好”、首条建议“复查与节奏”，AI prompt 含“康养陪伴策略/不要主动重复病名”。

## 7. 部署与验证（2026-12-09 06:31–08:15）
- 分批部署 **13 个文件**，重建 backend，并重建 worker/beat（每日档案任务在 worker）：
  `service/care_segment_service.py`、`service/time_slot_guidance.py`、`controller/daily_guidance_controller.py`、`service/chat_servcie.py`、`agent/tcm_service.py`、`service/consultation_assessment.py`、`controller/daily_care_controller.py`、`controller/records_controller.py`、`controller/voice_controller.py`、`service/dialog_voice_bridge.py`、`service/records_service.py`、`service/daily_report_service.py`、`service/tcm_care_advice.py`；
- 备份：`/opt/zhongyi-agentic/backend/_backup_20261209-063108`（首轮 8 文件）、`_backup_20261209-063707`（高优先级复查修正）、`_backup_20261209-064213`（`rules_version=6`）、`_backup_20261209-064702`（措辞修正）、`_backup_20261209-070957`（语音 3 文件）、`_backup_20261209-071604`（高风险事件识别）、`_backup_20261209-072844`（健康概览 AI + 多病合并）、`_backup_20261209-073815`（每日档案陪伴提示）、`_backup_20261209-074523`（英文分层文案）、`_backup_20261209-074949`（首检陪伴提示）、`_backup_20261209-075942`（care-mode 10 语言标签/选项）；
- 重建后 `plans` 200、`knowledge/health` 200，backend `running healthy`；部署脚本冒烟时 backend 尚在 `health: starting`，首次 `plans:502` 属启动窗口，约 30 秒后恢复；
- **07:33 一次 compose recreate 报 stale container**（`ed29404ad961_zhongyi-backend` 不存在），backend 短暂 502；手动清理后 `docker compose up -d --force-recreate backend` 恢复，约 2 分钟。后续部署前先检查 `docker ps -a | grep zhongyi-backend` 是否有 hash 前缀的 Created 容器。
- 容器内文件哈希与本地一致（care_segment_service `c96e7f…`、records_controller `d01fac…`、time_slot_guidance `865acd…`、daily_care_controller `d5fddc…`、tcm_care_advice `2c811b…`、records_service `92123e…`、daily_report_service `520daf…`、chat_servcie `6807a2…`、voice_controller `255685…`、dialog_voice_bridge `2b30b0…`、daily_guidance_controller `830e3d…`）；worker/beat 已用同一镜像重建并 healthy；
- 未改数据库表结构；`care_segment_override` 写在既有 `member_profiles.basic_info` JSON；
- 真实测试成员验证（只读）：`care_mode=gentle_condition_care`、`rules_version=6`、`home_headline=上午养护（08–10）｜今天按自己的节奏，把日常调护做好`、`home_advice[0]=复查与节奏`、`prompt_has_strategy=true`、`prompt_has_no_repeat_rule=true`；
- 晨起问候验证：第一条为“今天不赶进度，照顾好自己就好…”；综合评估验证：`care_mode=gentle_condition_care` 且含“我先不急着谈病名…”；
- **健康概览 AI 验证**：`get_health_overview_ai(refresh=True)` 返回 `available=true`、`fallback=null`、`care_mode=gentle_condition_care`、`care_mode_label=温和陪伴 · 日常调护`，正文按档案/检查数据生成；
- **每日档案验证**：真实测试成员 `build_daily_archive` 返回 `sections.care=[“今天不赶进度，按自己的节奏把日常调护做好；累了就休息，不用硬撑。”]`，文本末尾含“【今日陪伴】…”；worker/beat 已重建，23:50 任务会使用新逻辑；
- **首检验证**：`tcm_care_advice.build_advice` 对糖尿病档案返回 `care_mode=gentle_condition_care`，`cautions.care[0]` 为同一陪伴提示；
- **API 多语言验证**：`_care_mode_state(..., lang)` 对 zh-CN/en/th-TH 分别返回“温和陪伴 · 日常调护 / Gentle companionship · Daily care / ดูแลอย่างอบอุ่น · ดูแลประจำวัน”，`options` 为 5 个公开 mode（auto/gentle_condition_care/rebalance_care/steady_maintenance/daily_wellness）；
- **语音/文字同口径验证**：同一测试成员，`voice_controller._care_segment_context_from_record(full)` 与 `ChatService._build_user_profile(full)` 得到的 `care_segment_context` 完全一致（533 字符，均含“康养陪伴策略/不要主动重复病名/120 红旗”），说明语音直连与 Agent 对话使用同一分层规则；
- 未发布 APK/HAP，未改 `app-version.json`；客户端无需改动即可看到分层后的首页文案（新增字段可忽略）。

## 8. 风险与后续

- **分类仍是启发式**：疾病词、风险标签、症状数量都可能误判；第一类置信度 0.9/0.6 分级，手动可改。后续可接医生确认/用户自选。
- **多病共存**：已合并最高优先级的**前两个**病症模块（去重、限 5 条），后续可做冲突消解与更多模块；不再只取单一病症。
- **健康概览 AI**：已接入分层策略，响应新增 `care_mode/care_mode_label`；旧快照因 `data_version` 含 care mode 会自动重建。
- **语音覆盖方式**：语音不再缺少策略——`/companion/stream` 直连与 ESP 详细模式注入 `prompt_block_from_record`，Agent `/voice/turn*` 通过 `ChatService._build_user_profile` + `tcm_service._prepare_profile` 注入，ESP 短答走同一对话框链路；但 `voice_prompt_v3` 模板本身未新增独立槽位，靠档案上下文段注入，后续可再加显式槽位便于审计。
- **非中文规则兜底**：英文首页/晨起已补 `headline_hint_en/home_line_en` 与英文陪伴句；th/vi/id/ms/fil/km/lo/my 的规则兜底仍用原通用骨架，AI/语音路径已按目标语言注入策略，后续补齐多语言模板。
- **客户端进度**：Web `CareModeCard` 已实现并通过 `npm run build` + `i18n:parity`；Android `HealthStatusActivity` 已加同一卡片，`assembleDebug` 成功；root 启动模拟器健康状态页后卡片与 5 个选项可见，点击“温和陪伴”后后端变为 `override/gentle_condition_care`，再点“自动匹配”恢复 `auto/rebalance_care`，**Android 查看/切换已验证**；HarmonyOS 真机 `77UYD26319040679` 安装 debug 签名 HAP 后同样完成查看/切换验证；release 签名 HAP 安装被拒（证书不受信任），发布需正式签名/许可。
- **程序分层不是临床分层**：不得用于诊断、保险、用药决策；仅用于内容与语气。

## 9. 回滚

- 代码回滚：按部署脚本备份目录恢复 13 个文件，重建 backend；
- 数据回滚：`PUT care-mode {"mode":"auto"}` 或删除 `member_profiles.basic_info.care_segment_override`；
- 首页准则：`invalidate_member_guidance()` 或等下一 2 小时时段自动重生成。

## 10. 客户端进度（2026-12-09）

- **Web**：`src/views/Records/components/CareModeCard.tsx` 已接入 `MemberDossier` 概览；调用 `GET/PUT /api/v1/records/members/{id}/care-mode?lang=`，展示当前 `care_mode_label`、5 个选项（标签由后端返回）、首条 `focus`；保存复用 `care.saved/care.saveFailed`，未新增 i18n 键；`npm run build` 通过。
- **Android**：`HealthStatusActivity` 新增“康养陪伴方式”卡，`loadCareMode()`/`renderCareMode()`/`updateCareMode()` 调用同一 API；标签来自后端，未硬编码模式文案；补充 `"康养陪伴方式/已保存/保存失败"` 的 9 语言运行时词条；`assembleDebug` 成功，模拟器 root 启动健康状态页后卡片与 5 个选项可见；点击“温和陪伴”后后端变为 `override/gentle_condition_care`，再点“自动匹配”恢复 `auto/rebalance_care`，**已验证**。
- **HarmonyOS**：`services/Api.ets` 新增 `CareModeState` 与 `careMode/updateCareMode`；`pages/Index.ets` 新增 `careMode` 状态、`loadCareMode/saveCareMode`、`careModeCard()` 和档案页 `onAppear` 加载；标签来自后端。真机 `77UYD26319040679` 安装 debug 签名 HAP 成功，卡片显示当前方式与 5 个选项；UI 点击“温和陪伴”后后端 `mode=override/care=gentle_condition_care`，再点“自动匹配”后恢复 `mode=auto/care=rebalance_care`。**真机查看/切换已验证**。release 签名 HAP 安装被拒（`code:9568322`），发布需正式签名/许可。
- **Web 多语言回归**：`npm run i18n:parity` PASS（10 语言 × 923 个静态 key 全部存在，非中文无 CJK 泄漏）；care-mode 选项标签由后端返回，未新增静态键。
- **本地构建包**：`_scratch/care_segments/release/`（Android APK + Harmony HAP + SHA256SUMS/README），仅本地，未发布。
- **发布策略**：三端代码与构建已完成；按 USB 真机调试规则，APK/HAP 仅本地构建/安装，不运行 `publish_next.py`、不上传、不改 `app-version.json`；Web 也暂不单独上线。
- **语音/ESP 真机**：ESP32-P4（COM4）本轮在线，串口日志显示电量 84%、芯片 49.5°C、CPU 13%；用 Windows TTS 播放“小安，我今天身体怎么样？”后串口无唤醒/ASR/WS 反应（PC 扬声器未能可靠触发），真人语音验收仍待人工，不得写成已验证。
- **阻塞（2026-12-09 08:30）**：三端代码/构建已完成，但（1）HarmonyOS 运行时需可用镜像或鸿蒙真机，当前 `hdc` 为空且镜像下载不完整；（2）语音/ESP 一致性需真人对着 COM4 设备说话；（3）三端发布需用户明确确认，受 USB 调试规则限制。以上条件连续多轮未具备，目标标记 blocked，不把未验证写成已验证。
