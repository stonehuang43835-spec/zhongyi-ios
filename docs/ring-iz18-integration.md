# IZ18 智能戒指对接参数与跨端方案（2026-11-25）

> 依据附件 `IZ18-parameter(1).xlsx`（中文/EN 两页）整理。
> 结论先说：**Android / iOS 可对接；纯血 HarmonyOS Next 按厂商参数“不支持”，要满足“任何移动端”必须先拿到 BLE 协议或鸿蒙原生 SDK。**

## 1. 产品身份

| 项目 | 参数 |
|---|---|
| 型号 | IZ18 智能戒指 |
| 方案商 APP | G Band |
| 主控 | Nordic 54L15，RAM 256KB / ROM 1.5MB |
| 兼容系统 | iOS 13.0+、Android 8.0+、HarmonyOS 5.0 以下；**纯血鸿蒙不支持** |
| 外观材质 | 钛合金 |
| 颜色 | 黑 / 金 / 银 |
| 尺寸 | 宽 8.0mm，厚 2.8mm；7–13 号 |
| 重量 | 戒指 4.5g；含包装 10g |
| 防水 | 5 ATM |
| 蓝牙 | BT 6.0，有效距离 5–10m |
| 工作温度 | 0–50℃；充电 0–40℃ |
| 湿度 | 工作 10–90%RH，存储 5–90%RH（不凝结） |

## 2. 传感器与电池

| 项目 | 参数 |
|---|---|
| 加速度传感器 | 明镐 DA267 |
| 心率 PPG | 聚飞 RA3220P ×2 PD |
| ECG/PPG/SpO2 | TI 4950；ECG 采样率标称 500MHz（需向厂商确认实际数据率/单位） |
| 电池类型 | 聚合物锂电池 |
| 戒指电池 | 15–28mAh |
| 充电仓电池 | 200mAh |
| 充电 | 戒指：充电仓磁吸；充电仓：Type-C |
| 充电时间 | ≤1 小时 |
| 续航 | 4–7 天 |

## 3. 健康与运动功能

### 3.1 健康监测
- ECG 心脏功能，支持 32 类心电诊断风险评估
- EDA 皮电（GSR）：皮肤含水量、情绪、皮质醇、交感神经活跃度、抑郁风险评估
- 日常活动：计步 / 卡路里 / 距离
- 全天睡眠监测
- 全天心率
- 全天血氧（0–24）
- 夜间睡眠呼吸暂停
- 全天 HRV
- 0–7 点洛伦兹散点图
- 全天压力
- 全天血压
- 全天体温
- 全天梅脱（MET）
- 全天血糖
- 全天身体成分
- 全天血液成分

> 血压、血糖、身体成分、血液成分、ECG 诊断属于健康管理参考，不能作为临床诊断依据；上线必须加免责声明并确认厂商数据来源/精度。

### 3.2 ECG 32 类
1. 停搏/心脏停搏
2. 心律不齐
3. 心动过缓
4. 心动过速
5. 房性早搏
6. 三联律
7. 二联律
8. 室性早搏
9. 心房扑动
10. 阵发性室性心动过速
11. 阵发性室上性心动过速
12. 交界性早搏
13. 心房肥大/扩大
14. 心室颤动
15. 心室扑动
16. 心房颤动
17. 心肌梗死（损伤型）
18. 心肌梗死（缺血型）
19. 心肌缺血
20. 心室肥大
21. 房性逸搏
22. 室性逸搏
23. 交界性逸搏
24. 心肌梗死（坏死型）
25. 三度房室传导阻滞
26. 二度房室传导阻滞 II 型
27. 二度房室传导阻滞 I 型
28. 一度房室传导阻滞
29. 预激综合征（WPW/WPF）
30. 左前分支传导阻滞（LAFB）
31. 右束支传导阻滞（RBBB）
32. 左束支传导阻滞（LBBB）

### 3.3 运动模式
12 大类，最多可选 147 种：

