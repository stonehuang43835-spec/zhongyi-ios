# 生产接口冒烟（2026-12-07）

- 环境：`https://tend.ldityun.com`
- 账号：测试账号 `19900000001`（App ID 见审核备注）
- member：`83feff09-440b-4cef-bb8c-2beecd4ba955`

| 接口 | 结果 |
|---|---|
| `POST /api/v1/users/login` | ✅ Success，返回 token |
| `GET /api/v1/records/families` | ✅ Success |
| `GET /api/v1/records/families/{id}/members` | ✅ Success |
| `GET /api/v1/records/members/{id}/health-overview` | ✅ Success |
| `GET /api/v1/members/{id}/wearables/summary?days=1` | ✅ Success |
| `GET /api/v1/members/{id}/wearables/daily?metric_type=steps&days=14` | ✅ Success |
| `GET /api/v1/devices?status=active` | ✅ Success |
| `GET /api/v1/records/members/{id}/checkups?limit=1` | ✅ Success |
| `GET /api/v1/membership/status` | ✅ Success |
| `GET /api/v1/clinical/privacy/export` | ❌ 404（后端已修但未部署） |

结论：iOS 首页/档案/设备/会员等页依赖的在线接口均可用；唯一不可用的是临床隐私导出/删除（部署后可用）。

## 新增页面接口（2026-12-07 晚）

| 接口 | 结果 |
|---|---|
| GET /api/v1/care/weekly-story?days=7 | ✅ Success |
| GET /api/v1/care/scripts | ✅ Success |
| GET /api/v1/care/dialect | ✅ Success |
| GET /api/v1/care/burnout | ✅ Success |
| POST /api/v1/care/check-in | ✅ Success |
| GET /api/v1/locations/members/{id}/records | ✅ Success |
| GET /api/v1/locations/members/{id}/fences | ✅ Success |
| GET /api/v1/locations/family/members | ✅ Success |
| GET /api/v1/xiaozhi/bindings | ✅ Success |

本周小结/照护话术/方言/倦怠/报平安/外出记录/围栏/家人位置/机器人绑定所依赖的接口全部可用。

## 隐私接口部署后实测（2026-12-07 21:0x）

部署 `clinical_privacy_controller.py` + `clinical_safety_router.py` 后：

| 接口 | 结果 |
|---|---|
| GET /api/v1/clinical/privacy/export | ✅ Success |
| GET /api/v1/clinical/privacy/retention/policy | ✅ Success |
| POST /api/v1/clinical/privacy/delete（错误确认文本） | ✅ 400（预期） |
| POST /api/v1/clinical/privacy/delete（确认删除） | ✅ Success |
| POST /api/v1/clinical/privacy/account-delete-request | ✅ Success |

`PRIVACY_ENDPOINTS PASS`。部署哈希与本地一致，backend 已重建（health starting → 正常）。

> 说明：验证脚本此前 FAIL 是因为 PowerShell 5.1 用 ISO-8859-1 发送中文 body；已改为 UTF-8 字节并加 BOM。

- 注销申请幂等：连续两次请求返回同一 request_id ef0ceb3b-…。
- 删除测试清空了演示账号临床数据，已重新播种 10 条穿戴指标 + 今日上报 + 手工事件；archive 分数 33（事件 13 条）。
