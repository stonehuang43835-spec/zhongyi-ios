# 鸿蒙 ↔ Android 一致性对齐（2026-12-12，Round 501）

> 基准：**本地最新 Android `1.5.474 / 507`**（线上为 `1.5.469 / 502`）。
> 用户要求：所有页面、菜单、功能布局 100% 一致；鸿蒙先发，iOS 下一轮。

## 1. 对齐前的实测差距

用 `_scratch/rules_audit/parity_deep_audit.py`（比 `final_gate.py` 更深）扫描：

| 维度 | 结果 |
|---|---|
| Android Activity | 82 |
| Harmony view | 99 |
| 页面映射缺口 | **0**（82/82 全部有对应） |
| 不可达页面 | **0**（97 个路由全部有入口） |
| 硬编码中文 | 0 |
| i18n 完整性 | 10 语言 × 1902 key 全等 |
| **「我的」页分组** | **缺 2 组**（家人与安全、设置与帮助） |

结论：**功能入口一个不缺**，差的是「我的」页的分组组织方式。

## 2. Android「我的」页权威结构

来源 `ProfileFragment.java` 的 `regroup*Rows()`（按调用顺序）：

| # | 分组 | 成员 |
|---|---|---|
| 1 | 常用工具 | 长辈模式、老人外出定位、今日首检 |
| 2 | 健康档案与计划 | 健康档案、沟通记录、复检计划、慢病策略、我的知识库 |
| 3 | 语音与设备 | 每日问候语、定义唤醒词、语音机器人、设备与数据、智能穿戴设备、灵动机器人 |
| 4 | 家人与安全 | 紧急求助、老人外出定位、家人留言与节日、报个平安、照护话术卡、照护者状态 |
| 5 | 设置与帮助 | 安全边界与能力说明、隐私与授权、语言、关于、**后台监测设置**、退出登录 |
| — | 其他 / 全部服务 / 康养服务 / 关于 | Android 侧同样保留（会员充值、推荐有礼、语言、关于、退出登录） |

## 3. 本轮改动

### 3.1 i18n 新增 4 个 key × 10 语言 = 40 条

| key | base 值 |
|---|---|
| `me_group_safety` | 家人与安全 |
| `me_group_settings` | 设置与帮助 |
| `me_bg_monitor` | 后台监测设置 |
| `me_bg_monitor_sub` | 保活 / 监测 / 同步 |

10 个语言目录（base + en_US/th_TH/vi_VN/id_ID/ms_MY/fil_PH/km_KH/lo_LA/my_MM）全部补齐，
`check_i18n.py` 复核：**1906 key × 10 语言，missing=0 extra=0 empty=0**。

### 3.2 `Index.ets` 的 `meView()` 插入两个分组

位置：「语音与设备」之后、「其他」之前（与 Android 顺序一致）。

- **⑪ 家人与安全**：6 行 —— 紧急求助→`sos`、老人外出定位→`elderLocation`、
  家人留言与节日→`familyCare`、报个平安→`checkIn`、照护话术卡→`caregiverScripts`、照护者状态→`burnout`。
- **⑫ 设置与帮助**：安全边界→`privacy`、隐私与授权→`consentPrivacy`、语言→`language`、
  关于→`about`、**后台监测设置**→`monitor`（带副标题「保活 / 监测 / 同步」）、退出登录→`logout()`。

副标题只复用**已存在**的 key（`me_sub_safety` / `me_sub_location` / `fc_sub` / `cs_sub` / `bo_sub` / `me_sub_consent`），
不新造文案，避免与 Android 语义漂移。

图标只用已存在的资源（`hp_shield_purple` / `hp_family_purple` / `hp_heart_purple` / `hp_bell_orange` /
`hp_chat_mic_purple` / `hp_heart_orange` / `hp_shield_orange` / `hp_settings_purple` / `hp_sparkle_orange` / `hp_logout_red`）。

### 3.3 构建结果

- `hvigorw ... -p buildMode=release assembleHap` → **BUILD SUCCESSFUL in 35s**
- 产物 `entry-default-signed.hap`：**10,129,729 B**（2026-12-12 20:09:11）

## 4. 对齐后复测

| 项 | 结果 |
|---|---|
| 「我的」页分组 | Harmony **8 组**（含全部 5 个 Android 组 + 其他/康养服务/关于） |
| 家人与安全 | 6 行 ✅ |
| 设置与帮助 | 4 行 + 后台监测 + 退出登录 ✅ |
| i18n | 1906 × 10，零缺失 ✅ |
| 硬编码 CJK | 0 ✅ |
| 页面映射 | 82/82 ✅ |
| 构建 | BUILD SUCCESSFUL ✅ |

## 5. 未完成 / 阻塞

- **真机安装验证未完成**：对齐后尝试 `hdc install -r` 时报 `[Fail][E001005] Device not found or connected`，
  设备从 `Connected` 变成 `Offline` 后完全消失（`hdc kill` + `hdc start` 重启服务也无效）。
  需要用户重新插 USB 线 / 解锁手机后**重新验证运行时表现**。
- **签名问题（发布前必须解决）**：设备已装应用 `appIdentifier = 6917623351591354761`、`debug: false`、
  `appDistributionType = app_gallery`；本地 release 证书安装报
  `code:9568322 signature verification failed due to not trusted app source`。
  必须用 AGC/应用市场下发且与设备已装应用同源的证书重新签名，否则在线升级会失败。
- **iOS**：本轮未动（按用户决定下轮处理）。iOS 当前线上 `iosVersion` 为空 = 从未发布。
