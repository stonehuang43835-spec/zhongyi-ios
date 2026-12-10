# 玉成 YC 设备全指标核查（2026-12-01）

## 设备与 SDK 锁定

- 设备：`YC121 71F2`，MAC `C4:F7:DD:1A:71:F2`，硬件类型 `hardwareType=1`，`deviceId=147`
- 固件：`deviceVersion=0.01`，`deviceMainVersion=0`，`deviceSubVersion=1`，`uiMainVersion=2`，`uiSubVersion=130`
- 电量：`deviceInfo.deviceBatteryValue=100`
- SDK：`hardware/android/app/libs/ycbtsdk-release.aar`
  - 大小：327,979 bytes
  - SHA256：`34FE7E0922CECD60C50B9E5FF51301E074F296F754BD832E2CA7E400E0DE1C2D`
  - 锁定版本：玉成 YC Android SDK **4.0.5**（官方 Demo 的 `ycbtsdk-release-4.0.5.aar`）
- 读取链路：`YCBTClient.initClient(ctx,false,true)` + `setReconnect(true)`；连接成功后
  `healthHistoryData` 按 `Sport/Sleep/Heart/Blood/All/Body` 读取，`source=yucheng` 上报。

## 真机原始数据（2026-12-01 12:01，测试账号）

> 原始 map 已通过 `YuchengRingReader` 的 `YC raw type=...` 日志导出，下面是审计结论。

| dataType | 含义 | 本次原始值 | 结论 |
|---|---|---|---|
| 1282 | 运动历史 | 有数据时：步数 86、3 kcal、0.05 km，时间 11:30 | 步数来自 **运动历史分段**；原来用 `sportStartTime`，已改为优先 `sportEndTime` |
| 1284 | 睡眠历史 | `map=null` | 当前设备/当前佩戴阶段无睡眠记录，不能显示旧 C16 的 0.5h 午睡 |
| 1286 | 心率历史 | 85→85→62 bpm，最新 12:00 | 取最新，62 bpm |
| 1288 | 血压历史 | 98/71→97/70→96/67，最新 12:00 | 取最新，96/67 mmHg |
| 1289 | 组合数据 | HR 62、SpO2 97、体温 36.4、HRV 0、step 86，最新 12:00 | HR/SpO2/体温有效；HRV=0 不能上报；stepValue 与运动历史同源，避免重复加总 |
| 1331 | 压力/身体 | `code=-4`，无数据 | 该设备本轮无压力/身体数据，不能显示旧 C16 的 11 分 |
| `getNowStep` | 当前步数 | `code=-4` | 该固件不支持此接口，不能用它兜底 |
| `getHistoryOutline` | 历史概要 | `code=-4` | 同上 |
| `getSleepStatus` | 当前睡眠状态 | `{sleepStatus=0}` | 当前未睡眠，不代表历史睡眠 |
| `getDeviceInfo` | 设备信息 | 电量 100、firmware 0.01 | 电量已接入本地 `RingDeviceStore` |

## 发现的真实问题

1. **旧设备数据混入新设备**
   - 测试账号先绑 C16，再绑 YC 后，本地 `ring_device.xml` 仍是 C16 的 MAC/device_id/睡眠结构
     （旧 `sleep_structure total=32`、旧步数口径），首页因此显示“昨日午睡 0.5 小时”、旧 HRV/压力。
   - 已修：`RingDeviceStore.saveBinding` 在 device_id 变化时清空旧设备的
     `last_read/last_metrics/sleep_structure/day totals/counter/battery` 等口径。
   - 已修：`RingSyncManager.sync` 发现“已绑定 MAC ≠ 本次上报 MAC”时拒绝上报，避免 YC 数据写进 C16。
   - 已修：YC 连接时若本地已绑其他设备，弹框要求先解绑，不再静默混算。