- 跑走 6：户外跑、健走、跑步机、室内步行、越野跑、竞走
- 骑行 4：户外骑行、室内骑行、山地骑行、小轮车
- 户外 11：登山、徒步、定向越野、攀岩、钓鱼、打猎、滑板、轮滑、跑酷、沙滩车、越野摩托
- 室内 24：椭圆机、划船机、爬楼机、踏步机、动感单车、室内健身、混合有氧、交叉训练、健身操、团体操、搏击操、力量训练、踏步训练、核心训练、柔韧训练、自由训练、HIIT、瑜伽、普拉提、体操、单杠、双杠、战绳、拉伸
- 舞蹈 16：广场舞、交际舞、肚皮舞、芭蕾、街舞、尊巴、拉丁、爵士、嘻哈、钢管舞、霹雳舞、民族舞、现代舞、迪斯科、踢踏舞等
- 搏击 12：拳击、摔跤、武术、太极、泰拳、柔道、跆拳道、空手道、自由搏击、剑术、柔术、击剑
- 球类 30：足球、篮球、排球、乒乓球、网球、羽毛球、棒球、垒球、橄榄球等
- 水上 9：划船、帆船、皮划艇、赛艇、龙舟、桨板、室内冲浪、漂流、滑水
- 冰雪 13：双板、单板、高山滑雪、越野滑雪、滑冰、冰壶、雪车、雪橇等
- 休闲 12：呼啦圈、飞盘、飞镖、风筝、拔河、踢毽子、电竞、漫步机等
- 棋牌 5：国际象棋、跳棋、围棋、桥牌、桌游
- 其他 5：跳绳、射箭、马术、爬楼、驾车

### 3.4 社交/预警/关爱
- 遥控拍照
- 经期跟踪（APP）
- 微信运动
- 久坐提醒
- 心率过高警报
- 运动达标提醒
- SOS
- 亲友关护（G Band 支持）

## 4. 与现有后端指标体系的映射

现有 `/api/v1/devices` 配对 + `/devices/ingest` 通用上报已经可承载戒指数据，任何移动端只需产出同一份 JSON。

| IZ18 数据 | 后端 metric_type | 单位 | 现状 |
|---|---|---|---|
| 心率 | `heart_rate` | bpm | 已有 |
| 步数 | `steps` | count/步 | 已有 |
| 卡路里 | `active_energy` | kcal | 已有 |
| 距离 | `distance` | m/km | 已有 |
| 睡眠 | `sleep` | h/min | 已有 |
| 血氧 | `spo2` | % | 已有 |
| 血压 | `blood_pressure` | mmHg | 已有 |
| 体温 | `temperature` | °C | 已有 |
| 压力 | `stress` | score | 已有 |
| 血糖 | `glucose` | mmol/L | 已有 |
| HRV | `hrv` | ms | 本次补全 |
| EDA/GSR | `eda` | µS | 本次补全 |
| 梅脱 | `met` | MET | 本次补全 |
| 体脂率 | `body_fat` | % | 本次补全 |
| 肌肉量 | `muscle_mass` | kg | 本次补全 |
| 体水分 | `body_water` | % | 本次补全 |
| 骨量 | `bone_mass` | kg | 本次补全 |
| 蛋白质 | `protein` | % | 本次补全 |
| 基础代谢 | `bmr` | kcal | 本次补全 |
| 内脏脂肪 | `visceral_fat` | level | 本次补全 |
| 睡眠呼吸暂停 | `sleep_apnea` | events/h | 本次补全 |
| 运动模式 | 事件/活动记录 | — | 待协议 |
| ECG 32 类 | ECG 会话 + 分类结果 | — | 待协议/新表 |
| 洛伦兹散点图 | ECG/HRV 派生 | — | 待协议 |
| 血液成分 | 需明确字段 | — | 待厂商定义 |

## 5. 跨端架构（确保“任何移动端”）

正确做法不是三端各接 G Band SDK，而是：

```text
iOS / Android / HarmonyOS 原生 BLE
        ↓ 本地解析为统一指标
POST /api/v1/devices/{id}/ingest  (X-Device-Token)
        ↓
后端 wearable_metrics / 汇总 / 目标 / 问询上下文
        ↓
PC / 移动端 / 康养师端同一份数据
```

现有后端能力：

- `POST /api/v1/devices` 创建/配对
- `POST /api/v1/devices/pair` 换 ingest token
- `POST /api/v1/devices/ingest` 批量上报
- `GET /api/v1/members/{id}/wearables/summary`
- 已有去重、目标联动、可穿戴摘要注入问询

关键：**BLE 数据采集在客户端，统一上报协议在后端。**

## 6. 最大阻塞：纯血鸿蒙

附件明确：

```text
HarmonyOS 5.0 以下 【纯血鸿蒙不支持】
```

当前我们的 HarmonyOS App 是纯血 HarmonyOS Next（ArkTS/ArkUI），因此：

- 不能直接使用 G Band Android SDK
- 不能依赖 WebView/H5
- 没有官方 HarmonyOS Next SDK 的情况下，无法保证戒指在鸿蒙上可用

“任何移动端都可以”在当前厂商支持下**无法成立**。

## 7. 必须向厂商索取

