# 外出定位实时查询与 AMap 地点名（2026-12-10）

## 需求

- 外出设置、外出记录增加「实时查询」，查老人此刻位置；
- 后端使用高德 Web 服务；
- 实时查询和外出记录尽量到 2–3 米，显示地名/建筑名。

## 入口

- `ElderLocationActivity`（外出设置）头部新增「实时查询」；
- `ElderLocationRecordsActivity`（外出记录）头部已有「实时查询」（原「当前位置查询」已统一命名）；
- 两者都进入 `LiveLocationActivity`：选择成员 → 请求手机立刻上报 → 显示地址、精度、距家距离、坐标、导航。

## 实时链路

- `POST /api/v1/locations/members/{id}/live-request` 创建请求；
- `LiveLocationReporter` 在 `RealtimeNotifyService` 每 ~15 秒拉 pending；
- 实时查询强制取一次 GPS（不再直接复用 30 米旧缓存），再反查地点并上报；
- `GET .../live-request/{request_id}` 返回 status/record。

真机实测：

```text
live request 32d15bad… fulfilled
lat=22.573227 lng=113.392469
address=广东省中山市港口镇广东玫瑰岛家居股份有限公司
distance_from_home_m=5.5
```

## 高德反查

- 生产 `backend/.env` 配置 `AMAP_WEB_KEY`（Web 服务 key，仅后端使用，客户端不下发）；
- `location_reverse._amap_reverse`：
  - WGS84→GCJ02；
  - `extensions=all`、`radius=10`；
  - 楼宇/小区/POI 按距离排序，选最近；
  - label 追加“最近约 X 米”。
- 缓存精度从约 10 米改为约 1 米（round 5 位），避免整片复用。
- 真实接口实测：

```json
{
  "name": "西关楼(万民汇MO CITY店)",
  "label": "广东省中山市港口镇西关楼(万民汇MO CITY店)万民公馆（最近约 10 米）",
  "distance_m": 9.7359,
  "provider": "amap"
}
```

## 精度边界

- 手机 GPS 报告精度可能约 30 米；高德返回的是最近楼宇/POI，不能保证显示到 2–3 米；
- 本次做到：最近楼宇/小区名 + 距该地点约 X 米 + 手机精度，不再只有“道路名”；
- 2–3 米级需要更高精度定位/室内定位或设备端 GPS 改善，当前不能承诺。

## 当前构建

- Android APK `F8348F1D…` 已安装；
- 后端健康 200；
- 外出设置/记录按钮未逐一真机点击截图；
- 未发布。


## 2026-12-10 12:35 追加：外出记录默认保留一周

- `GET /locations/members/{id}/records` 默认 `hours=168`（7 天），上限仍 168；
- 每次写入新位置后清理该成员 7 天前的原始位置点（`MemberLocationRecord`），
  不删除家庭提醒；
- Android 记录页原本已请求 `hours=168&limit=500`；
- 生产核对黄磊账号：`older7=0 / total=222`（当前库内无超过 7 天的记录）。
