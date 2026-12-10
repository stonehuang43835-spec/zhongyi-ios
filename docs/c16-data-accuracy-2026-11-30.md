# C16 数据抓取准确性改造（2026-11-30）

> 背景：用户反馈「目前各项指标数据都不准确，特别连走路步数都不准」。
> 设备：华为 CET-AL00（黄磊账号） + C16（扫描名 Smart band · Veepoo，MAC `41:42:1D:C0:9C:BA`，profile `veepoo_c16`）。
> 证据：`_scratch/real_device/evidence_20261130_c16_accuracy/`（含 evidence_summary.md、logcat 原始日志）。

## 1. 根因（真机日志确认）

| 问题 | 根因 |
|---|---|
| 心率/血压/HRV/压力"不准" | C16 走的是 IZ18 的 origin 包链路：血压/HRV/压力是**同协议历史估算位**，C16 产品能力本就不支持；心率取到的是更早半小时聚合（槽内 hr 全 0），不是当前值 |
| 走路步数不准/不动 | ① 步数基线（`counter_date`/`steps_uploaded`）不区分设备，IZ18→C16 切换后旧基线（452/980）把 C16 当日累计压成"不增加"；<br>② 之前首页用后端日聚合（IZ18+C16 两台设备 delta 相加），与手环自身计数偏差大 |
| 体温空卡 | 该 C16 固件 `getTemperatureFunction=UNSUPPORT`、`startDetectTempture` 无回调（硬件/固件不支持） |

**关键实测**：C16 的 `readSportStep` 总步数 = origin 126 个 5 分钟包 `stepValue` 累加（657=657），说明设备计数本身正常，问题在上报/展示口径。

## 2. 改造内容（手环专用读取链路）

- `RingReader` 新增 `bandMode`（`WearableProfiles.isBandDevice`：profile=`veepoo_c16` 或名称含 C16/Smart band）：
  - 读取顺序：电量 → `readSportStep`（步数/热量/距离）→ `readSleepDataSingleDay` → origin（**只累加 step/cal/dis**）→ **实时点测**；
  - 实时点测：`startDetectHeart`（心率）、`startDetectSPO2H`（血氧）、`startDetectTempture`（体温，能力位不支持则跳过，避免厂商英文 Toast 与 18s 白等）；
  - 点测失败时用最近成功读数快照兜底（≤15 分钟），否则不上报；自动同步在 10 分钟新鲜期内跳过点测复用快照；
  - **C16 不再上报** 血压/HRV/压力/MET；metric `source` 标注 `c16`。
- 步数基线：`RingDeviceStore` 新增 `counter_mac`；换设备时重置基线并上报新设备当前累计；同设备计数回落（清零/重置）重设基线不报负数；跨天首次上报当日累计。
- 展示：首页/戒指页对 C16 隐藏血压/HRV/压力与空体温卡；首页累计指标（步数/卡路里/距离）用设备自身当日累计（`ring_device.last_read`），心率/血氧用设备实测快照。
- 诊断：slot 日志增加 step/sport/cal/dis；origin 完成日志增加累计步数/热量/距离/包数。

## 3. 真机验证（2026-11-30 10:21–10:30）

- 点测心率 **110→115 bpm**、血氧 **99%→97%**（旧链路为 origin 历史 73/98）；`source=c16`；
- origin 累计步数 **657**（126 包）= `readSportStep` 657；增量 **111 / 94** 正确入库（旧基线曾把这些压成 0 或重复累计）；
- 同步上报指标仅 `steps/active_energy/distance/heart_rate/spo2`（不再有 BP/HRV/stress/met）；
- 自动同步：测量新鲜时约 15s（只读 origin+快照）；需点测时约 36–40s；crash buffer 空；
- 本地快照：`last_read` 包含 steps/kcal/distance/heartRate/spo2,temperature=-1（无假值）。

## 4. 边界与后续

- 手机 10:33 起锁屏需密码，**首页 C16 卡片布局的最终截图 / 走路增量复验待用户解锁后完成**；代码路径已按设备实测数据验证。
- 后端历史数据：今日 IZ18→C16 切换前已入库的旧步数/血压/HRV 记录仍在（档案/详情页日汇总可能偏大），属历史脏数据，
  建议后续做只读核对后清理或等跨日滚动；C16 首页展示已改为设备累计，不受影响。
- 体温：该固件不支持，未伪造；换支持体温的 C16 批次时点测链路会自动生效。
- 版本仍 **1.5.278/312 debug，仅 adb 安装，未发布**；最新 APK SHA256 `9068E7776A3F19DDB87A487B37935B90282DAE678010971817334C260D227393`。