1. **BLE GATT 协议文档**
   - Service UUID / Characteristic UUID
   - 配对/绑定/鉴权流程
   - 指令包格式、分包/重包、CRC/加密
   - 实时心率/血氧/HRV/EDA/ECG 数据包格式
   - 历史数据拉取协议
   - 时间同步、电量、固件版本、SOS/提醒下发
2. 或 **原生 SDK**
   - Android AAR
   - iOS Framework
   - **HarmonyOS Next ArkTS/HAR 或 C API**
3. ECG 原始波形/诊断结果接口，及 32 类结果的字段定义
4. 数据精度、采样率、校准说明
5. 医疗合规/免责声明要求
6. 厂商授权、SDK 分发许可、隐私协议

没有 1 或 2，任何“鸿蒙已支持”的说法都是假实现。

## 8. 分阶段落地

### Phase 1：协议/账号准备
- 拿到协议或 SDK
- 确认 G Band 账号体系是否必须
- 确认 IZ18 广播名、MAC/序列号规则

### Phase 2：后端
- 已补 metric 白名单（HRV/EDA/MET/体成分等）
- 新增 ECG 会话表/API（raw waveform + 32 类结果 + 免责声明）
- 数据入库/汇总/趋势/问询摘要

### Phase 3：Android / iOS
- 原生 BLE 扫描、配对、鉴权、历史同步
- 实时心率/血氧/ECG 页面
- 后台断线重连、电量、SOS

### Phase 4：HarmonyOS
- 仅在拿到 ArkTS/HAR 或 BLE 协议后实施
- 用 `@kit.ConnectivityKit` BLE 扫描/GATT
- 与 Android/iOS 共用同一上报 API

## 9. 当前结论

- Android/iOS：可按厂商 SDK/协议推进
- HarmonyOS：**厂商参数明确不支持纯血鸿蒙，需先补协议/SDK**
- 后端通用 ingestion 已具备；本次已补 IZ18 指标类型
- 客户端真实接入必须等 BLE 协议/SDK，不能用假数据或本地模拟冒充


## 重要更新：厂商官方 SDK 已确认支持纯血鸿蒙

用户提供 SDK 组织：

```text
https://github.com/HBandSDK
```

仓库：

| 平台 | 仓库 | 说明 |
|---|---|---|
| Android | `Android_Ble_SDK` | 原生 Android BLE SDK |
| iOS | `iOS_Ble_SDK` | 原生 iOS BLE SDK |
| HarmonyOS | `HarmonyOS_BLE_SDK` | **HarmonyOS 5.0+ / target 6.0.2 的 HAR** |
| uni-app | `uni-appSDK` | 跨端方案，但本项目不使用 WebView/uni-app |
| 微信小程序 | `WeChat_Mini_Program_Ble_SDK` | 小程序方案 |

### 已下载并验证
- `veepoo-vpble-sdk-1.2.8.har`（约 4.1MB）
- 文档：`docs/hb-sdk/docs/QUICKSTART.md`、`INTEGRATION.md`、`PERMISSIONS.md`、`API.md`

### 集成进度
- HAR 放入：
  ```text
  hardware/harmonyos/LingdongKangyang/entry/libs/veepoo-vpble-sdk-1.2.8.har
  ```
- `entry/oh-package.json5` 增加：
  ```json5
  "@veepoo/vpble-sdk": "file:libs/veepoo-vpble-sdk-1.2.8.har"
  ```
- 已执行 `ohpm install`
- `EntryAbility` 已初始化 `VPBleSDK`
- 已申请蓝牙 + 定位权限
- HarmonyOS `BUILD SUCCESSFUL`

### 结论修正
附件写的“纯血鸿蒙不支持”只适用于原 G Band APP；**Veepoo 官方 HarmonyOS BLE SDK 支持 HarmonyOS 5.0+**，因此纯血鸿蒙可以通过原生 HAR 接入，不需要 WebView。

仍需厂商确认：
1. IZ18 是否为 Veepoo 兼容设备（广播厂商 ID `0xF8F8`）
2. IZ18 的具体固件能力位与授权（ECG/血糖/血压等）
3. SDK 商业授权与再分发许可

下一步：
- 扫描 `0xF8F8` → `processScanResults`
- `connectDevice` 完成 GATT/MTU/订阅/密钥认证
- 读取电量、日常数据、心率/血氧/ECG/HRV/EDA
- 映射到现有 `/devices/{id}/sync`


### HarmonyOS 戒指页面已接入（构建通过）

- `services/RingSdk.ets`：扫描、连接、断开、电量、今日健康数据
- `Index.ets` 新增 `ring` 页面和设置入口：
  - 扫描 `0xF8F8`
  - 设备列表
  - 连接 / 断开
  - 显示电量
