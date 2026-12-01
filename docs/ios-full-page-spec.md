# iOS 端全页面/全功能/全布局对齐规范（与 Android 100% 一致）

> 用户强制要求（2026-11-28）：“全页面、全功能、全布局 100% 和安卓一样，将来 iOS 也是如此。”
> 本文是 iOS 接入的工程规范；页面清单以 [`docs/android-full-page-inventory.md`](android-full-page-inventory.md) 为准，设计 tokens/交互以 [`docs/cross-platform-ui-parity.md`](cross-platform-ui-parity.md) 为准，设备以 [`docs/wearable-device-registry.md`](wearable-device-registry.md) 为准。**禁止 iOS 另起一套设计/信息架构。**

## 1. 技术栈与工程
- SwiftUI + async/await；最低 iOS 16；单 App target；模块：`Core`（网络/会话/存储）、`DesignSystem`（tokens/组件）、`Features`（页面）、`Wearable`（Veepoo SDK 封装）。
- 后端复用现有 API（Bearer + X-Device-Token），不新增 iOS 专属接口；字段/错误码/402 `TokenRequired` 与 Android 完全一致。
- 多语言：Base + 10 语言（en/th/vi/id/ms/fil/km/lo/my/zh），key 命名与 Android/Harmony/Web 语义一致；非中文无 CJK。
- 环境：生产 `https://tend.ldityun.com`；测试账号/设备同 Android 规范。

## 2. 页面清单（必须逐页实现，按 P0→P1→P2）
- **P0**：登录/注册/引导；4 Tab 容器（今日/问询/档案/我的）；首页；问询；档案；我的；健康状态；指标详情（10 指标）；档案中心/完整档案；时段准则完整页；日报；舌象；目标/任务；设备与数据/能力；智能穿戴设备（连接/同步/电量/手动测量）；会员/额度/TOKEN 包；语音问询/兜底；家庭邀请/加入/审批；预警/后台监测/知情同意。
- **P1**：教练全套、统一教练/用户、咨询、服务台、临床工具、女性健康、ECG、历史、推荐、待审批。
- **P2**：头像裁剪（照片选取+裁剪，等价实现）、安装/更新引导（App Store 等价）、内部页面。
- 每页字段/顺序/按钮/入口/返回路径/空态/错误态/加载态/断网缓存与 Android 一一对应；仅允许平台控件外观差异（如系统导航栏/权限弹窗），不能改变信息架构或砍功能。

## 3. 设计系统（DesignSystem）
- 颜色/字号/圆角/间距直接映射 `care_*` tokens（bg `#F6F5FD`、ink `#20212F`、purple `#6C5CE7`、hermes `#F37021`、border `#E9E7F5` 等）；组件：HeroCard、MetricGrid、PrimaryButton、GhostButton、Input、Chip、LoadingBar（橙色动态百分比）、EmptyState、LastKnownBanner、BottomTabBar（+中央语音按钮）。
- 行为：加载先展示本地缓存，失败保留最近数据并标时间；颜色风险分级与数据信任分层与 Android 同值。

## 4. 核心功能对齐
### 4.1 问询
顶部栏（康养问询/历史问询）、4 个默认问题（第 1「今日我身体状态如何？」）、用户紫右气泡/AI 白左、附件/输入/麦克风/发送、语音不可用兜底、SSE 流式回复、402 TOKEN 弹窗、10 语言。
### 4.2 档案
家庭/成员切换+角色、概览（评分/风险封顶/依据/AI 摘要/维度/建议/免责）、13 Tab（基本信息/今日上报/康养档案/人物画像/目标任务/趋势/设备与数据/舌象/体检表/文档/时间线/待确认）、体检去重/cohort/evidence、舌象历史。
### 4.3 智能穿戴
- 使用 Veepoo iOS SDK；扫描/连接/密码 0000；设备识别用 `wearable-device-registry` 的 IZ18/C16/generic（manufacturer 0xF8F8、名称/SDK 型号/MAC、连接后 FeatureList 权威判定）；能力驱动读取，不支持项 skip/unsupported；
- 绑定：`/devices` + `/devices/pair` + X-Device-Token ingest；`binding-status` 阻断 bound_to_other；复用真实 MAC 设备不重复创建；
- 自动更新与 Android **完全同参数**：前台恢复 2s、成功 3min 新鲜跳过、未连接最小 3min、失败 2/5min 退避、手动让路、force 手动不受限、成功后刷新首页/档案/更新时间/电量；
- 展示「C16 已连接 · 电量 X%」/「智能穿戴设备」；未解绑默认保持连接，不重复提示。
### 4.4 会员/TOKEN
套餐额度按账号+年+功能记录和限制；TOKEN 5 档（10/20/30/50/100 元→20/45/72/130/280 点；1 点=1 次对话，报告 10、分析 5；365 天；每日 300）；额度耗尽 402 → 弹窗购买 → 自动重试；iOS 内购（IAP）需映射同一 token 产品，服务端验签后加余额。
### 4.5 爆款/传播
每日/每周分享卡（品牌/评分/风险/睡眠/活动/依从率/AI 总结/连续天数/依据/免责/二维码/邀请码），保存图片/系统分享；家庭邀请卡；长辈模式（大字/大按钮/语音优先）；隐私默认脱敏。


