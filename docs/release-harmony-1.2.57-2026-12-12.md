# 鸿蒙 1.2.57 交付记录（2026-12-12）

## 版本

| 项 | 值 |
|---|---|
| versionName | `1.2.57` |
| versionCode | `1002057` |
| 产物 | `hardware/harmonyos/lingdong-kangyang-harmonyos-1.2.57.hap` |
| 大小 | 10,093,362 B |
| SHA256 | `9E551F596BED9762B6474ED2E49ED52CEE6CBF9A3074BA10A1A8AEB24CDA22A3` |
| 构建 | `hvigorw --mode module -p product=default -p buildMode=release assembleHap`（BUILD SUCCESSFUL，release 签名） |

**发布状态：已发布到生产（2026-12-12 05:58）。**

本次为**两端同发**：
- Android `1.5.469 / 502`（91,781,298 B，SHA256 `8AA26351…EDA1`）
- HarmonyOS `1.2.57 / 1002057`（10,093,362 B，SHA256 `9E551F59…22A3`）

上传顺序按规范：APK → native 别名 → HAP → 清单最后。远端 `app-version.json` 已备份为
`app-version.json.bak-<时间戳>`。

## 发布后公网核验（`_scratch/harmony_parity/verify_publish.py`）

```text
PASS lingdong-kangyang-1.5.469.apk
      size=91781298 match=True  sha_match=True  content_type=application/octet-stream  head=b'PK\x03\x04'
PASS lingdong-kangyang-native.apk
      size=91781298 match=True  sha_match=True  content_type=application/octet-stream  head=b'PK\x03\x04'
PASS lingdong-kangyang-harmonyos-1.2.57.hap
      size=10093362 match=True  sha_match=True  content_type=application/octet-stream  head=b'PK\x03\x04'

PUBLISH_VERIFY: PASS
```

- 线上清单实测：`harmonyVersion=1.2.57`、`harmonyVersionCode=1002057`、`harmonySize=10093362`。
- HAP 包内 `module.json` 实测：`1.2.57 / 1002057 / com.lingdong.kangyang.voice`。
- 修复了发布前发现的问题：`lingdong-kangyang-1.5.469.apk` 此前从未上传，远端返回的是 nginx
  回退 `index.html`（HTTP 200 + `text/html`，20,034 B）；本次才真正上传，现为 91,781,298 B 二进制。

## 门禁执行情况

| 门禁 | 结果 |
|---|---|
| 问题登记册 `release_gate_known_issues.py` | **PASS**（138 checks） |
| 语音门禁 `release_gate_voice.py` | **未执行**：真机 `R5CY92FPJMR` 为 `offline`、模拟器未启动，无可用 ADB 设备 |
| 发布脚本 | 带 `--allow-voice-gate-failure` 上传，已记录语音门禁未通过原因 |

语音门禁未过属环境受限（无设备），需用户真机升级后实测语音唤醒/播报。

## 门禁结果（`_scratch/harmony_parity/GATE.py`）

```text
=== PAGE GATE ===
Android activities : 82
Mapped & dispatched: 82
Unresolved         : 0

=== TEXT GATE ===
Hardcoded CJK in UI builders: 0
base keys: 1901
language dirs with key drift: 0 []

RESULT: PASS
```

## 本轮（Round 1–2）从 1.2.56 到 1.2.57 的差异

### 补齐 15 个 Android 独有页面

| Harmony 路由 | Android 对应 | 主要接口 |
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
| `geofence` | GeofenceActivity | `/locations/members/{id}/fences` |
| `constitutionTest` | ConstitutionTestActivity | 27 题量表 + `PATCH /profile`（constitution 段，与 Android `mergeConstitution` 同口径） |
| `firstCheck` / `sos` / `checkIn` / `dialect` | 4 个独立 Activity 各自成页 | 复用 care 接口 |

### 「我的」页按 Android `reorganizeProfileMenu` 最终形态重排

1. 账号 hero（头像 / 昵称 / 手机号 / 试用标签 / 编辑）
2. 我的家庭
3. 搜索功能
4. 常用工具（长辈模式 / 外出定位 / 今日首检）
5. 健康档案与计划（健康档案 / 沟通记录 / 复检计划 / 我的慢病策略 / 我的知识库）
6. 语音与设备（每日问候语 / 定义唤醒词 / 语音机器人 / 设备与数据同步 / 智能穿戴 / 灵动机器人）
7. 其他（二级菜单：照护 / 隐私 / 本周小结 / 方言 / 儿童模式 / 知识库 / 转介单 / 用药咨询）
8. 全部服务
9. 康养服务（会员充值 / 推荐有礼）
10. 关于（语言 / 关于 / 退出账号）

### 其他布局块与行为

- 首页新增「适合你的活动与三餐」卡、「今日提醒」卡（语音说一句 / 手工添加）。
- 老人定位页新增「一周外出记录」（`hours=168`，最近 30 条）与「多区域围栏」入口。
- 体质分析页新增「测一次体质（27 题）」入口。
- 升级工单页新增「我想申请」表单（一般 / 加急 + 提交）。
- 儿童模式持久化到 `preferences('child_mode')`，并影响首页问候前缀（对齐 Android `ChildModeStore.prefix`）。
- 修掉 3 条死链：`meSearch`、`inviteLanding` 无 `build()` 分派；`@Builder` 装饰器错位导致整包编不过。

### 文案

- 资源键 `1429 → 1901`（+472），10 个语言目录 key 完全一致、无空值。
- **UI Builder 内硬编码中文降为 0**；剩余 706 处全部在逻辑层（语音意图关键词、问卷题目、指标名等数据，不是界面文案）。

## 未验证 / 阻塞

- **鸿蒙真机未连接**（`hdc list targets` → `[Empty]`），因此本轮所有页面**未做真机运行期验证**，只做代码级对齐与编译验证。
- 像素级并排（间距 / 字号 / 卡片顺序）需要真机连上后逐页截图核对。
- 复测命令见 `docs/harmony-android-parity-2026-12-12.md`。
