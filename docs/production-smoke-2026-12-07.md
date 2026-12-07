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
