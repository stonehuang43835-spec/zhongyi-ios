# 切换到新企业开发者账号发布（2026-12-10）

## 新账号信息

| 项 | 值 |
|---|---|
| 团队 | 9C9T9ZU6C8（Guangzhou Lingdong Cloud Technology Co., Ltd） |
| App ID | 6845349573 |
| Bundle ID | `com.lingdongyun.lively` |
| SKU | lingdong-kangyang |
| API Key ID | 72567K3VS8 |
| Issuer ID | aecf91bc-1dda-4183-a7b9-eac0449b4163 |
| 密钥文件 | 只在本机临时目录使用，未入库 |

## 已用新密钥完成（App Store Connect 侧）

- Bundle ID 已存在，已开启 **HEALTHKIT** 能力（其余能力：PUSH、IAP、BACKGROUND_GPU 等）；
- App 信息：名称「灵动康养云」、副标题、隐私政策 URL；
- 版本 1.0 本地化：描述、关键词、支持 URL、宣传文本；
- 截图：6.7" 4 张，全部 `COMPLETE`；
- 年龄分级：`TWELVE_PLUS`（医疗/健康/聊天/位置等已声明）；
- 类别：健康健美；Content Rights 声明；Copyright；
- **免费定价**（$0 价格表已创建）；
- 审核信息：联系人、演示账号 `19900000001 / Ldky2026iOS`。

## 代码侧已切换

`project.yml`：

- `PRODUCT_BUNDLE_IDENTIFIER` → `com.lingdongyun.lively`
- 版本 1.0，build 22

## 还差：GitHub Secrets（只能账号持有人操作）

公共仓库 `stonehuang43835-spec/zhongyi-ios` → Settings → Secrets and variables → Actions，更新 4 个：

| Secret | 新值 |
|---|---|
| `APPSTORE_KEY_ID` | `72567K3VS8` |
| `APPSTORE_ISSUER_ID` | `aecf91bc-1dda-4183-a7b9-eac0449b4163` |
| `APPLE_TEAM_ID` | `9C9T9ZU6C8` |
| `APPSTORE_PRIVATE_KEY_B64` | 新 `.p8` 的 Base64（见下方命令） |

PowerShell 一条命令复制到剪贴板（不打印密钥）：

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes('D:\weixinchat\xwechat_files\dgstonehuang_9c28\temp\RWTemp\2026-12\aba639b94ce5b4d0f57fb1a0f77426f0\AuthKey_72567K3VS8.p8')) | Set-Clipboard
```

## Secrets 更新后我会做

1. 推送公共仓库并打 tag → CI 用新团队证书/描述文件构建 1.0 (22)；
2. 上传后自动入组/提交 Beta 审核（`ios-ops-b22`）；
3. 把 build 22 关联到新 App 的 1.0 版本，跑提交流程校验；
4. App 隐私问卷发布后提交上架审核。

## 旧账号处理

- 旧 API Key 文件已不在本机；不再使用旧团队密钥；
- 撤销旧 API Key：Apple Developer → Users and Access → Integrations → App Store Connect API → Keys，删除 `4Y997WU92X`；
- 旧 App 记录/TestFlight 链接可后续在 App Store Connect 删除；旧证书会随密钥/团队停用失效。
## 进展（2026-12-10 14:40）

- 新团队签名构建 **1.0 (22)** 已上传成功（bundle `com.lingdongyun.lively`）；
- 已关联到新 App 的 App Store 版本 1.0；
- TestFlight 外部测试组已创建并开启公开链接：**https://testflight.apple.com/join/n1VPFv8q**；
- build 22 已提交 Beta 审核（`WAITING_FOR_REVIEW`）；
- 提交校验唯一阻塞：**App 隐私问卷**（`STATE_ERROR.APP_DATA_USAGES_REQUIRED`），需新 App 网页发布。