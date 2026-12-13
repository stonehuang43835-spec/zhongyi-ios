# 「我的」页逐项对照（Android ↔ Harmony）

> 基准：Android `1.5.474 / 507`。Android 分组来自 ProfileFragment 的 regroup*Rows()，Harmony 来自 meView() 的 meSectionTitle。

## Android 分组结构

### 常用工具（7 项）

- menuReferral
- menuLanguage
- menuAbout
- menuLogout
- 〔tag〕viral_elder_row
- 〔tag〕elder_location_row
- 〔tag〕first_check_row

### 健康档案与计划（0 项）


### 语音与设备（2 项）

- 〔tag〕robot_bind_row
- 〔tag〕health_group_card

### 设置与帮助（5 项）

- menuSafety
- menuConsent
- menuLanguage
- menuAbout
- menuLogout

### 家人与安全（0 项）



## Harmony 分组结构

### 常用工具（`me_group_tools`，3 行 / 0 跳转）

- 长辈模式
- 老人外出定位
- 今日首检

### 健康档案与计划（`ia_group_health`，5 行 / 0 跳转）

- 历史健康档案
- 沟通记录
- 复检计划
- 我的慢病策略
- 我的知识库

### 语音与设备（`ia_group_voice`，6 行 / 0 跳转）

- 每日问候语
- 定义唤醒词
- 语音机器人
- 设备与数据
- 智能穿戴设备
- 灵动机器人

### 家人与安全（`me_group_safety`，6 行 / 0 跳转）

- 紧急求助
- 老人外出定位
- 家人留言与节日
- 报个平安
- 照护话术卡
- 照护者状态

### 设置与帮助（`me_group_settings`，4 行 / 1 跳转）

- 安全边界与能力说明
- 隐私与授权
- 语言
- 关于
- 跳转：monitor

### 其他（`hp_section_other`，1 行 / 1 跳转）

- 其他
- 跳转：serviceHub

### 康养服务（`hp_section_services`，2 行 / 0 跳转）

- 会员充值
- 推荐有礼

### 关于（`hp_about`，2 行 / 0 跳转）

- 语言
- 关于


## 文案缺口（Android 有、Harmony 文案表无同名）

- menuAbout
- menuConsent
- menuLanguage
- menuLogout
- menuReferral
- menuSafety
