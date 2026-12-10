# 老人外出定位（2026-12-05）

## 需求口径

- 年龄门槛可配置（默认 65，范围 0–120）；达到门槛的成员可开启。
- 家庭创建者或老人本人可设置：
  - 家庭位置（经纬度 + 地址）
  - 提醒半径（默认 300 米）
  - 记录并提醒家人 / 关闭
- 记录间隔可配置（默认 30 分钟，范围 10–120）；离开家庭位置且手机在移动时：
  - 写入 `member_location_records`
  - 写一条 `family_alerts`（alert_type=location），家庭其他成员的现有家庭预警轮询/通知链路会弹出
- 关闭后停止本机记录，不再提醒；历史记录保留。

## 后端

新增：

- `app/src/model/location_models.py`
  - `family_location_settings`
  - `member_location_records`
- `app/src/controller/location_controller.py`，注册到 `app_config.py`

接口：

```text
GET  /api/v1/locations/members/{member_id}/setting
PUT  /api/v1/locations/members/{member_id}/setting
GET  /api/v1/locations/members/{member_id}/records
POST /api/v1/locations/members/{member_id}/records
GET  /api/v1/locations/families/{family_id}/settings
```

规则：

- 家庭成员可读；创建者或老人本人可改设置/上报。
- 年龄按 `birth_date` 计算，低于成员设置的 `min_age` 或年龄未填拒绝开启/上报。
- 开启必须有家庭经纬度。
- `min_age` 默认 65，`interval_minutes` 默认 30；两者都可按成员配置。
- 按 `interval_minutes` 去重（留 5 分钟容差），客户端也按该间隔调度。
- 上报时计算距家距离，写 FamilyAlert（`title=老人外出位置更新`，`severity=info`，source_id=记录 id）。
- 新表由 `SQLModel.metadata.create_all(checkfirst=True)` 自动建；生产需重建 backend/worker 才生效。

验证：

- `py_compile` 通过（model/controller/app_config）。
- 本机无后端依赖（sqlalchemy）与 Docker，未做运行时 API/DB 验证。

## Android

新增：

- `ElderLocationStore`：本机成员/家庭位置/开关/半径持久化
- `ElderLocationService`：前台 location 服务；30 分钟 inexact 闹钟；取最后位置或单次定位；距家 > 半径或速度 >0.6 时 POST
- `ElderLocationAlarmReceiver`：30 分钟触发
- `ElderLocationActivity`：创建者/老人选择成员、地址、当前位置、半径、开关、保存
- `ProfileFragment` 增加「老人外出定位」入口
- `BootReceiver`/`MainActivity` 恢复 30 分钟调度

Manifest 增加：

```text
ACCESS_BACKGROUND_LOCATION
FOREGROUND_SERVICE_LOCATION
ElderLocationActivity
ElderLocationService (foregroundServiceType=location)
ElderLocationAlarmReceiver
```

构建：`gradle assembleDebug` 成功。APK size 91,707,798，SHA256 `FB30AC82A125799AA19C68FE314D3F43B117D6F7308A3D5D1C0090821945D7E1`。

未真机验证：需要先部署后端、给老人档案填 65+ 出生日期、授予后台定位权限。

## 鸿蒙

新增：

- `services/ElderLocationTracker.ets`
  - `backgroundTaskManager` LOCATION 长时任务
  - 30 分钟定时 + `geoLocationManager.getCurrentLocation`
  - 距家 > 半径或速度 >0.6 时 `POST /locations/members/{id}/records`
- `Index.ets`「老人外出定位」页：
  - 家庭成员选择、开关、家庭地址、当前位置、半径、年龄门槛、记录间隔、保存
  - 启动/停止跟踪；登录恢复；退出停止
- `module.json5`：`LOCATION_IN_BACKGROUND` + `backgroundModes: ["location"]`
- 新增 API：locationSetting/saveLocationSetting/postLocationRecord

构建：HAP 构建成功。
HAP size 12,949,117，SHA256 `26879A92903164DA072F2C93A8BF8679AE9DAA5ADC37AA2A141BB097E523C681`。

风险：`ohos.permission.LOCATION_IN_BACKGROUND` 在 SDK 定义中 `provisionEnable=false`，实际后台定位可能需系统级授权/白名单；未真机验证。

## iOS

新增：

- `Core/ElderLocationService.swift`
  - CoreLocation 后台定位
  - 30 分钟定时、距离/速度判断、POST、状态
- `Core/OneShotLocation.swift`：设置家庭位置时取一次当前位置
- `Features/Profile/ElderLocationSettingsView.swift`
  - 成员选择、开关、地址、当前位置、半径、年龄门槛、记录间隔、保存
  - 老人本人开启后启动本机后台跟踪
- `ProfileTabView` 增加「老人外出定位」
- `RootView` 登录恢复、登出停止
- `project.yml` 增加定位用途说明 + `UIBackgroundModes: location`

