# 灵动康养云 iOS 工程（骨架）

状态：**骨架，未编译验证**（本机是 Windows，无 Xcode）。等 Apple 个人开发者账号 + macOS 构建环境（云 CI 或 Mac）就绪后，第一步先跑通编译。

## 1. 已实现

| 模块 | 内容 |
|---|---|
| `Core/APIClient.swift` | 统一信封 `Code/Message/Data`、字段取值助手（`str/num/int/obj/list`）、Bearer、`Accept-Language` |
| `Core/HealthAPI.swift` | P0 端点：建档状态、问候、档案、概览、AI 概览、档案归档、趋势、画像、今日准则、今日提醒、日报、体检、文档、时间线、舌象历史、穿戴 summary/metrics/daily、目标、任务、设备、会员 |
| `Core/SessionStore.swift` | 登录 `/api/v1/users/login`、建档状态取 `member_id`、账号语言 |
| `Core/RealtimeVoiceClient.swift` | `/api/v1/voice/realtime`：16k PCM 上行、事件解析、mp3 播放队列、本地 RMS 打断 |
| `DesignSystem/` | `care_*` tokens + HeroCard/PrimaryButton/SectionTitle/Chip/MetricTile/GhostButton/InputField/LoadingBar/EmptyState/Banner/IconCircle |
| `Features/Main/` | 四 Tab 外壳（今日/问询/档案/我的）+ 中央语音按钮；今日页接 morning/daily-guidance/wearable summary |
| `Features/Voice/` | 语音对话 Sheet |
| `Features/LoginView.swift` | 登录页 |

### 覆盖进度

| 优先级 | 页面数 | 已实现 |
|---|---|---|
| P0 | 12 | 登录、今日（部分） |
| P1 | 18 | 0 |
| P2 | 6 | 0 |
| 其他（询价/档案/我的/设备/会员…） | 约 14 | 0（占位页） |

编译状态：`BUILD SUCCEEDED`（GitHub Actions，macOS 26.7 / Xcode 26.6，免签名模拟器构建）。运行时未验证（无模拟器/真机）。

协议契约见 [docs/voice-realtime-protocol.md](../../docs/voice-realtime-protocol.md)；页面与功能范围见 [docs/ios-full-page-spec.md](../../docs/ios-full-page-spec.md)。

## 2. 工程生成

工程文件由 **XcodeGen** 生成（避免手写 `.pbxproj` 冲突）：

```bash
# macOS
brew install xcodegen
cd hardware/ios/LingdongKangyang
TEAM_ID=你的TeamID xcodegen generate
open LingdongKangyang.xcodeproj
```

`project.yml` 里 `DEVELOPMENT_TEAM: "$(TEAM_ID)"`，CI 或本地通过环境变量注入，不把 Team ID 写死进仓库。

## 3. 没有 Mac 的构建方式

1. 建一个私有 Git 仓库（GitHub/Gitee），把 `hardware/ios` 推上去；
2. 用 GitHub Actions 的 `macos-14` runner 编译（模板见 `ci/ios-testflight.yml`）；
3. 签名用 **App Store Connect API Key**（Issuer ID + Key ID + `.p8`）放进仓库 Secrets；
4. 产物上传 TestFlight，在 iPhone 上装 TestFlight 验收。

> 本地仓库已初始化，`origin` 为 Gitee 私有仓库 `git@gitee.com:dgstonehuang/zhongyi.git`；GitHub 作为镜像仓库用于跑 macOS CI。

### 3.1 已经配好的「只编译」流水线

`.github/workflows/ios.yml`：`xcodegen` 生成工程 → `xcodebuild` 编模拟器包（`CODE_SIGNING_ALLOWED=NO`）。
**不需要 Apple 开发者账号**，目的就是把当前未编译的 Swift 代码编过、暴露报错。签名/TestFlight 的步骤留到账号到位后再加。

## 4. 已知未做（按优先级）

1. Keychain 存 token（现在在 UserDefaults，上线前必须改）；
2. 首页健康数据卡、档案、指标详情、日报 —— 按 `docs/android-full-page-inventory.md` 逐页实现；
3. 智能穿戴 BLE（Veepoo iOS SDK）与 `/devices` 绑定、自动同步同参；
4. 会员/TOKEN：**iOS 必须走 IAP**，跳微信/支付宝会被拒审；
5. 多语言（Base + 10 语言）与文案 key 对齐；
6. 麦克风前台权限、后台音频策略（iOS 不允许后台常驻唤醒，只能前台对话）。

## 5. 编译后第一轮自测

- 登录一个已在安卓/鸿蒙建过档的账号 → 能拿到 `member_id`；
- 进入语音 Sheet → 说一句话 → 看到 `asr` 文本与逐句 `reply`；
- 播放中说话 → 触发打断（`interrupt`）→ 停止播放并回到聆听；
- 断网 → 提示"连接已断开"，返回后不崩溃。

<!-- beta retry 2026-12-10 14:36:22 -->

<!-- retry b24 20:03:54 -->
<!-- shots 2026-12-14 06:45:00 -->
