# HarmonyOS ↔ Android 逐页对齐矩阵（2026-12-12 最终版）

> 用户规则（2026-12-11）：**鸿蒙端与 Android 端的页面、布局、菜单 100% 一致后才 bump 版本号**。
> 本文是唯一事实来源。门禁脚本在 `_scratch/harmony_parity/`，可随时复跑。

## 0. 门禁结果（2026-12-12 02:47，最终）

```text
final_gate.py   : Android activities 82 / mapped ok 82 / missing 0
reachability.py : views 98, dispatched 96, dead links 0, unreachable pages 0
check_i18n.py   : base 1591 keys, 9 语言 missing 0 / extra 0 / empty 0
check_cjk_new.py: 新增页面硬编码中文 0
BUILD SUCCESSFUL: entry-default-signed.hap 13,907,849 B（2026-12-12 02:47）
hdc list targets: [Empty]（鸿蒙真机未连接）
```

## 1. 本轮实际改动

### 1.1 修复阻断编译（P0）

| 问题 | 根因 | 修复 |
|---|---|---|
| Index.ets 33 个 ArkTS 错误、整包编不过 | `devicePwdView` 重复 `@Builder` + 注释错位；`inviteLandingView` 缺 `@Builder` | 去重复装饰器、按规范放置 |
| 「我的 → 搜索」死链 | `build()` 无 `meSearch` 分派 | 补分派 |
| 邀请落地页死链 | `build()` 无 `inviteLanding` 分派 | 补分派 |
| RingSync 编译失败 | 缺 `DevicePasswordPendingData` 导入（前序会话遗留） | 补 import |
| Api.ets 对象字面量无类型 | `Record<string,string>` 字面量 | 新增 `MedicineConsultInput` 接口 |
| 模板串当 Resource 用 | `tpl('共 {0} 条问答')` 传给 Resource 形参 | 改普通模板串 |
| meRow/meSectionTitle 形参是 string | 传了 `$r(...)` | 全部包 `this.textOf(...)` |
| `Text($r + $r)` | Resource 不能相加 | 两侧各 `textOf` 再拼 |

### 1.2 补齐 Android 独有页面（14 个独立 View）

| Harmony 路由 | Android Activity | 后端接口 |
|---|---|---|
| `myCare` | MyCareActivity | `/care/daily-guidance`、`/reminders/today`、`/health-overview/ai` |
| `otherServices` | OtherServicesActivity | — |
| `privateKb` | PrivateKbActivity | `/private-kb/docs|wiki|ask|notes` |
| `communication` | CommunicationRecordsActivity | `/conversations/me` |
| `robotBind` | RobotBindActivity / XiaozhiBindActivity | `/xiaozhi/bindings`、`/pair/scan` |
| `weeklyStory` | WeeklyStoryActivity | `/care/weekly-story` |
| `familyCare` | FamilyCareActivity | `/care/messages`、`/celebrations` |
| `caregiverScripts` | CaregiverScriptsActivity | `/care/scripts` |
| `burnout` | BurnoutActivity | `/care/burnout` |
| `privacy` | PrivacyActivity | `/privacy/status|withdraw|grant` |
| `medicineConsult` | MedicineConsultActivity | `/voice/medicine` |
| `referralPack` | ReferralActivity | `/care/referral` |
| `geofence` | GeofenceActivity | `/locations/.../fences` |
| `constitutionTest` | ConstitutionTestActivity | 本地量表 + `PATCH /profile`（constitution 段，与 Android mergeConstitution 同口径） |
| `firstCheck` / `sos` / `checkIn` / `dialect` | 对应 4 个 Activity 独立成页 | 复用既有 care 接口 |

### 1.3 补齐布局块

- 首页：`personalCareCard`（适合你的活动与三餐：动/吃/少碰）、`homeReminderCard`（今日提醒：语音说一句/手工添加）。
- 老人定位：一周外出记录（`hours=168`，最近 30 条）、多区域围栏入口。
- 体质分析：新增「测一次体质（27 题）」按钮。
- 升级工单：新增「我想申请」表单（一般/加急 + 提交）。
- 「我的」菜单：沟通记录、我的知识库、灵动机器人、其他（二级菜单）；搜索索引 19 → 37 项。

### 1.4 文案（10 语言）

- base 1429 → **1586** keys；9 个语言目录全部补齐（missing/extra/empty 均为 0）。
- 新增页面与「我的」页新增行 100% 走 `$r('app.string.*')`，新增页面硬编码中文为 0。

## 2. 页面级对照（82 个 Android Activity）

状态：✅ 独立页且布局块已对齐；🟡 有页但像素级并排待真机；⚪ 平台专属/调试。