2. **后端汇总把未绑定设备的历史算进来**
   - `GET /members/{id}/wearables/summary` 原本按 member 聚合全部 `wearable_metrics`，即使 C16 已解绑，
     YC 页面仍显示 C16 的 HRV/压力/睡眠。
   - 已修（代码，待后端部署）：`device_service.metrics_summary` 只取该 member **最新 active 设备**的指标；
     无 active 设备时才回退全部（兼容旧数据）。
   - 后端当前未部署；部署完成后首页/档案/健康状态/YC 页才会同步为 YC 自己的口径。

3. **扫描把 YC 误判成 Veepoo**
   - 标准 BLE 扫码后曾给设备名追加 ` · Veepoo`，YC 设备名 `YC121` 被当成 Veepoo，点击走 Veepoo 归属校验，
     出现“无法连接该智能穿戴设备/无法校验归属”。
   - 已修：扫描结果先按内置 `WearableProfiles` 匹配；匹配为 `yucheng` 时直接进入 YC 列表，不再加 Veepoo 标记。

4. **自动绑定条件**
   - 原逻辑只要发现已识别设备且当前 MAC 不同就弹框，用户已有 C16 时也会被 YC/IZ18 弹框打扰。
   - 已修：`hasBoundWearable()` 只认真实绑定（`RingDeviceStore.device_id/mac`），不再把“曾配对记住”
     (`RingConnectionState.isPaired`) 当作已绑定；只有无任何绑定设备时才自动弹框。
   - 已修：已绑定旧设备时连接新设备会弹“解绑旧设备”对话框，不再静默绑定。

## 仍待完成 / 不能声称已验证

- **睡眠**：当前设备 `Health_HistorySleep=null`、`sleepStatus=0`，没有真实睡眠样本。
  睡眠结构（深/浅/REM/清醒/入睡/醒来）只有在设备真正产生睡眠记录后才能验收；不能把 C16 的 32 分钟当 YC 睡眠。
- **步数**：已拿到 86 步/3 kcal/0.05 km 的真实样本；需要在设备走动、跨天、重启后核对
  “设备总步数 vs 后端当日 sum”，确认分段不重复累加。
- **HRV/压力**：本轮原始值 0/`code=-4`，设备当前不支持或未产生数据；页面应显示无数据，不能拿旧设备值。
- **卡路里/距离**：与步数同源，待走动样本确认单位（距离已按米→km 处理）。
- **后端**：active-device 过滤代码未部署；未部署前测试账号仍会显示旧 C16 历史。
- Android 本轮最新 **1.5.338/372**，仅 adb 安装，未发布；发布门禁需重新跑。

## 复测命令

```powershell
# 原始 SDK map
adb logcat -b main -c; adb logcat -b main -d | findstr YuchengRingRead

# 本地绑定快照
adb shell run-as com.lingdong.kangyang.voice cat shared_prefs/ring_device.xml

# 后端汇总是否只含 active 设备
curl.exe --resolve tend.ldityun.com:443:43.142.53.224 "https://tend.ldityun.com/api/v1/members/<member_id>/wearables/summary?days=1"
```

## 自动绑定真机验收（2026-12-01 12:17）

1. 解绑 YC，本地 `ring_device.xml` 清空。
2. 重新进入设备页并扫描；8 秒后弹出“选择要绑定的智能穿戴设备”。
3. 弹框列表实际显示：
   - `Smart band · Veepoo` / `41:42:1D:C0:9C:BA`
   - `YC121 71F2` / `C4:F7:DD:1A:71:F2`
   - `IZ18 · Veepoo` / `EA:53:FE:52:50:28`
4. 选择 YC 后自动连接并绑定新 device_id `4a22bd3f-ad3e-4ef8-ad2b-e80819e823d1`，
   `profile_id=yucheng_ring`，上报 `inserted=7 duplicates=0`。
5. 说明：当前测试环境同时有 C16/IZ18 广播；真实用户只保留 YC 时只会出现 YC 一项。
6. 自动弹框只在本地无真实绑定设备时出现；已有绑定时不弹，连接新设备会提示先解绑。

