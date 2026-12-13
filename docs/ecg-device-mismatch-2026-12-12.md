# 心电图页「张冠李戴」修复：IZ18 用户被误报为玉成设备（2026-12-12）

## 一、结论：这是代码逻辑错误，不是设备问题

黄磊账号戴的是 **IZ18 智能戒指**，心电图页却提示
「玉成设备重连失败（code=1），请回设备页重连」。

这直接违反 AGENTS.md 的 P0 规则：**设备归属禁止张冠李戴，用户可见页面禁止写死型号**。

## 二、根因：用"不是手环"反推"玉成"

`EcgMeasureActivity.autoReconnectYcIfNeeded()` 原代码：

```java
boolean ycProfile = (profile != null && "yucheng".equalsIgnoreCase(profile.protocol));
if (!ycProfile) {
    // 老版本绑定可能把 YC 画像写成 generic_wearable；
    // 只要不是手环且已保存 MAC，仍按 YC 尝试重连。
    final String bindMac = new RingDeviceStore(this).mac();
    if (bindMac == null || bindMac.isEmpty() || WearableProfiles.isBandDevice(this)) return;
    ycProfile = true;      // ← 问题在这：IZ18 不是手环，于是被当成玉成
}
```

逻辑链条：
1. IZ18 的 profile 是 `veepoo_iz18`，protocol 不是 `yucheng` → `ycProfile = false`；
2. IZ18 不是手环（`isBandDevice() = false`），且已保存 MAC；
3. 于是 `ycProfile = true` → **把 IZ18 送进玉成 SDK 的 `reconnectDevice()`**；
4. 玉成 SDK 连不上 Veepoo 协议的 IZ18，返回 `code=1`；
5. 页面显示「玉成设备重连失败（code=1）」。

**这是"排除法推断型号"的典型错误**：设备型号必须正向确认，不能因为"不是 A"就认定"是 B"。

同一错误还出现在 `startMeasure()` 里：只要 `YCBTClient.connectState()` 残留 OK 状态，
IZ18 也会被派到 YC 采集链路。

## 三、修复内容

### 1. 新增正向判定 `WearableProfiles.isYuchengDevice()`

只有三个来源任一成立才算玉成：
- `profile.protocol == "yucheng"`
- `profile.id` 含 `yucheng`
- 设备名含 `YC` / `玉成` / `Yucheng`

并且**显式排除**：profile 是 IZ18 / C16 / CoolWear K6 时直接返回 false。

### 2. 心电图页两处入口都加了型号闸门

| 位置 | 修复 |
|---|---|
| `autoReconnectYcIfNeeded()` | `if (!isYuchengDevice()) return;` —— 非玉成设备根本不会走 YC 重连 |
| `startMeasure()` | `ycReady` 只在 `isYuchengDevice()` 为真时才探测 YC 连接态 |

这样 IZ18 用户**永远不会**再看到「玉成」字样。

### 3. 文案不再写死型号

新增 `currentDeviceLabel()`，返回当前绑定设备的真实名称（store.displayName → RingConnectionState），
缺失时回退「智能穿戴设备」。替换了以下写死点：

| 文件 | 原文案 | 现文案 |
|---|---|---|
| `EcgMeasureActivity` | 正在重新连接玉成设备… | 正在重新连接{当前设备名}… |
| `EcgMeasureActivity` | 玉成设备重连失败（code=1） | {当前设备名}重连失败（code=1） |
| `EcgMeasureActivity` | 等待玉成设备 ECG 数据… | 等待{当前设备名} ECG 数据… |
| `EcgMeasureActivity` | 正在测玉成心电… | 正在测{当前设备名}心电… |
| `EcgMeasureActivity` | 实时心电图波形（采样 N 点 · 玉成 ECG） | …（采样 N 点 · {当前设备名}） |
| `EcgMeasureActivity` | AI payload `device="Veepoo 灵动设备"` | 当前设备名 |
| `MetricDetailActivity` | IZ18 智能设备不支持体温测量… | {当前设备名} 不支持体温测量… |
| `MetricDetailActivity` | stageSource = "IZ18 光电估算" | {当前设备名} 光电估算 |
| `MetricDetailActivity` | …IZ18 不支持体温 | …部分型号不支持体温 |
| `RingConnectionState` | 设备名缺失默认 "IZ18" | 默认「智能穿戴设备」 |

## 四、全局复核结果

扫描全工程 Java 源码中用户可见的写死型号：

| 保留项 | 为什么保留 |
|---|---|
| `YuchengRingActivity` 内的「玉成」 | 这是**专门连接玉成设备的页面**，用户主动进入，名称正确 |
| `DeviceCapabilitiesActivity` 型号规格表 | 能力说明页，逐型号列出规格，属于设计意图 |
| `RingSyncManager` / `Reader` 的 `source="iz18"/"c16"` | 这些是**数据来源标记**（后端字段），不是 UI 文案 |
| `WearableProfiles` 内置 registry | 型号画像定义本身 |

**已全部清理**：所有会出现在用户界面上、且可能与实际设备不符的判断与文案。

## 五、验证

- Android 编译通过：`BUILD SUCCESSFUL`
- 逻辑验证（代码级）：
  - IZ18 用户打开心电图页 → `isYuchengDevice()` 返回 false（profile=veepoo_iz18）→ 不触发 YC 重连 → **不再出现「玉成」**
  - 玉成用户打开 → `isYuchengDevice()` 返回 true → 正常走 YC 重连

## 六、未验证（不许写成已验证）

- **未在真机上验证**（按 USB 调试规则只本地编译，未安装、未发布）。
- 需要黄磊账号装新包后打开心电图页确认：不再出现「玉成」，且页面显示当前设备名（IZ18 或自定义名称）。
- 玉成设备（YC121）本轮不在线，YC 分支的回归未实测。

## 七、教训（写进规则）

**型号推断必须是正向确认，禁止用"排除法"**：
"不是手环 → 是玉成" 这种写法在任何设备增多后都会失效。
本次已把 `isYuchengDevice()` 作为唯一判定入口，后续新增设备型号时只需扩展它。
