# 跨端一致性计划（Android / HarmonyOS / iOS / Web）

> 2026-12-06 用户要求：**后续任何更新必须四端一并实现，不能有差异**；当前目标完成后补齐其余端。

## 0. 硬规则（写入 AGENTS.md）

1. 任何用户可见改动（新页面/新字段/新文案/新交互/新接口）必须在**同一轮**完成四个客户端：
   Android（`hardware/android`）、HarmonyOS（`hardware/harmonyos/LingdongKangyang`）、
   iOS（`hardware/ios`）、Web（`zhongyi-agentic/frontend`）。
2. 后端接口契约只写一份（本文 + 对应 controller），四端共用；不允许客户端各自造字段口径。
3. 文案：Android 走 `ui_consent_i18n.json`（9 外语），Web 走 `src/i18n/index.ts`（10 语言），
   Harmony/iOS 走各自 string 资源；同一轮补齐，缺一视为未完成。
4. 验证：每端至少留一条可复现证据（截图/接口返回/构建日志），写入 `docs/OPTIMIZATION_PROGRESS.md`。
5. 发布仍遵守：Android 只 `adb install --no-streaming` 本地验证，禁止发版；Web 可部署前端容器。

## 1. 现状盘点（2026-12-06 17:20）

| 能力 | Android | HarmonyOS | iOS | Web |
| --- | --- | --- | --- | --- |
| 今日首检 | ✅ | ❌ | ❌ | ❌ |
| 舌象观察/历史照片 | ✅ | ❌ | ❌ | 部分（舌象数据集管理页，无个人记录页） |
| 本周小结（S5） | ✅ | ❌ | ❌ | ✅（`/care`） |
| 报平安（S2） | ✅ | ❌ | ❌ | ✅（`/care`） |
| 家人留言/节日（C5/C6） | ✅ | ❌ | ❌ | ✅（`/care`，留言只读） |
| 紧急求助/SOS（S3） | ✅ | ❌ | ❌ | ❌（待加确认弹窗） |
| 照护者倦怠（C1） | ✅ | ❌ | ❌ | ❌ |
| 就医转介单（C4） | ✅ | ❌ | ❌ | ❌ |
| 隐私与授权（X5） | ✅ | ❌ | ❌ | ❌ |
| 方言设置（S8） | ✅ | ❌ | ❌ | ❌ |
| 儿童模式（S9） | ✅ | ❌ | ❌ | ❌ |
| 每日记录时间戳（DAILY-001） | ✅ | ❌ | ❌ | 依赖后端接口，页面已有时间线 |
| 家庭提醒（W4/S4/S6） | 后端已发 | ❌ | ❌ | 无提醒中心 |

## 2. 共享后端契约（四端只读同一份）

- `GET /api/v1/care/weekly-story?days=7` → `Data: {headline, one_line, items[], suggestion, days, generated_at}`
- `POST /api/v1/care/check-in` `{type: wake|leave|return|safe, message?}`
- `GET/POST /api/v1/care/messages`、`POST /care/messages/{id}/read`
- `GET /api/v1/care/celebrations` → `Data.items[] {title, text, date, days_until, suggestion}`
- `GET/PUT /api/v1/care/dialect`
- `GET/POST /api/v1/care/burnout`
- `GET /api/v1/care/referral`
- `GET /api/v1/care/scripts`
- `GET /api/v1/care/status`
- `POST /api/v1/sos`（不自动拨打 120）
- `GET /api/v1/privacy/status`、`POST /api/v1/privacy/withdraw|grant`
- `POST /api/v1/first-check/analyze`、`GET /first-check/today|history|records/{id}/image`
- `GET /api/v1/media/{path}`（Bearer）
- `GET /api/v1/tongue/history|analyze`

## 3. 落地顺序

### Phase 1：Web 补齐（进行中）
1. ✅ `/care` 康养关怀页（周叙事 + 报平安 + 留言 + 节日），10 语言 key parity PASS；
2. ⬜ 紧急求助（确认弹窗 + `POST /sos`，不自动拨号）；
3. ⬜ 隐私与授权（状态 + 撤回/恢复）；
4. ⬜ 方言设置（普通话/粤语/四川话）；
5. ⬜ 照护者倦怠（题目 + 提交 + 历史）；
6. ⬜ 就医转介单（打印友好页）；
7. ⬜ 今日首检（getUserMedia 拍照 + 提交 + 历史）；
8. ⬜ 舌象个人记录页（拍照/上传 + 历史缩略图 + 详情）。

### Phase 2：HarmonyOS（ArkTS）
- 入口：我的 → 康养关怀（周叙事/报平安/留言/节日/隐私/方言）；首页问候接 W1/W2；
- 页面复用 Web 的信息架构，接口同 Phase 1；文案补 10 语言 string.json；
- 验证：DevEco 构建 + 真机/模拟器截图（无设备时写“运行时未验证”）。

### Phase 3：iOS
- 同上，SwiftUI 页面 + 同一接口；Xcode 本机不可用，需 CI/真机验证后标 ✅。

### Phase 4：一致性门禁
- 新增 `_scratch/release_gate_cross_port.py`：检查四端是否都有对应入口/接口/文案 key；
- 任一端口缺失 → gate FAIL，禁止发布。

## 4. 本轮已完成（2026-12-06）

- Web：新增 `src/api/modules/care.ts`、`src/views/Records/CareHubPage.tsx`、路由 `/care`；
- Web i18n：20 个 care key 补齐 10 语言，`pnpm i18n:parity` PASS；
- 前端已部署（`FRONTEND_DEPLOY_DONE`），线上 `/care` 200，`CareHubPage-*.js` 已发布；
- 后端契约核对：weekly-story 字段为 `headline/one_line/items/suggestion`，celebration 为 `title/text/date/days_until`，页面已适配。
