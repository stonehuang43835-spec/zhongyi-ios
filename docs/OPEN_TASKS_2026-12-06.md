# 未完成事项 → 目标任务（2026-12-06 03:10 夜间执行）

> 来源：`docs/VOICE_ROBOT_RULES_MASTER_2026-12-05.md` §13 未完成事项 + 用户 2026-12-05 反馈的「老人外出定位」问题。
> 原则：只有拿到代码级/测试级/真机证据才算完成；未验证的一律写「待验证」，不写「已修复」。
> 本轮执行时间：2026-12-06 03:00–03:55（Asia/Shanghai），无人在场，无真机手机、无 DEPLOY_PASS。

## 0. 本轮环境与阻塞

| 项 | 状态 |
|---|---|
| Android 真机（R5CY92FPJMR） | **未连接**，只有 `emulator-5554`；不能做真机页面/语音验收 |
| ESP32-P4（COM4） | 已连接并在运行：应用描述 `version=2.0.51`、构建时间 **2026-12-05 21:24:24**（当前烧录版本早于 23:01 构建） |
| 后端部署 | `DEPLOY_PASS` **未设置**，本轮后端改动**无法部署到生产** |
| SD 卡/数字人资源 | 未检测到可读 SD 卡；数字人依赖 `S:/sdcard/system/emotion/{crying,happy,loving,neutral,surprised,thinking}.{eaf,sjpg}` |

## 1. P0

### 1.1 ESP32 3D 数字人 + 对话结束回康

- **已做**：`DigitalPeopleScreen` 接入语音 UI——
  - 资源就绪时，点「康」或唤醒进入 `kDeviceStateListening/Speaking` 后切到全屏数字人（`EnterVoiceUi()`）；
  - **不显示逐句文字**：`kShowTextBubbles = false`，不再创建聊天气泡，`ShowUserMessage/ShowSystemMessage` 在无气泡时直接 no-op；
  - 会话结束 `kDeviceStateIdle` 连续 6×500ms 后自动 `exit_voice_ui_locked()` 回「康」主页（`CareRingScreen::Create()`）；
  - 切屏前 `CareRingScreen::StopTimersForLeave()` 删除 500ms 定时器，避免旧 label 释放后定时器访问（历史 Load access fault 形态）。
- **编译**：`idf.py build` 成功，`build/xiaozhi.bin` = 0x688330（6.84MB）。
- **未做（阻塞）**：未烧录、未真机目视。原因：需要 SD 卡六个表情资源 + 人在现场看屏幕、对设备说话；远程无法验证。
- **交付形态结论**：ESP32-P4 无真 3D 引擎，全屏数字人 = SD 卡 EAF/SJPG 预渲染表情 + 无文字气泡，符合“预渲染数字人说话”的形态。

### 1.2 全屏数字人时返回/结束路径（所有页面返回回康）

- **已做**：数字人会话结束固定回 `CareRingScreen`；`ExitToCareRing()` 可作为其它入口的统一返回。
- **未做**：设置页/绑定页/聊天页等其它入口的返回仍各自实现，**未逐个真机验证**“绝不回出厂 App 网格”。

### 1.3 症状/受伤问题公共 KB 命中验证

- **已核对代码**：`xiaozhi_mcp._answer` 先 `_looks_like_assistant_echo` → 安全 → 提醒 → 隐式记录 → **公共 KB（`_voice_kb_context`，2.5s 超时，命中打 `public kb hit`）** → `preanswer` 个人档案 → LLM（公共 KB 在前、个人记录在后，`max_tokens=600` + `thinking disabled`）。
- **关键词**：`脚踝/脚肿/腿肿/水肿/肿/受伤/扭伤/骨折/关节…` 已在 `_looks_like_health_question`。
- **未做**：没有用真实“脚踝扭伤/皮肤瘙痒”问句触发一次生产日志；需要设备或生产 WS 环境。

