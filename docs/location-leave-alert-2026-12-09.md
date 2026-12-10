# 老人离开家未主动提醒修复（2026-12-09）

## 现象

黄磊账号已开启外出定位：

- `family_location_settings.enabled=true`
- `notify_family=true`
- 家坐标 22.573275,113.39248
- 半径 300m
- 手机轨迹正常（当天 07:41 起已有 1187m 等记录）

但 `family_alerts` 当天没有任何 `location` 提醒，家人收不到“老人已离开家”。

## 根因

`location_insight.location_alert(prev_distance, distance, radius)` 只在
“上一条在家 → 这一条离家”的状态迁移时返回提醒。

实际轨迹服务为了省电，**离家 100m 后才开始采集**，所以当天第一条记录往往已经在外面；
再叠加“上一条记录是昨天/更早且也在外面”，`prev_distance` 和 `distance` 都在半径外，
`location_alert` 返回 `None`，后端 never 创建 `FamilyAlert`，Android 自然没有通知。

## 修复

`location_controller.create_location_record`：

1. 保持原有“在家 → 离家 / 离家 → 回家”状态迁移提醒；
2. 新增兜底：如果本次记录在半径外，且**当天还没有“老人已离开家”提醒**，即使上一条也是
   在外，也用“无基线”再判一次，创建当天第一次离家提醒；
3. 按 `FamilyAlert.title == "老人已离开家"` + 本地日界去重，同一离开段不重复刷屏；
4. 回家后再次离家，原有状态迁移仍会重新提醒。

## 生产处理与验证

- 代码已部署生产，`plans` 健康 200；
- 已核对黄磊当天实际记录：07:41 起就在外（1187m），确认这是“无在家基线”场景；
- 已为当天 07:41 的真实离家记录补发一条 `family_alerts`（title=老人已离开家，
  body=黄磊 07:41 已离开家，距家约 1187 米 · 广东省中山市港口镇港口大道辅路），
  created_at=2026-12-09 18:58（本地），供 Android 下一次轮询投递；
- 由于真机 USB 在验证时掉线（`adb devices` 为空），**Android 通知栏最终展示未完成截图验证**；
- 下一次真实离家记录会走新兜底逻辑，不再依赖上一条必须在家。

## Android 通知栏实测（2026-12-09 20:22）

真机 R5CY92FPJMR `dumpsys notification --noredact`：

```text
id=2097006356 channel=family_health_alert importance=HIGH seen=true
android.title = 家庭健康预警 · 黄磊
android.text  = 老人已离开家：黄磊 07:41 已离开家，距家约 1187 米 · 广东省中山市港口镇港口大道辅路
mCreationTime = 2026-12-09 18:58:39
contentIntent -> ElderLocationHomeActivity (requestCode=2097006356, has extras)
```

说明补发的当天 07:41 离家记录已成功投递到通知栏；点击目标为位置页。
后续自动触发仍待下一次真实离家验证。

## Android 投递链路

`RealtimeNotifyService` 启动后调用 `FamilyAlertNotifier.poll`，拉取
`/api/v1/notifications/family-alerts`，对未读项 `notifyAlert`，并通过
`NotificationRouter.forAlert` 落到位置记录页。后端不创建 `FamilyAlert` 时，这条链路
再正常也不会有通知。


## 2026-12-09 22:07 追加：第二次离家仍没有提醒

真机/生产复核：

- 当天已有一条 18:58 补发的“老人已离开家”，`_has_leave_alert_today` 会按当天去重；
- 轨迹服务只在离家 100m 后才上报，**到家时原来直接 return，不告诉后端“已回家”**；
- 用户回家后再离家，后端看到的仍是“上一条在外、这一条也在外”，
  `location_alert` 返回 None，兜底又被“当天已提醒”挡住，所以第二次离家没有通知。

### 新修复（待装 APK）

- Android `ElderLocationService`：在离家半径内也上报一次 `source=home_state` 心跳
  （只发经纬度，不反查门牌）；后端据此建立“在家”基线；
- 后端 `location_controller` 保留 `source=home_state`，轨迹列表/每日地点过滤掉这些心跳；
- 下一次“在家 → 离家”即可按状态迁移提醒，不再依赖当天是否已提醒。

APK 已构建 `3DA92F68…E015`，但安装时 USB 再次掉线（`adb devices` 为空），
**本次 APK 未安装成功**；当前手机仍运行上一版，不能把这次修复写成已生效。

当前最新轨迹 21:53 仍在外；在装着旧 APK 的情况下，回家/再离家的基线仍然缺失。
