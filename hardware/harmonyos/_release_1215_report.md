# 鸿蒙 1.2.15 交付报告（harmony-1211，2026-11-28）

> 任务：设备数据动态更新到历史档案/主页最新记录（task-31）。
> 边界：仅改 `hardware/harmonyos/**`；未改 app-version/docs、未发布。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| 版本 | **1.2.15 / versionCode 1002015**（buildVersion 18，bundle `com.lingdong.kangyang.voice`） |
| HAP | `D:\DSH\zhongyi\hardware\harmonyos\lingdong-kangyang-harmonyos-1.2.15.hap` |
| HAP 大小 / SHA256 | **8,224,632 B** / `CE5B0BDAAF78FA3D56A3D8FE907966542CC9F0D58C0F6AE1096B604487D7DFEE` |
| APP | `D:\DSH\zhongyi\hardware\harmonyos\lingdong-kangyang-harmonyos-1.2.15.app` |
| APP 大小 / SHA256 | **2,710,839 B** / `34C2BE40CF4D6BDF19A259FF4B203A4764F606161EE8A95DF121218D3EC62BCE` |
| 签名 HAP | `release-keys\entry-default-release.hap`（与分发包 HAP 同 SHA256） |
| APP 内嵌 HAP | SHA256 = 签名 HAP（MATCH=True） |

## 2. 改动内容

### 2.1 首页/健康状态：只展示最新记录（禁止旧记录覆盖新值）
- `loadHomeSummary` 拉取后调用新增 **`preserveNewestSummary`**：逐类型比较 `latest_at`（后端 summary 已按 `start_at` 生成最新值），
  仅当新响应比现有值更新才替换；旧响应/失败响应不会覆盖新值。
- summary 缺项才回退 `/wearables/metrics?metric_type=X&days=7&limit=1` 最新一条（沿用 1.2.12），
  并在卡片显示「最近记录 · 时间」；若某类型 summary 有值则不显示旧 fallback。
- 新数据到达后 `recentCache`（5 分钟兜底缓存）立即失效并重新取最新；兜底接口失败时保留上一次已知最新记录。
- 新增 **`recomputeHomeUpdatedLabel`**：首页/健康状态时间标签取 summary + 兜底记录的真实最新时间，避免用旧标签。
- 健康状态页「指标速览」复用 `homeMetricCells()`（同一套最新值逻辑），且 `health-overview` 支持 `refresh=true`。

### 2.2 历史档案：进入/切换/回前台强制刷新
- `openHealthArchive()`、`reloadArchivePeriod()`（日/周/月/年 tab）、`onPageShow`（当前页=archive）、档案页自动刷新定时器
  全部 `loadMemberArchive(true)`；
- `loadMemberArchive` 强制请求 `archive?period=…&refresh=true`（`Api.memberArchive(memberId, period, refresh)`），
  不再直接复用 600s 缓存结果；仅在同周期切换时用 last-known 先展示、后台刷新后替换；失败保留最近档案。

### 2.3 设备同步后立即失效缓存并刷新
- 新增 `invalidateDeviceDataCaches()`：只清当前成员的 `home_/health_/archive_<period>` last-known 快照 + 5 分钟兜底缓存；
- 新增 `refreshAfterDeviceDataChanged()`：清缓存 → 强制刷新首页 → 若当前在健康状态页/档案页则分别 `loadHealthStatus(true)`、`loadMemberArchive(true)`；
- 接入点：`syncRingData` 成功（含登录后自动同步）、静息血压实测成功上报、体温实测成功上报。
- 同步/刷新失败：保留最近记录，不回退更旧值。

### 2.4 版本
- `AppScope/app.json5`：1.2.14→**1.2.15**，1002014→**1002015**，buildVersion 17→**18**；i18n 无新增 key（950 ×10 不变）。

## 3. 构建/签名/verify

| 步骤 | 结果 |
|---|---|
| 增量 assembleHap（改后自检） | BUILD SUCCESSFUL 33s 46ms，0 error |
| `hvigorw clean` | BUILD SUCCESSFUL 4s 586ms；clean 后 `entry/build` 不存在 |
| assembleHap（clean 后） | BUILD SUCCESSFUL 36s 626ms |
| assembleApp（clean 后） | BUILD SUCCESSFUL 31s 255ms |
| 签 HAP / 替换 APP 内 HAP / 签 APP | sign-app success |
| verify APP（脚本第 5 步） | `verify: Verify success` / `verify-app success`（14:49:05） |
| verify HAP（附加） | `verify-app success`（`_verify/verify1215_hap.cer/.p7b`，14:49:11） |

日志：`_build_1215_release.log` + `_build_1215_release_summary.log`。

## 4. 静态核验（无设备依赖）

| 项 | 结果 |
|---|---|
| HAP module.json | versionCode=**1002015** / versionName=**1.2.15** / bundle 正确 |
| HAP 结构 | 19 条目、无 sourceMaps；`resources.index` 627,408 B；`ets/modules.abc` 3,087,036 B |
| 新逻辑产物 | abc 检出 `preserveNewestSummary` / `refreshAfterDeviceDataChanged` / `invalidateDeviceDataCaches` / `recomputeHomeUpdatedLabel` / `refresh=true` 请求串（各 2 处） |
| APP 内嵌 HAP | SHA256 与签名 HAP 完全一致（MATCH=True） |
| i18n | base 仍 **950 key**（本次无新增文案，10 语言不变） |

## 5. 运行时验证：待 DevEco 自动签名（用户侧）
- 设备在线：`63Q0225C25022158`（HUAWEI Mate 80 Pro / HarmonyOS 7.0.0.111 / API26，UDID `735D1C81…51B8B2`）；
- 本机 release 证书无法侧载（`9568322 not trusted app source`），现有 DevEco 自动调试 profile 仅绑定旧 Mate 70 UDID；
  **需用户在 DevEco 执行 3 步**：`Ctrl+Alt+Shift+S` → 签名配置 → 勾选「自动生成签名」→ Run（详见 `_scratch/harmony_device_verify/manual-autosign-guide.md`）；
- 真机 UI 测试脚本已就绪：`_scratch/harmony_device_verify/run_device_verify.ps1`、`ui_flow_verify.ps1`；
- **1.2.15 真机运行时未验证**，装好后立即补测：首页最新值+时间、同步后立即更新、档案 refresh、断网保留最近记录。

## 6. 发布后在线校验
- 脚本待 Lead 发布后生成/运行（`_scratch/verify_online_harmony_1215.ps1`），期望版本 1.2.15/1002015 + HAP SHA。
