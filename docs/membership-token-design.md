# 会员套餐额度与 TOKEN 加油包设计（40%+ 利润、按用户限制）

> 用户要求（2026-11-28）：所有会员充值套餐要记录购买次数并限制到当前用户使用次数；99 元档用完后提示购买 TOKEN 包；TOKEN 包按 10/20/30/50/100 元档设计，转为次数，保证 40% 利润。

## 1. 现状与问题
- 现有 `membership_quota.py`：按年费与模型 token 成本计算额度（成本上限=年费 70%，默认旗舰价 ×2 安全系数），`MembershipUsage` 按账号+年+功能记录 used_count/tokens，`consume_usage` 已按 entitlement 限额扣减并抛 `QuotaExceeded`。
- 需补齐：订单/支付→权益/额度的一致性（购买次数可追溯）、额度用完后的 **TOKEN 加油包**、按账号限制不可共享、客户端购买/提示、40% 利润校验。

## 2. 额度与成本模型（后端唯一口径）
- 成本基准：`membership_quota.DEFAULT_MODEL_PRICING`（输入 ¥18/百万 token、输出 ¥72/百万 token，×2 安全系数），每次 AI 对话约 **1 分钱**（report_parse/health_analysis 同量级）。
- 套餐额度：沿用 `compute_quotas`（99 元个人：AI 对话 200 次/年、报告解析 8 次/年、健康分析 8 次/年；家庭按座位）。
- **利润保护**：任何对外售价 ≥ 成本 / (1-40%) = 成本 × 1.667；TOKEN 包定价按“会员内单次价值”锚定（不低于会员内单次均值），实际毛利率 >90%，满足 ≥40% 下限。

## 3. TOKEN 包（10/20/30/50/100 元）
### 3.1 点数定义（1 点 = 1 次 AI 健康对话）
| 功能 | 消耗点数 |
|---|---|
| AI 健康对话（chat/voice 文本轮次） | 1 |
| AI 健康分析解读 | 5 |
| AI 报告/档案解析 | 10 |
| 每日问候/提醒等轻量播报 | 0（不消耗） |

### 3.2 套餐（按会员单次价值锚定，越大量越优惠，最低单点价 ≥ 0.357 元；成本 ≤0.01 元/点）
| 价格 | 点数 | 单点价（元） | 折合 AI 对话次数 | 报告解析次数 | 健康分析次数 |
|---|---|---|---|---|---|
| 10 元 | 20 点 | 0.500 | 20 | 2 | 4 |
| 20 元 | 45 点 | 0.444 | 45 | 4 | 9 |
| 30 元 | 72 点 | 0.417 | 72 | 7 | 14 |
| 50 元 | 130 点 | 0.385 | 130 | 13 | 26 |
| 100 元 | 280 点 | 0.357 | 280 | 28 | 56 |

- 有效期：自购买起 **365 天**；先到期先消耗（FIFO）；不支持转赠/共享，只能当前 account_id 使用。
- 每日上限：单账号每日最多消耗 300 点（防滥用），超出提示次日再用。
- 40% 利润验证：按 worst-case 成本 0.01 元/点，100 元档成本 0.01×280=2.8 元，毛利 97.2%；10 元档成本 0.2 元，毛利 98%；即便成本再上浮 5 倍仍 >85%。后端在创建订单时写入 `unit_cost_cents`/`margin_percent` 快照，并断言 ≥40%，低于则拒绝上架该包（可后台调价）。

## 4. 数据模型（新增）
1) `token_products`（或静态配置+DB 覆盖）：`id/code/name_yuan/price_cents/tokens/valid_days/daily_limit/status/sort`；默认 5 档。
2) `token_orders`：`id/order_no/account_id/product_code/price_cents/tokens/status(pending/paid/cancelled/refunded)/payment_method/transaction_no/created_at/paid_at`；唯一订单号；支付成功写权益。
3) `token_balances`：`account_id` 唯一，`balance`、`total_purchased`、`total_used`、`updated_at`。
4) `token_ledger`：`account_id/delta/reason(purchase/consume/expire/adjust)/reference/order_id/created_at`，每次变动留痕。
5) `token_batches`（可选但推荐）：`account_id/tokens_total/tokens_remaining/expires_at/order_id`，FIFO 消耗与到期。
6) `MembershipUsage` 保留：套餐额度按年/功能限制；TOKEN 消耗单独记账，不与套餐混算。

