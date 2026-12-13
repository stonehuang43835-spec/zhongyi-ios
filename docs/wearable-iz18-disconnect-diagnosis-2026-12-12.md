# IZ18 周期性失联诊断（2026-12-12，WEAR-008）

> 用户问题：「黄磊戴的 IZ18，偶尔会出现无法读取数据，也找不到了，感觉手环死机一样，
> 放到充电器充电后，马上又好了，这是戒指硬件问题还是？」
>
> **结论：是设备侧（IZ18 固件）BLE 进入不响应状态，不是 App 判定错、也不是电池真的耗尽。**
> 但 App 把 5 分钟级的小断连放大成了几小时的数据空洞，这部分是我们自己的问题，已修/待修见 §4。

## 1. 直接证据：写指令返回 code=-1，重连即恢复

真机 R5CY92FPJMR（三星 SM-S9280 / Android 16），17:40–17:42 连续发生两次：

```text
17:40:29.874  RingReader: session#6 battery write failed code=-1 critical=true elapsedMs=13
17:40:29.874  RingReader: session#6 ABORT reason=write failed: battery code=-1
17:41:50.682  RingReader: session#7 battery write failed code=-1 critical=true
17:41:50.688  RingAutoSync: auto sync failed #1 ... backoffMs=120000
17:42:17.298  RingAutoSync: connection lost (dataAgeMs=360683), proactive reconnect
17:42:18.734  RingAutoSync: connectState code=0
17:42:19.298  RingAutoSync: notifyState=0
17:42:19.921  RingReader: session#8 battery write ok elapsedMs=14
17:42:22.524  RingReader: session#8 ready metrics=6
```

判读：

- `write failed code=-1` 发生在**第一条指令（读电量）**、耗时仅 11–13 ms，
  说明 **GATT 写通道已经失效**——不是超时、不是数据解析失败，是设备不收指令了。
- 同一台设备在 `connectState code=0` + `notifyState=0` 重新连接后，
  14 ms 内就 `battery write ok`、2.6 秒读完 6 项指标。
- **"放上充电器就好"** 是关键旁证：如果真是电池耗尽，充电不可能几秒内恢复通信。
  更像是固件在低电/休眠/看门狗状态下关掉了 BLE 响应，充电触发了唤醒。

## 2. 生产库证据：空洞长、且恢复后没回填

成员 `8830ddb9-8ccc-4f0c-8dcd-ba906d94e598`（黄磊，IZ18 `EA:53:FE:52:50:28`）：

| 空洞起点 | 空洞终点 | 时长 |
|---|---|---|
| 2026-12-10 10:12 | 2026-12-10 13:44 | **211 分钟** |
| 2026-12-11 11:06 | 2026-12-11 21:33 | **627 分钟** |
| 2026-12-11 21:33 | 2026-12-12 01:00 | **207 分钟** |

`device_sync_logs` 在 12-10 10:10–13:50 这个 3.5 小时窗口里只有 5 条：

```text
12-10 10:12  ins=9  ok
12-10 13:19  ins=1  ok
12-10 13:20  ins=0  error      ← 失败
12-10 13:44  ins=3  ok
12-10 13:45  ins=1  ok
```

即：**App 在这段时间几乎没成功连上过**，恢复后也没有把 10:12→13:44 的存量补回来
（恢复第一次只 `ins=3`，且是当天的口）。按天看步数也没补：
12-10 只有 2,524 步 / 22 条，而 12-09 是 4,752 步 / 52 条、12-08 是 13,859 步 / 40 条。

## 3. 为什么不是"硬件坏了"，也不只是"电池不准"

| 假设 | 证据 | 结论 |
|---|---|---|
| 电池真的耗尽 | 充电后**几秒**恢复通信；真机读到 `percent=84 isPercent=true` | ❌ 不成立 |
| App 判定错（把有电当没电） | 判定链路已改为 `WearableBattery` 五态；同一时刻重连即读到 84% | ❌ 不是主因 |
| 戒指硬件损坏 | 每次恢复后心率/血压/血氧/HRV/睡眠全部正常返回，6 项指标齐全 | ❌ 不像损坏 |
| **固件 BLE 进入不响应（低电/休眠/看门狗）** | `code=-1` 在首条指令即刻失败；重连/充电即恢复；周期性复发 | ✅ **最符合** |

