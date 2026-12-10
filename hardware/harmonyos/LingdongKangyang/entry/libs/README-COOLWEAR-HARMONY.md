# CoolWear HarmonyOS SDK 接入位

**当前状态（2026-12-04）：官方 SDK 未发布，不能内置。**

- 官方入口：https://luckringmax.coolwear.fit/sdk/developer.html
- 官方仓库：https://github.com/Coolwear/harmonyOS-SDK
- 实测仓库只有 15 字节 README；无 HAR、无源码、无 Release。
- 官方页面标注“HarmonyOS SDK 正在整理与更新中”。

## 当前可用

- 工程已内置 Veepoo Harmony HAR：
  `entry/libs/veepoo-vpble-sdk-1.2.8.har`
- 依赖声明：`entry/oh-package.json5` → `"@veepoo/vpble-sdk": "file:libs/veepoo-vpble-sdk-1.2.8.har"`

## 官方 HAR 发布后的接入步骤

1. 把 `coolwear-*.har` 放到 `entry/libs/`；
2. `entry/oh-package.json5` 增加：
   ```json
   "dependencies": {
     "@coolwear/ble-sdk": "file:libs/coolwear-ble-sdk.har"
   }
   ```
3. 在 `entry/src/main/ets/` 新增 CoolWear 驱动，复用现有 `WearableDevice`/同步/上报抽象；
4. 把 CoolWear 设备加入统一「智能穿戴设备」页，不新建平行入口；
5. 真机验证扫描、连接、心率/血氧/睡眠/步数与后端上报。

不要用 Android AAR 或 iOS framework 冒充鸿蒙 SDK；三者二进制不兼容。
