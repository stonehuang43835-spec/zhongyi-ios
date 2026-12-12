# iOS 发布账号（最终，2026-12-11）

## 最终 App Store Connect 记录

| 项 | 值 |
|---|---|
| Team | 9C9T9ZU6C8（Guangzhou Lingdong Cloud Technology Co., Ltd） |
| App ID | **6845584375** |
| Bundle ID | **com.ldityun.kangyang** |
| SKU | lingdong-kangyangyun |
| API Key | 72567K3VS8 / aecf91bc-1dda-4183-a7b9-eac0449b4163 |

## 已完成

- 代码 bundle id 已切到 `com.ldityun.kangyang`，版本 **1.0 (23)**；
- CI 新团队证书 + 描述文件签名，构建上传成功；
- build 23 已关联 App Store 版本 1.0；
- TestFlight 外部组公开链接：**https://testflight.apple.com/join/Qmspk3Tc**（build 23，Beta 审核 `WAITING_FOR_REVIEW`）；
- App Store 元数据：描述/关键词/支持 URL/隐私政策/副标题/4 张 6.7" 截图（COMPLETE）/年龄分级 12+/健康健美/免费定价/审核演示账号。
- 提交校验唯一阻塞：**App 隐私问卷**（`STATE_ERROR.APP_DATA_USAGES_REQUIRED`），需在该 App 网页发布。

## 发布步骤

1. App 隐私：App Store Connect → 灵动康养云（6845584375）→ App 隐私 → 发布；
2. 发布后由 CI 触发 `ios-ops-submit-b23` 提交上架审核。

## 旧记录

- 旧 App 6843284382、6845349573 均作废；
- 旧 API Key `4Y997WU92X` 建议在 Apple Developer 网页撤销；
- 旧 TestFlight 链接（NxrDNXCf、n1VPFv8q）作废。
## 提交结果（2026-12-11 16:05）

- TestFlight build 23 Beta 审核：**APPROVED**（2026-12-11 02:56 美西）；
- App Store 版本 1.0 (23)：**已提交审核**，状态 `WAITING_FOR_REVIEW`（2026-12-11 08:04 UTC）；
- App 隐私问卷已由账号持有人发布并校验通过；
- 新 TestFlight 链接：https://testflight.apple.com/join/Qmspk3Tc
## 2026-12-11 晚：穿戴聚合 build 26

- 代码：新增 `CoolWearWearableService`（K6 扫描/连接/电量/计步/心率/血氧/血压）+ `WearableHub`（Veepoo + CoolWear 同时扫描、按设备分派）；启动服务延迟 1.5s，先出首页。
- 构建 **1.0 (26)** 已上传（`VALID`，export compliance false）。
- 阻塞：Apple API 对 24/25/26 均返回 `404 no resource builds` 添加到 TestFlight 组；而 23 可以（23 已在上架审核中的版本里）。判断为 1.0 审核期间新构建无法入组。
- 处理：需在 App Store Connect 网页把 1.0「从审核中移除」，然后重新提交 build 26；或等审核结束。
## build 27（arm64-only，2026-12-11 21:20）

- lipo 仅保留 arm64，上传不再有 90747 架构警告；
- 构建 1.0 (27) `VALID`，Beta App Review 已 **APPROVED**；
- 仍无法加入 TestFlight 外部组：Apple 对 24/25/26/27 均返回 `404 no resource builds`（23 可以），判断与 App Store 1.0 正在审核有关；
- API 取消审核均被拒绝（PATCH submitted=false 非法、state 非法、DELETE 403），只能在网页「从审核中移除」。
## build 28（Apple 健康同步，2026-12-11 22:35）

- 新增 Apple Watch / 健康 App 导入：步数、心率、活动能量、距离、昨晚睡眠，经 `/devices/{id}/sync` 写入档案；
- 穿戴后端按设备隔离缓存（修复多设备串号）；
- 构建 1.0 (28) `VALID`，Beta 审核已提交（201）；
- TestFlight 组加入仍 404；App Store 1.0 仍在 `WAITING_FOR_REVIEW`。
## 2026-12-12 18:2x：TestFlight 解锁

- App Store 1.0 被拒后状态回到 `PREPARE_FOR_SUBMISSION`，TestFlight 外部组恢复可加构建；
- **build 30 已加入外部组，Beta 审核 `APPROVED`**，公共链接 https://testflight.apple.com/join/Qmspk3Tc 生效；
- App Store 重新提交仍被旧 reviewSubmission `a01f9691` 占用（409 ITEM_PART_OF_ANOTHER_SUBMISSION），需网页 Resolution Center 回复后重新提交；
- build 31（登录超时/502 自动重试）CI 构建中，通过后上传并加入同一外部组。
## 2026-12-12 18:40：build 31 已进 TestFlight

- build 31（登录超时/502 自动重试、5xx 友好提示）上传 `VALID`，已加入外部组，Beta 审核 `APPROVED`；
- 已关联 App Store 版本 1.0，等待网页 Resolution Center 解除旧 submission 后重新提交；
- 链接不变：https://testflight.apple.com/join/Qmspk3Tc
## 2026-12-12 18:50：上架提交仍待 Resolution Center

- 版本元数据核验完整：zh-Hans 描述/支持 URL/4 张 6.7" 截图、审核信息、build 31 已关联；
- API 提交仍 409：旧 submission `a01f9691` 占用 + “Version is not ready to be submitted yet”；
- TestFlight 不受影响：build 31 已批准并可从 https://testflight.apple.com/join/Qmspk3Tc 安装；
- 待账号持有人网页回复 2.1 材料（含真机录屏）后重新提交。
## 2026-12-12 19:00：Apple 仍锁住版本创建/提交

- `POST appStoreVersions` 1.0.1 → 409 `You cannot create a new version of the App in the current state`；
- `POST reviewSubmissionItems` → 409 旧 submission `a01f9691` 占用；
- `DELETE` 空 submission / 旧 item / 旧 submission 均 403/409，确认只能由账号持有人在网页 Resolution Center 处理；
- TestFlight build 31 不受影响，可安装验证。
## 2026-12-12 19:05：build 32（电量可信度）

- Veepoo 电量严格按 SDK `isPercent`：0–4 格不再 ×25 冒充百分比；首页超过 30 分钟显示「旧值」；
- build 32 已上传、加入 TestFlight 外部组、Beta 审核 `APPROVED`，并关联版本 1.0；
- App Store 提交仍 409（旧 submission 未闭环），等待网页 Resolution Center。