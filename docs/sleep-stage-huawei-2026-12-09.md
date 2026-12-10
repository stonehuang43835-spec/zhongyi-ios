# 睡眠分期：华为手表 vs IZ18 差异与优化（2026-12-09）

## 现象

- 华为运动健康 2026-12-09 07:15：
  - 总睡眠 5 小时 52 分
  - 深睡 2 小时（34%）
  - 浅睡 2 小时 9 分（37%）
  - 快速眼动 1 小时 43 分（29%）
- 生产 `wearable_metrics` 中同成员最近一条 IZ18 睡眠：
  - 总睡眠 5.9 小时
  - 深睡 0 小时 55 分
  - 浅睡 3 小时 54 分
  - 无快速眼动字段

**总时长基本一致（5.87h vs 5.9h），但深睡/浅睡差异很大，且旧版没有 REM。**

## 原因

1. **算法不同**：IZ18（Veepoo PPG）与华为手表（PPG+加速度+华为睡眠算法）不是同一套分期模型；深睡/浅睡分钟数不能逐分钟对齐。
2. **旧 APK 未解析 REM**：`RingReader` 只有在精准睡眠曲线（SleepPrecisionData）时解析 REM；旧版本/未开科学睡眠时无 REM，`value_text` 只有深睡/浅睡。
3. **Health Connect 只导入了总时长**：`HealthConnectActivity` 原来读取 `SleepSessionRecord` 只算 `end-start`，丢弃了 `stages`，所以即使华为把分期写入 Health Connect，App 也看不到。

## 本次优化

1. **Health Connect 分期导入**
   - 新增 `SleepStageStore`：按日期缓存深睡/浅睡/REM/清醒分钟。
   - `HealthConnectActivity` 读取 `SleepSessionRecord.stages`，按 `STAGE_TYPE_DEEP/LIGHT/REM/AWAKE/OUT_OF_BED` 汇总并缓存。
2. **睡眠详情优先使用系统分期**
   - `MetricDetailActivity` 睡眠详情：
     - 有 Health Connect 分期（3 天内）时，优先展示深睡/浅睡/REM；
     - 显示「分期来源：Health Connect / 手机健康（华为等）」；
     - 无 HC 分期时回退 IZ18，来源标为「IZ18 光电估算」。
3. **差异说明**
   - 睡眠解读增加：不同手表/戒指的深睡/浅睡/REM 算法不同，数值不能逐分钟直接对比；同一设备看 7–30 天趋势更有意义。
4. **戒指页补 REM**
   - `YuchengRingActivity` 睡眠摘要增加“快速眼动”。

## 构建

- Android `assembleDebug` **BUILD SUCCESSFUL**（2026-12-09 07:46），APK 92,534,618 B，SHA256 `BE92AF62…43E6`（含连接巡检修复）。

## 怎么用

1. 华为手机：设置 → 健康连接/Health Connect，确认「华为运动健康」已作为数据源写入睡眠。
2. App：我的 → 设备与数据 → 自动同步手机健康数据 → 授权睡眠；同步后打开睡眠详情。
3. 若 Health Connect 中没有华为睡眠分期（部分华为机型不写入 HC），睡眠详情仍显示 IZ18，并明确标注“IZ18 光电估算”，不会伪装成华为数据。

## 尚未验证

- 该华为机型是否把睡眠 **stages** 写入 Health Connect，未在真机验证；只有总时长时仍只能用 IZ18。
- 未重新同步用户本人 IZ18 最新数据；DB 中样例是旧版上报，无 REM。
- 旧 APK 用户需安装本次 `BE92AF62…43E6` 才能看到 HC 分期/来源标签。
- 真机 UI 未截图验收。
