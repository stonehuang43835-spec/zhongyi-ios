# 穿戴设备账号级绑定与「换新手机自动恢复」（2026-11-30）

> 用户需求：任何穿戴设备都按 **MAC 绑定账号（手机号/用户 ID）**；用户换新手机后，在新手机登录应**自动加载**之前绑定的穿戴设备。
> 本文件记录真实实现/验证；未验证项明确标注；本轮 Android 仅本地安装，未发布。

## 1. 结论

| 项 | 结果 |
|---|---|
| 服务端「MAC ↔ 账号/成员」绑定 | **本来就已具备**（`member_devices.external_id` = MAC，`member_id` → 家庭 owner account；`GET /api/v1/devices` 登录态按账号可见范围返回）→ **本轮无需改后端** |
| 新手机登录/冷启动自动加载已绑定设备 | **已实现并模拟器实测通过**（Android `RingDeviceRestore`） |
| 自动加载后能否继续同步 | 设计上：无 ingest_token 时走登录态 `/devices/{id}/sync` 兜底；**无真实 BLE 设备，端到端上报未验证** |
| 服务端删除设备后不恢复 | 负向验证通过 |
| 发布 | 未发布（1.5.278/312 本地安装；用户确认后再 bump+GATE+发布） |

## 2. 现状问题（修复前）

- 绑定时（`RingSyncManager.bind`）：密码校验成功 → 读数 → `POST /api/v1/devices`（external_id=MAC）→ `/devices/pair` 换 `ingest_token` → 只写本地 `RingDeviceStore`。
- `RingDeviceStore` 是**本机缓存**：换新手机/重装/退出重登会清空（登出 `RingSessionGuard.onLogout` 主动清）。
- `RingAutoSync` 依赖本地 `RingConnectionState.lastMac` + `isBound()`；本地为空 → 不自动连接、不自动同步；
  「我的 → 智能穿戴设备」显示「未连接设备 · 点此添加」→ **新手机上永远看不到旧绑定**（除非重新找设备手动连）。
- 旧 `isBound()` 还要求 `ingest_token` 非空 —— 即使从云端拉回 device_id，也会被判为“未绑定”。

## 3. 实现（Android-only，3 个改动点 + 1 个新类）

| 文件 | 改动 |
|---|---|
| `RingDeviceRestore.java`（新） | 登录后/回前台：本地无 device_id → `GET /api/v1/devices?status=active&limit=50&lang=<语言>`（登录态）→ 选当前成员名下、`external_id` 非空的物理设备（排除 apple_health/huawei_health/health_connect/import/webhook/manual 等导入平台）→ 恢复 `device_id/mac/member_id/display_name/profile_id` → `RingConnectionState.setRemembered(mac,name)` → 广播 `ACTION_RING_SYNCED`。失败退避 30s、服务端无设备退避 5min；不跨成员恢复。 |
| `RingDeviceStore.java` | `isBound()` 改为以 `device_id` 为准（token 只在配对时明文返回一次，换机拿不到）；新增 `hasIngestToken()` |
| `RingConnectionState.java` | 新增 `setRemembered()`：记住 MAC/名称用于静默重连，但 `sessionConnected=false`（UI 不误显示“已连接”） |
| `RingSyncManager.java` | 有 device_id 无 token → 直接登录态 `/devices/{id}/sync` 兜底；无 device_id 才新建绑定（避免换机后重复建设备） |
| `LoginActivity.java` | 登录成功、写入 member 后立即 `RingDeviceRestore.restoreAfterLogin()` |
| `MainActivity.java` | onResume：先 `RingDeviceRestore.maybeRestore()` → 成功则 `RingSessionGuard.onLogin()` 复核归属 → `RingAutoSync.maybeSync()` |

安全约束：
- 只恢复**当前登录成员**名下设备（跨成员设备不恢复：本地绑定成员与当前成员不一致会被 `RingSessionGuard` 立即清除）。
- 归属校验仍在：恢复后 `RingSessionGuard.onLogin → binding-status` 复核，`bound_to_other` 会清绑定并断开。
- 登出仍清空本地绑定；换账号不会复用旧绑定（登出清 + 只恢复当前成员名下）。

## 4. 验证（emulator-5554，1.5.278/312，本地安装）

### 4.1 测试数据准备（只用测试账号，事后已清理）
- 账号：`19900009999`（成员 `3e6b2d15-4574-41a8-b443-4026a0b79d7a`）。
- 用登录态创建并配对一台测试设备：MAC `AA:BB:CC:DD:EE:01`，device_id `7fe0ac09-3544-47ab-9c6a-e404512bc5c7`，
  `/devices/pair` 后 status=active（profile `veepoo_iz18` / type ring）。
