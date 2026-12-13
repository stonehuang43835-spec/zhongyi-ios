# 智能穿戴设备连接/绑定/解绑不稳定 —— 全链路诊断（2026-12-13）

> 触发：用户反馈四类症状——
> ① 连接成功但不自动进入「我的设备」；② 进了但没改名称；
> ③ 解绑了还在「我的设备」；④ 明明有电、设备正常，但「附近的设备」里找不到。
>
> 本文是**只读取证 + 根因定位**，先给定论与可落地方案；未改动业务代码（改动需你确认后再动手）。
> 核查范围：`YuchengRingActivity`、`WearableDeviceList`、`RingDeviceStore`、`RingSyncManager`、
> `RingAutoSync`、`DevicesActivity`、`RingDeviceRestore`、`WearableProfiles`，以及后端
> `device_service` / `device_friendly_name` / `device_unbind`。

---

## 0. 结论先行：这不是"代码写得糙"，是**同一个事实存了 5 份，且没有单一写入口**

| 症状 | 直接原因 | 根因 |
|---|---|---|
| ① 连上却不在「我的设备」 | 「我的设备」只显示 `device_id` 非空的记录；`device_id` 由**上报时才绑定**（`RingSyncManager.routeSync` → `bind()`）产生 | **"连接"与"绑定"是两条互不保证的链路**：先把设备连上，再靠一次成功上报"顺带"绑定。上报被判跳过/失败，设备就永远不进「我的设备」 |
| ② 进了但没改名 | 名称取自本地 `RingDeviceStore.display_name`，只有 `pair()` 返回 `display_name` 时才写；后端 `friendly_name`（"黄磊的智能手环"）**客户端从未主动拉取** | 后端有 `POST /devices/{id}/refresh-name` 与 5 分钟刷新窗口，**Android 一次都没调用**；名称只在绑定的那一瞬间取一次 |
| ③ 解绑了还在列表 | 两个解绑入口各写一套清理：戒指页 `YuchengRingActivity.doUnbindRing`、设备页 `DevicesActivity.finishUnbind` | **清理逻辑重复实现**，且依赖 `WearableDeviceList.remove(mac)`；`mac` 取不到时静默跳过（`if (!boundMac.isEmpty())`），记录留在列表里 |
| ④ 有电却扫不到 | 扫描有 13 秒硬超时（`scanHandler.postDelayed(this::stopStandardScan, 13000)`），且 `seen` 集合按 MAC 去重、**一次扫描只认第一个结果** | 设备若在 13 秒后才广播（深度休眠设备尤其明显），本轮就永远看不到；`seen` 还会把"第一次扫到但名称为空"的结果锁死，后续带名称的广播被丢弃 |

**一句话**：状态有 5 份副本（`RingDeviceStore` / `WearableDeviceList` / 后端 `member_devices` /
`DeviceIdentity` / `RingConnectionState`），每份各有各的写入时机，谁都不是"真相"，
所以任何一步没走到，界面就与事实不一致。

---

## 1. 五份状态副本与写入者（冲突的来源）

| # | 存储 | 关键字段 | 谁写 | 谁读 |
|---|---|---|---|---|
| 1 | `RingDeviceStore`（SharedPreferences 扁平） | `device_id` `ingest_token` `mac` `profile_id` `display_name` | 连接流程、`saveBinding`、`saveProfileId`、`saveDisplayName` | 几乎所有页面、`RingAutoSync` |
| 2 | `WearableDeviceList`（同文件多设备快照） | 上述字段的**拷贝** + `member_id` `bound_at` | `RingDeviceStore` 每次 save 都 `capture()`（8 处） | 「我的设备」列表、自动同步选设备 |
| 3 | 后端 `member_devices` | `status` `external_id` `device_meta.friendly_name` `device_pwd` | `POST /devices`、`/devices/pair`、`/devices/{id}/sync`、`unbind` | Web / Harmony / iOS / ESP |
| 4 | `DeviceIdentity`（按 MAC 分槽） | `platform` `profile_id` `name` | 连接/绑定时写 | 密码判定、平台识别 |
| 5 | `RingConnectionState` | `lastMac` `connected` | 连接/断开 | 自动同步、设密页 |

**设计缺陷**：1 与 2 是"同一份数据的手工镜像"，`capture()` 在 8 个地方被调用，
每处都带着"当前 store 是不是这台设备"的隐式假设。代码里已经为此打过 3 次补丁：

- `WearableDeviceList.capture()` 有 `sameDevice` 判断（REC-028，防身份张冠李戴）；
- `ensure()` 里专门修 `generic_wearable` 覆盖问题；
- `pruneByMember()` 在每次渲染前裁剪（换账号场景）。

