# 家庭多成员账号同时在线：预警广播端到端验证报告

- **任务**：task-4（Owner：family-alert-verify）
- **执行时间**：2026-11-28 06:33–06:47（Asia/Shanghai，主机时间）
- **生产后端**：`https://tend.ldityun.com`（Docker `zhongyi-backend`，未重启、未改源码、未部署）
- **App**：Android 1.5.170 / versionCode 204（`hardware/android/app/build/outputs/apk/debug/app-debug.apk`，SHA256 `7215E026…A88A5A`，与在线清单一致），设备 `emulator-5554`（Android 14）
- **代码依据**：
  - 后端：`zhongyi-agentic/backend/app/src/controller/realtime_notify_controller.py`、`service/records_service.py:2393-2421`（报告风险自动广播 hook）、`service/checkup_analysis_service.py`（风险分级规则）
  - App：`hardware/android/app/src/main/java/com/lingdong/kangyang/voice/RealtimeNotifyService.java`、`FamilyAlertNotifier.java`、`AnomalyNotifier.java`、`RecordsCenterActivity.java:592-609`
- **证据目录**：`_scratch/family_alert_verify/evidence/`（全部证据已脱敏，未写任何密码/密钥）

## 一、结论

**后端语义与 App 接收链路全部通过；跨家庭隔离成立；去重成立。** 共 6 类 18 项检查全部 PASS：

1. **真实链路成立**：家庭成员 B 创建「高风险 / 中风险检查报告」→ 后端 `_create_checkup_with_items` 自动判定 `risk_level=high/medium` 并写入 `family_alerts` 广播表（`source_id=checkup:<id>:<risk>`）；未使用接口级广播冒充真实链路。
2. **A、B 都可见（含本人）**：A（家庭创建者）与 B（被广播成员本人）的 `GET /api/v1/notifications/family-alerts` 都返回同一条广播，字段含 `member_id=触发成员`、`alert_type=report`、`severity=high/medium`。
3. **跨家庭隔离**：另一个测试家庭的账号 C 的列表始终只有自己家庭的 3 条旧预警，触发前后数量/内容不变（A 家庭广播对 C 完全不可见）。
4. **去重成立**：同 `family+alert_type+source_id` 重复 POST 返回同一条记录、行数不增；App `RecordsCenterActivity.publishCheckupAlerts` 的重复发布路径（同 `checkup:<id>:<risk>`）命中后端自动广播的去重，A/B 列表条数不变。
5. **App 端收到系统通知**：模拟器安装 1.5.170/204、登录测试账号 A 后，`RealtimeNotifyService` 常驻每 3s 轮询；B 触发高风险报告后 **1.49s** 收到系统通知（通道 `family_health_alert`，IMPORTANCE=4 HIGH），中风险同样到达；通知权限被关闭时通知不出现，恢复后新预警 **2.64s** 恢复到达。
6. **发现 4 个需要修复的问题**（详见第七节）：通知权限关闭期间预警被静默消费且不补发、App 内无家庭预警兜底入口、后端"当前家庭"解析依赖成员创建顺序、广播 `member_id` 归属校验缺失；另有 5 条低优先改进项。

> 一句话：**「家庭健康异常强制通知」的核心链路（后端判定→广播→全家可见→App 系统通知）已可复现地验证通过；主要风险集中在"通知权限被用户关闭"场景和 App 内缺少兜底提醒。**

## 二、验证对象与测试数据（全部为既有测试账号/测试家庭）

| 角色 | 账号（测试号） | account_id | 家庭 | 成员记录 |
|---|---|---|---|---|
| A（家庭创建者，模拟器登录） | 19900008128（测试号 `phone_a`，显示名 `invite-test-8128`） | d87d0ed7-4ba9-4940-a2fc-c2b2943f5f67 | `379aa063-6c5e-43a3-bd49-915f445cfcdb`「邀请联调家庭」 | A 本人成员 `bef5b9f7-b428-43e4-9f5c-c6c385de8e6b` |
| B（家庭成员，仅 HTTP 会话） | 19900018128（测试号 `phone_b`） | fbab59bc-3fa1-4b1e-9050-38bc1f693a38 | 同 A 家庭（同时保留自己的个人家庭 `33e60163-…`） | B 在 A 家庭的成员 `d8db63e0-4b75-4fe1-95ac-c4d42d499566`「邀请联调成员」 |
| C（隔离对照，另一测试家庭） | 19875312786（测试号 `pending_home_account`，显示名 `pendinghome343`） | 94ac02d1-2eb4-4966-bdba-2f10bc509a7b | `569fd3f4-340f-4d84-b543-96b32bfb0e99`「审核通知家庭338」 | `8f78df31-…` |