- 后端语言参数核对：`GET /devices?lang=zh-CN` → display_name「IZ18 智能戒指」；`lang=en` → 「IZ18 Smart Ring」。
- 验证结束后 `DELETE /api/v1/devices/{device_id}`：设备已删除；测试账号回到验证前状态。

### 4.2 基线（旧 APK，无恢复逻辑）
清空本地 `ring_device.xml` / `ring_connection.xml` → 重启 App → 两个文件未重建、logcat 无 `RingRestore` → 旧版不会自动恢复（问题复现）。

### 4.3 修复后（新 APK）
清空同样的本地缓存 → 重启 App（有网），logcat：

```text
I MainActivity: onResume: schedule ring restore + RingAutoSync
I RingRestore: restore start member=3e6b2d15-… lang=zh-CN
I RingRestore: restored device_id=7fe0ac09-3544-47ab-9c6a-e404512bc5c7 mac=AA:BB:CC:DD:EE:01 name=IZ18 智能戒指 member=3e6b2d15-…
I MainActivity: ring binding restored from cloud: IZ18 智能戒指
I RingGuard: binding-status external_id=AA:BB:CC:DD:EE:01 member=3e6b2d15-…
I RingGuard: binding-status result=bound
I RingGuard: ownership verified mac=AA:BB:CC:DD:EE:01
I RingAutoSync: silent connect mac=AA:BB:CC:DD:EE:01
```

本机 prefs 重建：`device_id` / `mac` / `display_name` / `member_id`（`ingest_token` 为空，符合预期）；
`ring_connection.xml`：`last_mac` / `last_name` / `paired=true`。
UI（我的）：「智能穿戴设备 — **IZ18 智能戒指 不在身边 · 上次连接 -- · 电量未知**」（原来是「未连接设备 · 点此添加」）。
截图：`_scratch/text_audit/lead/me_ring_restored_2026-11-30.png`。

### 4.4 负向验证（服务端已删除 + 本地清空）
重启 → logcat `RingRestore: no restorable device for member=…`，本地 ring 缓存**未重建** → 以服务端为权威，不会凭空恢复已删除设备。

### 4.5 环境还原
- 模拟器 `settings get global http_proxy` → `null`，本地 CONNECT 代理已停止。
- `adb logcat -b crash -c` 已清空；安装包版本仍 `1.5.278 / 312`。
- 当前 APK SHA256：`B23B38730762691C99E7F39DB6B748191669BD17D1CF5C21FB0EC935611AA77B`。
- **未发布**：线上仍是 1.5.267/301。

## 5. 未验证 / 限制（不虚报）

1. **无真实 BLE 设备**：换机后“连接设备 → 读数 → 登录态兜底上报 `/devices/{id}/sync`”未做端到端验证；代码路径为既有兜底链路 + 本轮接线。
2. **真实“重新登录”路径未实操**：测试账号密码未知，无法登出再登录；本轮用“清空本地 ring 缓存 + 冷启动”精确模拟换机后的差异状态，`MainActivity` 恢复路径实测通过；`LoginActivity` 恢复调用为代码接线。
3. **多设备/多成员**：当前策略=恢复当前登录成员名下最近创建的一台物理设备；同一账号多台设备、或设备绑在家庭其他成员名下时，本轮不恢复（避免跨成员数据错配），如需“账号级任选设备”后续再扩展。
4. 后端未改，无需部署；**Android 需随下一版 APK 发布**（发布前 bump + GATE + 用户确认）。

## 6. 复测方法

```powershell
$adb='D:\tools\android-sdk\platform-tools\adb.exe'
# 1) 需要联网（模拟器 DNS 修复见 _scratch/emu_net/README.md）
# 2) 清空本地设备缓存，模拟换新手机
& $adb shell am force-stop com.lingdong.kangyang.voice
& $adb shell "run-as com.lingdong.kangyang.voice rm -f /data/data/com.lingdong.kangyang.voice/shared_prefs/ring_device.xml /data/data/com.lingdong.kangyang.voice/shared_prefs/ring_connection.xml"
& $adb logcat -c; & $adb shell am start -n com.lingdong.kangyang.voice/.MainActivity
# 3) 查看
& $adb logcat -d | findstr RingRestore
& $adb shell "run-as com.lingdong.kangyang.voice cat /data/data/com.lingdong.kangyang.voice/shared_prefs/ring_device.xml"
```

前提：该账号在服务端确实存在 active 绑定设备（MAC 已绑定到当前登录成员）。

## 7. 真机验证（2026-11-30 09:40–09:45，华为 CET-AL00 + 黄磊真实账号）✅