### 1.4 APP 会话续聊真机验证

- **已核对代码**：`ChatFragment` 进入问询页先拉 `/api/v1/conversations/me`，按 `updated_at` 选最新且有消息的会话；`onResume` 节流刷新。
- **未做**：真机未连接，未验证“APP 已打开、ESP 后写入、回前台自动出现”。

## 2. P1

| 项 | 状态 | 证据/下一步 |
|---|---|---|
| 总.5 屏幕闪动/撕裂 | 代码已关 PPA（`enable_ppa_accel=false`，sdkconfig 已在工作区），本轮编译通过 | 未烧录观察；若仍闪改 tear mode/DSI buffer |
| 6 设置页蓝屏 | 绑定轮询懒启动改动仍在工作区 | 未真机点设置/返回/断网压力测试 |
| 7 ESP32 电量/网络入口 | 未重做（上一版设置无反应已回滚） | 需要小步重做 + 真机验证 |
| 8 舌象/穿戴纯查询过滤 | 后端排除 `local_tongue` 已核对 | Android 历史/每日档案未真机确认 |
| 9 每日档案 23:50 验证 | 本轮给 `build_daily_archive` 增加 `location` 段 | 需今晚 23:50 后核对生产 `sections` 含「外出定位」且不含舌象/数据查询/回音 |
| 10 全端回归 | 未做 | 需真机 + 人工说话，文本注入不算声学验收 |

## 3. 新增：老人外出定位（用户 2026-12-05 反馈）

现象：黄磊账户已开启外出定位，但 ① 每日记录明细没有移动记录；② 家庭成员没收到通知。

**已修（代码级）**

- `backend/app/src/service/location_insight.py`（新）：`format_location_lines()` 把当天 `member_location_records` 转成「14:05 距家约 620 米 · 小区北门（移动中）」，排序/去重/上限 12 条；`location_alert()` 只在「家内→家外（离家，high）」「家外→家内（回家，info）」产生提醒。
- `daily_report_service.build_daily_archive`：新增 `sections["location"]` 与摘要段 `【外出定位】`，并进入最终去重截断列表。
- `location_controller.create_location_record`：改用 `location_alert` 判断状态迁移；删除每 30 分钟“正在移动”刷屏提醒。
- Android `ElderLocationSync`（新）：登录/回前台按服务端 `GET /locations/members/{id}/setting` 自愈——`enabled && eligible && 成员一致` 才在本机启动采样；否则关闭。解决“创建者给老人开启、老人手机永不采样”。
- Android `ElderLocationService.schedule`：`setInexactRepeating` → `setAndAllowWhileIdle` 一次性闹钟逐次续排（Doze 下不再长期推迟）。
- Android `FamilyAlertNotifier`：首轮基线只把 30 分钟前的旧预警记为已读，最近 30 分钟仍通知（避免刚登录吞掉“刚离家”）。
- Android `HealthArchiveActivity`：每日明细新增「外出定位」栏目。
- i18n：`ui_consent_i18n.json` 9 种语言补「外出定位」。

**跨端一致性**：HarmonyOS 本来就有 `restoreElderLocationTracking()`（`Index.ets`：读 `/locations/members/{id}/setting`，enabled 就 `ElderLocationTracker.start`），本轮 Android 的 `ElderLocationSync` 与它对齐；也就是说这条链路此前只有 Android 缺“开机/回前台自愈”。

**已验证**：`_scratch/backend_fix/test_location_tracking.py` 20/20 OK；`release_gate_known_issues.py` → `ISSUE_REGISTRY_GATE PASS (28 checks)`；Android `assembleDebug` BUILD SUCCESSFUL（1.5.456 / 489）。

**已部署并生产验证（2026-12-06 07:14–07:18）**