## 4. App 侧放大了影响（我们的问题，必须改）

1. **重连频率不够**：失联期间只有 5 分钟一次自动重连 + 失败退避 2/5 分钟。
   设备恢复后，最坏要等下一个退避窗口才被发现。已改：断连时不受 5 分钟新鲜度门控，
   退避到期即重连（`RingAutoSync` 断连门控修复）。
2. **恢复后不回填**：IZ18 的 origin 只读 `whichDay=0`（当天），睡眠读 `{0,1,2}`。
   跨天后的空洞无法补。**待办**：确认固件是否支持 `whichDay=1/2` 回读，支持就补读并提示"已补读最近数据"。
3. **告警文案不准**：现在超 2 小时只说"检查是否没电"。
   **已改**：新增 `notifyDeviceAsleep`，直接说"设备长时间没有响应，通常是休眠了，请放上充电器 10–15 秒再取下来"。
4. **电量从未写入生产**（WEAR-007 遗留）：`device_meta` 里 `battery_percent/at/percent_mode/level/
   charging/drop_at` **全部为空**，说明新电量链路还没跑起来（需重启后端镜像才会写）。
   这会让"电量 vs 失联"的归因继续缺数据。

## 4.1 本轮已落地的修复与预防（2026-12-12 二次整改）

| # | 措施 | 代码位置 | 作用 |
|---|---|---|---|
| 1 | **快重试**：前 2 次失败改为 8 秒后重试，之后才 2min/5min 退避 | `RingAutoSync.QUICK_RETRY_MS/QUICK_RETRY_MAX` | 抓住"设备刚唤醒"的几十秒窗口；旧逻辑第一次失败就退避 2 分钟，正好错过 |
| 2 | **充电唤醒广播**：手机开始充电时立即清退避 + 强制重连 | `ChargingWakeReceiver`（新）+ Manifest 注册 | 把用户已验证的"放上充电器"变成主动恢复触发点 |
| 3 | **后台充电唤醒**：同上，已绑定 + 未连接/数据不新鲜才触发 | `ChargingWakeReceiver.onReceive` | 避免每次充电都无谓连 BLE，省电 |
| 4 | **「立即同步」清退避** | `HomeFragment` + `RingAutoSync.resetBackoffForWake()` | 用户明确要同步时，不被"刚失败过"挡住 |
| 5 | **专用休眠告警**：文案直接给"放上充电器 10–15 秒" | `WearableAlertNotifier.notifyDeviceAsleep` + 11 语言文案 | 旧文案"检查是否没电"用户不知道怎么办 |
| 6 | **恢复即清提醒** | `clearDeviceAsleep` 在同步成功时调用 | 恢复后不留残留通知 |

**注意**：`ChargingWakeReceiver` 监听的是**手机**充电，不是戒指充电——戒指没有系统广播。
但对用户来说这两个动作通常同时发生（手机和戒指一起放充电座），所以它是有效的低成本触发器。
戒指本身的唤醒仍依赖"物理放上充电座"。

## 4.2 真机当场抓到的两个自身缺陷（2026-12-12 18:30–18:38）

这轮真机测试的价值在于：**它把我们自己代码里的两个缺陷直接暴露了出来**。

### 缺陷 A：`running` 卡死 180 秒，期间完全无法同步

```text
18:27:16  syncInternal → silent connect mac=EA:53:FE:52:50:28
18:28:42  skip: busy running=true     ← 一直卡住
18:30:00  skip: busy running=true
18:31:15  auto sync watchdog timeout  ← 180s 后才被兜住
```

`connectDevice` 之后**没有任何 BLE 回调**（连 `connectState` 都没来），`running` 一直为 true。
看门狗最终兜住了，但代价是整整 3 分钟不能同步、而且每 60 秒 tick 都被 `busy` 挡掉。
这就是用户"感觉死机了"的一部分体验来源。

**结论**：`WATCHDOG_MS=180s` 对"连接无回调"这种场景偏长。真机已见 `code=-1` / `code=-2` 两种失败码，
说明设备端确实处在不同状态。**待优化**：把"连接阶段"单独设更短的超时（如 45 秒），
但必须谨慎——睡眠三读本身就需要 8–20 秒，缩短要看是否影响既有成功路径。