### 4.6 语音指令/自动存档（与 Android/Harmony/Web 同一契约）
- 唤醒/按住说话 → 云端 ASR /voice/transcribe（16k mono WAV）→ /voice/command（带 spoken_at/ended_at/member_id/language）→ 解析卡（时间/餐次/食物/症状/用药/活动）→ 自动存档（daily_reports + health_events + voice_utterances）→ 确认语音「已存档记录，请主人放心」→ 撤销 /voice/utterances/{id}/undo；
- 不在客户端解析食物/时间；低置信/失败专业提示+再说一次/改用文字；急症 120/家人话术；10 语言；
- 语音确认优先 udio_base64，否则 /voice/tts（腾讯 101001）；支持重播/停止/慢速；
- 唤醒词：iOS 可用系统 Speech + 本地 KWS（若审核允许），否则提供大按钮按住说话，能力与 Android 一致。
### 4.7 长辈模式
- 全页面 1.4x 字号、≥56pt 可点区域、高对比、简化首页（今日行动/语音/紧急联系人/大按钮）；设置开关持久化；与 Android 同字段/入口/布局。
## 5. 当前状态补充（2026-11-28）
- 语音指令/自动存档、长辈模式已纳入本规范；后端 /voice/command 已上线，iOS 接入时直接复用，无需自研解析。

## 5. 自动更新（与 Android 同参数，强制）
- 前台恢复（scenePhase active）2s 后静默检查；
- 成功同步 3min 内新鲜跳过 BLE；未连接最小间隔 3min；失败 2min/5min 退避；成功清零；
- 戒指页可见/手动同步中让路；手动同步 force；
- 成功刷新首页健康数据、`更新于`、电量、档案三小卡；失败保留最近数据+上次更新时间；
- 日志 `[AutoSync] skip/start/success/fail reason=…`。

## 6. 数据与 API 契约（与现有后端一致）
- 登录/会话/成员/家庭/报告/档案/指标/问询（SSE）/语音/日报/久坐/时段准则/AI 干预/TOKEN/分享卡；
- 统一响应 envelope：`Code/Message/Data`；错误 `TokenRequired` 402 结构；时间 UTC→本地展示；累计指标本地日期聚合；
- 设备 ingest metric_type 白名单与增量规则同 Android。

## 7. 质量门禁
1) 全页面 parity checklist（同 Android 清单）逐页 PASS；P0=0；
2) 同账号/同设备/同时间数据对比，截图并排（iPhone/Android）；
3) i18n 10 语言 key 集一致、无 CJK、无硬编码；
4) 真机测试：C16/IZ18 连接/自动同步/手动同步/绑定安全/自动更新/断电断网/后台恢复；
5) 分享卡/TOKEN 购买/402 重试/家庭邀请端到端；
6) 每次 Android 新增页面/功能，iOS 必须在同一迭代补齐，否则不得宣称 100% 一致。

## 8. 当前状态
- 无 iOS 工程；本规范 + 页面清单 + 设备 registry + API 契约已就绪。
- 接入顺序建议：Core/DesignSystem → 登录/4Tab/首页/问询/档案/我的 → 指标详情/健康状态/准则/日报 → 设备 BLE/自动同步 → 会员 TOKEN/分享卡 → P1 页面。

## 9. 构建与发布前置条件（2026-12-01）

**本仓库不接收、不保存、不记录 Apple ID 密码与二次验证码。** 任何"给我账号密码"的交接方式都不成立：Apple 强制 2FA，密码无法被第三方使用；正确的交接物是 API Key。

### 9.1 必须由你本人完成（一次性）

