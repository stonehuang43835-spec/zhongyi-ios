# 一次性验收清单（2026-11-28 21:xx 更新）

> 用户要求：鸿蒙真机先断开，全面开发，回头一次性验收。本文用于最终一次性验收，区分「已实测」「待一次性真机验收」「已知限制」，不虚报。

## 1. 当前可验收版本
| 端 | 版本 | 状态 |
|---|---|---|
| Android | **1.5.195 / 229**（线上，APK 已 SHA 校验） | 可安装验收；真机已覆盖 1.5.194/228，1.5.195 待重新连接后覆盖 |
| HarmonyOS | 1.2.18/1002018 开发中，最新绿色 HAP `61A5C619…`（21:01） | 待最终 clean 签名 HAP/APP；运行期一次性验收 |
| Web | 生产已部署（dist 20:46:20；frontend healthy） | 可直接验收 |
| 后端 | 生产已部署（腾讯 TTS/ASR、voice command/undo、准则质量门禁、consent history） | 可直接验收 |
| iOS | 无工程；规范 `docs/ios-full-page-spec.md` 就绪 | 不在本轮安装验收 |

## 2. 已实测 PASS（可复现证据）
### Android 1.5.194/228–1.5.195/229
- **TokenGate 402 全链路 PASS**：真实 402（`/voice/turn/text-stream`）→ 弹窗（所需点数/余额/5 档）→ 购买 +20（余额 80→100）→ 订单 `pack_10/paid` 落库 → 自动重试 → 关闭开关后正常 200；根因 `TokenPacks` code `token_x`→`pack_x` 修复。
- **发布门禁 GATE PASS**：安装提示只出现一次、返回/稍后/外部点击可关闭、不重复弹；清理残 task 后 A/B/C 全 PASS。
- **网络异常 P1 修复**：断网/`Unable to resolve host`/超时不再显示英文/Java 原文，统一 11 语言友好文案。
- 首页/四 Tab/准则质量/AI 今日行动卡/问询/档案/我的/会员 5 档次数/TOKEN/长辈模式/语音兜底/crash 空：cross-tester 逐项 PASS。
- **准则个性化 P0 关闭**：真实档案引用（高血压/硝苯地平/青霉素）、依据≥2、三餐不同、运动个性化；旧缓存升级自动清理。
- 云语音页 UI：按住说话/权限/录音/失败提示/撤销/确认卡；**真实麦克风 ASR 待用户发声**（ADB 当前 offline）。

### Web 生产
- **18/18 PASS**：首页/问询/档案 6 Tab/会员 5 档+年度次数+家庭+30+当前权益/TOKEN 5 档购买（+20）/多语言。
- **会员 i18n P1 关闭**：en/th/vi 无「会员中心/家庭共享/到期时间」中文。
- **语音记录 12/12 PASS（fake mic）**：PCM→WAV 16k mono 上传、transcribe、command `saved=true`、已存档提示、解析卡、undo `undone=true`；真实浏览器麦克风待用户验收。
- **402 全链路 10/10 PASS**；Web 聊天无 Pydantic 原文。

### 后端生产
- 腾讯云 **TTS 101001** / **ASR 16k_zh** 接通，TTS 样本/回环识别 PASS。
- `/api/v1/voice/command` 全意图 PASS：饮食/症状/活动/用药（含 1 片）/心情/睡眠/体征/今日状态/计划/家人/急症；自动存档+时间戳+确认+撤销+幂等；急症 120 话术。
- `/api/v1/voice/utterances/{id}` 与 `/undo` 的 `_UUID` 缺陷修复，生产 undone=true。
- `/api/v1/clinical/consent/history` 只读历史上线并验证。
- 准则个性化/三餐/运动/依据/质量门禁；consent versions/accept/revoke。
- `/api/v1/voice/turn/text-stream` 纳入 ai_chat 额度检查，402 生效；QA 开关已关闭。

### HarmonyOS 1.2.18（仅构建/静态，未装真机）
- 登录/首页/我的/问询/档案 1:1；老人模式/全屏语音；VoiceCommand 真实接口接入；会员权益/token UI；设备能力/健康预警；档案概览修复。
- task-102：ConsentPrivacy（status/versions/history/accept/revoke 全真实）、AvatarCrop（UI；上传接口已交付待 parity 一行启用）、ClinicalTools 12 项、ServiceHub 6 组 27 项、Escalations/CoachRegistration 独立页壳。
- 最新 HAP `61A5C619B77923B77FCE4B430A57A6859CF434ADD152AE139826344BC6C1B2C5`（11,728,545B）；后续构建会更新。
- **P0 未清零**：UnifiedCoach/UnifiedUser 真实页、教练/工单数据、HealthStatus/MetricDetail/Extra、RecordsCenter/Archive、Guidance/Report、Tongue/Goals、Family、分享卡、Register/Onboarding 视觉等。