> 注1：A/B/C 均为**测试账号**（199 测试号段，来自既有联调脚本产物），只用于本次验证；密码只从既有测试账号 JSON 运行时读取，**未在任何文件/回复中写入明文**（本报告与所有脚本均不含密码）。
> 账号来源：A/B 复用上一轮联调脚本 `_scratch/test_invite_api.py` 创建的测试账号（文件 `_scratch/invite_test_result.json`）；C 复用 `_scratch/pending_home_account.json` 的测试账号。**未注册新账号，未使用/修改任何真实用户档案。**

**本次新增测试数据（全部落在测试家庭内，未触碰他人数据）**

- 挂在 B 成员上的检查报告 9 条：高风险 5 条（CEA 20/22/24/26/28 ng/mL，>3 倍上限触发 high）、中风险 4 条（总胆固醇 6.5/6.6/6.8/6.9 mmol/L，超上限触发 medium），机构固定「联调验证机构（测试数据）」；
- `family_alerts` 12 条：`report/high`×5、`report/medium`×4、`wearable/medium`×2、`wearable/low`×1（后者为去重/归属/回退用例）；
- 依据：`GET /api/v1/notifications/family-alerts?limit=100`（A/B 均 12 条）、`GET /records/members/{B成员}/checkups`（9 条）。

## 三、后端语义验证（生产 API，真实链路优先）

### 3.1 真实链路：检查报告风险自动判定 → 家庭广播

同一后端函数 `records_service._create_checkup_with_items()`（`records_service.py:2393-2421`）在报告入库时计算 `analysis.risk_level`，为 medium/high 时写 `FamilyAlert`（`alert_type=report`、`source_id=checkup:<checkup_id>:<risk>`、`family_id=成员所在家庭`）。**App 上传报告解析与手工创建报告都走该函数**，本次通过其手工创建入口 `POST /api/v1/records/members/{B成员}/checkups` 触发（真实入库链路，非直接写广播表）。

请求（B 会话，脱敏无密码）：

```json
POST /api/v1/records/members/d8db63e0-4b75-4fe1-95ac-c4d42d499566/checkups
{"checkup_date":"2026-11-28","institution":"联调验证机构（测试数据）","checkup_type":"laboratory",
 "summary":"家庭预警联调验证报告（测试数据，非真实用户）",
 "items":[{"item_name":"癌胚抗原（CEA）","value_text":"20.0","value_num":20.0,"unit":"ng/mL",
           "ref_low":0.0,"ref_high":5.0,"ref_text":"0-5"}]}
```

响应（HTTP 200）关键字段：`id=718ced12-…`、`analysis.risk_level="high"`、`analysis.risk_label="高风险"`、`analysis.risk_summary="本次报告整体为高风险：癌胚抗原（CEA） 偏高。…"`。

随后后端自动产生广播行（A 的 GET 响应，原文节选）：

```json
{"id":"84f51971-1bee-4dce-ac3b-454a1a10713d",
 "family_id":"379aa063-6c5e-43a3-bd49-915f445cfcdb",
 "member_id":"d8db63e0-4b75-4fe1-95ac-c4d42d499566",
 "member_name":"邀请联调成员","alert_type":"report","severity":"high",
 "title":"邀请联调成员的检查报告风险高",
 "body":"本次报告整体为高风险：癌胚抗原（CEA） 偏高。这些结果需要尽快由对应专科医生复核，不能只靠调养。",
 "source_id":"checkup:718ced12-dc38-4f39-9081-44b7f11371b0:high",
 "created_at":"2026-11-27T22:36:07.837460"}
```

中风险用例：总胆固醇 6.5（参考 2.8–5.2）→ `analysis.risk_level="medium"`，自动广播 `source_id=checkup:707b96ea-…:medium`，A/B 同样可见。

### 3.2 A、B 均可见（含触发者本人）

| 检查项 | 触发前 A | 触发后 A | 触发前 B | 触发后 B |
|---|---|---|---|---|
| 高风险报告广播可见 | 0 | 1（命中 `checkup:718ced12…:high`） | 0 | 1 |
| 中风险报告广播可见 | — | 1（命中 `checkup:707b96ea…:medium`） | — | 1 |
| 列表条数 | 0 | 1→2 | 0 | 1→2 |

> 结论：触发者 B 本人和家庭其他成员 A 都能在各自会话的 `GET /api/v1/notifications/family-alerts` 中看到同一条广播；`member_name=邀请联调成员`（触发成员）——满足「含本人」语义。

### 3.3 跨家庭隔离

C 家庭（`569fd3f4-…`）在验证开始前已有 3 条历史预警（`report/medium`、`wearable/high`、`report/high`，属于早前联调测试，非本次数据）。本次 A 家庭触发 12 条广播后，C 的列表**仍为 3 条且全部 `family_id=569fd3f4-…`**，无任何 A 家庭 `source_id`/`family_id` 泄漏。证据：`backend_e2e.json` 的 `high_broadcast.assert.C_isolated` / `medium_broadcast.assert.C_isolated`，以及 `backend_followup.json` 的 `isolation_check`。

