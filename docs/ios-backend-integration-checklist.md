# iOS 真实后端联调清单（2026-12-01）

## 现状

- 目前所有页面截图与冒烟都跑在 **演示模式**（启动参数 `-demoSession`），`APIClient.payload` 命中 `DemoMode` 后返回本地演示数据，**没有真实请求**。
- 去掉该参数即走真实接口（`https://tend.ldityun.com`），代码路径完全一致，区别只在数据来源。

## 需要准备的凭据（不要写进仓库）

| 凭据 | 用途 | 存放要求 |
|---|---|---|
| 测试账号手机号 + 密码 | 登录、取 `member_id` | 只放在本机环境变量 / CI Secrets；**禁止提交到仓库与文档** |
| 对应成员的档案 | 首页/档案/指标页有数据 | 测试成员建议单独创建，验证后清理 |
| （可选）App Store Connect API Key | 后续签名与 TestFlight | 只在 CI Secrets |

仓库里始终不出现密码；如果 CI 要跑真实接口，用 GitHub Secrets（`IOS_TEST_PHONE` / `IOS_TEST_PASSWORD`）注入环境变量，由测试代码读取。

## 启动方式

```bash
# 演示数据（用于截图与布局回归）
xcrun simctl launch <device> com.lingdong.kangyang.voice.ios -demoSession -demoTab 0

# 真实后端（手动登录）
xcrun simctl launch <device> com.lingdong.kangyang.voice.ios
```

## 逐页回归清单（每页 3 条判定）

| 页面 | 数据来源 | 空态 | 错误态 |
|---|---|---|---|
| 登录 | `/users/login` 返回 token | 手机号/密码为空时按钮禁用 | 密码错误提示、网络失败可重试 |
| 今日 | `/daily-care/morning`、`/daily-guidance`、`/wearables/summary` | 无数据时显示 `--` 而非 0 | 断网保留旧值并提示 |
| 问询 | `/voice/turn/text-stream` SSE | 空会话显示默认 4 问 | 402 提示额度不足；流中断可重发 |
| 档案 | `/records/members/{id}`、`/health-overview` | 无评分显示"暂无评分" | 403 时提示无权限 |
| 指标详情 | `/wearables/metrics` | 无点显示"该时间段暂无数据" | 加载失败显示重试 |
| 健康状态 | `/health-overview`、`/ai` | AI 未生成时可点生成 | AI 失败提示 |
| 舌象 | `/tongue/analyze`、`/history` | 无记录空态 | 保存失败必须显示 `save_error` |
| 记录中心 | `/checkups`、`/documents`、`/timeline` | 空分栏提示 | 单接口失败不影响其他栏 |
| 会员 | `/membership/status`、`/plans` | 未开通显示"未开通" | 403/401 提示重新登录 |
| 家庭 | `/records/families/{id}`、`/invites/requests` | 无成员/无申请空态 | 审批失败提示 |
| 设备 | `/devices?member_id` | 无设备空态 | 同步失败提示 |
| 教练/咨询 | `/coaches`、`/coach-consultations` | 无教练空态 | 提交失败提示 |
| 隐私 | `/clinical/privacy/export|delete` | — | 删除失败不得显示成功 |
| 后台监测 | 本地 `@AppStorage` | — | **尚未接服务端，已知差距** |

## 判定标准（缺一不可）

1. **真实数据**：字段与 Android 同源，单位/时区/空值一致；
2. **真实错误**：断网、401、402、500 各有明确提示，不白屏；
3. **可恢复**：任何失败后能重试或返回，不卡死。

## 已知阻塞

- 穿戴 BLE 与会员购买需要厂商 SDK / Apple IAP 配置，真实联调无法覆盖这两项。
- CI 中跑真实接口需要把测试账号放进 Secrets；没有账号前，CI 只验证演示数据路径。