> 设备：华为 CET-AL00（序列 WWY0222A10002808，HarmonyOS 4/Android 12），app 1.5.278/312（debug，`adb install -r`，未发布）。
> 账号：黄磊（18665115332 / member 8830ddb9-8ccc-4f0c-8dcd-ba906d94e598）。
> ADB 连接注意：该机在本机需 `ADB_LIBUSB=1` 才能被 adb 识别（HDB/WinUSB 接口），详见 AGENTS.md「华为真机 ADB」。
> 初始为**新手机状态**：本地 `ring_device.xml`/`ring_connection.xml` 均为空 map；服务端已有 active IZ18 绑定
> `d17a4fe3-f12c-4b9b-b39a-c5904a062df1`（MAC `EA:53:FE:52:50:28`，last_sync 00:06Z）。

1. **自动恢复 + 实连 + 读数上报：通过。** 冷启动 logcat：
   `RingRestore: restored device_id=d17a4fe3… mac=EA:53:FE:52:50:28` → `RingGuard: binding-status result=bound`
   → `RingAutoSync: silent connect` → `connectState code=0 / notifyState=0 / pwd CHECK_AND_TIME_SUCCESS`
   → `RingReader: ready metrics=10`（电池 71%、步数 980、睡眠 6.8h、HR 68、BP 117/84、SpO2 99、HRV 77、压力 25、MET 1.0）
   → `RingSync: fallback sync via bearer → bearer sync ok inserted=3`；服务端 last_sync 更新到 01:43:53Z。
   本地 prefs 恢复 device_id/mac/display_name；UI 我的页显示「IZ18 智能戒指 已连接 · 电量 71%」。
2. **解绑：通过。** App「解绑智能穿戴设备（释放给其他账户）」→ 确认后本地 ring prefs 清空、UI「已断开」，
   服务端该设备 status=**revoked**、`?status=active` total=0。
3. **重新绑定（恢复设备可用状态）：通过。** 手动 MAC 连接 → 密码 0000 → 读数 10 项 →
   `RingSync: ring bound device_id=139a9ca6-… / ingest ok inserted=10`；新设备 active（同 MAC），旧记录保持 revoked；
   UI「智能穿戴设备已连接（Veepoo）」，档案数据更新至 09:44。
4. crash buffer 为空；最终账号恢复为「已绑定 + 可同步」状态。
5. 证据目录：`_scratch/real_device/evidence_20261130_0941/`（`evidence_summary.md`、`logcat_stream.txt`、
   各阶段 uiautomator dump、截图、服务端设备列表前后 JSON）。

## 8. 2026-11-30 追加：解绑 IZ18 → 连接 C16（真机验证）

> 设备：华为 CET-AL00（黄磊账号）；C16 = 扫描名「Smart band · Veepoo」，真实 MAC `41:42:1D:C0:9C:BA`。
> 证据：`_scratch/real_device/evidence_20261130_0957_c16_connect/`（含 evidence_summary.md）。

1. **IZ18 解绑（PASS）**：App 内解绑 → 本地 ring 缓存清空、服务端两条 IZ18 记录 revoked、active=0。
2. **后台清理 C16 旧绑定（PASS）**：C16 原绑定在 Harmony 测试账号「誉倩」（member `01ce5996…` / device `bd553d69…`），
   黄磊连接时被绑定安全校验拦截（bound_to_other）。用该测试账号登录后 `POST /devices/unbind-external`
   → released=1、binding-status=unbound、该记录 revoked。**未使用真实用户账号造数据。**
3. **C16 连接 + 自动绑定 + 上报（PASS）**：扫描 → Smart band → 密码 0000 → 读数 10 项 →
   `RingSync bind model=C16` → 服务端 active 设备 `a6e07c54…`（C16/veepoo_c16/band），ingest inserted=10。
   实测：电量 88–89%、步数 452、睡眠 6.9h、心率 73、血氧 98%、HRV 60、压力 12。
4. **C16 换新手机恢复（PASS）**：清本地 ring 缓存 → 冷启动自动恢复 C16（display=C16 智能手环、profile=veepoo_c16、
   token 为空）→ 自动连接 + 上报；UI「C16 智能手环 已连接 · 电量 88%」。
5. **本轮兼容修复（代码）**：
   - `RingSyncManager`：绑定型号/名称按实连设备推断（不再写死 IZ18），配对后保存后端 display_name/profile_id；
   - `WearableProfiles.supports`：**设备真实能力位优先**（bp/temp/hrv/stress/met），解决同型号不同固件与静态 profile 登记不一致；
   - `WearableProfiles.applyAuthoritative`：优先按设备名/MAC 匹配型号，已有后端显示名不被短标签覆盖；
   - `YuchengRingActivity`：连接名/扫描页文案不再写死「IZ18」。
   - 实测该 C16 能力位：bp/HRV/stress SUPPORT、temperature UNSUPPORT，与旧 static profile 的 C16 假定相反 → 以设备为准。
6. 最终服务端（黄磊）：唯一 active = C16（`a6e07c54…`），IZ18 均为 revoked；誉倩账号该记录 revoked。
   crash buffer 空；app 1.5.278/312 debug 仅 adb 安装，**未发布**（线上 1.5.267/301）。