- 后端 4 个文件已上传并重建（备份 `/opt/zhongyi-agentic/backend/_backup_20261206-070814` 与 `_backup_20261206-071308`），容器内 sha256 与本地一致，`/api/v1/membership/plans` 200，健康 `healthy`；
- worker / beat 已同镜像重建重启（每日 23:50 任务才会用新代码）；
- 容器内实测：`utc_day_bounds(2026-12-05)=(12-04 16:00, 12-05 16:00)`；`_parse_recorded_at('2026-12-05T18:21:06+08:00')=2026-12-05 10:21:06`；`format_location_lines` 输出 `18:21 距家约 24 米（移动中）`；
- **生产数据**：黄磊（member `8830ddb9`，relation=self）只有 2 条定位记录，`recorded_at` 都比 `created_at` 快 8 小时（时区 bug 实锤）；已按 `recorded_at - 8h` 修正这 2 条；
- 重建 2026-12-05 汇总后，`health_events.details.sections.location = ["18:21 距家约 24 米（移动中）"]`；
- 07:15 的新记录（1193 米）是新代码处理的，`family_alerts` 里生成了 **「老人已离家 · 距家约 1193 米」high**（旧代码只会写“正在移动”）；
- 2026-12-06 当天窗口预览：`["07:15 距家约 1193 米（移动中）"]`（今晚 23:50 自动进当天明细）。

**未验证（阻塞）**

- ~~后端**未部署**（缺 `DEPLOY_PASS`）~~ → 07:14/07:16 已部署 backend + worker + beat，见上；
- ~~Android **未安装到真机**~~ → 07:39 用 `adb install --no-streaming -r` 安装成功（1.5.456 / versionCode 489，设备 `R5CY92FPJMR`）；首次用 streaming 方式推 90MB 包会卡住并掉线，**以后真机装包用 `--no-streaming`**；
- 家庭通知端到端仍未复验（需要家庭另一成员的手机，或同账号第二台设备）；
- 历史其它日期的每日汇总未重建（只重建了 2026-12-05 用于验证）。

**真机验证（2026-12-06 07:39–07:44，设备 R5CY92FPJMR）**

- 版本：`1.5.456 / versionCode 489`；启动无崩溃。
- **每日明细**：档案 → 我的 → 历史健康档案 → 每日健康记录 → 2026-12-05「查看明细」→ 出现 **「外出定位 · 18:21 距家约 24 米（移动中）」**（截图 `_scratch/real_device/location_daily_detail_20261206.png`）。
- **服务端设置自愈**：把本机 `elder_location.xml` 的 `enabled` 改成 false、杀进程再启动 → 日志
  `ElderLocationSync: server setting enabled -> start sampling for 黄磊`，随后 `ElderLocation: location reported`，本机 prefs 被写回 `enabled=true`。
- **时区修复**：该次上报入库 `recorded_at=23:42:48.686`、`created_at=23:42:51.934`（差 3 秒=网络耗时），不再差 8 小时。
- **防刷屏**：这次上报仍在家外（1106 米），`family_alerts` 的 location 条数保持 2 条，没有重复写“离家”。
- **闹钟**：`ELDER_LOCATION_TICK` 为一次性（`repeatInterval=0`），下次 +9m38s，符合 `setAndAllowWhileIdle` 逐次续排。

## 4. 复测清单（有真机/有密码后按顺序做）