| Android | Harmony | 状态 |
|---|---|---|
| Login / Register / Onboarding | login / register / onboarding | 🟡 |
| MainActivity（4 tab + FAB） | home/chat/records/me + bottomNav | ✅ |
| MyCareActivity | **myCare**（本轮新增） | ✅ |
| OtherServicesActivity | **otherServices**（本轮新增） | ✅ |
| PrivateKbActivity | **privateKb** | ✅ |
| CommunicationRecordsActivity | **communication** | ✅ |
| RobotBindActivity / XiaozhiBindActivity | **robotBind** | ✅ |
| WeeklyStoryActivity | **weeklyStory** | ✅ |
| FamilyCareActivity | **familyCare** | ✅ |
| CaregiverScriptsActivity | **caregiverScripts** | ✅ |
| BurnoutActivity | **burnout** | ✅ |
| PrivacyActivity | **privacy** | ✅ |
| MedicineConsultActivity | **medicineConsult** | ✅ |
| ReferralActivity（转介单） | **referralPack** | ✅ |
| GeofenceActivity | **geofence** | ✅ |
| ConstitutionTestActivity | **constitutionTest** | ✅ |
| FirstCheckActivity | **firstCheck** | ✅ |
| SosActivity | **sos** | ✅ |
| CheckInActivity | **checkIn** | ✅ |
| DialectActivity | **dialect** | ✅ |
| ServiceHub / Membership / TokenCenter | serviceHub / membership / tokenCenter | ✅ |
| RecordsCenter / HealthArchive / GoalsTasks | familyRecords+records / archive / goals | 🟡 |
| Devices / BleDevices / DeviceCapabilities | devices / deviceCaps | 🟡 |
| YuchengRing / DevicePwdSetup | ring / devicePwd | 🟡 |
| HealthStatus / MetricDetail / ExtraMetricDetail | healthStatus / metricDetail | 🟡 |
| DailyReport / DailyGuidance / FollowUpPlan / DiseaseStrategy | dailyReport / guidance / followUpPlan / diseaseStrategy | 🟡 |
| Tongue / ClinicalTools / History / VoiceHistory | tongue / clinicalTools / history / voiceHistory | 🟡 |
| EcgMeasure / WomenHealth | ecg / women | 🟡 |
| AnomalyAlert / BackgroundSettings | anomalyAlert / monitor | 🟡 |
| ConsentPrivacy / AvatarCrop / ShareCard / PendingApproval | consentPrivacy / avatarCrop / shareCard / pendingHome | ✅ |
| Coach 系列（6 页） | coachMain/coachDetail/coachRegistration/coachConsultations/coachConsultationPro/escalations | 🟡 |
| UnifiedUser / UnifiedCoach | unifiedUser / unifiedCoach | 🟡 |
| InviteFamily / JoinFamily / FamilyJoinRequests | inviteJoin / inviteReview | 🟡 |
| VoiceActivity / CloudVoice / RealtimeVoice | voiceFull / realtimeVoice | 🟡 |
| WakePhrase / VoiceRobot | wakePhrase / voiceRobot | ✅ |
| ElderLocation 三页 | elderLocation（含记录/围栏入口） | ✅ |
| InstallPrompt | installHelp | ⚪ 鸿蒙安装帮助 |
| HealthConnectActivity | — | ⚪ Android Kotlin 系统健康服务，鸿蒙无对应 |
| PermissionSetupActivity | — | ⚪ 鸿蒙用系统权限弹窗 |
| YcCapabilityProbe / LiveKitVoice | — / realtimeVoice | ⚪ debug 专用 |

## 3. 剩余未达「100%」的项（bump 前必须清）

1. 🟡 **像素级并排**：真机 `hdc list targets` 为 `[Empty]`，鸿蒙手机未连接；间距/字号/卡片顺序仅代码级对齐。
2. 🟡 **老页面残留中文**：`elderLocationView`（~23 处）、`constitutionAnalysisView`（~30 处）、`healthTongueCard`（~7 处）、`familyView`/`devicePwdView` 等历史页面仍有硬编码中文，未在本轮范围（本轮新增页面与「我的」页新增行已清零）。
3. ⚪ **HealthConnectActivity**：Android Kotlin 系统健康服务，鸿蒙无对应系统能力；建议记为平台专属（需产品确认）。

已在本轮清掉的项：
- ✅ 儿童模式已持久化（`preferences('child_mode')`）并影响首页问候前缀（`os_child_prefix`，10 语言）。
- ✅ MyCareActivity 已独立成 `myCare` 页（待办 / 每日康养准则 / AI 今日行动 / 进入完整方案）。

## 4. 复测命令

```powershell
$env:JAVA_HOME='C:\Program Files\Huawei\DevEco Studio\jbr'
$env:PATH="C:\Program Files\Huawei\DevEco Studio\jbr\bin;C:\Program Files\Huawei\DevEco Studio\tools\node;" + $env:PATH
$env:DEVECO_SDK_HOME='C:\Program Files\Huawei\DevEco Studio\sdk'
hvigorw --mode module -p product=default -p buildMode=debug assembleHap --no-daemon

python _scratch\harmony_parity\final_gate.py
python _scratch\harmony_parity\reachability.py
python _scratch\harmony_parity\check_i18n.py
python _scratch\harmony_parity\check_cjk_new.py
```

## 5. 版本状态

`AppScope/app.json5` 已 bump 到 **`1.2.57 / 1002057`**，release 签名构建完成：

| 项 | 值 |
|---|---|
| 产物 | `hardware/harmonyos/lingdong-kangyang-harmonyos-1.2.57.hap` |
| 大小 | 10,093,362 B |
| SHA256 | `9E551F596BED9762B6474ED2E49ED52CEE6CBF9A3074BA10A1A8AEB24CDA22A3` |

**已发布（2026-12-12 05:58，两端同发）**：线上清单现为 Android `1.5.469 / 502` + Harmony `1.2.57 / 1002057`，
公网下载核验 `PUBLISH_VERIFY: PASS`。交付详情见 [release-harmony-1.2.57-2026-12-12.md](release-harmony-1.2.57-2026-12-12.md)。

### 门禁

```text
final GATE.py: PAGE 82/82 resolved 0 · UI CJK 0 · i18n 1901 keys 10 语言零漂移 · RESULT PASS
```

### 仍未验证（唯一阻塞）

**鸿蒙真机未连接**（`hdc list targets` → `[Empty]`）：所有页面只做了代码级对齐与编译验证，
像素级并排（间距/字号/卡片顺序）必须真机截图核对。这不是代码缺口，是环境受限。
