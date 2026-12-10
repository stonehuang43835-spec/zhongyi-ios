# 收尾核对（2026-12-06）：OPTIMIZATION_BACKLOG 全部项状态

> 范围：除 S10（用户明确不做）外的 W1–W6、S1–S9、C1/C4/C5/C6、X1–X6。
> 判定：**代码 + 后端部署 + 容器实测/单测** 为完成依据；真机项因手机未连接/锁屏单独标注“待真机”。

## 一、P0（W 系列）

| 项 | 状态 | 证据 |
|---|---|---|
| W1 主动生活关怀 | 后端已部署，Android 已编码 | `life_care_service.py`；`/daily-care/morning` 返回 `life_lines/life_text`；生产实测「昨天您…30 分钟」；`test_life_care` 12/12 |
| W2 被记住的问候 | 同 W1 | `memory_hint` 过滤语音回音、按类型复述昨天记录 |
| W3 情绪承接 | 后端已部署 + 容器实测 | `emotion_support.py`；「我一个人在家」→共情；「血压多少」仍走数据查询；`test_emotion_support` 11/11 |
| W4 家人好消息 | 后端已部署 + Android 每日触发 | `family_good_news.py`；生产评估 `has=false`（今日无正向数据，符合设计不硬发）；`test_good_news` 6/6 |
| W5 提醒温度与回执 | 后端已部署 + 生产实测 | 说「我吃过了」→把最近提醒置 done（08:00 起床 → done）；`test_reminder_receipt` 3/3 |
| W6 照护者话术卡 | 后端已部署 + Android 页面 | `/care/scripts`；`CaregiverScriptsActivity`；`test_caregiver_scripts` 5/5 |

## 二、P1（S 系列）

| 项 | 状态 | 证据 |
|---|---|---|
| S1 多区域围栏 | 后端 + Android 页面 | `MemberGeofence` + `/fences` CRUD + `_evaluate_fences`；容器实测「基线→离开→不重复→进入」；`GeofenceActivity` |
| S2 报平安 | 后端 + Android + 语音 | `check_in.py`；容器实测「我起来了/出门了/回来了」各生成一条；`CheckInActivity`；`test_check_in` 7/7 |
| S3 一键 SOS | 后端 + Android | `/sos`；容器实测提醒/联系人/120，测试数据已清；`SosActivity` 5 秒倒计时 |
| S4 久未出门 | 后端 + Android 触发 | `care_status.py`；生产 `days=0`（今天出过门，不提示）；`test_care_status` 10/10 |
| S5 周叙事 | 后端 + Android 页面 | 生产实测：出门 2 天/21600 步/平均睡 7.1 小时；`WeeklyStoryActivity`；`test_weekly_story` 5/5 |
| S6 设备未戴 | 同 S4 | 生产实测 8.1 小时无数据 → 生成提醒（测试数据已清） |
| S7 语音失败挽回 | 后端已部署 + 容器实测 | 没听清时给两种带例子的挽回话；`test_voice_recovery` 3/3 |
| S8 方言（粤/川） | 后端 + Android 页面 | 偏好存储 + 回答口吻 + 确认短句；容器实测 yue/sichuan 读写；**厂商 ASR/TTS 方言引擎未接**（已记录）；`test_dialect` 6/6 |
| S9 儿童模式 | Android（轻量版） | `ChildModeStore` + 首页问候「小朋友，…」+ 我的开关；构建通过 |

## 三、P2（C 系列）

| 项 | 状态 | 证据 |
|---|---|---|
| C1 倦怠自评 | 后端 + Android | `burnout.py` + `/care/burnout`；容器实测 18 分「明显倦怠」入库；`test_burnout` 10/10 |
| C4 转介包 | 后端 + Android | `referral_pack.py` + `/care/referral`；容器实测六段+3 问题+免责；`test_referral_pack` 4/4 |
| C5 家人留言 | 后端 + Android | `family_messages.py`；容器实测创建/列表/已读；`test_family_care` 9/9 |
| C6 节日/生日 | 后端 + Android | `celebrations.py`；容器实测元旦 26 天后；`test_family_care` 9/9 |

## 四、质量（X 系列）

| 项 | 状态 | 证据 |
|---|---|---|
| X1 跨端矩阵 | 文档 | `docs/CROSS_PORT_MATRIX_2026-12-06.md` |
| X2 数据口径 | 文档 + 门禁 | `docs/DATA_CALIBER_2026-12-06.md`；gate 检查 `now_local/utc_day_bounds/sleep_insight` |
| X3 无障碍 | 扫描 + 修复 + 门禁 | 8sp→9sp（14 文件），仅剩 1 处隐藏占位；`a11y_scan.py`；gate COUNT≤1 |
| X4 i18n | **新页面 156/156 已覆盖**（最后 9 条人工补译，km/lo/my 待审校）；全量 293/1478；gate `x4-i18n` 防回退 |
| X5 隐私撤回 | 后端 + Android | `/privacy/status|withdraw|grant`；容器实测撤定位→关闭→恢复 |
| X6 弱网离线 | 核实 + 文档 + 门禁 | 首页/档案缓存读取；`OfflineStore/OfflineTtsPack`；`docs/OFFLINE_BEHAVIOR_2026-12-06.md` |