## 3. 一次性验收步骤（建议 15–20 分钟）
### Android（真机）
1) 覆盖安装线上 **1.5.195/229**（保留登录/数据）；
2) 首页：AI 行动卡/时段准则无原始字段/更新于；准则完整页三餐不同、依据≥2、档案个性化；
3) 问询：默认问题/历史/语音入口；断网时显示中文友好提示，不出现英文 Java 原文；
4) 会员中心：5 档+年度次数 99/199；TOKEN 购买；额度用尽 402 → 5 档 → 购买 → 重试；
5) 语音页「语音问询 → 按住说话 · 云端识别」：说“帮我记录早餐吃了2个鸡蛋、2个馒头、一碗粥” → 解析卡/已存档记录请主人放心/撤销；
6) 长辈模式切换；安装提示不重复弹；crash buffer 空。
### Web
1) 会员中心 5 档价格/年度次数/家庭+30/当前权益；TOKEN 购买；
2) 问询/档案 IA；en/th/vi 无中文硬编码；
3) 语音记录：按住说话（真实麦克风）→ 转写→已存档→撤销。
### HarmonyOS（一次性真机）
1) 安装最终 clean 签名 1.2.18 HAP/APP（覆盖保留登录）；
2) 逐页与 Android 1.5.195 并排：首页/问询/档案/我的 + P0 子页；按钮/字段/入口/空错态；
3) 老人模式/语音页/会员次数/TOKEN/分享卡；C16 已连接时数据展示；
4) 运行期证据以本次一次性验收为准；缺页/P0 清单随 HAP 交付。
### 后端/数据
- 会员/TOKEN 流水、voice_usage、device_meta/profile、consent history、准则/档案接口无原始字段。

## 4. 已知限制（不宣称完成）
- **Android 真实麦克风语音**：真机 ADB 当前 offline（需重新插拔 USB），用户尚未实际说一句话；API/后端链路已 PASS。
- **Harmony 全页面 P0**：未清零；最终 clean 签名 HAP/APP 未交付；运行期全部待一次性验收。
- **iOS**：无工程，仅规范。
- **真机 C16/IZ18**：历史证据有，最新 1.5.195 未重新验；C16 体温/血压等硬件限制按设备能力显示。
- **真实浏览器麦克风**：Web fake mic PASS，真实麦克风待用户验收。
- **全页面 parity 100%**：P0 未清零，不宣称一致；最终按 parity matrix v3 复核。

## 5. 交付物索引
- Android：线上 `app-version.json` **1.5.195/229**；APK 版本化文件 + native 别名；SHA 实下载一致。
- Harmony：最终 1.2.18 HAP/APP + SHA（待 harmony-1211 交付）。
- Web：生产 dist 20:46:20；源码 `zhongyi-agentic/frontend`。
- 文档：`docs/android-full-page-inventory.md`、`docs/cross-platform-ui-parity.md`、`docs/ios-full-page-spec.md`、`docs/membership-token-design.md`、`docs/wearable-device-registry.md`、`docs/viral-growth-design.md`、`docs/voice-command-contract.md`、`docs/i18n-progress.md`、`docs/handover-2026-11-28.md`。
- 证据：`_scratch/cross_client_verify/final_acceptance/`、`token_round/`、`voice_web/`、`_scratch/voice_elder/`、`_scratch/harmony_ui_parity/`、`docs/voice-samples/tencent_101001_sample.mp3`。

## 6. 2026-11-29 当前版本与阻塞（勿误读为全部完成）
- Android 线上 1.5.215/249；模拟器验收自定义唤醒词/首页稳定/语音链路；真机 ADB 断开，1.5.215 未覆盖安装。
- Harmony 1.2.22/1002022 已装真机；首页四时段/四页可开；自定义唤醒词页已构建；真机锁屏，运行期待解锁；锁屏唤醒、4 步向导、实时同步仍未对齐。
- Web 生产已部署同步缓存/可见页轮询/scrollY 保持；全页面 parity 仍按矩阵复核。
- 后端 sync 稳定、四时段、TTS/ASR 成本扣次已部署；完整验收证据待补。
