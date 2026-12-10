# 鸿蒙 1.2.11 交付报告（harmony-1211，2026-11-28）

> 本文件仅记录构建/签名/功能同步证据，不包含任何密钥、口令或 token。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| 版本 | **1.2.11 / versionCode 1002011**（buildVersion 14） |
| bundleName | `com.lingdong.kangyang.voice` |
| min/target API | 6.1.1(24)（HarmonyOS NEXT，与 1.2.10 一致） |
| HAP（分发包） | `D:\DSH\zhongyi\hardware\harmonyos\lingdong-kangyang-harmonyos-1.2.11.hap` |
| HAP 大小 / SHA256 | 8,077,453 B / `1AD5B63D1C7219B3B3128F87816FF2037A8852E335250289C585823B2084485B` |
| APP（分发包） | `D:\DSH\zhongyi\hardware\harmonyos\lingdong-kangyang-harmonyos-1.2.11.app` |
| APP 大小 / SHA256 | 2,665,476 B / `F6C619F6134D334E0DFF6D037010CB4378CE364A9F4F521E8071DBD39B1D9275` |
| 签名 HAP（签名脚本产物） | `hardware\harmonyos\release-keys\entry-default-release.hap`（与分发包 HAP 同一 SHA256） |
| APP 内嵌 HAP | `entry-default.hap`，SHA256 与签名 HAP 完全一致（MATCH=True） |
| 在线版本（未动） | 1.2.10 / 1002010；`zhongyi-agentic/updates/app-version.json` 未修改（Lead 负责发布） |

## 2. 构建 / 签名 / 校验（全部通过）

流程：先 `hvigorw clean`（工程根 `LingdongKangyang`，确认 `entry/build`、`build/outputs` 已删除）→ `scripts\build-release-app.ps1`（assembleHap → assembleApp → 发布证书签 HAP → 用签名 HAP 替换 APP 内 HAP → 签 APP → verify-app）。

| 步骤 | 结果 |
|---|---|
| hvigor clean | BUILD SUCCESSFUL in 4 s 63 ms（clean 后 build 目录确认为空） |
| assembleHap（clean 后） | BUILD SUCCESSFUL in 24 s 960 ms，0 error（仅既有 deprecation/ArkTS warn） |
| assembleApp（clean 后） | BUILD SUCCESSFUL in 29 s 380 ms |
| 签 HAP | hap-sign-tool sign-app（本地发布证书）成功 |
| 签 APP | sign-app 成功 |
| verify-app（APP，脚本第 5 步） | `verify: Verify success` / `verify-app success`，Digest verify result: true |
| verify-app（HAP，附加验证） | `verify: Verify success` / `verify-app success`（`_verify/verify1211_hap.cer/.p7b`） |
| 签名证书链 | Huawei CBG Developer Relations CA G2（与历史 1.2.x 一致） |

原始构建日志：`hardware\harmonyos\_build_1211_release.log`（含 clean + 全量构建 + 签名 + verify；控制台中文步骤名为 GBK 重定向产生的乱码，英文关键行完整）。
关键行摘录：`_build_1211_release_summary.log`。

HAP 内 `module.json` 实测：versionCode=1002011、versionName=1.2.11、bundleName=com.lingdong.kangyang.voice。

## 3. 改动文件清单

| 文件 | 行数/大小 | 说明 |
|---|---|---|
| `AppScope/app.json5` | 256 B | 沿用 1.2.11 残留并核对：1002011 / 1.2.11 / buildVersion 14 |
| `entry/src/main/ets/services/Api.ets` | 2,719 行 / 77,643 B | quota 改 `{year,note,seats?,family_ai_chat_bonus_per_seat?,features}`（删除错误字段 year_note）；MembershipPlan 补 year_price_yuan/description；新增历史档案/家庭预警/舌象历史类型+方法+信封 |
| `entry/src/main/ets/services/Notify.ets` | 158 行 / 5,534 B | 新增 `publishFamilyAlert()`：通知 id=3000+hash(alertId) 唯一；点击 dshPage=`familyAlerts` |
| `entry/src/main/ets/pages/Index.ets` | 10,192 行 / 447,870 B | 4 项能力 UI + 逻辑 + 轮询/缓存/计时器；详见 §4、§5 |
| `entry/src/main/resources/{base,en_US,fil_PH,id_ID,km_KH,lo_LA,ms_MY,my_MM,th_TH,vi_VN}/element/string.json` | 10 个文件 | 新增 76 个 key（每语言 826→902），key 完全一致、占位符一致 |

