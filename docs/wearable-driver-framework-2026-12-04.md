# 穿戴设备统一驱动框架（2026-12-04）

## 结论

可以做到：**新 SDK 只写一个驱动适配器，所有 IZ18 规则由统一管线继承**，不再每次改页面、同步调度、校验、上报。

现在做不到的原因是三套实现各自为政：

| 设备 | 读取 | 页面 | 同步/落库 | 能力 |
|---|---|---|---|---|
| IZ18/C16 | `RingReader` | `YuchengRingActivity` | `RingSyncManager` + `RingDeviceStore` + `LocalDataDb` | `WearableProfiles` + `RingCapabilities` |
| 玉成 YC121 | `YuchengRingReader` | `YuchengRingActivity` | 同上（YC 分支） | 同上 |
| CoolWear K6 | `K6BandActivity` 内部回调 | 独立 K6 页 | **只显示，不上报/不落库** | 未进 profile/能力矩阵 |

新设备如果照现在的做法接，就会重复实现“扫描/连接/读取/页面/校验/上报/缓存”，必然每次都要改代码。

## 目标架构

```
扫描/连接/读取（SDK 差异）
        ↓
WearableDriver 适配器（每个 SDK 一个）
        ↓
canonical metrics（统一字段/单位/时间）
        ↓
WearableSyncPipeline（唯一管线）
  ├─ 范围/单位校验（MetricContract）
  ├─ RingSyncManager.sync（绑定/ingest/兜底）
  ├─ LocalDataDb 10 分钟落库
  ├─ RingDeviceStore（电量/当日累计/上次同步）
  ├─ WearableLatest / 广播刷新（5 分钟前端）
  └─ 能力矩阵/新鲜度/文案
        ↓
统一 UI（能力驱动，不再按型号写死）
```

### 驱动接口（建议）

```java
public interface WearableDriver {
    String profileId();                       // veepoo_iz18 / veepoo_c16 / yucheng_ring / coolwear_k6
    boolean matches(String name, String mac); // 扫描预匹配
    void connect(Context ctx, String mac, ConnectCallback cb);
    void disconnect();
    boolean isConnected();
    WearableCapabilities capabilities();      // 静态 profile + 连接后真实能力位
    void read(Context ctx, ReadMode mode, ReadCallback cb); // 只产出 canonical metrics
}
```

`ReadCallback` 只回传：

```java
onBattery(int percent)
onMetrics(List<CanonicalMetric> metrics, String summary)
onStatus(String message)
onError(String message)
```

`CanonicalMetric` 固定字段：`type/value/unit/measured_at/source/extra`；`type` 使用后端白名单（heart_rate、blood_pressure、spo2、hrv、stress、temperature、sleep、steps、active_energy、distance、met）。

### 统一管线负责（驱动不重复写）

- **5 分钟前端**：`RingAutoSync.maybeSync` 仍按 5 分钟触发；页面读 `WearableLatest` 不再各自缓存 10 分钟。
- **10 分钟落库**：`DataPrefetcher.maybePersistEvery10Min` 强制写 `LocalDataDb`（与前端刷新解耦）。
- **2 小时 AI 预取**：`AiSlotPrefetcher/AiSlotCache` 与设备无关，沿用。
- **绑定/恢复**：`RingDeviceStore`/`RingDeviceRestore`/`RingSessionGuard` 统一，驱动只提供 `profileId` 与设备名。
- **校验**：心率 30–210、血压、血氧、体温、HRV、压力、MET、步数增量/当日累计等，全部在 `MetricContract`。
- **上报**：`RingSyncManager.sync` 统一处理 platform/data_type/source/token/兜底。
- **UI**：`WearableCapabilities` 决定显示哪些指标/按钮；页面不再按型号写 if/else。
- **错误**：看门狗、abort、失败退避、重连都放管线；驱动只报错。

## 新设备接入清单（以后只做这 4 步）