### 3.4 去重（同一 `source_id` 只产生一条）

1. **接口级**：B 连续两次 `POST /api/v1/notifications/family-alerts`，body 相同、`source_id=verify-dedup-20261128063559`：
   - 第 1 次返回 `id=…`，第 2 次返回**同一个 id**（HTTP 200），A 列表对该 `source_id` 只命中 1 条，列表条数不变（`dedupe.visible_count_a=1`）。
2. **App 重复发布路径**（`RecordsCenterActivity.publishCheckupAlerts` 会用 `source_id=checkup:<id>:<risk>` 再 POST 一次）：B 用同一 `source_id=checkup:718ced12-…:high` 重复发布 → 返回已存在的广播 id `84f51971-…`，A/B 列表条数前后都是 3，**无重复行**（`app_republish_dedupe.count_unchanged=true`）。
3. 后端自动广播 hook 自身也做同样去重（`records_service.py:2402-2409`），再加 `POST` 端点去重（`realtime_notify_controller.py:83-94`），双保险。

### 3.5 鉴权与边界

| 用例 | 结果 |
|---|---|
| GET 未登录 | 401 `Code=Unauthorized` |
| POST 未登录 | 401 `Code=Unauthorized` |
| GET `limit=0` / `limit=1000` / `limit=abc` | 200（回退 30 / 截断 100，返回 12 条）；422 参数校验 |
| POST 缺 `title` | 422 校验失败（未落库） |
| 重复轮询 | 15s 后再次 GET，条数/内容稳定（不重复生成） |
| 非法 `member_id`（`not-a-uuid`） | 200，回退归属到发布者本人成员（`fallback_to_self=true`） |

### 3.6 后端额外发现（非阻断，详见第七节）

- 广播归属：B 可用 A 的 `member_id` 发布预警，后端只校验「同家庭且成员 active」，**不校验发布者是否该成员本人**（实测存储 `member_name=invite-test-8128`）。
- "当前家庭"解析：`_current_member()`（`realtime_notify_controller.py:43-50`）取该账号最早创建的一条 active 成员记录。B 账号同时有「个人家庭成员」与「加入家庭成员」两条 active 记录，本次恰好解析到邀请家庭；若顺序相反 B 将收不到家庭预警（顺序依赖，非确定性语义）。
- `created_at` 为 naive（服务器 UTC）返回，不带时区。

## 四、App 侧验证（emulator-5554，Android 14）

### 4.1 安装与登录

1. `adb -s emulator-5554 install -r app-debug.apk` → Success；`dumpsys package` 确认 `versionCode=204 / versionName=1.5.170`；SHA256 与在线清单一致（`7215E026…A88A5A`）。
2. **环境注意（重要）**：模拟器 DNS 故障——`ping 43.142.53.224`、`ping 8.8.8.8` 都通，但 `ping tend.ldityun.com` 报 `unknown host`（解析器 10.0.2.3 不可用，宿主机解析正常）。因此 App 会话使用 `http://43.142.53.224`（同一生产后端、`usesCleartextTraffic=true`）；**HTTPS 生产域名路径已用 Python 会话验证，两者返回完全相同的 12 条预警集合**（`final_state.json.https_and_http_same_set=true`）。
3. 清理旧的测试账号会话后（模拟器原登录的 `pendinghome343` 也是测试账号，非真实用户），UI 登录 A（手机号+密码+服务器地址），`shared_prefs/voice_robot_session.xml` 确认：`member_id=bef5b9f7-…`、`family_id=379aa063-…`、`display_name=invite-test-8128`、`server=http://43.142.53.224`；token 仅记录前 8 位 `eyJhbGci…`（JWT 头相同，会话区分以 account_id 为准）。
4. 登录后进入 MainActivity，首页显示「Good morning, invite-test-8128」（截图 `evidence/app_home_logged_in_A.png`）。

### 4.2 常驻服务与轮询（真实 logcat tag）

- 源码确认真实 tag：**`RealtimeNotify`**（`RealtimeNotifyService.java:23`）、`FamilyAlertNotifier`、`FamilyJoinNotifier`；**不是** `RealtimeNotifyService`。
- `dumpsys activity services`：`.RealtimeNotifyService`、`.HealthMonitorService` 均 running（`serviceType` 相关字段见 `app_verify.json`）。
- 轮询周期源码为 **3000ms**（`RealtimeNotifyService.java:72`），每轮 3 个请求（`FamilyJoinNotifier.checkAll` 2 个 + `FamilyAlertNotifier.poll` 1 个）。
- 实测通知到达延迟 1.2–2.6s，与 3s 轮询一致；**成功轮询没有日志**（`FamilyAlertNotifier.poll` 成功路径不打 Log），因此本次用 `dumpsys notification --noredact` + 本地 `seen_ids` + 截图取证（见第七节第 7 条建议）。