## SDK 构建锁版验证

`gradle verifyYcSdk` 已验证：AAR SHA256 必须等于
`34FE7E0922CECD60C50B9E5FF51301E074F296F754BD832E2CA7E400E0DE1C2D`，不一致构建失败。

## 本设备快照优先（1.5.338/372）

- YC 页 `refreshSyncedSummary` 在 YC profile 下优先展示 `last_metrics`，格式“设备最新：…”。
- 真机显示：`步数86步 · 活动3kcal · 距离0.05km · 心率62bpm · 血压96/67mmHg · 血氧97% · 体温36.40℃ · 电量100%`。
- 首页 `filterHomeSummaryForCurrentDevice` 按 `types[*].last_device_id` 过滤，并用 `injectLocalYuchengMetrics` 补本设备数据；真机首页心率 62、血压 96/67。
- **仍未解决**：首页问候/AI 时段建议由后端 `/daily-care/morning`、`/daily-guidance` 生成，仍可能显示旧 C16 的“昨日午睡 0.5 小时”；必须部署 active-device summary 过滤后修复。
- 设备当前无睡眠/HRV/压力有效数据；睡眠必须隔夜佩戴，步数必须走动后复测；未完成前不能锁定“全部指标已验证”。

## YC121 能力位实测（2026-12-01 13:24，1.5.350）

`YuchengCaps` 真机日志：

```text
sleep=true step=true heart=true bp=true spo2=true hrv=false temp=true ecg=true ecgDiag=true
```

- **HRV 该机固件明确不支持**（`hrv=false`），不能用“没数据”判断为异常，也不应继续做 HRV 验证。
- 压力/Stress 没有对应 YC 能力位，原始 `code=-4`，按不支持/无数据处理。
- 睡眠、ECG 能力位为 true。
- 13:00 本机快照：心率 144bpm、血压 113/83mmHg、血氧 91%、体温 36.8℃、步数 86 步（12:00 样本）；这些是设备原始快照，尚未与临床设备对照校准。
- ECG：启动 `EcgYc start code=0`；当前收到的回调只有 `type=788` 接触状态（曾出现 `EcgStatus=0→1`），尚未收到 `Real_UploadECG` 波形。已补“戒指戴在一只手指上，另一只手指按住外侧金属电极”的提示；需要按此姿势复测。

## ECG 波形真机通过（2026-12-01 13:27，1.5.352）

根因：`RingAutoSync` 在 ECG 测量期间仍可能后台连接/发命令，打断 ECG 实时流。`EcgMeasureActivity.onResume` 现在调用 `RingAutoSync.setRingPageVisible(true)`，测量期间让自动同步让路；`onPause` 恢复。

真机日志与 UI：

```text
EcgYc start code=0
EcgYc real type=788 map={EcgStatus=0...}
EcgYc real type=788 map={EcgStatus=1...}
EcgYc real type=1541 map={code=0, data=[...nonzero adc...], dataType=1541}
EcgYc adc chunk=58 samples=928
```

页面显示：

```text
ECG 接触状态 1 · PPG 0 · 请另一只手指贴紧戒指外侧保持不动
实时心电图波形（采样 928 点 · 玉成 ECG）
```

结论：**YC ECG 波形链路已真机跑通**。仍需继续做：波形质量/心率算法、YC AI 诊断（`AITools`）接入、停止/超时/报告同步；不能把“有波形”写成“诊断已通过”。

## ECG 波形 + AI 结果代码（1.5.353）

- `stopYcEcg` 在 `appEcgTestEnd code=0` 且有采样时调用 `AITools.getAIDiagnosisResult`。
- 结果展示心率、`qrstype` 节律提示、房颤提示，并明确“仅作趋势参考，不能替代医院心电图与医生诊断”。
- 本轮 1.5.353 已构建安装；AI 结果尚未真机跑满 3000 点验证，不能算通过。
- 仍然：ECG 波形已实测 928 点；AI 诊断待有足够采样后复测。