## 9. 2026-11-30 追加：C16 数据抓取准确性改造
- 用户反馈「各项指标不准确、走路步数不准」。根因：C16 误用 IZ18 origin 估算位（血压/HRV/压力）、心率取历史半小时值、
  步数基线不区分设备（IZ18→C16 切换后旧基线压住新设备增量）、首页用后端日聚合导致与手环计数不符。
- 改造：手环专用链路（电量→步数→睡眠→origin 只累加步数/热量/距离→心率/血氧实时点测）+ 设备级步数基线 + 
  C16 不再上报血压/HRV/压力/MET + 首页/戒指页隐藏不适用指标、累计指标用设备当日累计。
- 真机验证：点测心率 110→115bpm、血氧 97–99%；origin 步数 657=readSportStep 657，增量 111/94 正确入库；
  上报仅 steps/energy/distance/hr/spo2；自动同步 15s（免点测）/36–40s（含点测）；crash 0。
- 详见 `docs/c16-data-accuracy-2026-11-30.md` 与 `_scratch/real_device/evidence_20261130_c16_accuracy/`。
- 待办：手机锁屏需密码，首页卡片最终截图与走路增量复验待用户解锁；后端历史脏数据（切换前旧记录）待清理/跨日滚动。

## 10. 2026-11-30 追加：C16 步数虚高（4,770）修复
- 根因：①旧增量逻辑把整日总量重复上报（IZ18 980×3、C16 452×3）→ 后端当日 sum 5,430+；
  ②后端跨设备 sum 被首页直接展示；③C16 设备自带绑定前历史（绑定时刻设备已有 452 步、前夜睡眠 6.8h，
  来自前任测试/搬运）；用户绑定后实际只走了约 200 步。
- 修复：`bound_at` 绑定时刻锚点（本机绑定写入/恢复取服务端 created_at）；绑定日只累加绑定后 origin 步数；
  绑定前睡眠不上报/不展示；RingSyncManager 每次同步用"设备当日累计 - 后端当日 sum"做校准（可为负）；
  首页/戒指页展示设备口径并隐藏不适用指标。
- 验证：10:41 自动同步 display=223/9.3/0.19，`reconcile desired=223 backendSum=223 correction=0`；
  后端当日合计 steps=223、energy=9.3、distance=0.19，与设备一致；心率点测 82bpm；crash 0。
- 说明：后端明细含负数校准条目（合计正确）；更早日期历史仍含旧数据；1.5.278/312 debug 仅 adb 安装未发布
  （SHA256 38341C1B…90F314）。详见 `docs/c16-data-accuracy-2026-11-30.md` §5 与
  `_scratch/real_device/evidence_20261130_c16_accuracy2/`。

## 11. 2026-11-30 追加：C16 全指标准确性审计（11:00–11:12）
- 发现并修复隐藏泄漏：①`RingBpMonitor` 在 C16 上执行 startDetectBP，写入 70/40、99/68 假血压（AI 综合解读因此引用）；
  ②戒指页仍显示手动血压/体温/ECG 按钮；③首页"更多"仍显示 MET/ECG；④档案页/健康状态页/设备与数据页仍展示
  血压/HRV/压力/体温/旧睡眠与后端累计值；⑤同步摘要仍带绑定前睡眠；⑥血氧点测 18s 超时太短（C16 需约 50s）。
- 修复：手环 profile 能力优先（bp/hrv/stress/met/temp 按产品能力判断，不再信 C16 反向能力位）；RingBpMonitor 手环拦截；
  所有页面按 C16 口径显示（血压 --/--、睡眠绑定前隐藏、步数/热量/距离用设备当日累计）；血氧点测 40s+手动重试；
  点测失败逐指标快照兜底且保留原测量时间。
- 真机验证：首页 心率73@11:03 / 血氧96 / 步数288 / 卡路里12 / 距离0.25 / 睡眠--；戒指页仅"心率73·血氧96"；
  档案页血压--/--、睡眠--、步数288；健康状态页仅心率/血氧/步数；设备页今日288/12/0.25、最新血压—。
  后端今日合计 steps=288/energy=12/distance=0.24；BP/HRV/stress/met 10:53/10:00/10:00/10:05 后无新写入；crash 0。
- 边界：后端历史脏数据（BP 70/40、99/68、117/84；HRV/压力/MET 旧值；绑定前睡眠）仍在库里，客户端已隐藏隔离，
  但服务端 AI 综合解读仍可能引用（实测仍提 70/40）；彻底消除需后端部署过滤/清理（当前无 DEPLOY_PASS）。
- 版本 1.5.278/312 debug 仅 adb 安装未发布（APK SHA256 B48FBA76…2D9786）。
