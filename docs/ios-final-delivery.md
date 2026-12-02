# iOS 端交付总结（终稿，2026-12-02）

## 一、结论先说

- **有 Android 基准的 22 个页面，全部完成逐块比对**（结构、字段、交互）；
- **另有 17 个页面**在 Android 仓库没有对应截图，已按设计系统与信息架构一致性验收，并明确标注"未与 Android 比对"；
- **编译与截图验证**跑在独立公开仓的 GitHub Actions 上，模拟器构建 + 真机架构构建（含 BLE SDK 链接）**双硬门禁**，本会话连续绿；
- **穿戴 BLE 已从"等 SDK"推进到"代码+链接全通"**，只差真机实测；
- **会员购买（IAP）未做**，属外部依赖；
- **本地化 88 key × 10 语言**，页面级中文仍有约 350 条待抽取。

即：**能对齐的都对齐了，不能对齐的（无基准/外部依赖）都如实标注了**，没有把未验证项包装成已完成。

## 二、页面覆盖矩阵

| 状态 | 数量 | 说明 |
|---|---|---|
| 已逐块比对 Android | **22 页** | 首页、问询 Tab、档案 Tab、我的、登录、注册、历史健康档案、健康状态、指标详情、今日方案、目标与任务、记录中心、舌象、设备与数据、会员中心、家庭、加入家庭、推荐有礼、头像、教练、语音对话、安装与更新 |
| 无基准（设计系统一致性） | **17 页** | 日报、分享卡、预警、教练详情/咨询、会诊、临床工具、女性健康、历史问询、语音指令、隐私、知情同意、协议、后台监测、关于、服务台、建档引导 |
| 合计 | 39 页 | |

- 逐页明细：[ios-page-inventory.md](ios-page-inventory.md)
- 逐块差异表：[ios-android-diff-table.md](ios-android-diff-table.md)
- 设计系统巡检：[ios-design-system-audit.md](ios-design-system-audit.md)

## 三、设计系统

| 项 | 状态 |
|---|---|
| care_* 色板 | ✅ 全部走 `Tokens.*`，静态扫描裸颜色 **0 处** |
| 共享组件 | `HeroCard`、`PageHeader`、`SegmentPills`、`Chip`、`GhostButton`、`IconCircle`、`InputField`、`LoadingBar`、`EmptyState`、`Banner` |
| 页头一致性 | ✅ 除 5 个有意例外（聊天气泡、语音全屏、分享卡画布、登录根视图、首页自定义头）外全部用 `PageHeader` |
| 分段胶囊 | ✅ 3 处重复实现已收敛为 `SegmentPills` |

## 四、本地化

| 项 | 值 |
|---|---|
| 已抽取 | **88 key × 10 语言**（zh-CN/en/th/vi/id/ms/fil/km/lo/my） |
| 覆盖范围 | 4 个 Tab、22 个已比对页面的标题/主按钮/统计标签/表单字段/分区标题 |
| 未完成 | 约 350 条页面级中文（长段说明、免责声明、动态文案） |

## 五、穿戴 BLE（Veepoo/HBand 官方 iOS SDK）

| 项 | 状态 |
|---|---|
| SDK | `VeepooBleSDK.framework` 2.2.X，仅真机 arm64 切片，已入库 `Vendor/` |
| 第三方依赖 | JL_BLEKit、DFUnits、JLDialUnit、GRDFUSDK、ABParTool、ZipZap、iOSMcuManagerLibrary、SwiftCBOR、ZIPFoundation + FMDB/MJExtension 源码，共 23 MB |
| 链接 | ✅ 真机架构构建通过（模拟器不链接，走 `canImport` 兜底） |
| 能力 | 扫描 → 连接 → 默认密码 0000 校验 → 电量 → 心率 → 当天步数；读不到返回 `nil`，不伪造 |
| 未验证 | ⛔ **真机实测**（需要一台 iPhone + 已付费签名或 TestFlight） |
| 接入细节 | [ios-ble-integration.md](ios-ble-integration.md) |

## 六、CI 与工程

| 项 | 说明 |
|---|---|
| 主仓（私有） | GitHub `zhongyi` + Gitee `origin`，含全部源码与文档 |
| iOS CI 仓（公开） | `git@github-ios:stonehuang43835-spec/zhongyi-ios.git`，只含 `hardware/ios` + workflow |
| 同步命令 | `powershell -File tools\ios_public_sync.ps1`（`-Shots` 触发截图） |
| 读结果 | `git fetch ios-public ci-logs` → `git show FETCH_HEAD:ci-logs/last-build.log` |
| 门禁 | 模拟器构建 ✅ + 真机架构构建（BLE 链接）✅，任一失败即红 |
| 截图 | 核心路由 20 页（`00-login` + 4 Tab + 15 个二级页），`docs/ios-shots/` |

## 七、未验证项（不可声称已完成）

1. **真机 BLE 实测**：未做过一次"扫描→连接→密码→读数"的真机流程；
2. **会员购买（IAP）**：未配置商品、未接 StoreKit、未做收据校验；
3. **真实后端联调**：所有截图基于 `-demoSession` 演示数据，没有一页连过生产；
4. **全量多语言**：88 / 约 440 条；
5. **无基准的 17 页**：只验证了"能开、结构统一、文案完整"，不能声称与 Android 一致；
6. **推送通知、应用内更新、ECG**：均未实现（ECG 依赖 BLE）。

## 八、需要你提供的三样东西

| 需要 | 用途 | 放置要求 |
|---|---|---|
| Apple 付费开发者账号（Team ID + App Store Connect API Key） | 真机签名 / TestFlight / IAP | 只放 CI Secrets，**不要贴在聊天里** |
| Apple 内购商品 ID（如 `membership.personal.year99`） | 会员购买 | App Store Connect 后台创建 |
| 一个测试账号（手机号 + 密码） | 真实后端联调 | 单独创建，验完清理，不写进仓库 |

## 九、下一步建议顺序

1. 真机签名 → 跑通 BLE 扫描/连接/读数（半天到一天）；
2. 真实后端联调：按 [ios-backend-integration-checklist.md](ios-backend-integration-checklist.md) 的 13 页逐项核对；
3. IAP 商品创建 → 接 StoreKit 2 + 服务端验签；
4. 本地化按文件继续抽取（优先 4 个 Tab 与 22 个已比对页面）；
5. 等 Android 端补齐 17 页的基准截图后，做最后一轮逐块比对。
## 十、最终验证记录（2026-12-02）

| 项 | 结果 |
|---|---|
| 代码提交 | 私有仓 `1365283`（本地化 94 key） |
| 公开仓构建提交 | `0256581`（`ci: i18n batch6 [build]`） |
| 模拟器构建 | ✅ `BUILD SUCCEEDED` |
| 真机架构构建（链接 BLE SDK） | ✅ `BUILD SUCCEEDED` |
| CI 截图 | ✅ 23 张，全部非空 |
| 页面源码 | 39 个 Swift 页面文件 |
| 本地化 | 90+ key × 10 语言 |
| 文档 | 10 份 `docs/ios-*.md`，入口 [ios-README.md](ios-README.md) |
| 工作区 | iOS 相关文件已全部提交，无未提交改动 |

> 说明：截图基于 `-demoSession` 演示数据与模拟器，**不是**生产环境真实账号；真机 BLE 与 IAP 未验证。

