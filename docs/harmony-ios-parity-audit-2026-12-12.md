# 鸿蒙 / iOS ↔ Android 一致性深度审计（2026-12-12）

> 基准：本地最新 Android 版 `1.5.474 / 507`（线上为 `1.5.469 / 502`）。

> 本审计比 `_scratch/harmony_parity/final_gate.py` 更深：门禁只统计“页面映射数量”，这里额外检查**入口可达性、菜单项、布局块**。

## 1. 页面覆盖

| 项 | 数量 |
|---|---|
| Android Activity | 82 |
| Harmony view | 99 |
| Harmony 已分派路由 | 97 |
| iOS *View.swift | 74 |

## 2. 缺口清单

### 2.1 Android 有、Harmony 无显式映射

（无）

### 2.2 被标为 PLATFORM 但其实是功能页

- `YcCapabilityProbeActivity` → 需确认是否真的平台专属
- `HealthConnectActivity` → 需确认是否真的平台专属
- `PermissionSetupActivity` → 需确认是否真的平台专属

### 2.3 Harmony 有 view 但**没有入口**（unreachable）

（无）

### 2.4 iOS 页面覆盖

- iOS 源文件里的 View：74 个
- 已发布 iOS 版本：**空（未发布）**

## 3. 「我的」菜单项对比

Android ProfileFragment 用户可见文案 19 条：

```
MISS 保活 / 监测 / 同步
OK   健康档案与计划
OK   关于
OK   后台监测设置
OK   复检计划
MISS 家人与安全
OK   常用工具
OK   康养服务
OK   我的慢病策略
OK   我的知识库
MISS 扫码绑定、家庭语音设备
OK   搜索功能
MISS 最近使用
MISS 档案 / 报告 / 设备 / 设置
MISS 没有找到，换个关键词试试
OK   灵动机器人
MISS 设置与帮助
OK   语音与设备
MISS 输入关键词后显示匹配功能
```

Harmony Index.ets 缺失文案：**8** 条
- 保活 / 监测 / 同步
- 家人与安全
- 扫码绑定、家庭语音设备
- 最近使用
- 档案 / 报告 / 设备 / 设置
- 没有找到，换个关键词试试
- 设置与帮助
- 输入关键词后显示匹配功能

## 4. 首页 / 布局块

- OK   personalCareCard（适合你的活动与三餐）
- OK   homeReminderCard（今日提醒）
- MISS 健康数据网格
- MISS AI 今日行动
- OK   底部导航 4 tab