辅助脚本（`hardware/harmonyos/_scratch/phase14_*.py`，可丢弃）：Api/Notify/Index 补丁、i18n 数据与校验。
附加核验产物：`_verify/resources1211.index`（HAP 内编译资源索引）、`_verify/verify1211_hap.cer/.p7b`、`_verify/app-embedded.hap`。

## 4. 四项能力落地情况

### A. 家庭会员 AI 对话额度 +30 / 隐藏成本（⚠️→✅ 源码完成）
- 会员页家庭档新增「家庭优惠卡」：`m_family_bonus_title` + 数据驱动 `m_family_bonus_line`（读 `/membership/plans` 同档 family/personal 的 `quota.features.ai_chat.limit`，自动得出 228/428/628 与 +30 差）+ `m_family_total_line`（按座位展开总额度 = 每位额度 × 当前家庭成员数）+ `m_family_seats_note`。
- 额度说明 `membershipQuotaNote()`：优先后端 `quota.note`，`quota.year` 仅在 >0 时拼接（当前生产 year=null，不显示空年份）；不引用 `year_note`。
- 成本/预算：全仓（ets + 10 语言资源）grep `成本|预算|token_budget|reserved_cost|model_pricing|m_budget|m_reserved` 结果 0；会员页/我的页无成本字样。
- 价格/下单流程沿用既有 12 档逻辑，未改价格与下单。

### B. 历史健康档案（✅ 源码完成）
- `Api.ets`：`memberArchive(memberId, period)` → `GET /api/v1/records/members/{id}/archive?period=day|week|month|year`。
- 新页 `archiveView`：日/周/月/年切换；综合评分大字（按 80/60 分色）+ `score_label`/`score_delta_note` + 周期范围；`summary`；`focus[]`；`counts`（事件/检查报告/中高风险报告/文档）；`metrics`（睡眠/步数/心率/血压，空值隐藏 + 暂无占位）；`updated_at` 本地时间。
- **本地 600s 缓存**：`archiveFetchedAt + archiveFetchedPeriod + archive.period` 三重校验，同周期重复进入/切回不重复请求；刷新按钮强制。
- **每 10 分钟自动刷新**：进入档案页启动 `setInterval(..., 600000)`；返回键、页面返回按钮、底部导航离开、`aboutToDisappear`、logout 均清理。
- 入口：「我的」新增「历史健康档案」按钮（与「家庭健康预警」同排）。
- 后端 600s 缓存（`archive_service.CACHE_SECONDS=600`）不重复实现，前端只做本地缓存与定时刷新。

### C. 家庭健康异常预警（✅ 源码完成）
- `Api.ets`：`familyAlerts(limit)` → `GET /api/v1/notifications/family-alerts?limit=30`（家庭全体成员含本人由后端保证）。
- 前台轮询：登录（loadProfile 成功）后启动，**8 秒**间隔；回前台 `onPageShow` 立即补拉一次；logout/`aboutToDisappear` 停止。
- 去重与通知：按持久化 `last_seen_id`（preferences `family_alert_store`）判断新预警；**首次使用只记基线不弹历史存量**；新增一次最多弹最近 3 条；`Notify.publishFamilyAlert` 唯一通知 id 避免互相覆盖；点击通知经 `dshPage=familyAlerts` → PendingNav → 直达预警页（冷启动/热启动均支持）。
- 新页 `familyAlertsView`：通知开关状态 + 开启按钮（`Notify.requestPermission`）、轮询说明、共 N 条、含本人及全体成员说明；每条含严重度徽标（高/中/低/提醒分色）、成员名、标题、正文、时间。
- 「未加入家庭」与「无预警」后端都返回空 items，前端统一展示「暂无家庭健康预警」。

