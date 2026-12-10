# 灵动康养云 · 系统优化记录（Round 397，2026-11-30）

> 本文件只记录本轮**真实执行/验证**的内容；未验证、未部署项明确标注，不虚报完成。
> 工作目录 `D:\DSH\zhongyi`；规则：USB 真机调试期只 `adb install -r`，不发布 APK/HAP、不改线上 `app-version.json`；
> 无 `DEPLOY_PASS` 不部署后端/前端。语音真机测试按要求暂缓。

## 0. 任务板状态（先说明，避免误导）

- 新会话开始时 `team_task_list` 返回**空**（不是交接文件所说 28 pending + 8 in_progress）。
- 已从上一会话溢出文件恢复最后快照（2026-11-30 08:40:52，100 条：completed 64 / pending 28 / in_progress 8）：
  `_scratch/task_board/team_task_list_snapshot_2026-11-30.json`、
  `_scratch/task_board/recovered_pending_2026-11-30.md`、`selected_tasks_detail.md`。
- 本轮在任务板重建了可继续执行的条目：task-1/2/3（task-94 三端审计，已完成）、task-4（模拟器网络修复，已完成）、
  task-5（task-107 backlog）、task-6（Web P0 修复，已完成）、task-7（后端 P1 修复，已完成）、
  task-8~11（parity/2h 准则行动卡/C16 设备/会员商业化 backlog）。**原 task-79/90/91/92、41/43/61/62/82/83、
  44/56/64/65/69/72/75/76/89、80/86/88/95/100 的原 id 已写进对应新任务描述，后续按主题继续。**
- 注意：快照只含 task-1..task-100；交接文件提到的 task-101~108 不在其中，本轮未恢复其详情。

## 1. 结论总表

| 项 | 结果 |
|---|---|
| 模拟器生产网络直连（DNS 不可用） | **已修复**，可复现脚本+文档（`_scratch/emu_net/`） |
| Android 冷启动语言与账号语言不一致（中英混排 P0） | **已修复并真机（模拟器）验证** |
| 问询页把后端系统提示词当消息气泡显示（P0 隐私/质量问题） | **后端根因修复 + Android 渲染兜底**，后端 11/11 回归通过；模拟器验证气泡不再出现提示词 |
| Android 首页 English 模式中文残留（6 个） | **清零**（英文模式首页 uiautomator dump CJK=0） |
| Android i18n 覆盖工具/门禁 | 新增 `scripts/i18n_coverage.py`（基线 1007 条用户可见中文、74 条全语言覆盖；本轮后 85 条） |
| Web 公共入口 3 页 i18n（P0） | **已修复**，本地 dist + Chrome 10 语言实测非中文 CJK=0；key parity 门禁 PASS；**未部署** |
| 后端 3 类用户可见问题（P1） | **已修复代码+回归 13/13**；**未部署**（需 `DEPLOY_PASS`） |
| 鸿蒙 parity / C16 / 真机语音 | **未做**（无 HarmonyOS NEXT 设备、无 C16、华为/三星未连 ADB） |

## 2. 本地验证环境：模拟器恢复联网（先修环境才能验证）

- 现象：`emulator-5554` 的 `net.dns1=8.8.8.8` 在本机不可达 → `unknown host tend.ldityun.com`，App 只能显示
  11/26 旧缓存与 `--` 空态；裸 IP 可通。
- 方案：宿主 `_scratch/emu_net/proxy_connect.py`（标准库 HTTP CONNECT 代理，127.0.0.1:8899，宿主解析 DNS）+
  模拟器 `settings put global http_proxy 10.0.2.2:8899` + 重启 App。
- 证据：代理日志 `CONNECT tend.ldityun.com:443`；首页显示真实数据（`11/30/26 · Daily care`、`上午养护（08–10）`、
  `最近更新 08:5x`），截图 `_scratch/text_audit/lead/home_online_2026-11-30.png`。
