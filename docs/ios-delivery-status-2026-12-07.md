# iOS 交付状态（2026-12-07 20:45）

## 一、已完成

### 页面与功能对齐

- Android 用户端页面 **全部覆盖**（登录、首页、问询、档案、我的、设备、家庭、会员/额度、语音、舌象、指标、记录、目标、计划、知识库、用药、机器人、平安、倦怠、位置、围栏、SOS 等）；
- 首页按 `fragment_home.xml` 补齐 hero（每日康养/场景 chips/快捷入口）；
- 档案页补健康概览（评分/维度/优势/留意/建议/语音/刷新）；
- 新增 9 个页面依赖的生产接口全部实测 `Success`；
- 仅剩教练角色端 3 页（用户端不需要）与 RobotBind 真机联调。

### 构建与 TestFlight

| 版本 | 构建 | 状态 |
|---|---|---|
| 1.0 | 6–15 | 全部 `VALID`；1.0 (15) 已关联 App Store 版本 |
| 1.0.1 | 16、17 | `VALID`；16 提交 Beta 审核（`WAITING_FOR_REVIEW`），17 已入组待提交 |

- 签名：CI 自建 Distribution 证书 + App Store 描述文件 + `altool` 上传；
- 外部链接：`https://testflight.apple.com/join/NxrDNXCf`（已开启）；
- 审核信息：联系方式、演示账号、Beta 隐私/官网 URL、What to Test 均已填。

### App Store 提交资料

- 描述 196 字、关键词 34 字、支持 URL、隐私政策 URL、副标题；
- 6.7" 截图 4 张全部 `COMPLETE`；
- 年龄分级（12+）、类别健康健美；
- **Content Rights 声明**、**Copyright**、**免费定价（$0 价格表）** 已通过 API 补齐；
- 一键校验/提交脚本：`tools/submit_app_store.py`。

### 后端（代码就绪，待部署）

- `clinical_privacy_controller.py`：导出 / 删除 / 留存 / 账号注销申请；
- 幂等、鉴权、只读申请不破坏数据；OCR 审查无 Critical/High；
- 生产实测仍是 404，需 `DEPLOY_PASS` 部署。

## 二、阻塞

| 阻塞 | 证据 | 需要 |
|---|---|---|
| Beta 审核 | 1.0.1 (16) `WAITING_FOR_REVIEW`（12:01 UTC 提交） | Apple |
| App 隐私问卷 | 提交校验仅剩 `/v1/appDataUsages/ APP_DATA_USAGES_REQUIRED`；API 无创建能力 | 账号持有人在网页发布 |
| 隐私/注销接口 | `tools/verify_privacy_endpoints.ps1` 实测 404；无 `DEPLOY_PASS` | 部署密码 |

## 三、下一步（按顺序）

1. 等 1.0.1 (16) Beta 审核结果 → 通过后提交 17、验证外部链接；
2. App 隐私发布后运行 `python tools/submit_app_store.py --submit`；
3. 部署后端两个文件并跑 `verify_privacy_endpoints.ps1`；
4. App Store 审核通过即上架。

## 四、真实边界（未验证，不写成已完成）

- 真机 BLE（Veepoo/RobotBind）未联调；
- TestFlight 外部安装未实际执行（审核未通过）；
- App Store 审核未提交（App 隐私未发布）；
- 账号注销的“后台实际删除”仍为人工/SLA 流程。
