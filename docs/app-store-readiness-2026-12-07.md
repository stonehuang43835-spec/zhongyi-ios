# App Store 提交就绪检查（2026-12-07）

自动检查（App Store Connect API）：

| 检查项 | 结果 | 证据 |
|---|---|---|
| 版本状态 | ✅ `PREPARE_FOR_SUBMISSION` | 1.0 |
| 关联构建 | ✅ **build 14** | `46132a11-…` |
| 构建处理状态 | ✅ `VALID` | |
| 出口合规 | ✅ `usesNonExemptEncryption=false` | |
| 描述 | ✅ 196 字 | |
| 关键词 | ✅ 34 字 | |
| 支持 URL | ✅ `https://tend.ldityun.com/` | |
| 隐私政策 URL | ✅ 已填 | jsDelivr 托管 |
| 副标题 | ✅ 已填 | |
| 6.7 英寸截图 | ✅ 4 张且全部 `COMPLETE` | `APP_IPHONE_67` |
| 年龄分级 | ✅ 已填 | 医疗/健康/位置/聊天 |
| 审核演示账号 | ✅ 必填且已填 | `19900000001` |
| Beta App Review | ⏳ `WAITING_FOR_REVIEW` | build 6 |

未纳入自动检查（Apple 无 API）：

- **App 隐私问卷**：需在网页填写（答案见 `app-store-privacy-answers.md`）；
- **账号注销**：需后端接口 + 部署（见 `ios-release-runbook.md`）。

结论：除 Beta 审核等待、App 隐私问卷、账号注销外，App Store 提交资料已就绪。

## 2026-12-07 晚补充：提交校验暴露并已修复的 3 项

用 `POST /v1/reviewSubmissionItems` 做提交校验时，Apple 返回的缺失项与处理：

| 缺失项 | 处理 | 结果 |
|---|---|---|
| `contentRightsDeclaration` | PATCH `/v1/apps/{id}` → `DOES_NOT_USE_THIRD_PARTY_CONTENT` | ✅ 回读确认 |
| `copyright` | PATCH `/v1/appStoreVersions/{id}` → `2026 Lingdong Kangyang Yun` | ✅ 回读确认 |
| App 定价缺失 | `POST /v1/appPriceSchedules`：baseTerritory=USA，manualPrices=免费价格点（`...p:10000`，$0） | ✅ 201，manualPrices 1 条 |

重新校验后，`associatedErrors` **只剩**：

```
/v1/appDataUsages/  STATE_ERROR.APP_DATA_USAGES_REQUIRED
Answers to what data your app collects and how it's used are needed.
```

即：**App Store 提交唯一剩余阻塞是 App 隐私问卷**；该资源无公开创建接口（`POST /v1/appDataUsages` 返回 404），只能网页填写并发布。

最终校验（2026-12-07 20:20）：dd version item: 409，associatedErrors 仅 /v1/appDataUsages/ STATE_ERROR.APP_DATA_USAGES_REQUIRED；Beta 仍 WAITING_FOR_REVIEW。
