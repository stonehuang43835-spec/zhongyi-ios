# 设备归属与体质分析页审计（2026-12-05）

## 结论

黄磊账号当前**没有绑定 YC121**。

后端 `GET /api/v1/devices?status=active` 只返回：

```text
name=IZ18
profile_id=veepoo_iz18
display_name=IZ18 智能戒指
external_id=EA:53:FE:52:50:28
member_id=8830ddb9-8ccc-4f0c-8dcd-ba906d94e598
status=active
```

`YC121` 是体质分析页的**硬编码文案**，不是设备绑定结果，也不是从另一个账号串过来的真实设备。

## 根因

1. `HealthAnalysisActivity` 4 处写死 “YC121”：
   - 综合健康评分副标题
   - 身体信号副标题
   - 页面说明
   - 类注释
2. `ConstitutionTestActivity` 2 处写死 “YC121”。
3. `EcgMeasureActivity` 上报 payload 写死 `"玉成 YC121 智能戒指"`。
4. `YuchengRingActivity` 的 profile 标签写死 `"玉成 YC121 戒指"`。
5. `health-overview` 生产接口 500：
   `RecordsService.get_health_overview() got an unexpected keyword argument 'lang'`。
   页面因此显示“读取失败，稍后重试”，但雷达仍用其他接口的数值渲染，造成“评分失败 + 雷达有分”的割裂。

## 修复

### Android

- 体质分析：统一改为“可穿戴设备数据”“来自可穿戴设备最近一次同步”。
- 体质测评：改为“可穿戴设备数据”。
- 心电图上报：`device=可穿戴设备`，不再冒充 YC121。
- 戒指页：YC profile 标签改“玉成智能戒指”，不再写死 YC121。
- 保留 `YcCapabilityProbeActivity` 的 YC121 硬编码：它是**显式只读硬件能力探针**，不是用户健康数据页。

### 后端

- 部署 `records_service.py`，补齐 `get_health_overview(..., lang=...)` 签名。
- 生产 `health-overview?refresh=true` 已恢复 200。

### 附带修复

- `WeatherSceneView.drawRain` 数组越界（seeds 长度 28，`i+16` 最大 31）导致首页雨景崩溃；改为取模。
- 已在模拟器重新打开首页与体质分析，无新的 crash。

## 验证

### 后端

```text
GET /devices?status=active
→ 只有 IZ18（veepoo_iz18）

GET /health-overview?refresh=true
→ HTTP 200
→ 黄磊综合健康评分 58（需关注）
```

### Android 1.5.441 实际页面

模拟器打开「首页 → 健康数据 → 体质分析」：

```text
综合健康评分：58 · 需关注
结合档案、检查报告与可穿戴设备数据
数据充分：有检查/体检报告数据；有睡眠记录；有活动/步数记录；有心率记录；有今日情况上报
六维雷达：睡眠 95、活动 32、血氧 95、心率 95、恢复 95、体温待补
血压 115/83（00:08）
```

- **页面不再出现 YC121**；
- **不再“读取失败”**；
- 体温待补是因为 IZ18 `getTemperatureFunction=UNSUPPORT`，不是把 YC121 的数据搬过来；
- 数据来自成员级 `/wearables/summary` + 当前 active 设备 IZ18。

## 设备隔离规则（新增）

- 用户可见页面禁止写死具体设备型号/名称，必须使用“可穿戴设备”或当前成员的实际设备名。
- 设备数据只认“当前登录账号 → 当前成员 → active 设备”链路；不得用本地缓存的旧设备冒充。
- 只有显式硬件探测工具可以指定 MAC/YC121，且不得展示为健康数据。
- 页面评分/雷达/血压/睡眠必须同源；健康概览失败时不能只显示雷达假高分。

## 发布

- Android **1.5.441 / 475**
- SHA256 `8D987696A161D049CB32D7CED5DFFCC42D418055E32D11749B20B41293DC3297`
- 下载：https://tend.ldityun.com/downloads/lingdong-kangyang-1.5.441.apk
- 语音门禁 PASS（5/5 路由）。