### 4.3 通知权限状态（Android 13+ 运行时权限）

| 阶段 | `POST_NOTIFICATIONS` | AppSettings importance |
|---|---|---|
| `pm clear` 后（首次启动，点「Later」） | `granted=false` | NONE |
| `pm grant` 后（等价用户允许通知） | `granted=true` | DEFAULT |
| T2 阶段 `pm revoke`（模拟用户关闭） | `granted=false` | NONE（且系统杀掉 App 进程） |
| T3 前重新 `pm grant`（恢复） | `granted=true` | DEFAULT（最终态已恢复允许） |

### 4.4 T1/T2/T3 结果

| 用例 | 操作 | 结果 |
|---|---|---|
| **T1** | 通知权限开启；B 创建高风险报告（CEA 22） | **1.49s 后系统通知到达**：标题「家庭健康预警 · 邀请联调成员」，正文「邀请联调成员的检查报告风险高：本次报告整体为高风险…」，通道 `family_health_alert`（IMPORTANCE=4 HIGH，带声音/振动）；截图 `evidence/app_notification_T1.png`；`dumpsys` 原文见 `evidence/notif_dump_T1.txt` |
| **T2** | `pm revoke` 关闭通知权限后 B 创建中风险报告（TC 6.6） | **12s 内无任何通知**（medium 计数 0→0）；系统因权限变更杀掉 App 进程（`logcat: Killing … permissions revoked`），`RealtimeNotifyService` 约 11s 后按 START_STICKY 自动重启，属 Android 正常行为 |
| **T3** | 重新 `pm grant` 恢复权限；B 创建高风险报告（CEA 24） | **2.64s 后通知恢复到达**；截图 `evidence/app_notification_T3.png` |
| 中风险通知 | 另两次触发（`appops` 尝试期间权限实际仍开启，见下方说明） | 中风险预警同样弹出通知（`dumpsys` 中记录标题「…检查报告风险中」，内容「本次报告整体为中风险：总胆固醇 偏高…」） |
| 前台场景 | T1 触发时 App 前台（`MainActivity` resumed） | 仍收到系统通知（家庭预警为强制通知，与 `AnomalyNotifier` 前台不打扰的策略不同） |
| 通知存续 | 最终 `dumpsys notification` | 同组「Lingdong Care Cloud」堆叠多条「家庭健康预警·邀请联调成员」；截图 `evidence/notification_shade_final.png` |

**关于两次无效的权限关闭尝试（保留在 `evidence/invalid_attempts/` 供避坑）**：在该模拟器/Android 14 上，`adb shell appops set <pkg> POST_NOTIFICATION ignore` 不生效；`appops set --uid 10193 POST_NOTIFICATION ignore` 虽显示 `Uid mode: ignore`，但通知仍被系统投递——**不能作为"用户关闭通知"的等价验证手段**。有效手段是 `pm revoke`（T2 已覆盖），其副作用是系统杀进程后自动重启服务（不影响结论，但测试时需预留 10–15s）。

### 4.5 App 本地"已读"状态

`shared_prefs/family_alerts.xml` 的 `seen_ids` 最终 12 条＝后端 12 条预警全部被轮询记录；其中：
- T1/T3（权限开启）的预警在 `seen_ids` 中有记录，且对应系统通知已实际弹出；
- **T2（权限关闭）的中风险预警同样被记录 `seen`，但从未 post 过通知** → 恢复权限后也不会补发（第七节 Bug 1 的直接证据）。

## 五、时间线（主机时间，2026-11-28）