### D. 舌象观察增强（✅ 源码完成）
- 拍照入口：`cameraPicker.pick(context, [PHOTO], {cameraPosition: back})`（系统相机，未新增 CAMERA 权限）；相册沿用 `picker.PhotoViewPicker`。
- 图片处理 `compressTongueImage()`：读文件 → `image.createImageSource` → `getImageInfo` → `getImageProperty(PropertyKey.ORIENTATION)` 解析 1..8 → 按原始宽高比 `desiredSize` 缩放到**最长边 1280** → `PixelMap.rotate/flip` 方向修正 → `packToData(image/jpeg, quality 85)` → base64 data URL；失败回退原图并 toast 提示。
- 分析进度：**爱马仕橙** `Progress(Linear)` + 动态百分比（压缩阶段 5%→30%，分析阶段 35%→92% 每 300ms +3%，完成 100%），对齐 Android 5→92 节奏。
- 历史：`GET /api/v1/tongue/history?page=1&page_size=20`，按 `created_at` 日期分组倒序展示（时间、舌色/苔色、证候提示、分析摘要），支持加载更多；分析成功后自动刷新首页历史。
- 删除旧硬编码 `chooseTongueImage` 与 3 处中文硬编码，全部改走 i18n。

## 5. i18n 对齐

- 新增 76 key：会员家庭优惠 4、历史档案 28、家庭预警 21、舌象 23（`m_family_*` / `arc_*` / `fa_*` / `tg_*`）。
- 10 语言（base/en_US/th_TH/vi_VN/id_ID/ms_MY/fil_PH/km_KH/lo_LA/my_MM）全部 **902 key**：missing=extra=dup=empty=placeholder_mismatch=0，ALL OK。
- 编译级验证：HAP 内 `resources.index`（599,916 B，1.2.10 为 552,913 B）中实测包含全部新 key 及多语言译文（含 km_KH 等），说明 10 语言资源确实编译进包。

## 6. 版本差异说明（非阻塞）

- 1.2.10 在线 HAP 10,127,720 B，本版 8,077,453 B。逐条目对比：仅 1.2.10 含 `ets/sourceMaps.map`（1,259,347 B 调试符号），其余条目一致（libs 6 个 so 大小完全相同、module.json、resources.index 更大、modules.abc 2,967,992 B）。本版由 `build-release-app.ps1` 的官方 release 流水线 clean 构建，该流水线不产出 sourceMaps；签名/verify 均通过。
- 未做真实设备安装/交互验证：`hdc list targets` = `[Empty]`，本轮无鸿蒙设备。以下事项**只有真机可验证**，本报告不下真机结论：
  1. `cameraPicker` 拍照链路（系统相机拉起、返回 URI 可读）；
  2. 相册选图是否被系统预旋转（若系统已按 EXIF 转正，可能出现二次旋转，需要真机看方向）；
  3. 本地通知权限弹窗、通知点击深链（冷启动/热启动）；
  4. 前台 8s 轮询在真机后台/锁屏下的行为；
  5. 家庭预警两账号实测（Android 交接文档同样列为未实测项）。

## 7. 未完成项 / 已知限制

1. 后端口径的动态内容（归档 `summary`/`focus`/`score_label`、预警标题正文、舌象分析文本）为中文，前端只做界面框架 i18n；非中文语言下这些后端返回文本仍为中文（与 App 既有检查报告解读等一致，需后端多语言化才能根治）。
2. 舌象历史后端 `image_url` 返回 null（不保存历史图片），列表不显示缩略图，仅文字摘要。
3. 归档页单周期本地缓存（同一时刻只缓存最近查看周期；切回更早周期会重新请求，后端 600s 缓存兜底）。
4. 未发布：`zhongyi-agentic/updates/app-version.json`、在线 HAP、docs 均未改（按任务边界由 Lead 处理）。