1. 写 `XxxWearableDriver`：扫描/连接/读取，把 SDK 字段映射为 canonical metrics。
2. 在 `WearableProfiles` 加 profile：`id/display_name/match/capabilities`（名称、MAC、能力位）。
3. 注册到 `WearableRegistry`。
4. 跑统一验收：扫描→连接→绑定→读一次→5 分钟刷新→10 分钟落库→断连重连→解绑/换机恢复。

不再改：`YuchengRingActivity`、`RingAutoSync`、`HealthMonitorService`、`RingSyncManager`、`LocalDataDb`、首页/档案/健康分析页面。

## 迁移顺序（不破坏 IZ18）

1. **抽规则层**：把 `RingReader`/`YuchengRingReader` 共有的校验、`measured_at`、上报、广播抽成 `WearableSyncPipeline` + `MetricContract`；IZ18 行为不变，补回归。
2. **K6 第一个接入**：K6 只读实时数据，先经管线做校验/本地展示，确认单位和字段后再决定是否写档案；这是验证框架的最佳样本。
3. **YC 迁移**：用 `YuchengWearableDriver` 替换 `YuchengRingReader` 的页面直调；保留原协议细节。
4. **IZ18/C16 迁移**：`VeepooWearableDriver` 包装 `RingReader`，页面只依赖统一接口。
5. **统一 UI**：`YuchengRingActivity` 收敛为通用设备页，按能力渲染；K6 不再单独页。

## 边界与风险

- 各 SDK 的扫描/配网/密码/MTU/通知差异必须留在驱动内，不能硬塞进管线。
- IZ18 的 `getWear()=0`、C16 无血压/体温、K6 单位未验证等 quirks 必须用 capability/contract 表达，不能靠页面判断。
- K6 目前**没有绑定/上报**；接入统一管线前要先确认字段、单位、采样语义，避免污染健康档案。
- 这是一次结构性重构，需要真机回归 IZ18/C16/YC/K6；建议按上述顺序小步迁移，每步保留回退。

## 验收标准（与 IZ18 对齐）

- 新设备接入后，5 分钟前端刷新、10 分钟 `LocalDataDb`、2 小时 AI 预取均自动生效；
- 绑定/换机恢复/解绑走同一套；
- 指标范围/单位/时间校验与 IZ18 一致；
- 首页/档案/健康分析只读统一快照，不出现“某设备单独一套”；
- 新 SDK 的代码只新增驱动 + profile，不改公共页面/调度。

## 已落地（2026-12-04 第 1 阶段）

- 新增 `WearableDriver`、`WearableRegistry`、`MetricContract`、`WearableSyncPipeline`；
- 新增 `VeepooWearableDriver`（IZ18/C16）与 `YuchengWearableDriver`（YC121）适配器，先包装现有 reader，不改变运行行为；
- `MetricContract` 已集中指标类型/单位/范围/start_at/source 校验；
- `assembleDebug` 构建通过；现有 IZ18/C16/YC 页面尚未切换，避免未回归先改行为。

下一阶段：把 IZ18/C16 与 YC 的读取/上报切到 `WearableSyncPipeline` → K6 驱动 → 能力驱动 UI → 真机回归。

### 第 1 轮补充（2026-12-04）

- 新增 `CanonicalMetric` 类型化指标与 `WearableCapabilities` 能力视图（`WearableDriver.capabilities()` 默认实现）。
- `RingAutoSync` 的 IZ18/C16 与 YC121 后台读取/上报已切到 `WearableRegistry` + `WearableSyncPipeline`；页面内手动读取仍走原链路，等待真机回归后再切。
- 构建通过，Huawei 真机安装启动无 crash buffer；后台同步日志待有设备时抓 `WearablePipeline`。
- 下一轮：迁移 `YuchengRingActivity` 手动读取 → K6 驱动 → 能力驱动页面。

### 第 2 轮（2026-12-04）

