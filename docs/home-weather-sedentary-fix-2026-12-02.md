# 久坐提醒按实时步数判定 + 首页天气穿衣卡（Android 1.5.382）

日期：2026-12-02 · 版本：Android 1.5.382 / versionCode 416 · 仅模拟器 adb install，**未发布**

## 一、问题与根因

用户反馈：黄磊中途已经走动，App 仍提示“已连续坐 120 分钟”；要求提醒前参考真实步数、主动刷新设备数据，步数没变化才提醒。

根因有两层：

1. **步数活动信号只覆盖手环**：`RingReader.finish` 只在 `bandMode`（C16）时调用
   `RingDeviceStore.saveDayTotals`，IZ18 戒指与玉成 YC 的步数变化不会写入 day totals，
   `SedentaryReminder.onWearableDaySteps` 根本不会触发。
2. **提醒前不刷新**：`SedentaryReminder.check` 只读本地 `last_movement`；自动同步最长 5–10 分钟一次，
   手机步数传感器在无 `ACTIVITY_RECOGNITION` 权限/手机不在身边时也拿不到活动，于是走动后计时不重置。

## 二、修复

### 1. 所有设备保存当日步数（活动信号）

- `RingReader.finish`：`steps >= 0` 时对所有设备 `saveDayTotals`；戒指热量/距离未知存 `-1`，不伪造 0。
- `YuchengRingReader.parseSport`：按本地日期累计今日运动段步数/热量，写 day totals。
- `RingDeviceStore.saveDayTotals` 会触发 `SedentaryReminder.onWearableDaySteps`。

### 2. 提醒前强制刷新（pending 状态机）

`SedentaryReminder.check`：

1. 达到 60 分钟阈值（08:00–21:30、未 snooze、未在 60 分钟重复窗口）时，先记录基线
   （`last_movement`、设备当日步数、手机步数）并 `RingAutoSync.syncNow(force)`，本轮**不提醒**；
2. 后续 tick 评估：
   - `last_movement` 更新，或设备步数增加 **≥10 步**，或手机步数增加 **≥5 步** → 取消提醒、重置计时；
   - 等待 ≥90s 且同步已结束（或等待 ≥180s 兜底）仍无变化 → 才发通知 + TTS；
3. `onMovement` / `debugSetLastMovement` 清空 pending；关闭久坐开关也清空。

阈值调整：`onWearableDaySteps` 由“≥1 步”改为“≥10 步才算起身”（避免设备微动清零 60 分钟计时）；
手机 `onStepCounter` 改为“≥5 步”。

### 3. 验证日志（模拟器 debug）

```
SedentaryReminder: pre-refresh: request device sync before remind inactiveMin=70 wearable=-1 phone=-1
SedentaryReminder: pre-refresh: waiting for device sync before remind waitedMs=58897 syncRunning=false wearable=-1->-1
SedentaryReminder: pre-refresh: no step change after 118903ms (71min inactive), remind now
SedentaryReminder: sedentary notification sent: 久坐提醒
```

把 `ring_device` 的 `day_steps_total` 从 100 改到 150 后重启：

```
SedentaryReminder: pre-refresh: movement detected, reminder cancelled movement=...->... wearable=100->150 phone=-1->-1
```

## 三、首页天气穿衣卡

位置：首页问候头与 AI 康养 hero 之间（`fragment_home.xml` → `cardHomeWeather`），即「康养准则」之前。

### 数据源（均无需 API Key）

| 数据 | 来源 | 说明 |
|---|---|---|
| 城市 | IP 定位 `whois.pconline.com.cn/ipJson.jsp`（GBK）→ 档案 `profile.basic_info.city` → 本地缓存 | 无需定位权限 |
| 天气 | Open-Meteo `api.open-meteo.com/v1/forecast` | 当前/体感/湿度/风/降水/今日最高最低 |
| 空气 | Open-Meteo `air-quality-api.open-meteo.com` | PM2.5/欧洲 AQI，可选，4s 超时 |

### 刷新节奏

- 每天 **06:00** 后第一次打开或后台巡检刷新（`HomeWeather.refreshIfDue` + `HealthMonitorService.tick`）；
- 其余时间用缓存；`HomeFragment` onResume 与 5 分钟轮询只重渲染；
- 失败保留旧缓存，10 分钟后重试；从未成功则隐藏卡片（不显示错误占位）。

### 穿衣建议（`WeatherAdvice`）

- 基础：按体感温度 7 档（很冷/冷/偏凉/凉爽/舒适/偏热/炎热）；
- 附加最多一条：雨雪 > 大风（≥29 km/h）> 温差 ≥8° > 空气差（AQI≥100 或 PM2.5≥75）；
- 个性化：高血压（含高温变体）/ 心脏 / 呼吸 / 关节风湿 / 糖尿病 / 阳虚怕冷 / 阴虚内热 / 年龄 ≥65；
  无档案或档案无有效数据时不显示个人提示，不编造。

### Geocode 坑

Open-Meteo 直接查“中山市”会命中湛江下辖的同名村庄（21.31,110.57），必须先去掉“市/地区/盟”后缀，
再按 `population` 取最大结果，才能得到中山市（22.52,113.38）。

### 模拟器实测

- 首页显示：`中山市 阴 28° / 体感 31°C · 最高 29° / 最低 19° · 空气 轻度污染 / 穿衣建议 / 更新于 14:09`；
  截图 `_scratch/home_clean.png`。
- 把缓存 `at` 改成昨天 05:00 后打开首页：日志 `HomeWeather: weather updated city=中山市 ...`，证明 6 点后自动刷新；
- 天气缓存 `home_weather.xml` 中 `city=中山市`、`lat=22.52306`、`lon=113.37912`。

## 四、限制 / 待办

1. **未接真机**：本轮 `adb devices` 为空，戒指（IZ18）/YC 真实步数链路未真机复测；需真机确认
   `saveDayTotals` 后的 `onWearableDaySteps` 增量与久坐取消日志。
2. 天气为外部公开 API（Open-Meteo / pconline），国内网络失败时卡片隐藏；如需国内稳定性，后续可加后端天气代理与缓存。
3. 天气卡目前**仅 Android**；Web / HarmonyOS 未接入，i18n 也未补这两端。
4. 模拟器 system process 偶发 ANR（`Process system isn't responding`），非 App 崩溃，真机不受影响。
5. 本版本仅模拟器 `adb install`，未执行发布脚本、未改线上版本清单。

## 五、复测命令

```powershell
$env:ADB_LIBUSB='1'
$adb='D:\tools\android-sdk\platform-tools\adb.exe'
# 首页天气
& $adb logcat -d -s HomeWeather:*
# 久坐（需在 08:00–21:30）
& $adb shell am force-stop com.lingdong.kangyang.voice
& $adb shell am start -n com.lingdong.kangyang.voice/.MainActivity --ei debug_sedentary_minutes 70
& $adb logcat -d -s SedentaryReminder:*
```