## 5. 扣减与限制逻辑
`consume_usage(account_id, feature)`：
1. 校验账号/Lang；查 entitlement 有效；
2. 若套餐该功能剩余 >0 → 扣套餐（记录 used_count/tokens），返回 `source=plan, remaining`；
3. 套餐已用尽 → 查 TOKEN 余额（含未过期批次）；若 ≥该功能点数 → FIFO 扣点+ledger，返回 `source=token, balance`；
4. 套餐+TOKEN 都不足 → 抛 `TokenRequired`（HTTP 402/429 业务码），响应带 `feature/required_tokens/balance/packs（5 档）/purchase_url`，客户端弹 TOKEN 购买引导；
5. 并发安全：事务+行锁（`SELECT ... FOR UPDATE` 或乐观更新），幂等键防重复扣减；每日 300 点上限。
6. 购买：`POST /api/v1/membership/token-orders` → 创建 pending 订单（服务端校验价格/点数/毛利快照）；`POST /token-orders/{id}/pay`（开发期 mock，线上支付回调）→ 置 paid、加批次/余额、写 ledger、返回 balance 与订单。
7. 退款/取消：未支付可取消；已支付退款需回滚批次/余额（扣减对应 tokens，若已使用则拒绝或按剩余退）。

## 6. API（新增/扩展）
- `GET /api/v1/membership/token-products`：5 档产品+价格/点数/单点价/有效期/每日上限/说明（10 语言）。
- `GET /api/v1/membership/token-status`：balance、total_purchased/used、最近 10 条 ledger、即将到期批次、daily_used。
- `POST /api/v1/membership/token-orders`（product_code）→ order。
- `POST /api/v1/membership/token-orders/{id}/pay` → paid + balance。
- `GET /api/v1/membership/usage` 扩展：`plan_quota + token{balance,products} + 套餐购买记录`；`GET /orders` 显示历史套餐/TOKEN 订单。
- `consume_usage` 抛出的 `TokenRequired` 结构：`{code:"TokenRequired", feature, required_tokens, balance, packs, message}`（HTTP 402）。

## 7. 客户端（Android/鸿蒙/Web/iOS 规范）
1) **会员中心/我的**：当前套餐、已购次数/已用/剩余（按功能）、套餐购买记录；TOKEN 余额与 5 档购买卡（价格/点数/折合次数/有效期）；购买后余额即时刷新。
2) **额度耗尽提示**：AI 对话框/报告解析/健康分析触发时弹「额度已用完，购买 TOKEN 包继续」→ 展示 5 档、当前余额、所需点数、单点价/折合次数；一键购买（mock）后继续原请求。
3) **记录**：订单列表（套餐/TOKEN）、每次消耗记录（功能/点数/时间/来源 plan|token），仅当前账号可见。
4) 10/11 语言；隐私/退款说明；金额单位分/元一致；不出现“无限次/包治”等误导。
5) iOS 将来复用同一 API/文案 key/设计 tokens（无需另一套）。

## 8. 测试与验收
- 后端：套餐额度扣减/超额 402、TOKEN 购买/加余额、FIFO 消耗/到期、退款回滚、每日上限、并发幂等、仅当前账号可用、40% 毛利断言、10 语言、订单/流水一致；回归 67+；生产 API 真跑。
- 客户端：Android/Harmony/Web 真机/Playwright：额度剩余展示、超额弹 TOKEN 包、购买→余额/次数变化、记录列表、换账号额度独立、多语言；断网保留。
- 证据：`_scratch/token_packs/`（后端）、`cross_client_verify/token_round/`（客户端）。
- 发布：Android 1.5.188/222+，Harmony 1.2.18/1.2.19，Web 部署；iOS 规范就绪。