- `YuchengRingActivity` 手动「立即读取并同步」已切到统一驱动 + `WearableSyncPipeline`：
  - IZ18/C16：`WearableRegistry.current` → Veepoo 驱动；
  - YC121：`WearableRegistry.byProfile("yucheng_ring")`；
  - 不再直接调用 `RingReader`/`YuchengRingReader` + `RingSyncManager`。
- `WearableSyncPipeline` 支持传入本次连接的 MAC，避免页面 `connectingMac` 与 `RingConnectionState` 不一致。
- 构建通过；真机安装启动，crash buffer 为空；无 IZ18/YC 在线，读取数值待真机回归。

### 发现的关键结构问题（下一步）

`RingDeviceStore` 仍是**单设备模型**：一个账号本地只保存一个 device_id/mac/ingest_token。
- 当 IZ18 已绑定时，K6 的 `RingSyncManager.sync` 会被“已绑定其他设备”拦截；K6 目前只能实时展示，不能并行同步。
- 要满足“多设备都接入统一管线”，必须先把本地绑定改为**设备列表 + active device**：
  - 每个设备独立 device_id/mac/ingest_token/profile/凭据；
  - active device 由最近活跃/用户选择决定；
  - 同步时按 driver 的 profile 路由到对应设备，不再只读单例 store。
- 这是 K6 全量同步与“多个 SDK 设备并存”的前置；下一轮先做 multi-device store，再接 K6 驱动/能力 UI。

### 第 3 轮（2026-12-04）

- 新增 `WearableDeviceList`：按 MAC 保存每台设备的完整 `RingDeviceStore` 快照 + active mac；
  - `RingDeviceStore.snapshotAll()/applySnapshot()` 支持整机快照切换；
  - capture 钩子已接入绑定、profile、显示名、同步结果、电量、当日累计、能力、last_read；
  - `RingDeviceRestore.maybeRestore` 启动时 `ensureActive`；登出/切号 `RingSessionGuard` 清空列表。
- 作用：为多设备并存/切换提供存储层，不再只有一个 device_id/token；单设备代码仍读 active 扁平 store，行为兼容。
- 构建通过，Huawei 真机安装启动无 crash。
- 下一轮：设备列表 UI（切换 active）→ K6 驱动 → 能力驱动页面。

### 第 4 轮（2026-12-04）

- 「智能穿戴设备」页新增「我的设备」列表：读取 `WearableDeviceList`，显示名称/型号/绑定态/MAC；
  非当前设备行可点击切换 active（断开当前 SDK → 应用目标快照 → 重新扫描/进入 K6 页）。
- K6 扫描到 QW800 时自动写入设备列表（未绑定记录）；K6 连接成功时也会 ensure 记录。
- 构建通过并安装真机；当前 QW800 未广播/设备列表为空，切换 UI 待有记录时做真机证据。
- 下一轮：K6 驱动（K6LiveStore → canonical metrics → pipeline）→ 能力驱动 UI。

### 第 5 轮（2026-12-04 K6 全链路）

- 新增 `K6LiveStore`：把 K6BandActivity 实时回调（心率/血氧/血压/HRV/压力/体温/步数/活动/睡眠）转成 canonical metrics，落本地快照。
- 新增 `CoolWearWearableDriver` 并注册 `coolwear_k6`；读取 K6LiveStore 快照，走 `WearableSyncPipeline`。
- 单页 K6 分支改为：ensure/activate K6 设备槽 → pipeline 上报；解决 IZ18 绑定拦截。
- 真机实测：K6 连接 QW800 后点「立即读取并同步」，后端返回“档案最新：心率 74bpm · 血氧 98% · 压力 41分 · 更新于 14:34”；
  本地 ring_device 已写入 K6 device_id（721dca25…），`wearable_device_list` 同时保存 K6 记录。