- 复现/撤销命令与边界：`_scratch/emu_net/README.md`。本轮结束已撤销全局代理并停掉代理进程，模拟器恢复原状。

## 3. P0 修复 1：Android 冷启动语言与账号语言不一致

- 现象（Android 14/API34 模拟器，账号语言 zh-CN、系统英文）：首页同一屏 `Good morning / Today's wellness
  guidelines` 与 `今日陪伴 / 晨起问候` 混排；`cmd locale get-app-locales` 显示 per-app locale 停留在 `en`。
- 根因：`LingdongApp.onCreate` 调 `AppCompatDelegate.setApplicationLocales`，在 API33+ 只是转发框架
  `LocaleManager`；Application 阶段 AppCompat 应用上下文未就绪，转发**静默失败**（appcompat 1.6.1 字节码已核对：
  API≥T 走 `getLocaleManagerForApplication()`，为 null 时什么都不做），框架 locale 停留旧值。
- 修复：新增 `hardware/android/.../AppLanguage.java` —— 统一入口 `AppLanguage.apply(context, code)`：
  API33+ 直接写框架 `LocaleManager.setApplicationLocales`，低版本回退 AppCompat；`LingdongApp`、`LoginActivity`、
  `ProfileFragment`、`MainActivity.syncAccountLanguage` 全部改走该入口。
- 验证（模拟器 1.5.278/312，已 `adb install -r`）：
  - 账号 zh-CN + 框架 zh-CN，手动 `cmd locale set-app-locales ... --locales en` → 冷启动后框架恢复 **zh-CN**，界面全中文；
  - 账号 en + 框架 zh-CN → 冷启动后框架变 **en**，界面全英文（首页 CJK=0）；
  - 结束状态：账号 zh-CN、框架 zh-CN，界面中文（截图 `_scratch/text_audit/lead/home_zh_final_2026-11-30.png`）。

## 4. P0 修复 2：问询页内部系统提示词泄漏

- 现象（Android 审计实测）：问询页一条用户消息气泡 = 用户原话 + `\n\n【语音畅聊模式】你是"小安"……禁止 Markdown…`
  整段后端系统提示词；截图 `_scratch/text_audit/android/screenshots/chat_prompt_leak.png`，dump
  `_scratch/text_audit/android/ui_dumps/chat_en_s0.xml`。
- 根因：`voice_controller.py` 为模型拼 `query = 用户话 + 陪伴记忆 + 健康上下文 + VOICE_MODE_SUFFIX(系统提示词)`；
  `chat_servcie.py` 又把 `chat_request.query` 直接作为用户消息 `content` 落库，历史会话原样回传给客户端。
- 修复（后端根因 + 客户端兜底，双保险）：
  - `schema/chat_schema.py`：`ChatRequest` 新增 `display_query`（用户可见原文，可选）。
  - `utils/chat_display.py`（新）：`user_visible_query()` / `strip_internal_prompt()`——优先 display_query，
    否则剥离 `【语音畅聊模式】` 及其后内容。
  - `service/chat_servcie.py`：用户消息落库、会话标题、档案自动更新 `user_message` 全部改用 `user_visible_query()`
    （2 处 Message.content + 2 处 after_chat + 1 处 title）。
  - `controller/voice_controller.py`：3 处 `ChatRequest(...)` 传 `display_query=payload.text.strip()`。
  - Android `ChatAdapter.sanitizeForDisplay()`：渲染时再剥离一次（兼容线上存量脏数据，后端未部署前也能止血）。
  - 存量清洗 SQL（**未执行**，需授权）：`_scratch/text_audit/backend/sql/cleanup_chat_prompt_leak.sql`。
- 验证：
  - 后端回归 `test_prompt_leak_fix.py`：**11/11 OK**（含 FastAPI 无关的纯逻辑 + 源码接线断言；`py_compile` 4 文件通过）。
  - 模拟器实机（同一含泄漏历史的账号）：问询页 dump 中 `语音畅聊模式|禁止 Markdown` 命中 **0**；用户原话保留；
    截图 `_scratch/text_audit/lead/chat_fixed_2026-11-30.png`。
