# 灵动康养云发布与验收清单（2026-11-29）

> 本清单只记录本轮会话中真实执行/验证过的内容。未验证项明确列为“未验证”，不得视为完成。

## 1. 版本与发布

| 端 | 版本 | 状态 |
|---|---|---|
| Android | 1.5.261 / 295 | 线上已发布；华为真机 GATE PASS（更新提示 A/B/C）；实时语音对话模式/常驻/首音/按句 TTS/pause 协议/长期记忆/心理知识库已上线；真人麦克风 50 次与 LiveKit 用户音轨未完成 |
| HarmonyOS | 1.2.43 / 1002043 | 线上 HAP 已发布；Windows 已见 CET-AL00 USB，但 hdc list targets Empty（设备端 HDC 授权未过）；最新签名 APP/HAP 已构建，运行期未验证 |
| 后端 | 生产 https://tend.ldityun.com | health=200；准则已落库 `daily_guidance_records`，同账号同时段重复打开返回 cache_hit、不重复生成；sync/voice/preferences 已部署 |
| Web/PC | 生产 dist | 已部署；首页/manifest 200；`/records` en 中文 151→93；跨端刷新内部滚动保持，不回顶 |

## 2. Android 已验证

- [x] 1.5.218 六项修复：晨起播报先同步可穿戴、周/月趋势日聚合兜底、AI 行动卡兜底/重试、四时段边界强制刷新、语音知识库优先（后端）、离线 TTS 核实；GATE PASS、线上 SHA 一致。
- [x] 后端语音知识库优先已部署生产；生产高血压饮食问题 `/voice/companion/stream` 流式回答正常。
- [x] 新增 `docs/tts-offline-evaluation.md`：核实 sherpa-onnx + 中文 VITS 为可行开源方案，模型许可/体积待确认，暂未内置。
- [x] 1.2.38 指标 value_text 解析 + /wearables/daily 兜底；HAP 构建/发布，真机断连运行期未复测。
- [x] 1.2.39 康养师工作台 coachMain 软件级实现（ProfessionalApi consultations/escalationStats、serviceHub 入口）；构建/发布，真机断连运行期未复测。
- [x] 1.2.40 专业端登录打通：康养师身份登录直达 coachMain，不强制用户端向导；构建/发布，真机断连运行期未复测。
- [x] 1.2.41 coachMain 增加最近咨询列表/空态；构建/发布，真机断连运行期未复测。
- [x] 1.2.42 专业端咨询详情/消息/回复/结束并提交建议；构建/发布，真机断连运行期未复测。
- [x] 1.5.219 记录/档案查询 0 token 内置直答（voice/chat）、四时段提前 1 分钟预生成、问候前先同步穿戴；GATE PASS，线上 SHA 一致。
- [x] 1.5.221 内置 sherpa-onnx + 中文 VITS 离线 TTS（121MB 模型，APK 约 175MB）；LocalTts/ServerTts 本地优先；真机 SM-S9280 合成/播放通过；模拟器通过；模型许可证待确认。
- [x] 1.5.223 语音速度/断片修复（移除热路径知识库 rerank、云端 TTS 优先、守卫放宽）；首页实时异常健康提醒；用药咨询（拍照/文字/语音）；GATE PASS，线上已发布。
- [x] 1.5.224 最终修复：后端用药请求 BaseModel 502、思考提示单次、语音守卫 200 字/8 段；124 条首轮回归 123/124，安全类 23/23；GATE PASS，线上已发布。
- [x] 1.5.226 全局“问什么答什么”、只有“帮我记录”才存档、体检日期/高风险/用餐地点精确回答、直接答复系统 TTS、云端 TTS 10s 超时；360/360 语音回归通过；GATE PASS，线上已发布。
- [x] 测试账号 test-simple-9999 的已绑定 Veepoo 手环 ec5f07b3-6fe2-4f48-b35f-72aab5e5078d 已删除（MAC 41:42:1D:C0:9C:BA）；pending C16 未绑定测试设备保留。
- [x] 后端本地 OCR（RapidOCR）已重建部署：报告图片/扫描 PDF 本地识别，报告元信息本地规则，设备解读 local_analysis 本地优先；生产上传/解析实测通过，parser=image-local-ocr/pdf-local-ocr、source=rule。详见 docs/token-free-audit.md。
- [x] 1.2.43 时段准则提前 1 分钟 + 晨起/准则先同步穿戴；构建/发布，真机断连运行期未复测。
- [x] 模拟器四主页面：首页/问询/档案/我的 可打开，无崩溃。
- [x] 首页四时段：07:00-12:00 晨间、12:00-16:00 午间、16:00-20:00 午后、20:00-07:00 晚间。
- [x] 首页滑动后等待 12 秒不回顶。
- [x] 自定义唤醒词页面：默认“你好小安/本轮结束”，保存/恢复默认；模拟器保存 `xiaoyu/bye` 后重新进入保持。
- [x] 自定义唤醒词账号级同步：云端 PATCH “小玉/小安退下”，打开页面自动拉取显示。
- [x] 自定义唤醒词严格匹配：自定义后默认“小安”不再误触发。
- [x] 语音 query_data 误吞记录修复：`帮我记录午餐吃了番茄鸡蛋` → record_diet saved=true。
- [x] 语音记录/撤销/提醒生产链路：record_diet、/voice/utterances、/undo、create_reminder、/reminders/today custom 项通过。
- [x] 后端 67 项回归：0 failure / 0 error / 3 skipped。

