# 外出定位提醒周期（2026-12-10）

## 规则

1. 离家 **100 米** 第一次提醒；
2. 之后只要在移动，按老人设置的时间间隔提醒；
3. 同一地点 **50 米内停留超过 10 分钟**，只提醒一次“长时间停留”，不再按间隔刷；
4. 再次移动超过 50 米：提醒“继续移动”，然后恢复按间隔；
5. 到家（≤100 米）提醒一次“已回家”，之后停止，直到下一次离家。

## 实现

- `location_insight.location_cycle_alert()` 纯函数，输入：
  上一条距离、当前距离、最近 30 条位置、最近一条 location 提醒、设置间隔；
  输出：`left_home / stationary / resume / moving / back_home` 或 None。
- `location_controller` 不再用“当天已提醒过就整天不再提醒”的旧逻辑；
  每次定位写入后查询最近提醒和最近轨迹，再走周期函数。
- 离家阈值固定 100 米，不随设置的 300 米围栏半径变化；
  围栏（geofence）仍独立。
- 停留半径 50 米、停留时间 10 分钟为常量。
- 提醒写入既有 `FamilyAlert(alert_type=location)`，所有移动端共用。
- 旧 `location_alert` 保留兼容，但新链路不再调用。

## 回归

纯函数用例：

```text
prev 50m / now 111m / no previous alert    -> 老人已离开家
same place 10min / last left               -> 老人长时间停留
same place 20min / last stationary         -> None
moved 400m / last stationary               -> 老人继续移动
40min later moving / last resume           -> 老人仍在外面
distance 2m / last moving                  -> 老人已回家
distance 2m / last back_home               -> None
distance 111m / last back_home             -> 老人已离开家
```

生产：

- 后端已部署，health 200；
- 未用真实老人轨迹触发完整 10 分钟/间隔流程；
- 未发 HAP/iOS（只 Android 1.5.465 已发）。