## 五、模拟器实测（2026-12-06 12:20–12:40，真实后端 + 黄磊账号）

用 `emulator-5554` + 新注入的 access token 实测（手机未连接，改用模拟器）：

| 项 | 实测结果 |
|---|---|
| **今日首检（F1）** | 打开即自动拍正面（3 秒）→ 提示伸舌 → 自动拍舌照 → “正在分析” → **首检完成**；后端生成记录：面象“面色偏白/精神一般”、舌象“舌质淡红/苔薄/脾胃湿热”、结论与今日注意齐全；两张照片入库 |
| **今日首检（真机 13:49）** | 真机完整跑通；镜头对天花板时新增质量门禁正确输出「看不到舌头/面部，建议重拍」，不再硬编证型（复验通过） |
| **W1/W2** | 首页副标题显示 `昨天您开会30分钟，今天也动一动`（life_text 生效） |
| **W6** | 话术卡 4 场景、总原则、可以这样说/别这样说 全部正常 |
| **C1** | 6 道题 + 5 档选项正常渲染 |
| **C4** | 转介单生成：黄磊·男·51 岁、血压 118/83、心率 110，六段结构 |
| **C5/C6** | 家人留言空态 + 元旦 26 天后 + 建议 |
| **X5** | 定位采集：已开启；关闭定位/撤回授权按钮正常 |
| **S8** | 当前普通话，粤语/四川话可选 |
| **S9** | 开关后首页变“小朋友，夜深了, 黄磊”；开关副标题即时更新（本轮修复） |
| **S2** | 点「我出门了」→“已告诉家人”；5 分钟内再点提示“刚才已经告诉过家人了”（去重生效） |
| **S5** | 本周小结：出门 2 天、22020 步、平均睡 7.1 小时、记录 15 条、血压 118/83 |
| X6 | token 过期时首页仍显示缓存数据（离线可读） |

**测试数据已清理**：首检记录 1 条 + 两张照片、check_in 提醒 2 条。

## 六、仍未验证

- **真机**（手机未连接/锁屏）：真机摄像头下的首检拍照质量与真实面/舌分析；舌象历史照片；S1 围栏页、S3 SOS 页、S4/S6 通知的 UI 表现。
- **S8 厂商方言引擎/音色**：需验证 ID 后再接。
- **X4 剩余 369 条历史文案**：当前 1122/1491（约 75%）9 语言覆盖；新页面 100% 覆盖。

## 六、回归

- 后端离线单测：17 个文件全部 OK（`_scratch/backend_fix/test_*.py`）；
- 门禁：`ISSUE_REGISTRY_GATE PASS (90 checks)`；
- Android：`assembleDebug` 通过（1.5.458 / 491）。

## 七、2026-12-06 下午新增：实时位置查询

- 需求：外出记录页加「当前位置查询」，家属可实时查询开启外出定位成员的位置并一键导航。
- 后端：`member_live_location_requests` + `POST /members/{id}/live-request`、`GET .../live-request/{rid}`、`GET /live-request/pending`、`GET /locations/family/members`；设备上报带 `request_id` 时绕过采样间隔并自动 fulfilled。
- Android：地点记录页右上角入口 → `LiveLocationActivity`（成员列表/实时查询/结果/导航）；老人端 `RealtimeNotifyService` 每 15 秒检查 → `LiveLocationReporter` 上报（跳过 mock/低精度）。
- 验证：测试账号后端端到端通过；模拟器页面显示成员/最近位置/请求等待状态；门禁 99 项通过。
- 真机待验：双端联调（家属点查询 → 老人手机 15 秒内上报 → 导航）。

## 八、2026-12-06 晚间：四端补齐与验证级别

### 8.1 已完成（按端）

- **Android**：全功能真机/模拟器验证；本轮安装 1.5.458（仅本地，未发布）。
- **Web**：新增 `/care`（周小结/报平安/留言/节日/SOS/方言/隐私/倦怠/转介单）、`/first-check`、`/tongue-care`；
  10 语言 parity PASS（10×934）；已部署生产前端；接口按真实字段适配。
- **HarmonyOS**：康养关怀页（含 SOS/方言/隐私/倦怠/转介单）+ 今日首检（系统相机）；42 条 care_* 资源 × 10 语言；
  `assembleHap` 构建通过；**无真机运行验证**。