**补丁越多，说明这个结构越不该存在。** 每次新增"设密/解绑/切换"入口，都要记得同步 5 份状态，
漏一处就产生你看到的那种"时好时坏"。

---

## 2. 逐症状取证

### 2.1 症状①：连上却不进「我的设备」

`YuchengRingActivity.renderSavedDevices()`（判断是否入列表的唯一位置）：

```java
if (!WearableDeviceList.isBound(record)) continue;   // isBound = device_id 非空
```

`device_id` 的唯一来源是 `RingSyncManager`：

```java
private static void routeSync(...) {
    if (!store.deviceId().isEmpty()) { ...ingest/sync... }
    else { bind(app, mac, metrics, callback); }        // ← 只有走到这里才会 pair 出 device_id
}
```

而 `bind()` 的前置条件在 `sync()` 开头：

```java
if (metrics == null || metrics.length() == 0) {
    post(callback, cb -> cb.onError("没有可上报的数据"));   // ← 直接 return，不绑定
    return;
}
```

**结论**：只要"这次读到的指标"为空或被 `MetricContract.sanitize` 全部过滤掉，
就**永远不会绑定**，哪怕蓝牙连得好好的、密码也校验通过了。
C16 这类只出步数/心率、且睡眠要单独读的设备，很容易碰到"这次没有可用指标"。

另外还有一道闸：

```java
if (bound.isBound() && boundMac != null && !boundMac.equalsIgnoreCase(mac)) {
    finishError(... "当前账号已绑定其他设备，请先在设备页解绑后再同步");
}
```

**当前账号只要还挂着另一台已绑定设备（哪怕是 revoked 残留），新设备就永远绑不上。**
你库里同一个成员名下有 4 条 IZ18 记录（含 revoked），正好命中。

### 2.2 症状②：进了「我的设备」但名称为空/没更新

- 名称写入只有两处：`RingSyncManager` 里 `store.saveDisplayName(serverDisplayName)`（仅 `pair` 时），
  以及扫描时 `WearableDeviceList.ensure(..., name)`（仅 K6 分支）。
- 后端 `device_friendly_name.build_friendly_name()` 会生成「黄磊的智能手环」，
  接口 `POST /api/v1/devices/{id}/refresh-name` 也存在（`device_controller.py:400`），
  **但 Android 侧 grep 结果为 0 次调用**。

**结论**：名称是"绑定那一瞬间的快照"。之后成员改名、或绑定那次拿到的是 `generic_wearable`
的后端名，就一直是旧的/空的，用户看到"没改名称"。

### 2.3 症状③：解绑后仍在「我的设备」

两个入口，两套清理：

| 入口 | 清理动作 |
|---|---|
| `YuchengRingActivity.doUnbindRing` | `RingConnectionState.clear` → `RingDeviceStore.clearBinding()` → `WearableDeviceList.remove(mac)` → `DeviceIdentity.clear` |
| `DevicesActivity.finishUnbind` | 先从**列表响应**里反查 `external_id`，再 `WearableDeviceList.remove(boundMac)`；查不到就 `if (!boundMac.isEmpty())` **静默跳过** |

关键顺序问题：`RingDeviceStore.clearBinding()` 会 `prefs.edit().clear()`，
**清空了扁平 store**；如果此时 `WearableDeviceList.remove()` 用的 mac 不是来自用户点的那台，
或者 `devices` 数组里没匹配到 `device_id`，删除就被跳过 —— 列表里那条记录原封不动。

**结论**：解绑的"删除"是**尽力而为**，没有失败提示，也没有兜底（比如按 MAC 全表扫描再删）。

### 2.4 症状④：有电却在「附近设备」找不到

```java
private void startStandardScan() {
    ...
    standardScanner.startScan(standardCallback);
    scanHandler.postDelayed(this::stopStandardScan, 13000);   // ← 13 秒硬超时
}
```

```java
private void handleStandardResult(ScanResult result) {
    String mac = result.getDevice().getAddress();
    if (mac == null || !seen.add(mac)) return;   // ← 同一 MAC 只处理第一次
    String name = result.getScanRecord() == null ? null : result.getScanRecord().getDeviceName();
    ...
    if (matched.generic) return;                 // ← 未识别到内置画像就整条丢弃
}
```

三个独立死穴：

1. **13 秒窗口**：深度休眠设备常在 15–30 秒后才广播，本轮必然空手（登记册 `REC-030` 已记录该硬件特性）。
2. **`seen` 只认第一次**：第一包若名称为空（很常见，厂商把名字放在 scan response 里），
   就 `matched.generic` → `return`，**后续带名字的包全被 `seen` 挡掉**，永远出不来。
3. **`matched.generic` 直接丢弃**：不做"未知设备也列出来"的兜底，用户看到的是"什么都没有"。

---

## 3. 优化方案（按性价比排序）