| 时间 | 事件 |
|---|---|
| 06:33 | 读取 AGENTS/交接文档/后端源码/既有测试脚本，确认 tag、API、风险规则 |
| 06:35:59 | A/B/C 三个会话登录（`https://tend.ldityun.com`），基线：A=0、B=0、C=3 条预警 |
| 06:36:06 | B 创建高风险报告（CEA 20）→ 后端判定 high → 自动广播 |
| 06:36:07 | A 列表出现广播（`source_id=checkup:718ced12…:high`），B 同 |
| 06:36:11 | B 创建中风险报告（TC 6.5）→ 自动广播，A/B 均可见 |
| 06:36:13 | 接口级去重：相同 `source_id` POST 两次 → 同一 id、单行 |
| 06:36:39 | App 重复发布路径去重（`checkup:<id>:<high>`）→ 命中已有行，条数不变 |
| 06:36:41 | 归属校验用例：B 以 A 的 member_id 发布 → 存储 member_name=A（发现） |
| 06:40:23 | 模拟器安装 1.5.170/204、清数据、确认 DNS 故障后以 IP 服务器登录测试账号 A |
| 06:41:42 | App 前置快照：版本 204、A 会话、`RealtimeNotifyService` running、通知权限 false |
| 06:41:45 | `pm grant` 通知权限（granted=true / importance=DEFAULT），等待首轮基线 |
| 06:41:51.6 | **T1**：B 创建高风险报告 |
| 06:41:53.1 | **T1 通知到达（+1.49s）**，截图/dumpsys 取证 |
| 06:41:58.8 | `pm revoke` 关闭通知权限（系统杀进程并计划重启服务） |
| 06:41:59.1 | **T2**：B 创建中风险报告 |
| 06:42:11.2 | **T2 确认 12s 内无通知**（服务随后自动重启） |
| 06:42:13.1 | 重新 `pm grant` 恢复权限 |
| 06:42:18.4 | **T3**：B 创建高风险报告 |
| 06:42:21 | **T3 通知恢复（+2.64s）**，截图/dumpsys 取证 |
| 06:43:29–06:44:28 | 两次"appops 关闭通知"尝试失败（环境限制，标注为无效方法） |
| 06:45:07 | 最终态：A=12、B=12、C=3；https 域名与 http IP 结果一致；App 权限已恢复 allow；服务运行 |
| 06:45–06:46 | 清理/归档证据，确认无密码明文；`adb devices` 此时新增真机 `R5CY92FPJMR`（本任务未使用） |

## 六、通过/失败清单

### 6.1 通过（PASS）

| # | 检查项 | 证据 |
|---|---|---|
| 1 | 高风险报告后端自动判定（risk_level=high） | `backend_e2e.json` → `high_report.analysis_risk_level=high` |
| 2 | 高风险广播 A 可见 | 同上 `high_broadcast.A_ok=true` |
| 3 | 高风险广播 B 本人可见 | `high_broadcast.B_ok=true` |
| 4 | 跨家庭隔离（C 不可见） | `high_broadcast.C_isolated=true` |
| 5 | 中风险报告自动判定 + A/B 可见 + C 隔离 | `medium_broadcast.assert` 全 true |
| 6 | 相同 source_id 去重（同 id、单行） | `dedupe.same_id=true, single_row=true` |
| 7 | App 重复发布路径去重（无重复行） | `app_republish_dedupe.same_alert=true, count_unchanged=true` |
| 8 | 未登录 401（GET/POST） | `backend_edges.json` |
| 9 | 重复轮询结果稳定 | `auth_and_stability.repeat_poll_stable=true` |
| 10 | APK 1.5.170/204 安装成功，SHA256 与在线一致 | `app_verify.json`、`Get-FileHash` |
| 11 | 测试账号 A 登录成功且会话正确 | `pre_state.session_prefs.member_id=A成员` |
| 12 | `RealtimeNotifyService` / `HealthMonitorService` 常驻 | `service_before/service_final` |
| 13 | T1 通知到达（1.49s，标题/内容正确） | `T1.notification_found=true` + 截图 + dumpsys |
| 14 | T2 权限关闭 → 无通知 | `T2.notification_found=false`（12s） |
| 15 | T3 权限恢复 → 通知恢复（2.64s） | `T3.notification_found=true` |
| 16 | 通知渠道 `family_health_alert` IMPORTANCE=4（HIGH，声音/振动） | `notif_channel_and_records.txt` |
| 17 | 中风险通知可到达（标题/正文正确） | `notif_dump_final.txt` 中风险记录 |
| 18 | 前台时仍强制系统通知 | T1 时 MainActivity resumed + 通知到达 |

### 6.2 失败/未通过

| # | 项 | 说明 |
|---|---|---|
| F1 | 通知权限关闭期间到达的预警永久丢失 | Bug 1（第七节），T2 用例实测复现 |
| F2 | 双真机同时在线验证 | 本任务仅模拟器（A 登录 App）+ B HTTP 会话；真机 `R5CY92FPJMR` 在验证后期才出现在 `adb devices`，未使用（建议 task-7 补测） |
| F3 | App 内"前台提示" | App 无家庭预警列表页/横幅（`btnBell` 仅 Toast），只有系统通知；权限关闭时无任何 App 内提示（见 Bug 2） |

## 七、发现的 bug / 风险与建议修复（未改已部署后端源码）

> 按严重度排序；行号针对当前工作区源码（与生产已部署版本一致）。

### Bug 1（中）通知权限关闭期间，预警被"静默消费"，恢复权限后不补发