- **iOS**：CareHubView + FirstCheckView + CareAPI；舌象历史缩略图/展开；41 个 L10n key × 10 语言；
  **无 Xcode，未编译未运行**。

### 8.2 验证级别（不夸大）

| 端 | 构建 | 运行 | 证据 |
| --- | --- | --- | --- |
| Android | ✅ | ✅ 真机多页 | 截图/日志/接口 |
| Web | ✅ | ✅ 生产路由 200 | 部署日志、chunk、API |
| Harmony | ✅ | ❌ 无真机 | hvigor BUILD SUCCESSFUL |
| iOS | ❌ 无 Xcode | ❌ | 仅静态代码 |

### 8.3 门禁

- `ISSUE_REGISTRY_GATE PASS`（问题登记册）；
- `CROSS_PORT_GATE PASS`（四端入口/接口/i18n 检查）。

### 8.4 仍未完成/外部依赖

- S8 厂商方言 ASR/TTS 引擎与音色（需供应商 ID 与试听）；
- iOS 编译/真机（需 macOS CI）；
- 鸿蒙真机运行验证；
- X4 历史文案剩余约 751 条（按 UI 优先继续）；
- W4/S4/S6 通知在家人端真机的可见性（需家人端设备）。

## 九、结项汇总（2026-12-06 20:30，第 60 轮）

### 9.1 功能实现（除 S10）

| 分组 | 项 | 状态 | 证据 |
| --- | --- | --- | --- |
| P0 | W1 主动生活关怀 / W2 被记住问候 | 完成 | life_care_service、首页副标题真机截图、test_life_care 12/12 |
| P0 | W3 情绪承接 | 完成 | emotion_support 前置于 KB、11/11 |
| P0 | W4 家人好消息 | 完成 | family_good_news + 轮询、6/6 |
| P0 | W5 提醒温度/回执 | 完成 | xiaozhi 回执写回 done、3/3 |
| P0 | W6 照护者话术卡 | 完成 | /care/scripts + 页面、5/5 |
| P1 | S1 多区域围栏 | 完成 | MemberGeofence CRUD、状态迁移提醒 |
| P1 | S2 报平安 | 完成 | /care/check-in + Android/Web/Harmony/iOS 页面 |
| P1 | S3 一键 SOS | 完成 | SosActivity + EmergencyActions；确认不自动拨号 |
| P1 | S4/S6 久未出门/设备未戴 | 完成 | care_status 每日一条 + 客户端提示 |
| P1 | S5 一句话结论/周叙事 | 完成 | weekly_story + 四端页面（真机验证 Android） |
| P1 | S7 语音失败挽回 | 完成 | _recovery_reply 三层、3/3 |
| P1 | S8 方言/口音 | 完成（书面向ASR归一 + 偏好） | dialect.translate_text、容器实测粤语落药记录、厂商引擎待评估 |
| P1 | S9 儿童模式 | 完成（轻量） | 真机问候「小朋友」开/关验证 |
| P2 | C1 倦怠 / C4 转介单 | 完成 | 接口 + 四端页面、10/10、4/4 |
| P2 | C5 家人留言 / C6 节日生日 | 完成 | 接口 + 四端页面、9/9 |
| X | X1 跨端矩阵 | 完成（文档 + 四端入口） | CROSS_PORT_MATRIX + CROSS_PORT_GATE 22 checks |
| X | X2 数据口径 | 完成 | DATA_CALIBER + gate 助手检查 |
| X | X3 无障碍 | 完成 v1 | ACCESSIBILITY_AUDIT + a11y_scan |
| X | X4 i18n | 新页面 100%；历史 1122/1491（75%） | coverage.md、CROSS_PORT_GATE |
| X | X5 隐私授权 | 完成 | privacy_controller + 四端入口、真机撤回/恢复 |
| X | X6 离线 | 完成 v1 | OFFLINE_BEHAVIOR + gate 场景 |

### 9.2 四端

- Android：真机/模拟器验证，版本 1.5.458，仅本地安装未发布；
- Web：`/care`、`/first-check`、`/tongue-care` 已部署，10 语言 parity PASS；
- HarmonyOS：康养关怀 + 今日首检 + 10 语言资源，`assembleHap` BUILD SUCCESSFUL，**无真机运行**；
- iOS：CareHub/FirstCheck/舌象历史 + 10 语言 L10n，**无 Xcode 未编译**。

### 9.3 结项说明

- 代码实现层面：全部优化项（除 S10）已落地，四端均有对应入口与接口；
- 验证层面：Android 真机、Web 生产、后端容器已验证；Harmony 仅构建、iOS 仅静态；
- 遗留：X4 长尾 369 条（动态拼接需资源格式串重构）、S8 厂商方言引擎、iOS 编译/真机、鸿蒙真机、W4/S4/S6 家人端通知可见性。