- 未验证：后端未部署，线上旧数据仍可能带提示词（Android 兜底已可隐藏）；部署后需跑 SQL 清理并复测。

## 5. Android i18n 门禁与首页中文清零

- 新增 `scripts/i18n_coverage.py`：扫描 Java/Kotlin 用户可见中文 + layout XML 硬编码 + 对照
  `assets/ui_consent_i18n.json` 词典覆盖；输出 `_scratch/text_audit/i18n/coverage.{md,json}`。
  - 基线：用户可见中文去重 **1007** 条，9 语言全覆盖仅 **74** 条，布局 XML 硬编码 16 条。
- `UiTranslator` 增加 debug 包缺失词条日志（tag `I18nMissing`，只记含中文的缺失），供逐页扫缺口。
- 补充词典（`assets/ui_consent_i18n.json`，9 语言）：`今日陪伴/提醒通知可一键打卡/晨起问候/已问候/待问候/
  午睡/晚餐/睡眠/已记录/待记录/今日康养准则/分/步/光电估算说明` 等 → 新增 115 条词条。
- 布局硬编码资源化（11 个 values 目录同轮同步）：`fragment_home.xml` 健康数据→`@string/home_metrics_title`，
  `fragment_care.xml` 分→`@string/care_score_unit`。
- 验证：English 模式首页 uiautomator dump 中文节点 **6 → 0**；覆盖基线 74→**85** 全语言覆盖、XML 硬编码 16→14。
- 剩余（未完成，已量化）：922 条中文缺词条（其中 597 唯一串只需补词典，284 行 setText/Toast 直出需改代码）、
  24 处异常原文直出、English 模式其他页面 CJK 71 个（健康状态 31/语音机器人 13/指标详情 10…）。
  清单：`_scratch/text_audit/android/hardcoded_zh.md`、`cjk_in_en.md`、`report.md`。

## 6. 三端审计结论（本轮新增证据）

- **Android**（`_scratch/text_audit/android/report.md`）：P0 页面级 1（提示词泄漏，已修）+ 静态异常原文直出 24 处（未修）；
  P1 页面级 15；用户可见硬编码中文 1075 行（DICT_ONLY 634 行 / CODE_CHANGE 284 行 / REVIEW 144 行）；
  English 模式 8 页 CJK 去重后 71；`optString` 对象直显未发现确认案例；未覆盖页面原因已列。
- **Web**（`_scratch/text_audit/web/report.md` + `fix_report.md`）：P0 `/`、`/about`、`/invite` 整页未 i18n（**已修**，
  9 外语 CJK 73/48/13 → **0/0/0**）；P1 4 个缺 key + JSON.stringify 直出 + 6 处 error.message 直出（**已修**）；
  组件硬编码中文 2667 处/77 文件（未修，属 backlog）；构建 `vite build` PASS；key parity 门禁 PASS（10 语言 × 1008 keys）。
- **后端**（`_scratch/text_audit/backend/report.md` + `fix_report.md`）：生产只读 57 个 GET 未发现 raw dict/None/Traceback；
  P1 6 类（干预备注泄漏内部 key、非中文通知/播报/概览返回中文、500 异常原文等，**代码已修**，回归 13/13）；
  P2 56 条待后续。
- **共同未知**：HarmonyOS 运行时（无 HarmonyOS NEXT 设备/模拟器）、真机（华为 CET-AL00 / 三星 SM-S9280 本轮未连 ADB）、
  iOS（无工程）。

## 7. 本轮代码改动清单（相对上一会话状态）

