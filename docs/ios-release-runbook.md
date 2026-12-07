# iOS 1.0 发布剩余步骤（Runbook）

> 更新时间：2026-12-07。已完成的自动化步骤见 `docs/ios-release-evidence-2026-12-07.md`。

## A. 等 Beta 审核通过（外部测试链接生效）

- 审核对象：build 6（提交时间 2026-12-06 18:45 美西）
- 查看：App Store Connect → TestFlight → 外部测试 → 1.0 (6)
- 通过后：
  1. 打开 `https://testflight.apple.com/join/NxrDNXCf` 确认可安装；
  2. 用 API 提交最新构建（`betaAppReviewSubmissions`，build 11/12）；
  3. 安装后用测试账号验证：登录 `19900000001` / `Ldky2026iOS` → 首页 hero → 问询 → 档案健康概览 → 设备页。

## B. 部署后端隐私接口（P0，用户可见）

原因：生产 `/api/v1/clinical/privacy/*` 返回 404（已用 `tools/verify_privacy_endpoints.ps1` 实测）。

```powershell
cd D:\DSH\zhongyi\zhongyi-agentic
$env:DEPLOY_PASS = '<部署密码>'
python _scratch/deploy_backend_fix.py --files `
  app/src/controller/clinical_privacy_controller.py `
  app/src/controller/clinical_safety_router.py
```

已部署（2026-12-07 21:05，哈希核对一致，backend 重建成功）；验证结果 PRIVACY_ENDPOINTS PASS（5/5）。部署后验证：

```powershell
cd D:\DSH\zhongyi
powershell -File tools\verify_privacy_endpoints.ps1
# 期望：PRIVACY_ENDPOINTS PASS
```

## C. 账号注销（Apple 5.1.1(v)）

现状（2026-12-07 更新）：iOS 已加「申请注销账号」入口（异步申请，承诺 15 个工作日），后端新增 `POST /api/v1/clinical/privacy/account-delete-request`（只写申请、不破坏数据、幂等）。**待部署后生效**；后台实际删除流程仍需运维按 SLA 执行。

两种补齐方式：

1. **后端接口（推荐）**：新增账号软删除 + 匿名化 + 撤销会话；iOS「隐私与授权」加注销入口，调用后清 session 回登录页；
2. 最小方案：在 `PrivacyView` 增加「注销账号（联系客服）」入口并说明处理时限，仍有被 Apple 驳回风险。

## D. App 隐私问卷（网页 2 分钟）

按 [app-store-privacy-answers.md](app-store-privacy-answers.md) 在 App Store Connect → App 隐私 逐项勾选并发布。

## E. 提交 App Store 审核

前置全部完成后：

1. App Store Connect → 版本 1.0 → 确认构建为最新（build 12）；
2. 「App 内购买」无（免费版）；
3. 检查截图（6.7" 4 张）、隐私政策 URL、年龄分级、类别、审核备注（演示账号）；
4. 点「提交审核」；或运行一条命令：`python tools/submit_app_store.py --check`（校验）→ `--submit`（提交）。

## F. 提交后

- 审核通过：App Store 上架；
- 被拒：把 Resolution Center 原文发我，按条修复后重新上传。

## 当前阻塞一览

| 项 | 需要谁 |
|---|---|
| Beta 审核结果 | Apple |
| 隐私接口部署 | 有 `DEPLOY_PASS` 的人 |
| 账号注销 | 后端接口 + 部署 |
| App 隐私问卷 | 账号持有人网页填写 |