### 缺陷 B：快重试"只设了时间、没有真正排程"（已修复并验证）

第一版实现只在 `fail()` 里把 `nextAttemptAfterMs = now + 8000`，**却从未调用任何 postDelayed**，
于是仍要等 `HealthMonitorService` 的 60 秒 tick 才重试——"快重试"等于没做。

修复后真机闭环验证：

```text
18:36:45  watchdog timeout → quick retry scheduled in 8000ms (attempt #2)
18:36:45  connectState code=-2 → auto sync failed #2 → quick retry scheduled (attempt #3)
18:38:01  quick retry fire → syncInternal force=true → silent connect
```

`quick retry fire` 证明 8 秒后确实主动重连了。**这条是真机验证过的，不是推断。**

## 4.3 ⚠️ 重要订正：`code` 的真实含义（2026-12-12 18:47，用户提示"我离开手机范围了"）

用户一句"我是离开手机范围了"直接推翻了我原先把 `code=-2` 当成"设备休眠"的判断。
**我随即反编译 `com.inuker.bluetooth.library.Code` 拿到权威定义**：

```text
REQUEST_SUCCESS   =  0
REQUEST_FAILED    = -1     ← GATT 写失败（真正的"设备睡死"）
REQUEST_CANCELED  = -2     ← 请求被取消（用户走远 / App 被杀 / 被新连接顶掉）
ILLEGAL_ARGUMENT  = -3
BLE_NOT_SUPPORTED = -4
BLUETOOTH_DISABLED= -5
SERVICE_UNREADY   = -6
REQUEST_TIMEDOUT  = -7     ← 超时（超距常见表现）
REQUEST_OVERFLOW  = -8
REQUEST_DENIED    = -9
REQUEST_EXCEPTION = -10
REQUEST_UNKNOWN   = -11
```

**结论订正**：

- `code=-2` = `REQUEST_CANCELED`，**不是设备休眠，也不是没电**。用户离开范围就能出现。
- 真正的"设备睡死"特征是：**握手成功（`code=0`）但指令写不进去（`code=-1`，11–13ms 内失败）**。
  这与我 16:49 / 17:40 抓到的日志一致（那次确实是 `write failed code=-1`）。
- 超距更可能表现为 `REQUEST_TIMEDOUT=-7` 或长时间无回调。

**因此修了两处**：

1. 日志补上可读名称：`connectState code=-2 (REQUEST_CANCELED)`、`notifyState=... (REQUEST_SUCCESS)`。
   以后不用再反编译猜数字含义。
2. `isLikelyDeviceAsleep()` **收紧**：显式排除所有"连接阶段失败"（含 `code=-2/-7`），
   只认"已连上但 `write failed` / `读数中断`"。避免用户走远时被误弹「请放上充电器」。

> 这一条记入教训：**看到 `code=-N` 必须查常量定义，不能凭"失败=设备坏了"推断。**
> 我之前把 17:40 的 `code=-1`（真实休眠）与 18:36 的 `code=-2`（用户走远）混为一谈，
> 是这次诊断里最需要纠正的判断。

## 5. 给用户的处置建议

**先按设备侧处理（成本低、已验证有效）**：

1. 每天固定时间放上充电器 10–15 分钟（即使显示有电）——用户已证明这能立刻恢复通信。
2. 观察是否集中在**低电/长时间未佩戴/久未充电**之后；若是，基本可确认固件休眠策略。
3. 若一天内反复发生（≥3 次），把这两个值给我们：
   - 首页「数据过期」横幅的失败原因（`lastFailWhy`，现在会显示）
   - `adb logcat -d | findstr "code=-1 connection lost"` 的时间点

**再看是否需要返修**：如果充电唤醒也无效、或重连后指标缺失（不是空洞而是读不到），
那才更像硬件问题，需要联系厂商。

**厂商侧待确认（已记入 WEAR-008 待办）**：
`code=-1` 对应固件的哪个状态？是否有 BLE 休眠/看门狗超时可配置项？

## 6. 未完成

- 未做 24–48 小时连续观察以统计复发频率（需要用户配合，且当前无法在不打扰用户的情况下长期挂 logcat）。
- 未验证 IZ18 是否支持 `whichDay=1/2` 回读补洞。
- 后端镜像未重启，电量仍不会写入生产库（本轮仅只读排查，未部署）。