> **2026-12-13 实施状态**：3.2（绑定解耦）、3.5（解绑清理）、3.6（扫描鲁棒性）与新增的
> 「协议名不是型号特征」（WEAR-015）已落代码并 `assembleDebug` 通过；3.3/3.4 未做；
> **真机复测未完成**（验证到一半 USB 设备被拔出）。详见 §6。

### 3.1 结构层：把"我的设备"变成**只读后端**，本地列表降级为缓存

现状是"本地列表为主、后端为参考"，导致五份状态互斗。建议反转：

```
权威源：后端 GET /api/v1/devices?status=active   （含 display_name / friendly_name）
本地：WearableDeviceList 只做"离线缓存 + 未同步操作队列"
连接：连接成功 → 立即 PATCH /devices/{id} 或 pair（不等指标）
```

**好处**：解绑后列表以后端为准，天然不会"还在"；改名以后端 `friendly_name` 为准，
5 分钟窗口自动刷新（后端已有 `refresh_friendly_names()`，客户端只要读 `display_name`）。

### 3.2 绑定与连接解耦（修症状①）

现在"必须读到指标才绑定"是错的设计。改成：

- 密码校验成功 → **立即绑定**（`POST /devices` + `/devices/pair`），指标稍后上报；
- 指标为空时只影响"数据"不影响"归属"。

代码落点：`RingSyncManager.routeSync()` 拆成 `ensureBound()` 与 `pushMetrics()` 两步，
`readAndSync()` 在连上后先调 `ensureBound()`。

### 3.3 消除"其他设备已绑定"的误拦（症状①的另一半）

`sync()` 开头那道 `boundMac != mac` 的拦截，应改为**只对 `status=active` 的设备生效**，
并对同成员下的 `revoked` 残留自动忽略（现在库里就有 4 条 IZ18 残留正是这么来的）。

### 3.4 名称刷新（症状②）

两处最小改动：

1. 绑定成功后与每次进入设备页时，调 `POST /devices/{id}/refresh-name`，把返回值写回
   `RingDeviceStore.saveDisplayName()` 与 `WearableDeviceList`；
2. 列表渲染时若本地名为空，直接展示后端 `display_name`（现在只在 pair 那次取）。

### 3.5 解绑清理收口（症状③）

抽一个**唯一**的清理入口，两个页面都只调它：

```java
WearableBinding.teardown(Context ctx, String mac, String clearResult)
  ├─ RingConnectionState.clear
  ├─ RingDeviceStore.clearBinding（仅当扁平 store 的 mac == 目标 mac）
  ├─ WearableDeviceList.remove(mac)   ← 找不到时按 MAC 大小写/格式再扫一遍
  ├─ DeviceIdentity.clear(mac)
  ├─ DevicePwdStore.clear（仅 cleared）
  └─ 返回 true/false，失败要提示而不是静默
```

现在的问题是"两个入口各写一遍"，下次加第三个入口又会漏。

### 3.6 扫描鲁棒性（症状④）

三处最小改动，都不改变现有交互：

1. **超时 13s → 25s**，并在超时后**保留已扫到的结果**（现在 `stopStandardScan` 只是停扫描，列表保留，这点是对的）；
2. `seen` 改成 `seen.put(mac, name)`：同名 MAC 再次到达且**这次有名字**时，**允许更新那一行**（而不是丢弃）；
3. `matched.generic` 时不再直接 `return`，改为"列在最后并标未识别"，或至少提供「显示全部蓝牙设备」开关。

### 3.7 文档与门禁

- `hardware/android/wearable/AGENTS.md` 增加一节「状态归属单一入口」，明确：
  **后端是归属真相，本地只是缓存；任何新页面不得自写解绑清理**。
- 建议新增门禁 `release_gate_wearable_state.py`，静态检查：
  ① 是否新增了 `WearableDeviceList.remove` 之外的删除逻辑；
  ② `routeSync` 是否仍以"有指标"为前提绑定；
  ③ 是否出现新的 `device_id` 本地判定分支。

---

## 4. 与现有登记册的关系

| 已有条目 | 覆盖情况 |
|---|---|
| `REC-014` | 已修"解绑后列表不消失"（`WearableDeviceList.remove` 按 MAC 精确移除），**但没解决两个入口重复实现** |
| `REC-028` | 已修"身份张冠李戴"，属于同一结构病的补丁 |
| `REC-030` | 已记录"IZ18 深度休眠不广播"，本诊断的症状④第 1 点与其同源 |
| `WEAR-001` | 断连后自动同步被新鲜度跳过 —— 与症状①同族（连接与绑定/同步耦合） |