## 3. HarmonyOS 已验证

- [x] 1.2.31/1002031 HAP 构建、真机安装、线上发布。
- [x] 康养师注册页 403 错误态修复：普通用户不再看到原始 HTTP JSON，改为本地化友好提示。
- [x] 1.2.32 修复“我的→知情同意与安全”误跳关于页，真机打开 consentPrivacy。
- [x] 1.2.33 修复“全部服务”误跳 settings，真机打开 serviceHub“全部服务/健康服务”。
- [x] 1.2.34 “我的”菜单顺序对齐 Android，分享移首页、语音记录移语音页，真机验证。
- [x] 1.2.35 关于页副标题版本动态化（不再硬编码 1.0.0），真机显示 v1.2.35。
- [x] 1.2.36 新增独立 TOKEN 中心页（余额/5 档/流水/刷新），真机验证。
- [ ] 1.2.37 服务中台分组/入口按 Android 重构：构建/安装成功，安装后设备断连，运行期未复测。
- [x] 新增 `docs/harmony-android-parity-matrix.md`，逐项梳理 Android Activity ↔ Harmony 页面。
- [x] 四步向导“完成保存”真机闭环：测试账号 onb_test_2821 走完四步，修复空身高/体重 422 后 completed=true、member_id 落库；原账号 session 已恢复。
- [x] 首页：夜深问候、今日康养准则、“晚间养护 20:00-07:00”。
- [x] 四主页面：首页/问询/档案/我的 真机可打开，无崩溃。
- [x] P0 修复：历史健康档案 `risk_cap=null` 导致 `TypeError: Cannot read property level of null`，1.2.28 修复，1.2.29 复测正常。
- [x] 我的→定义唤醒词：默认值/两行输入/恢复默认/保存按钮可见。
- [x] 我的→语音记录：调用 `/voice/utterances`，空态正常。
- [x] 会员中心：套餐 active、试用剩余、TOKEN 余额、5 档 TOKEN 包、每日上限。
- [x] 家庭档案：成员/邀请/新建/编辑/申请审核/添加成员表单。
- [x] 加入申请审核：空态、通知权限入口。
- [x] 分享健康成果：每日卡/每周卡/隐藏姓名/隐藏指标/保存/分享按钮。
- [x] 设备与数据：标准 BLE 扫描/空态。
- [x] 全部服务/设置：账号、服务地址、版本、10 语言入口、戒指、提醒、康养师、模型、检查更新。
- [x] 语言切换：English/ภาษาไทย 成功，切回简体中文并重启保持中文。
- [x] 长辈模式：简化首页/大按钮/大字号，可退出恢复标准首页。
- [x] 指标详情：血压/睡眠空态、日/周/月、统计、解读、校对入口、免责声明。
- [x] 健康状态：综合分 33、维度评分、无闪退。
- [x] 康养师、家庭健康预警页。
- [x] 四步向导真机预览：步骤 1/4→4/4 导航、姓名必填校验、确认页回显；未提交。

## 4. Web/PC 已验证

- [x] Web 生产 `/public` 真实登录态加载，无 JS 错误。
- [x] 中文/英文知情同意书 i18n 修复并生产复测：无 `consent.*` raw key；中文“我已阅读并同意”可关闭弹窗（测试账号）。
- [x] 知情同意 10 语言抽验：zh-CN/en/th/vi/id/ms/fil/km/lo/my 均无 raw key、无 JS error。

## 5. 未验证 / 未完成（不标完成）

- [ ] Android 真机 R5CY92FPJMR 覆盖安装 1.5.218：设备不在 `adb devices`，只有 emulator-5554。
- [ ] Android 真机全页面、真实麦克风、锁屏/黑屏唤醒、前台服务保活、血压 10 分钟、真实提醒验收。
- [ ] Harmony 锁屏常驻唤醒/语音会话/自然轮次插话：未实现/未验证。
- [ ] Harmony 65 View 全量 parity：仅逐页抽验，未全量。
- [ ] Harmony 语音问询实际发送/AI 回复：未代用户同意知情同意，未发送。
- [ ] Web/PC 全页面 parity、真实浏览器语音/提醒全量验收未完成。
- [ ] Web 会员中心 en 已修复（917→5 中文字）；th/vi/id/ms/fil/km/lo/my 仍主要回退英文，临床问询/Onboarding 等页面中文残留；完整 10 语言母语化未完成。
- [ ] 三端仍存在功能差异（Harmony 锁屏唤醒等），不能宣称 100% 一致。
- [ ] 最终 P0 清零与发布签字未完成。

## 5. 证据位置

- 文档：`docs/i18n-progress.md`（Round 272–297）、本清单。
- 后端测试：`_scratch/backend_fix/test_backend_fixes.py`，容器内 67 tests OK。
- Harmony Faultlog：`_scratch/jscrash.log`（P0 闪退栈）。
- 模拟器/真机布局 dump：`_scratch/g*.json`、`_scratch/fam*.json`、`_scratch/onb*.json`、`_scratch/healthstatus.json`、`_scratch/sleep2.json` 等。
- 发布脚本：`_scratch/publish_next.py`、`_scratch/release_gate_update_prompt.py`。

## 6. 测试数据

用户测试记录、邀约家庭成员、提醒、语音记录均保留，未删除；等用户明确指令再统一清理。