- 已通过 `ohpm install`，HAR 依赖可编译
- HarmonyOS `BUILD SUCCESSFUL`

注意：还没有真实 IZ18 设备联调；且需确认 IZ18 是 Veepoo 兼容设备。

### 戒指页面多语言
- 新增 `ring_*` 资源：标题、扫描/断开、扫描中、未发现、连接失败、已连接、已断开、提示、未命名
- 7 语言：base / en_US / th_TH / vi_VN / id_ID / ms_MY / fil_PH
- `Index.ets` 戒指页面改用 `$r('app.string.ring_*')`
- HarmonyOS `BUILD SUCCESSFUL`


## 厂商授权更新（用户转述，2026-11-25）

用户转述厂商回复：

> SDK 这些是免费的，不用授权。

免费常规功能：

```text
心率
计步
睡眠
血压
血氧
运动
血液 / 身体成分 / 血糖校准
ECG 获取数值
```

结论：
- 上述常规功能不再按“需另外购买授权”处理
- 连接 SDK 的密钥认证仍由 `connectDevice` 内部完成
- Android/HarmonyOS 系统蓝牙/定位权限仍需申请
- 仍需真实 IZ18 设备验证连接、数据字段和精度
- 高端/扩展能力是否收费以厂商最终书面说明为准


## 免费指标读取（HarmonyOS）

`RingSdk` 新增：

```text
readFreeMetrics(): Promise<RingFreeMetrics | null>
```

返回：

```ts
steps / distanceM / caloriesKcal
heartRate / systolicBP / diastolicBP
spO2 / ecg
```

戒指页面连接后显示：

```text
steps · bpm
BP / SpO2 · ECG
```

构建：
```text
BUILD SUCCESSFUL
```

注意：数据来自 `HealthService.getHealthData` 当天 5 分钟分片；仍缺真实 IZ18 验证。

## Android 真机联调结果（2026-11-26，最终 1.5.43）

真机：Samsung SM-S9280（S24 Ultra，Android 16，ADB `R5CY92FPJMR`）
设备：IZ18 戒指，广播名 `IZ18 · Veepoo`，地址 `EA:53:FE:52:50:28`。

- **1.5.40**：点击 IZ18 / 按 MAC 连接立即闪退，logcat 根因
  `IncompatibleClassChangeError: McuMgrOtaManager$vp_a implements non-interface class FirmwareUpgradeCallback`
  （mcumgr 兼容桩把 interface 写成了 class）。
- **1.5.41**：按 vpprotocol AAR 字节码重写 13 个 mcumgr 兼容类型后，真机
  `connectState code=0 → notifyState=0 → confirmDevicePwd(0000) → write response=0 → onPwdDataChange
  (CHECK_AND_TIME_SUCCESS, 设备编号 8602, 版本 00.12.00)`，崩溃消失。
- **1.5.43**：修复扫描回调泄漏与状态覆盖；IZ18 在扫描停止后自动置顶（不再需要滚几十屏），
  连接成功后状态稳定显示「玉成戒指已连接（Veepoo）」。

完整证据与复现命令：`docs/android-iz18-real-device-verify.md`。
截屏：`docs/android-iz18-scan-1.5.43.png`、`docs/android-iz18-connected-1.5.43.png`。

下一步：密码校验成功后读取电量/心率/血氧/睡眠/步数并映射到 `/api/v1/devices/{id}/ingest`。

## Android 读数与后端上报（2026-11-26，1.5.46）

- 读取方式：`readBattery → readSportStep → readSleepData → readOriginDataSingleDay(whichDay=0,position=1,watchDay=3)`，
  用官方 v2 Demo 的 `IOriginData3Listener` 拿 5 分钟原始数据/半小时聚合/血氧/HRV；全程串行，密码校验完成后才发指令。
- 真机可读：电量 94%、步数 665、心率 74、血压 117/84、血氧 97%、HRV 55ms；睡眠、体温当前无数据。
- 后端链路：登录态 `POST /api/v1/devices` → 免登录 `POST /devices/pair` 换 `ingest_token` →
  `POST /devices/ingest`（X-Device-Token）；token 失效用 `POST /devices/{id}/sync` 兜底。
- 累计型指标（步数/能量/距离）只报当日增量；二次同步幂等（inserted=0/duplicates=4，steps_total 不翻倍）。
- 后端核验记录：`_scratch/iz18_1546_verify.txt`；截屏：`docs/android-iz18-sync-1.5.46.png`。