```powershell
# 1) 后端部署（需要 DEPLOY_PASS）
$env:DEPLOY_PASS='<password>'
python _scratch\deploy_backend_fix.py --files service/location_insight.py service/daily_report_service.py controller/location_controller.py service/sleep_insight.py

# 2) 回归
python _scratch\release_gate_known_issues.py
python _scratch\backend_fix\test_location_tracking.py
python _scratch\backend_fix\test_consultation_quality.py

# 3) Android 真机（只本地安装，禁止发版）
& 'D:\tools\android-sdk\platform-tools\adb.exe' -s R5CY92FPJMR install -r hardware\android\app\build\outputs\apk\debug\app-debug.apk
# 看日志：ElderLocation / ElderLocationSync / FamilyAlertNotifier
& 'D:\tools\android-sdk\platform-tools\adb.exe' -s R5CY92FPJMR logcat | findstr /I "ElderLocation FamilyAlertNotifier"

# 4) 每日明细
# 健康档案 → 每日健康记录 → 查看明细 → 应出现「外出定位」；离家/回家应各有一条家庭预警

# 5) ESP32 数字人（需要 SD 卡 + 人在现场）
# 先备份当前 app 分区：
python -m esptool --chip esp32p4 -p COM4 -b 460800 read_flash 0x200000 0x900000 _scratch\claw4_app_backup_20261206.bin
# 只写 app 分区（禁止 @flash_args：0xf00000 resources 会 24 位地址回卷）：
python -m esptool --chip esp32p4 -p COM4 -b 921600 --flash_size 32MB write_flash 0x200000 _scratch\MetalioClaw4_official\build\xiaozhi.bin
# 抓日志：python _scratch\claw4_capture.py COM4 30 _scratch\claw4_dp.log
# 预期：点「康」→ 全屏数字人、无文字气泡；说完停 3 秒 → 回「康」；无 task_wdt / Load access fault
```

## 5. 2026-12-06 08:10 用户新需求：外出定位入口拆分 + 地图轨迹（已完成并真机验证）

用户要求：①「我的」里「老人外出定位」改名「外出定位」；②点进去分「外出设置 / 外出记录」；③记录按日期、要地图轨迹（30 分钟采集、离家 100 米才采集），现在只显示距离，要能看到具体地点；④「我的」里这些行要像按钮一样有箭头和分隔线。

- **入口**：`ProfileFragment` 三行（分享/长辈模式/外出定位）统一 `icon + 标题 + 描述 + › + 分隔线`；「外出定位」→ 新增 `ElderLocationHomeActivity`（外出设置 / 外出记录）。
- **设置**：`ElderLocationActivity` 标题改「外出设置」，口径改「离开家 100 米开始采集轨迹，离开提醒半径通知家人」，字段「采集间隔」。
- **记录**：新增 `ElderLocationRecordsActivity`——日期 chips（今天/昨天/MM-dd，最近 7 天）、高德瓦片地图 + 轨迹（WGS-84→GCJ-02 纠偏，起/终/家三个点）、当天地点列表（时间 + 距家米数 + 地址）。
- **采集**：`ElderLocationService` 阈值改 `TRACK_MIN_DISTANCE_M=100`，上报前后台反查中文地址（`Geocoder`）并随记录入库。
- **地图**：`assets/elder_location_map.html` 无第三方库，手写 slippy map；瓦片 `webrd0{1-4}.is.autonavi.com`（高德，实测手机可访问；OSM 实测丢包 100%）。
- **i18n**：`ui_consent_i18n.json` 新增 23 条 × 9 语言。
- **真机**：1.5.457 / 490 安装于 R5CY92FPJMR；截图 `_scratch/real_device/profile_menu_20261206.png`、`location_hub_20261206.png`、`location_records_map_20261206.png`、`location_records_yesterday_20261206.png`、`location_records_full_20261206.png`、`location_settings_20261206.png`。**仅本地安装，未发布。**
- **地址名称**：系统 Geocoder 只到道路级（真机 feature/premises 均为 null，同一条路的所有点位都显示「港口镇港口大道辅路」，用户以为定位没动）。已改为**后端 POI 反查**（OSM Photon）：上报前取「红星美凯龙 · 广东省中山市港口镇港口大道」并入库，旧记录在记录页逐条补全；后端不可用再回退系统 Geocoder。
- **真机复验（08:42）**：新记录 `address=红星美凯龙 · 广东省中山市港口镇港口大道`；记录页 5 条分别为「万民汇MO CITY」「红星美凯龙」；截图 `_scratch/real_device/location_records_poi_final_20261206.png`。
- **POI 级名称限制**：现在用 OSM Photon（不需要 Key），POI 覆盖取决于 OSM 数据；要「丽雅花园」这类更完整的 POI 仍建议接高德/腾讯 Key（可选）。

