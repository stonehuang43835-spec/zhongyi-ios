# 测试阶段全量放开会员/额度（2026-12-03）

## 行为

- 新增总开关 `BETA_UNLIMITED_USAGE`（默认开启；当前测试阶段）。
- `MembershipMiddleware`：所有已登录用户跳过会员/试用/onboarding 拦截（仍校验 JWT；无 token 的接口照常 401）。
- `membership_service.consume_usage`：AI 功能不扣次数、不校验 TOKEN，返回 `source=beta_unlimited`、`remaining=-1`，客户端不会再收到 402 `TokenRequired`。
- `membership_service.resolve_access`：所有账号返回 `has_access=true`、`status=active`、`plan_type=beta_unlimited`，`/membership/status` 不再显示到期/额度；onboarding 状态保留真实值。
- 支付/订单接口保留，但不再是使用前提；不修改已有订单、权益、价格数据。

## 回退

生产恢复收费时，在服务器环境设置：

```
BETA_UNLIMITED_USAGE=0
```

然后重建 backend（`docker compose ... up -d --build backend`）。代码里 `beta_unlimited()` 会恢复原有会员/额度校验。

## 边界

- 仅关闭“使用门槛”，不伪造会员订单/权益，不影响已有付费用户。
- 所有用户仍受账号鉴权、数据归属、医疗安全规则约束。
- 测试期结束后应恢复开关，并检查 `TokenRequired`/`MembershipRequired` 链路。