- **位置**：`FamilyAlertNotifier.java:50-87`（`poll`）：先把 `id` 写入 `seen_ids`（第 71-73 行）、再调 `notifyAlert()`；`notifyAlert()` 在无权限时抛 `SecurityException` 被 catch 吞掉（110-112 行）。
- **实测证据**：T2 用中风险报告触发（`alert_id=5ae9079b-…`），权限关闭的 12s 内无通知；恢复权限（T3）后该预警仍不补发；`seen_ids` 已含该 id。最终 `dumpsys` 中 medium 通知计数为 0（而中风险通知本身是可正常弹出的，见 4.4）。
- **影响**：用户在通知关闭时段（可能很久）内所有家庭中/高风险预警都被吞掉，且 App 没有任何二次提示；违背"家庭健康异常强制通知"的产品目标。
- **建议**：
  1. `poll()` 开头判断 `NotificationManagerCompat.from(ctx).areNotificationsEnabled()`，不可用时不更新 `seen_ids`（或只写"待通知"集合）；
  2. 把 `seen_ids` 拆成 `seen` 与 `notified` 两个集合，`notifyAlert` 成功后才写 `notified`，权限恢复后对 `seen - notified` 补发；
  3. 权限被关闭时在 App 首页/提醒中心显著提示"家庭预警通知已被系统关闭"并提供跳转设置；
  4. 服务端计数可加埋点（如 `family_alerts` 已读回执），便于统计未送达。

### Bug 2（中）App 内没有家庭预警兜底入口

- **位置**：`HomeFragment.java:174-175`：`btnBell` 点击仅弹 Toast；全局无家庭预警列表页（`GET /family-alerts` 只被 `FamilyAlertNotifier` 轮询用于本地通知）。
- **影响**：通知权限关闭、或用户清掉通知后，用户无法在 App 内看到"哪位家人出现了什么风险"；这也是 Bug 1 体验恶化的放大器。
- **建议**：把 `btnBell` 接到「家庭预警」页面（复用 `GET /api/v1/notifications/family-alerts?limit=30`），支持下拉刷新/已读；首页家庭成员卡增加风险红点；消息文案带 `member_name/severity/created_at` 并按本地时区展示。

### Bug 3（中）后端"当前家庭"解析依赖成员创建顺序，多家庭身份账号可能收不到预警

- **位置**：`realtime_notify_controller.py:43-50` `_current_member()`：`select(FamilyMember).where(account_id==当前账号, status=="active").order_by(created_at.asc()).first()`；GET（113-121 行）与 POST（73-77 行）都基于它。
- **实测证据**：B 账号有 2 条 active 成员记录（个人家庭 `33e60163` 的 `2b01198e-…`、邀请家庭 `379aa063` 的 `d8db63e0-…`），本次因邀请家庭成员创建更早才正确解析；而 App 会话里的 `family_id=379aa063` 并未参与该接口。
- **影响**：会因创建顺序不同出现"同一家庭 A 能看到、B 看不到"的不确定性；对「个人→加入家庭」流程（若先创建个人成员再加入）很可能漏广播。
- **建议**：接口增加可选 `family_id` 参数并由客户端传 `SessionStore.familyId()` 优先使用；否则按账号的默认家庭（`record.families.default_family_id`）或会员 `MembershipEntitlement.family_id` 解析；加入家庭时把个人 self 成员归档（`status=archived`）而不是保留双 active。

### Bug 4（中）广播 `member_id` 归属校验缺失（家庭成员可冒充他人发布预警）

- **位置**：`realtime_notify_controller.py:77-82`：只校验 `requested_member` 属于同家庭且 active，就把它作为广播归属；不校验发布者 == 该成员本人（或 owner 代理家人）。
- **实测证据**：B（家庭成员）用 A 的 `member_id=bef5b9f7-…` 发布 → HTTP 200，存储 `member_id=bef5b9f7-…`、`member_name=invite-test-8128`（"安全"测试用例，仅测试家庭内）。
- **影响**：任一家庭成员可伪造"某家人出风险"的强制通知，造成家庭内误报/骚扰；异常穿戴数据目前由 App 端发布，这种设计放大滥用面。
- **建议**：`member_id` 只允许等于当前账号自身成员（`self`），其他成员仅家庭 owner 可代发并需显式 `on_behalf_of` 字段；服务端记录 `created_by_account_id` 便于审计。

### Bug 5（低）穿戴类预警 `source_id` 无日期，同值的复发异常终身不提醒

- **位置**：`AnomalyNotifier.java:216`：`source_id = "wearable:" + top.metric + ":" + top.valueText`；后端去重键 = family+alert_type+source_id（`realtime_notify_controller.py:83-94`）。
- **影响**：心率 45 bpm 今天提醒过 → 下周再次 45 bpm 不会再播；且不同成员同值也共用一条（后端去重只看家庭+type+source_id，不含成员）。
- **建议**：`source_id` 加入日期（如 `wearable:heart_rate:45:20261128`）或异常事件时间窗口；后端去重键建议加 `member_id`。