Android（`hardware/android/app/src/main/`）：
- 新增 `java/com/lingdong/kangyang/voice/AppLanguage.java`
- 改 `LingdongApp.java`、`LoginActivity.java`、`ProfileFragment.java`、`MainActivity.java`（语言入口统一）
- 改 `UiTranslator.java`（缺失词条 debug 日志 + 去噪）
- 改 `ChatAdapter.java`（渲染兜底剥离内部提示词）
- 改 `res/layout/fragment_home.xml`、`res/layout/fragment_care.xml`（硬编码中文资源化）
- 改 `res/values*/ui_strings.xml`（11 个语言目录新增 `home_metrics_title`、`care_score_unit`）
- 改 `assets/ui_consent_i18n.json`（+115 条 9 语言词条）
- 新增 `scripts/i18n_coverage.py`（仓库脚本，非 Android 工程内）

后端（`zhongyi-agentic/backend/app/src/`）：
- 新增 `utils/chat_display.py`、`service/user_text_i18n.py`
- 改 `schema/chat_schema.py`、`service/chat_servcie.py`、`controller/voice_controller.py`（提示词泄漏 P0）
- 改 `service/intervention_engine.py`（干预备注不再泄漏内部 key/语言码）
- 改 `response/exception/global_exception.py`、`controller/tongue_analysis_controller.py`（异常原文不外传）
- 改 `controller/reminder_controller.py`、`controller/daily_care_controller.py`、`service/records_service.py`、
  `controller/records_controller.py`（reminders/morning/health-overview 本地化 + `?lang=`）

Web（`zhongyi-agentic/frontend/`）：
- 新增 `src/i18n/publicEntry.ts`、`scripts/i18n_key_parity.cjs`
- 改 `src/i18n/index.ts`、`src/views/Home/LandingPage.tsx`、`AboutPage.tsx`、`src/views/Invite/InviteLandingPage.tsx`、
  `src/components/common/BrandLogo.tsx`、`KnowledgeHarvestPage.tsx`、`PublicModelManagementPage.tsx`、`package.json`

## 8. 测试与证据（可复跑）

```powershell
# 后端：用户可见本地化/异常/干预备注回归（本轮重跑 13/13 OK）
cd D:\DSH\zhongyi\zhongyi-agentic\backend
$env:PYTHONPATH='D:\DSH\zhongyi\zhongyi-agentic\backend'
D:\DSH\zhongyi\_scratch\backend_fix\.venv\Scripts\python.exe D:\DSH\zhongyi\_scratch\text_audit\backend\test_fix_regressions.py

# 后端：问询页提示词泄漏回归（11/11 OK）
... \python.exe D:\DSH\zhongyi\_scratch\text_audit\backend\test_prompt_leak_fix.py

# Web：i18n key 门禁 + 构建（均 PASS）
cd D:\DSH\zhongyi\zhongyi-agentic\frontend
node scripts\i18n_key_parity.cjs
npm run build

# Android：i18n 覆盖扫描
cd D:\DSH\zhongyi
python scripts\i18n_coverage.py

# Android 构建（本轮成功；输出 app-debug.apk，SHA256 7B7F1C99…B38D2B）
$env:JAVA_HOME='D:\tools\jdk17'; $env:ANDROID_HOME='D:\tools\android-sdk'; $env:ANDROID_SDK_ROOT='D:\tools\android-sdk'
Set-Location hardware\android; D:\tools\gradle-8.2.1\bin\gradle.bat assembleDebug --console=plain
```

模拟器验收证据目录：`_scratch/text_audit/lead/`（首页在线/英文/中文截图、chat 修复后截图、uiautomator dump）。
说明：本轮 `adb logcat -b crash` 中的崩溃均为 `com.android.commands.uiautomator` 工具自身
（多个 agent 并发 dump 导致 `UiAutomationService already registered`），**不是 App 崩溃**；已清空 crash buffer。

## 9. 发布状态（强制记录）

```text
线上（生产清单）：1.5.267 / 301（未变）
本轮本地构建：1.5.278 / 312（版本号未 bump，仅 adb install -r 到 emulator-5554）
发布：未发布 1.5.278（用户未确认前不发布；本轮未运行 publish_next.py，未改线上 app-version.json）
更新门禁：未跑（release_gate_update_prompt.py 需在发布前跑出 GATE PASS）
```

