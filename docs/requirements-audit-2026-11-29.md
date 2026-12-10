# 今日要求核查表（2026-11-29）

本表只记录本轮能拿出证据的项；未验证明确标出，不把“接口通”写成“真机语音通过”。

## A. Android 真机
| 要求 | 状态 | 证据 |
|---|---|---|
| 首页本地数据表优先、打开不空白 | 已落地并真机验证 | Samsung 1.5.240 真机首页显示“显示最近记录 · 17:58”、心率 65、血压 143/98、血氧 96、电量 74%；`lingdong_local.db` 中 health_snapshots 1 / health_metrics 10 / daily_guidance 1 / ai_data 1 |
| 健康数据 10 分钟刷新并写表 | 已落地 | `HomeFragment.loadHomeMetrics` 按 SQLite fetched_at 节流；成功 `LocalDataDb.saveHealthSnapshot` 写快照+10 项指标；失败保留旧记录 |
| 准则 2 小时一次、打开不重复生成 | 已落地并由生产 API 验证 | PG `daily_guidance_records`；同账号同时段第二次 `cache_hit=true`、0.24-0.39s；旧版本记录按 `rules_version=2` 迁移一次 |
| 准则与本人身体情况吻合 | 已落地规则 v2，真实用户生产验证 | 真实账号生产响应：高风险复查、血压 114/82、血脂管理、具体用药；不再先给通用“午后养护” |
| 首页不自动回顶/不频繁刷新 | 之前真机验证，1.5.242 未改动滚动逻辑 | 上滑后等待 12 秒仍停留在原滚动位置；首页 hint 已全语言改为 10 分钟最多一次 |
| 自定义唤醒词默认“你好小安/本轮结束” | 已落地，UI 真机可见 | 真机定义唤醒词页显示默认值 |
| 只有唤醒进入会话、结束语后安静 | 已修，真机唤醒验证部分 | 华为真机实际捕获“你好小。”并进入 session；结束语后不再播报含“小安”的确认语，4 秒静默；因无真人持续说话，完整多轮仍需用户语音复测 |
| 用户插话立即停播且不误截断 TTS | 已修，未完成真人复测 | AEC 状态日志、门限 2600、6×50ms、播放启动静默 1.2s；1.5.242 发布 |
| 思考提示康养/AI 大师匹配 | 代码已有，未做本轮真人语音验证 | `startThinkingPrompts(isHealthTopic)`；不虚报 |
| 语音记录/提醒/历史 | 后端接口已验证，App 页面此前真机有历史 | 生产 voice/command 记录/查询；本轮未完成全部真机操作 |

## B. HarmonyOS
| 要求 | 状态 | 证据 |
|---|---|---|
| 真机安装 HAP/65 View | 阻塞 | 当前华为 CET-AL00 为 Android 12/API31（HarmonyOS 4），ADB 可通，HDC `[Empty]`；HDB Interface 已正常，但该系统不支持 HarmonyOS NEXT HAP |
| HAP 需要的环境 | 未满足 | 需 HarmonyOS NEXT 真机或对应模拟器；不能把 Android APK 冒充 HAP 通过 |

## C. Web/PC
| 要求 | 状态 | 证据 |
|---|---|---|
| 跨端同步不刷新回顶 | 之前 Playwright 验证，本轮未改 | 内层滚动恢复测试 900→834，非顶部；需回归 |
| 10 语言/全页面 parity | 未完成 | 仅英语若干页收敛，其他语言仍回退；不虚报 |

## D. 后端
| 要求 | 状态 | 证据 |
|---|---|---|
| PG 仍为云端唯一库 | 已验证 | PostgreSQL 16.16 / zhongyi_db / 87 表；daily_guidance_records 3 行 |
| 四时段准则、个性化 | 本轮已落地 v2 | 生产 QA 响应个性化建议；`rules_version=2` |
| 记录/沟通/检测转提醒 | 已有接口，未本轮全量验收 | 既有 reminder/voice command |
| TTS/ASR 成本计入套餐/重算 | 未完成 | 待后续专项 |
| 所有查询有数据直答、无数据转 AI | 语音记录/今日做什么已修复并 API 验证 | 记录钓鱼 saved=True；今日做了什么直接回“今日活动：钓鱼” |

## E. 验收证据
- 云端 PG：`zhongyi_db` / PostgreSQL 16.16 / 87 表。
- 端侧 SQLite：`lingdong_local.db` 147456 字节，4 张表。
- Android 线上/华为真机：1.5.242/276；华为 AudioTrack 实际播放 TTS。
- 本地测试用户已创建，用户原测试数据保留。

## 明确未完成
1. 真人完整语音多轮（唤醒→记录→回读→结束语安静）的系统性复测。
2. HarmonyOS NEXT 真机/HAP 65 View。
3. Web 10 语言全页面 parity。
4. TTS/ASR 套餐成本重算。
## 发布门禁（2026-11-29）
- 模拟器脚本：A PASS，B 可见提示，C 被模拟器 System UI ANR 阻断；不能记 GATE PASS。
- 华为真机手工：目标 9.9.9 待弹提示出现一次；点“稍后”后重启不再弹；清理测试 prefs。
- 结论：产品提示关闭路径真机通过；脚本环境问题待修复后才可写 GATE PASS。