### Bug 6（低）轮询频率与请求量偏高

- **位置**：`RealtimeNotifyService.java:60-88`：固定 `Thread.sleep(3000)`，每轮 `FamilyJoinNotifier.checkAll`（2 个请求）+ `FamilyAlertNotifier.poll`（1 个）；
- **影响**：单设备约 3 请求/3s ≈ 8.6 万请求/天，常驻前台服务持续耗电与服务器压力（生产 nginx/后端需承受 N 倍设备数）。
- **建议**：合并为单个 `/notifications/poll` 接口（申请人+预警一次返回）；5–10s 周期；App 前台/后台、充电/省电模式分级退避；重要节点保留"强制通知"。

### Bug 7（低）成功轮询无可观测日志

- **位置**：`RealtimeNotifyService` 的 `TAG="RealtimeNotify"` 仅在无 token/异常时打 Log；`FamilyAlertNotifier.poll` 成功路径无日志。
- **影响**：现场/联调无法用 logcat 确认轮询是否工作（本任务只能用 dumpsys/截图取证）。
- **建议**：debug 版输出 `poll #n items=x new=y notified=z`（tag 统一为 `RealtimeNotify`）；生产可仅保留故障日志。

### Bug 8（低）`seen_ids` 不区分账号；首登基线与换账号行为不稳定

- **位置**：`FamilyAlertNotifier.java:22-24`：`PREF="family_alerts"`、`KEY_SEEN="seen_ids"` 与账号无关；`baseline = !prefs.contains(KEY_SEEN)`（60 行）。
- **影响**：同设备换账号登录时不会重新建立基线（可能立刻弹旧预警），不同账号的 seen 混用；若新账号 token 变化而服务不重启，也会沿用旧会话 seen。
- **建议**：prefs key 带 account id（`seen_ids_<accountId>`）或在登录/退出时清理预警 prefs。

### Bug 9（低）`family_alerts.created_at` 无时区返回

- **位置**：`realtime_notify_controller.py:64`：`created_at: row.created_at.isoformat()`（naive；容器时区 UTC）。实测 `"2026-11-27T22:36:07.837460"` 对应北京时间 06:36。
- **影响**：App 目前不展示时间；鸿蒙端/后续通知中心若按本地时间解析会差 8 小时。
- **建议**：统一返回带时区 ISO8601（如 `...Z` 或 `+08:00`）。

### 观察项（非 bug）

- 后端自动广播与 App `RecordsCenterActivity.publishCheckupAlerts` 双写：source_id 规则一致时依靠去重无害，但属重复设计，建议文档化契约（`source_id=checkup:<uuid>:<risk>`）或删掉客户端重复发布。
- `severity` 仅限长未做枚举校验（任意字符串可落库/展示），建议 pydantic 用 `Literal["low","medium","high"]`。
- `POST /family-alerts` 对"不在任何家庭"账号返回 400 `NoFamily`，GET 返回空列表——语义可接受，建议 App 端提示文案对应。
- App 强制通知不区分前台（家庭预警有意如此），与穿戴异常 `AnomalyNotifier` 前台不打扰策略不同，建议在文档中明确。

## 八、限制与未验证项

1. **单设备**：A 在模拟器登录 App，B 仅有并发 HTTP 会话（同一时刻 A 的 App 轮询与 B 的 API 会话并行，但非"两台真机各自登录"）。双真机/双账号同时在线建议由 task-7（真机 `R5CY92FPJMR`）补测。
2. **模拟器 DNS 故障**：App 侧走 `http://43.142.53.224`（生产同机 IP、cleartext 开启），未在 App 内验证 `https://tend.ldityun.com` 域名路径；HTTPS 路径已由 Python 会话验证且数据集一致。
3. **App 发布侧未走 UI**：B 的触发使用 `POST /records/members/{B成员}/checkups`（与 App 上传报告解析走同一后端自动广播函数），未在模拟器上实际走「记录中心→上传报告/添加成员报告」UI；`RecordsCenterActivity.publishCheckupAlerts`/`AnomalyNotifier` 的 App 内发布链路以接口级等价调用验证（去重通过），未做 UI 级。
4. **未验证**：鸿蒙端接收；通知点击跳转/锁屏/勿扰模式；同一设备多账号切换；后端 ingest 层（穿戴异常仍由 App 端判定发布，后端未统一判定——交接文档已列为已知问题）。
5. **未使用真机**：验证期间 `R5CY92FPJMR` 出现在设备列表，但本任务范围与已规划的真机回归（task-7）不重叠，未对真机做任何操作。
6. **生产数据边界**：只操作测试家庭 379aa063 内测试成员（d8db63e0）的报告与广播；C 家庭 3 条历史预警为早前联调遗留，未改动；未删除任何数据、未改他人档案、未重启后端、未部署。
7. `pm revoke` 通知权限会触发系统杀 App 进程（Android 行为），服务约 11s 后 START_STICKY 重启；本次 T2/T3 结论已考虑该因素。

