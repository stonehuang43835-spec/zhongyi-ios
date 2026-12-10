# IZ18 心电图恢复与硬件能力审计（2026-12-05，1.5.438）

## 1. 问题

用户反馈 IZ18 原本有 ECG，首页「更多」里的心电图入口消失。

## 2. 根因

不是硬件不支持，而是 **profile 静态能力把 ECG 写成 false**：

- 客户端内置 `WearableProfiles`：`veepoo_iz18.capabilities.ecg=false`
- 后端 `device_profiles.py`：`veepoo_iz18.capabilities.ecg=False`
- `WearableProfiles.supports("ecg")` 直接按静态 profile 返回 false
- 首页 `HomeFragment` 再叠加 `ecgNativeAvailable` 条件，两张门一起把入口隐藏

`RingCapabilities` 实际从 SDK 的 `FunctionDeviceSupportData` 读能力；native `libnative-lib.so` 在 arm64 产物存在（2,011,512 字节，ELF section 范围有效），入口不应由静态 profile 决定。

## 3. 修复

1. 后端 `device_profiles.py`：`veepoo_iz18.ecg=True`。
2. 客户端内置 profile：`veepoo_iz18.ecg=true`。
3. `WearableProfiles.supports("ecg")`：IZ18 直接返回 true；不再被远程旧缓存/静态 false 覆盖。
4. 首页「更多」：ECG 入口只判断 `!band && supports("ecg")`，不再要求 native 加载成功；点击后由 `EcgMeasureActivity` 给出明确不可用原因，而不是入口消失。
5. 玉成/Veepoo 戒指页 ECG 按钮：按 profile 能力显示，不再按 native 隐藏。
6. 后端 registry 已部署。

## 4. 硬件能力审计

| 设备 | 已恢复/保留 | 真正不支持（能力位/固件） | 说明 |
|---|---|---|---|
| IZ18 | 心率、血压（光电估算）、血氧、HRV、压力、睡眠、步数、距离、卡路里、MET、**ECG** | 体温（`getTemperatureFunction=UNSUPPORT`，origin 恒 0） | ECG 入口已恢复；体温不伪造 |
| C16 | 心率、血氧、睡眠、步数、距离、卡路里（按实际能力位） | 血压/HRV/压力/MET 产品不支持；该固件体温不支持；无 ECG | 不因“怕报错”额外屏蔽已支持项 |
| 玉成 YC | 心率、血压、血氧、HRV、压力、体温、睡眠、步数、ECG | — | 走 YC SDK ECG |
| CoolWear K6 | 心率、血压、血氧、HRV、压力、体温、睡眠、步数 | ECG 尚未接入 CoolWear 驱动 | 新 SDK 接入项，不是原 IZ18 能力 |

**原则：只有设备能力位/固件明确不支持才隐藏；不能用静态 profile 覆盖真实能力，也不能用 native 库是否加载来决定“入口是否存在”。**

## 5. 验证

- 模拟器 1.5.438 首页：健康数据卡 →「更多」→ 显示「心电图 可测量」。
- 点击进入 `EcgMeasureActivity`，页面正常打开。
- 模拟器 x86_64 的 `libnative-lib.so` 本身损坏（页面会明确提示），**不代表 arm64 真机**；arm64 原生库 ELF section 校验有效。
- 真机 ECG 实测未完成（当前没有连接华为真机），不得写成已验证。

## 6. 发布

- Android **1.5.438 / 472**
- SHA256 `AD74923046C4E9336A65AFC0B815DF5DF7A1C7E9C2416CF709EDD41F2CFA71C5`
- 下载：https://tend.ldityun.com/downloads/lingdong-kangyang-1.5.438.apk
- 门禁 `VOICE_GATE PASS`（语音回归 3/3）。
