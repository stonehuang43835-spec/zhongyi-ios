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