## 九、复现方法

所有脚本在 `_scratch/family_alert_verify/`（Python 3.12，仅标准库）：

```powershell
cd D:\DSH\zhongyi
# 1) 后端语义（真实链路 high/medium、A/B 可见、C 隔离、去重、401）
python _scratch\family_alert_verify\backend_e2e.py
# 2) 补充：App 重复发布去重 / 归属校验 / 非法 member_id 回退 / limit 截断
python _scratch\family_alert_verify\backend_followup.py
# 3) 接口边界（只读）
python _scratch\family_alert_verify\backend_edges.py
# 4) App 侧（前置：APK 已安装并登录测试账号 A，通知权限开启）
python _scratch\family_alert_verify\app_verify.py          # T1/T2/T3 + 证据
python _scratch\family_alert_verify\final_state.py         # 最终状态/截图/渠道/seen_ids
```

关键命令：

```powershell
$ADB='D:\tools\android-sdk\platform-tools\adb.exe'
& $ADB -s emulator-5554 install -r hardware\android\app\build\outputs\apk\debug\app-debug.apk
& $ADB -s emulator-5554 shell pm grant com.lingdong.kangyang.voice android.permission.POST_NOTIFICATIONS
& $ADB -s emulator-5554 shell dumpsys activity services com.lingdong.kangyang.voice | Select-String RealtimeNotifyService
& $ADB -s emulator-5554 shell dumpsys notification --noredact | Select-String '家庭健康预警'
# 真实 logcat tag（成功轮询无日志）：
& $ADB -s emulator-5554 logcat -v time -s RealtimeNotify:V FamilyAlertNotifier:V FamilyJoinNotifier:V
```

复现前置：测试账号凭据来自 `_scratch/invite_test_result.json`（A/B）与 `_scratch/pending_home_account.json`（C）；脚本运行时读取，不写盘。若 A/B 账号失效，按 `_scratch/test_invite_api.py` 流程（注册→建家庭→邀请→审核）重建测试账号即可。

## 十、测试数据保留 / 清理说明

- **保留**（不删除）：测试家庭 `379aa063-…` 内 9 条检查报告（5 高/4 中）与 12 条 `family_alerts`，用于本报告可复现取证；均为测试账号数据，不影响真实用户。后端未提供删除接口，故不做清理；如需清理，可在测试账号范围内按 `source_id` 删除（不建议在生产动库）。
- **模拟器状态**：已安装 1.5.170/204、登录测试账号 A（原登录的也是测试账号 `pendinghome343`，非真实用户会话）、通知权限已恢复为允许、`RealtimeNotifyService` 运行中；通知栏中的测试通知已清理（截图证据已保存）。
- **测试账号 A/B/C**：保留（均为既有联调测试账号，用途标注见第二节）；**未修改密码、未新增账号**。
- **安全**：`DEPLOY_PASS` 未使用/未落盘；所有证据中 token 仅前 8 位、无密码明文；未修改已部署后端源码与 Android 源码。

## 附录：证据文件清单（`_scratch/family_alert_verify/evidence/`）

| 文件 | 内容 |
|---|---|
| `backend_e2e.json` | 真实链路 high/medium、A/B/C 可见性、去重、401、逐步请求/响应（脱敏） |
| `backend_followup.json` | App 重复发布去重、归属校验、非法 member_id 回退、limit 截断 |
| `backend_edges.json` | 未登录/参数边界 |
| `app_verify.json` | App 前置状态、权限、T1/T2/T3、通知延迟、logcat 摘要 |
| `final_state.json` | 最终 A/B/C 条数、https/http 一致性、渠道、权限、seen_ids、服务 |
| `notif_dump_T1.txt` / `notif_dump_T3.txt` / `notif_dump_final.txt` | `dumpsys notification --noredact` 原文片段（标题/正文/通道） |
| `notif_channel_and_records.txt` | `family_health_alert` 通道 IMPORTANCE=4 与通知记录 |
| `app_notification_T1.png` / `app_notification_T3.png` / `notification_shade_final.png` | 通知栏截图 |
| `app_home_logged_in_A.png` | 模拟器登录测试账号 A 首页 |
| `app_logcat.txt` | 相关 logcat（含权限变更杀进程/服务重启证据） |
| `invalid_attempts/` | 两次无效的 `appops` 关闭通知尝试（避坑记录） |
