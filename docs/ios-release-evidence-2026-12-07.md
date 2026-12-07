# iOS 1.0 发布证据（截至 2026-12-07 11:20）

## 1. 构建与 TestFlight

| 项 | 值 |
|---|---|
| Bundle ID | `com.lingdong.kangyang` |
| App Store 版本 | 1.0 |
| 最新构建 | **build 7** `aeac0c00-a895-4d5e-aa77-a85cd3d0a5fa`，`VALID` |
| 上一构建 | build 6 `e4ef3a9e-f9ee-41d1-b54f-1b764436383d`，`VALID`（外部 Beta 审核对象） |
| 已过期 | build 5 `b316f6cc-…`（含旧内购界面，已置 expired） |
| 上传方式 | GitHub Actions `ios-release`，CI 自建分发证书 + 手动签名 + `altool` |
| 外部链接 | `https://testflight.apple.com/join/NxrDNXCf`（`publicLinkEnabled=true`） |
| 分组 | build 6、7 均在内部测试与外部测试组 |

## 2. App Store 元数据（已通过 API 写入并回读验证）

| 项 | 值 |
|---|---|
| 名称 | 灵动康养云 |
| 副标题 | AI 康养与家庭健康记录（12 字） |
| 描述 | 196 字 |
| 关键词 | 34 字（上限 100） |
| 支持 URL | https://tend.ldityun.com/ |
| 隐私政策 URL | jsDelivr 托管 `docs/privacy-policy.html` |
| 截图 | 6.7 英寸 4 张：首页 / 问询 / 档案 / 我的，全部 `COMPLETE` |
| 年龄分级 | 医疗信息 `INFREQUENT_OR_MILD`、健康话题 true、共享位置 true |
| 类别 | 健康健美 |
| 审核联系人 | 408506421@qq.com |
| 演示账号 | 19900000001 / Ldky2026iOS（`demoAccountRequired=true`） |
| 版本关联构建 | build 7 |

## 3. 测试账号（生产环境）

- 手机号 `19900000001`，账号 ID `d909b38c-6068-4608-90a9-6cd4554e1033`
- 已验证：注册、登录、`/users/me`、`/records/families` 均成功

## 4. 代码与构建证据

- CI 日志分支 `ci-logs`（`last-build.log` 两段 `BUILD SUCCEEDED`）
- 截图分支 `ci-shots`（tab-0/1/3 哈希不同，`launch.log`/`app.log` 记录启动；`route-capabilities.png` 已人工核对：当前设备 IZ18、接入通道、IZ18 规格矩阵均正常渲染）
- 页面清单：`docs/ios-android-page-map.md`（用户端全覆盖，剩硬件/教练端）
- 隐私接口修复：`clinical_privacy_controller.py` + OCR 审查记录（未部署）

## 5. 未完成 / 阻塞

| 项 | 原因 |
|---|---|
| 外部 Beta 链接生效 | build 6 仍 `WAITING_FOR_REVIEW` |
| 隐私导出/删除可用 | 后端路由已写但**未部署**（无 `DEPLOY_PASS`），生产仍 404 |
| 账号注销（Apple 5.1.1(v)） | 需后端接口 + 部署 |
| App 隐私问卷 | Apple 无 API，需网页填写（答案见 `app-store-privacy-answers.md`） |
| ECG / 玉成探针 / RobotBind | 依赖真机与设备，代码未做 |