## 6. 本轮其它发现

- **REM-003（新，2026-12-06 07:45 用户反馈）：问“还有多久到提醒”答“没有提醒记录”**。提醒本身在库（`health_tasks` d0be51ee：起床 / 2026-12-06 08:00 / pending），问题是：`xiaozhi_mcp` 只有“建提醒”分支，查询句里含“提醒我”还会被误判成又要新建；`chat_preanswer` 的待办匹配也没有“提醒/闹钟/还有多久”。已新增 `service/reminder_query.py`（查询判定 + 倒计时 + 今日列表 + 已到点），MCP 改为**先查后建**、工具描述补“已设置的提醒/闹钟”，preanswer 接同一条链路；生产实测 `_answer('现在距离提醒我起床还有多少时间')` 返回“距离今天 08:00的「起床」提醒还有 10 分钟。到点我会通知你。”。
- **REM-004（新，2026-12-06 08:00 实锤）：自定义起床提醒其实没排上**。真机 08:00 的 `ReminderAlarmReceiver` 确实响了，但 `ReminderVoiceService` 播的是“该**早餐**了”（固定康养提醒）；`health_tasks` 里 08:00 起床任务从未进入 `reminder_store`。根因：`reminder_service.list_today_custom` 用 `datetime.now()`（容器 UTC）算“今天”，本地 00:00–08:00 时 UTC 还是前一天 → `once` 类型的当天提醒被 `due_day != start.date()` 过滤。已改 `now_local()` + `matches_local_day`；修复后真机 `reminder_store` 已出现 `{kind:custom,title:起床,time:08:00}`（但今天 08:00 已过，只对明天/新提醒生效）。
- **真机提醒排程已确认**：`dumpsys alarm` 有 `RTC_WAKEUP ... tag=*walarm*:com.lingdong.kangyang.voice.REMINDER_FIRE`，`origWhen=1796515200000` = **2026-12-06 08:00:00 +08**。

- **LOC-004（新）：一天只有一条定位记录的真凶是时区**。客户端上报 `2026-12-05T18:21:06+08:00`，controller 用 `replace(tzinfo=None)` 直接当 UTC 存，`recorded_at` 比 `created_at` 快 8 小时；节流 `(datetime.now() - last.recorded_at)` 变成负数，之后每次上报都判“未到记录间隔”。生产 2 条记录全部命中该特征，已修正并部署 UTC 转换。
- **生产日志噪声**：07:16–07:38 有约 1874 条 `POST /api/v1/users/refresh 400 无效的刷新令牌`，UA 为 `sdk_gphone64_x86_64`（模拟器里的旧包，token 失效后每 3 秒重试）。已 `adb -s emulator-5554 shell am force-stop` 停掉，与后端改动无关。
- **OTA 分区不够**：`check_sizes.py` 警告 `ota_1`（0xb00000，4MB）装不下 6.84MB 的 app（overflow 0x288330）。当前 OTA 只能写 `ota_0`，真正的 OTA 升级会失败，需要重新规划分区或恢复 factory 直写流程。
- **烧录地址红线**：该工程 `@flash_args` 仍含 `0xf00000 resources`，esptool 4.8.1 是 24 位地址会回卷，**禁止整体烧录**；只允许 `0x200000` app 分区。
- **门禁跨日误报已修**：`release_gate_known_issues.py` 原来写死 `2026-12-05T04:00:00Z` 作午睡样本，跨过 12-06 00:00 后 `nap_hours=None` → 门禁 FAIL。已改为按“现在”生成当日 12:00 本地时间；同时 `sleep_insight.summarize` 增加跨零点兜底（昨天的午睡不写成“今日午睡”）。