**建议新登记**：`WEAR-011`（绑定依赖指标导致连上也不进列表）、
`WEAR-012`（名称不刷新）、`WEAR-013`（解绑清理双实现）、
`WEAR-014`（扫描 13s 窗口 + seen 锁死 + generic 丢弃）。

---

## 5. 核查边界

- 本文为**静态阅读 + 代码取证**，未在真机上复现全部四条（本轮只有三星手机，C16/IZ18 均在休眠不广播）。
- 后端 `friendly_name` 与 `refresh-name` 存在性已核对代码，**未实测接口返回**。
- 3.x 的改造方案尚未实施；实施前建议先做 3.5（解绑收口）与 3.6（扫描三条），
  这两项改动小、风险低、能立刻消掉用户最能感知的两个症状。

---

## 6. 本轮已实施的改动（2026-12-13）

### 6.1 已落代码

| 项 | 文件 | 改动 | 对应症状 |
|---|---|---|---|
| 绑定与连接解耦 | `RingSyncManager` | 新增 `ensureBound()`：只建归属、不依赖指标；`bind()` 指标为空时不再发空 ingest，直接回 `onSynced("设备已绑定，等待读取数据")` 并复位 `syncing` | ① 连上不进「我的设备」 |
| 连上即绑 | `YuchengRingActivity` | 新增 `ensureBoundThenRead(mac)`，在**密码校验通过后**立即调用；Veepoo 与无密码机型两条分支都接；绑定失败也继续读数并在状态栏说明 | ① |
| 解绑清理兜底 | `DevicesActivity` | **先取 mac 再 `clearBinding()`**（原顺序反了，兜底永远拿不到值）；列表快照找不到时用该值兜底；拿不到时记 warn 而非静默 | ③ 解绑后仍在列表 |
| 删除匹配兜底 | `WearableDeviceList.remove()` | 精确匹配失败时再按"去分隔符"比较（`41421DC09CBA` ↔ `41:42:1D:C0:9C:BA`）；增加 not-found 日志 | ③ |
| 扫描窗口 | `YuchengRingActivity` | 13s → **25s** | ④ 有电扫不到 |
| 扫描去重 | 同上 | 新增 `seenNamed`：空名首包之后，**带名的同一 MAC 允许再处理一次** | ④ |
| 型号识别 | `WearableProfiles` / `YuchengRingActivity` | `IZ18.name_patterns` 去掉 `Veepoo`；`matchScan()` 先剥 `" · Veepoo"` 再匹配；`ringName`/置顶不再用 `VEEPOO`；`veepooProfileId()` 先剥后缀 | ①②③的连带原因 |

### 6.2 关键真因：同一台设备被识别成两种型号（WEAR-015）

真机日志原样：

```text
matchScan name=Smart band          mac=41:42:1D:C0:9C:BA -> veepoo_c16   ✅
matchScan name=Smart band · Veepoo mac=41:42:1D:C0:9C:BA -> veepoo_iz18  ❌
addDevice 41:42:1D:C0:9C:BA name=Smart band · Veepoo
```

原因链：① `IZ18` 的 `name_patterns` 含 `Veepoo` 且排在 `C16` 前面 → ② 扫描回调又给设备名拼
`" · Veepoo"` → ③ 第二次匹配命中 IZ18。**于是手环显示成戒指、按戒指能力位读数、设密/解绑走错分支。**
这一条把「改名字不生效」「设密失败」「解绑走错路径」串成了同一根因。

### 6.3 验证证据

```text
gradle assembleDebug                     → BUILD SUCCESSFUL（本轮 4 次构建均通过）
ISSUE_REGISTRY_GATE                      → PASS (138 checks)
真机（三星 SM-S9280）：扫描能正常发现设备
  addDevice 41:42:1D:C0:9C:BA（C16）  界面显示 "Smart band · Veepoo / -60 dBm / 连接"
  addDevice 42:57:60:00:6B:30（QW800）界面显示 "QW800 / -64 dBm / 连接"
```

### 6.4 未完成（不得写成已验证）

- **真机复测未完成**：装机验证做到一半 USB 设备被拔出（`adb devices` 为空），
  WEAR-011/013/015 的修复**只有编译与代码推演证据，没有真机跑通证据**。
  需插回手机后重跑：连上 C16 → 看是否立即进「我的设备」→ 解绑 → 看是否立即消失。
- **WEAR-012（名称不刷新）未实施**，仍是 `open`。
- **扫描 generic 设备不展示**未改（需产品决策）。
- 用户质疑"是否该去 Git 上借鉴"：本轮已 `git log` 核对——穿戴相关只有本项目自己的 6 个提交
  （`47b24a5` / `6bac397` / `0a974b9` / `4bf753d` / `5508bfb` / `bea6cd8`），
  **没有可借鉴的上游实现**；问题出在本地状态模型设计，而不在缺少参照代码。