iOS 状态：tree-sitter 语法解析 70/70 PASS；**未编译、未真机**（Windows 无 Xcode）。

## 未完成/风险

- 后端未部署，功能尚不可端到端使用。
- 没有 65+ 测试成员（测试账号年龄未填），Android/鸿蒙/iOS 均未做真实 30 分钟移动记录。
- Harmony 后台定位权限可能被系统限制。
- Android/iOS/Harmony 通知依赖既有 `family_alerts` 轮询；需确认三端家庭预警页能展示 `alert_type=location`。
- 新增页面文案为中文硬编码，未补 11 语言/9 语言资源。


## 可配置补充（2026-12-05）

- 后端 `family_location_settings` 新增 `min_age`（默认 65），保留 `interval_minutes`（默认 30）。
- 启动时对已存在的表执行：
  `ALTER TABLE family_location_settings ADD COLUMN IF NOT EXISTS min_age INTEGER DEFAULT 65`。
- 三端设置页增加：
  - 年龄门槛（岁）
  - 记录间隔（分钟，10–120）
- Android 闹钟、鸿蒙定时器、iOS Timer 都使用设置里的 `interval_minutes`，不再写死 30。
- 后端上报去重按 `interval_minutes - 5` 容差，防止客户端时钟误差。


## Android 真机验证（2026-12-05 13:2x）

设备：`R5CY92FPJMR`（Samsung SM-S9280），已 `adb install -r`，版本 1.5.447。

已验证：

- 「我的 → 其他 → 老人外出定位」入口可见
- 页面打开，成员显示“黄磊 · 51 岁”
- 年龄门槛可编辑为 **50**，记录间隔可编辑为 **10**
- 点击「使用当前位置作为家庭位置」后自动填入
  `广东省中山市港口镇木河迳东路`
- 保存时后端返回 404，页面显示：
  `保存失败：服务暂未开放`
  —— 说明新 `/api/v1/locations/...` 接口**生产尚未部署**，不是客户端崩溃。

未验证：

- 真实保存/30 分钟或 10 分钟移动记录/家庭通知
- 后台定位长时间运行
- 65+ 测试成员（当前成员 51 岁；门槛设为 50 可绕过，但后端仍未部署）

## 上线前必须

1. 部署后端（新表 + `/api/v1/locations`）；没有部署时三端保存都会 404。
2. 给测试老人填出生日期，设置门槛与间隔，真机走一次“离家移动 → 10 分钟记录 → 家庭预警”。
3. 确认家庭成员的现有预警页能展示 `alert_type=location`。
4. Harmony 后台定位权限、iOS 后台定位真机验证。


## 后端部署与真机保存（2026-12-05 13:45）

- 后端已部署（`_scratch/deploy_backend_fix.py`，5 个文件），备份目录
  `/opt/zhongyi-agentic/backend/_backup_20261205-134240`。
- `https://tend.ldityun.com/health` → 200
- `https://tend.ldityun.com/api/v1/membership/plans` → 200
- `/api/v1/locations/members/{id}/setting` 未登录 → 401（路由已存在，非 404）
- 真机 `R5CY92FPJMR` v1.5.447：
  - 保存成功：黄磊、家庭位置 `广东省中山市港口镇木河迳东路`、年龄门槛 **50**、记录间隔 **10**、关闭状态
  - 离开页面再进入，后端读回 50 / 10 / 地址，说明 `family_location_settings` 写入成功
  - 打开开关保存：页面显示“已开启：按设置间隔检查，移动时通知家人”，前台服务启动
  - 立即关闭并保存：页面显示“已关闭”，`dumpsys activity services` 不再有 `ElderLocationService`
- 未做移动记录/家庭提醒（人在家庭位置，避免给真实家庭制造位置记录）；记录接口逻辑待用测试账号验证。

## 部署后剩余验收

- 用测试老人离开家庭位置，验证按 10 分钟/30 分钟各一条 `member_location_records`
- 验证 `family_alerts` 出现 `alert_type=location`，家庭其他成员端弹通知
- 验证 10 分钟去重、关闭后不再记录


## 10 分钟间隔真机证据（2026-12-05 13:50）

开启后 `dumpsys alarm`：

```text
tag=*walarm*:com.lingdong.kangyang.voice.ELDER_LOCATION_TICK
type=ELAPSED_WAKEUP ... window=+7m30s0ms repeatInterval=600000
```

`repeatInterval=600000` 即 10 分钟，证明 Android 闹钟按页面设置的 10 分钟调度，
不是写死 30 分钟。测试后已关闭开关，页面显示“已关闭”。

## 后端部署结果

- `/health` → 200（等待启动后复测）
- `/api/v1/membership/plans` → 200
- `/api/v1/locations/members/{id}/setting` 未登录 → 401，路由存在
- 真机保存 50 岁门槛/10 分钟/家庭地址 → 200；退出重进读回，DB 表已创建
- 未创建移动记录，未向家庭发位置提醒（避免真实账号产生位置数据）