- 下一版发布前必须：bump `versionCode/versionName`（1.5.279/313 起）→ assembleDebug + lintDebug → 清空 crash buffer →
  跑 `_scratch/release_gate_update_prompt.py` 得 GATE PASS → 用户确认后一次性发布，并按发布清单更新 `docs/i18n-progress.md`。

## 10. 待部署 / 待用户决定（不虚报为完成）

1. **后端部署（需 `DEPLOY_PASS`，建镜像生效）**，12 个文件：
   `service/user_text_i18n.py`、`service/intervention_engine.py`、`service/records_service.py`、
   `response/exception/global_exception.py`、`controller/tongue_analysis_controller.py`、`controller/voice_controller.py`、
   `controller/reminder_controller.py`、`controller/daily_care_controller.py`、`controller/records_controller.py`、
   `service/chat_servcie.py`、`schema/chat_schema.py`、`utils/chat_display.py`
   → `python _scratch/deploy_backend_fix.py --files ...`（脚本自动备份、重建 backend 容器）。
   部署后只读冒烟：任务备注无内部 key、`?lang=en` 无 CJK、500 无 `original_error`、历史消息不再带提示词。
2. **Web 前端部署（需 `DEPLOY_PASS`）**：本地 dist 已验证，前端未上传。
3. **两段存量数据清洗 SQL（需授权执行，均含备份/回滚段）**：
   `_scratch/text_audit/backend/sql/cleanup_intervention_notes.sql`（31 条干预备注）、
   `_scratch/text_audit/backend/sql/cleanup_chat_prompt_leak.sql`（含提示词的历史用户消息）。
4. **i18n 全量收口（backlog）**：Android 922 条缺词条/284 处 setText 直出/24 处异常原文；Web 2667 处硬编码中文
   （`/records/*`、`/admin*`、`/public/models` 等）+ 135 key 的 8 语言母语润色；后端 th/vi/id/ms/fil/km/lo/my 正式译文。
5. **客户端下版补 `lang`**：Android `MorningGreeting.java:68`、health-overview 调用（服务端已支持 `?lang=`）。
6. **真机/鸿蒙**：华为/三星未连 ADB；HarmonyOS NEXT 无设备，parity 与 HAP 运行期未验证。
7. **语音**（用户要求暂缓）：真人 50 次、锁屏唤醒、插话停播、结束语真机可听 = 未验证（保持上一会话结论）。

## 11. 回滚方式

- Android：回装上一版 APK（`lingdong-kangyang-1.5.267.apk` 为线上版）；本轮源码改动可按 §7 文件清单逐个还原。
- 后端：本轮未部署，无需回滚；日后部署由 `deploy_backend_fix.py` 自动备份到 `/opt/zhongyi-agentic/backend/_backup_*`。
- Web：本轮未部署，`dist` 为本地构建；生产仍为旧版。
- 环境：模拟器全局代理已撤销（`settings get global http_proxy` → null），代理进程已停止。

---

## 12. 同日补充（Round 398，2026-11-30 09:30）

用户新增需求「穿戴设备 MAC 绑账号、换新手机登录自动加载旧设备」已在同日完成并模拟器验证：
- Android 新增 `RingDeviceRestore`（登录/回前台从 `GET /api/v1/devices` 恢复绑定）+ `isBound` 语义调整 +
  `RingSyncManager` 登录态兜底上报；后端无需改动。
- 证据：`docs/wearable-cloud-restore-2026-11-30.md`（含基线/正向/负向验证、复测命令、限制）。
- 当前本地 APK SHA256 更新为 `B23B38730762691C99E7F39DB6B748191669BD17D1CF5C21FB0EC935611AA77B`
  （仍 1.5.278/312、仅模拟器安装、未发布）。上文 §9 的 SHA 为当日更早构建，以本节为准。
