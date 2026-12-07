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