- 发现：后端 bind 返回 profile_id=generic_wearable，覆盖了本地 coolwear_k6；下一轮需要保留驱动 profile，避免能力位丢失。
- 同步成功后的设备列表刷新已补 `refreshSyncedSummary → renderSavedDevices`。

### 第 6 轮（2026-12-04）

- K6 绑定不再被后端 `generic_wearable` 降级：
  - `RingSyncManager.bind` 识别 coolwear profile，platform=coolwear、model=coolwear_k6，配对后强制保存 `coolwear_k6`；
  - `WearableDeviceList.ensure` 会把已有的 `generic_wearable` 记录修正为内置 profile；
  - K6 同步前 activate 后再次校正 active store profile。
- 能力驱动 UI：智能穿戴设备页的健康数据描述、血压/体温/ECG/生理期按钮改为 `WearableCapabilities.supports(...)`，不再按型号 if/else；
  新 SDK 只要 profile 能力位正确，按钮和描述自动出现/隐藏。
- 构建通过；K6 真机同步链路保持可用（上一轮已验证档案最新值）。
- 下一步：接入清单/自动注册、IZ18/C16/YC 真机回归、5 分钟/10 分钟/2 小时调度证据。

### 第 7 轮（2026-12-04）

- profile 增加 `driver_class`；`WearableRegistry.current` 对未注册 profile 反射实例化；
  `LingdongApp.onCreate` 调 `WearableRegistry.ensureDrivers` 做启动自检/自动注册。
  新 SDK 只需加 `XxxWearableDriver` + profile（含 driver_class/capabilities），不再改注册表。
- 新增接入清单 `docs/wearable-driver-integration-checklist.md`（4 步 + 验收 10 项）。
- 调度规则代码核对：
  - `RingAutoSync` FRESH_MS/MIN_INTERVAL_MS = 5 分钟；
  - `DataPrefetcher.DB_SAVE_MS` = 10 分钟，`maybePersistEvery10Min` force 绕过 slot 节流；
  - `AiSlotPrefetcher` 仍按 GuidanceSlot 2 小时边界预取。
- 构建通过；启动日志 `ensureDrivers profiles=… registered=…` 待设备日志刷出后补。
- 下一步：真机回归 IZ18/C16/YC/K6 + 导出 5/10/2h 日志证据。

### 第 8 轮（2026-12-04）

- 修复多设备切换丢设备：`WearableDeviceList.activate` 先 capture 当前 RingDeviceStore，再应用目标快照；
  `ensureActive` 发现已绑定但列表缺失时补 capture。
- 后端设备列表回填：`RingDeviceRestore` 在首次恢复和活跃设备检查两处 `seedDevices`，把账号下所有
  active 设备写入多设备列表（不覆盖本地 ingest_token）。
- 启动自检 `WearableFrameworkSelfCheck`：按内置 profile 打 driver/能力位/cadence（front5m/db10m/ai2h）。
- 构建通过；当前测试账号后端 active 列表只返回 K6（QW800），IZ18 未出现在该列表，因此 IZ18 真机回归待确认
  它的绑定账号/是否已解绑；K6 仍可正常同步。
- 真机日志：启动 `WearableRegistry: ensureDrivers profiles=4 registered=4`；self-check 日志待下一轮再抓。

### 第 9 轮（2026-12-04）

- 多设备前端一致性：`WearableLatest` 增加 active-source 过滤。
  - 根据当前 profile 计算 source（iz18/c16/yucheng/coolwear）；
  - 查询 metrics 改为 limit=10，优先选 source 匹配的最近一条，避免 K6 激活时首页显示旧 IZ18 的体温/血压/睡眠；
  - 缓存 key 加 source；`WearableDeviceList.activate` 清 WearableLatest/LastKnownStore。
- 账号设备核实：生产账号 active 设备列表目前只有 K6（QW800，721dca25…），IZ18 不在该账号；
  因此 IZ18/C16/YC 真机回归需先确认绑定账号/设备可用性。
- 构建通过；K6 仍可同步。