1. **加入 Apple Developer Program**（付费）：个人/公司 $99/年（约 ¥688），公司主体需 D-U-N-S 编号。免费 Apple ID 只能 7 天短期签名、不能 TestFlight、不能上架，**不可用于正式发布**。
2. 开启 **双重认证**（必须，否则无法生成签名证书）。
3. 在 Apple Developer 后台确认 **Team ID**（10 位，形如 `ABCDE12345`）。
4. 在 App Store Connect 创建 **API Key**（角色 App Manager），下载 `.p8`（**只能下载一次**），记下 **Issuer ID** 与 **Key ID**。
5. 在 App Store Connect 创建 App：
   - Bundle ID：`com.lingdong.kangyang.voice.ios`（不能用 Android 的包名，iOS 独立）；
   - 名称：灵动康养云（与 Android/Harmony/Web 一致，不做另起品牌）；
   - 分类：健康健美（Medical 类目需额外说明，避免被判医疗器械宣传）。

### 9.2 交给开发/CI 的只有三样（可随时吊销）

- `Team ID`
- `App Store Connect API Key`（Issuer ID + Key ID + `.p8` 文件）
- 一个用 Apple ID 登录过的 **CI 密钥库**（GitHub Actions / Codemagic secrets）

`.p8` 只放 CI secret，不进仓库、不进文档、不贴聊天；泄露可在后台立即吊销。

### 9.3 没有 Mac 也能推进（推荐路径）

本机是 Windows，无法本地跑 Xcode。可行方案：

1. CI 用 **macOS runner**（GitHub Actions macOS 或 Codemagic）编译 + 用 API Key 自动签名；
2. 构建产物直接上传 **TestFlight**，你在 iPhone 上装 TestFlight 测试——真机验证不需要 Mac；
3. 只有需要 **iOS 模拟器截图/交互调试** 或 **本地真机调试** 时才需要一台 Mac（Mac mini M 系即可，二手机约 ¥2000–3000）。

### 9.4 审核与合规红线（健康类 App 容易卡）

- **数字内容必须走 Apple 内购（IAP）**：TOKEN 包/会员若在 iOS 内跳微信/支付宝支付，会被拒审；需映射同一产品并由服务端验签（本规范 §4.4 已要求）。
- 隐私政策 + 健康数据用途说明必填；`NSMicrophoneUsageDescription`、`NSHealthShareUsageDescription`（若接 HealthKit）必须写具体用途。
- 不得出现"诊断/治疗/处方"措辞（与品牌口径一致），避免被归为医疗器械。
- 后台麦克风常驻不被允许：iOS 端只能"前台对话 + 大按钮按住说话"，不能承诺"随时叫得应"。

### 9.5 个人开发者账号（2026-12-01 采用）

先以**个人开发者账号**推进，需提前知道的限制：

| 能力 | 个人账号 | 影响 |
|---|---|---|
| 上架 App Store / TestFlight | ✅ | 可用 |
| 添加团队成员（多人协作签名） | ❌ | 只有账号持有人能管证书；CI 走 API Key，不受影响 |
| App Store 卖方名称 | 显示**个人真实姓名** | 康养类产品信任度偏弱；日后换公司主体需重新注册并转移 App |
| 企业内部分发 / 部分能力 | ❌ | 内测只走 TestFlight（外部测试需过 Beta 审核） |

**账号不得以明文形式交接**：密码 + 2FA 无法给第三方使用；只交接 `Team ID` + `App Store Connect API Key`（Issuer ID / Key ID / `.p8`）。

### 9.6 工程骨架（2026-12-01，未编译验证）

- 位置：`hardware/ios/LingdongKangyang/`，XcodeGen 生成工程（`project.yml`），不手写 `.pbxproj`；
- 已实现：登录（`/api/v1/users/login`）、建档状态取 `member_id`（`/api/v1/onboarding/status`）、实时语音客户端（`URLSessionWebSocketTask` + `AVAudioEngine` 16k PCM + mp3 播放队列 + RMS 打断）、设计 tokens、首页/语音 Sheet；
- 未做：指标/档案/日报/BLE/会员 IAP/Keychain/多语言；
- 构建：本机 Windows 无 Xcode，需 mac 或云 CI（模板 `hardware/ios/ci/ios-testflight.yml`）；**当前目录不是 git 仓库**，CI 需先建远程仓库；
- 状态口径：**未编译、未运行验证**，不得写"已支持 iOS"。
