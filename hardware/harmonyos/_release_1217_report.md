# 鸿蒙 1.2.17 交付报告（harmony-1211，2026-11-28）

> 任务 task-36：今日情况上报（手工/语音）+ 个性化久坐/注意事项提醒 + 融入每日健康数据。
> 边界：仅改 `hardware/harmonyos/**`；未改 app-version/docs、未发布；未 root/未绕过系统限制。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| 版本 | **1.2.17 / versionCode 1002017**（buildVersion 20，bundle `com.lingdong.kangyang.voice`） |
| HAP | `D:\DSH\zhongyi\hardware\harmonyos\lingdong-kangyang-harmonyos-1.2.17.hap` |
| HAP 大小 / SHA256 | **8,359,699 B** / `8874C3A88C5CB0002C70DCAE5EE89B774A46A9285108DBBDF1C9AF9E9AF8FDE9` |
| APP | `D:\DSH\zhongyi\hardware\harmonyos\lingdong-kangyang-harmonyos-1.2.17.app` |
| APP 大小 / SHA256 | **2,752,179 B** / `1EDC55210C15869B3EB6CFB7EACAF3DCED221A788FEE976BCE1CEF05A08C3C8D` |

## 2. 改动内容

### 2.1 今日情况上报（手工 + 语音）
- **首页「今日情况上报」卡**（健康数据卡下方）：未上报时橙色描边卡片（标题「今日情况上报」+ 副标「吃了什么、活动了多少、身体有没有不舒服」+「去上报」「语音上报」）；已上报显示摘要 chips（如「3 餐 · 30 分钟活动 · 无不适」）+「继续补充」。
- **上报页**（`dailyReport`）：
  - 饮食：早餐/午餐/晚餐/加餐 4 个输入框 + 快捷标签提示（清淡/荤素搭配/外食/少油/没吃）；
  - 活动与康养运动：多选 tags（散步/快走/太极/八段锦/拉伸/冥想）+ 时长滑杆 0–180 分钟；
  - 身体感觉：多选（无不适/乏力/头晕/睡眠差/关节痛/腹胀/其他）+ 程度（轻/中/重）；
  - 心情（好/一般/低落）与睡眠感受（好/一般/差）；备注自由文本；
  - 底部「保存今日上报」，保存成功 toast + 返回首页；已保存时进入编辑态（可编辑今日）。
- **鸿蒙语音**：使用现有 **Core Speech Kit**（`@kit.CoreSpeechKit`，`SpeechInput`）实时语音转文字填入备注；首页「语音上报」直接打开页并自动开始收音；麦克风权限被拒/识别失败时提示「语音输入不可用，请使用键盘语音键或文本输入」，**文本输入始终可用**（不阻塞主流程）。
- **离线草稿**：保存失败时写入本地 preferences 草稿并提示"已保留草稿，联网后可重试"；再次打开发起读取失败时回填草稿。

### 2.2 数据集成
- 保存后：`health-overview?refresh=true` 刷新 `daily_report` 字段 → 首页今日摘要 chips 更新；`loadHomeSummary()` 刷新首页最新记录；若当前在档案页则 `loadMemberArchive(true)`（档案 counts/事件随后端接口生效）；上报含活动时更新久坐基准时间。

### 2.3 今日提醒（久坐 + 个性化注意事项）
- 首页与健康状态页新增 **「今日提醒」卡**：
  - **久坐强调条**（橙色）：App 前台按最近活动时间计算「已连续坐 X 分钟，起来活动 2 分钟吧」；
    - 依据：步数 summary `latest_at`/步数增量（低置信兜底）、上次上报活动/起身时间；仅 08:00–21:30 生效，阈值 ≥90 分钟；
    - 按钮「已起身」（重置计时 + 本地记录）与「去上报」；
  - 其他个性化注意事项 2–3 条来自 `/api/v1/reminders/today?lang=&member_id=&last_active_at=&inactive_minutes=`（后端 task-34 扩展 `sedentary`/`daily_report_prompt`/`tips`，字段缺失时回退现有 items），可「展开全部/收起」；
  - 前台每分钟刷新久坐状态；触发久坐时通过 `Notify.publishAlert` 发本地通知（30 分钟内去重）；
  - 页面底部注明：**应用前台时提供提醒；系统限制后台长驻，关闭应用后可能收不到**（如实说明，不做后台保活）。
- 兼容：后端 `sedentary`/`tips` 字段未上线时，客户端仍用本地久坐计算 + 现有 `items` 展示，不报错。

### 2.4 i18n
- 新增 **45 key × 10 语言**（tags 用 `|` 分隔列表减少 key 数），base+9 各 **1020 key** 全对齐（missing/extra/dup/empty 全 0；占位符/分隔符校验通过）。

### 2.5 版本
- `AppScope/app.json5`：1.2.16→**1.2.17**，1002016→**1002017**，buildVersion 19→**20**。

## 3. 构建 / 签名 / verify

| 步骤 | 结果 |
|---|---|
| 增量 assembleHap 自检 | BUILD SUCCESSFUL，0 error（修复 splitTags 重名后） |
| `hvigorw clean` | BUILD SUCCESSFUL 3s 358ms；clean 后 `entry/build` 不存在 |
| assembleHap（clean 后） | BUILD SUCCESSFUL 22s 405ms |
| assembleApp（clean 后） | BUILD SUCCESSFUL 23s 264ms |
| 签 HAP / 替换 APP 内 HAP / 签 APP | sign-app success |
| verify APP（第 5 步） | `verify: Verify success` / `verify-app success`（15:13:41） |
| verify HAP（附加） | `verify-app success`（`_verify/verify1217_hap.cer/.p7b`，15:13:45） |

日志：`_build_1217_release.log` + `_build_1217_release_summary.log`。

## 4. 静态核验（无设备依赖）
| 项 | 结果 |
|---|---|
| HAP module.json | versionCode=**1002017** / versionName=**1.2.17** / bundle 正确 |
| HAP 结构 | 19 条目、无 sourceMaps；`resources.index` 679,668 B；`ets/modules.abc` 3,169,040 B |
| 新逻辑产物 | abc 检出 `dailyReportView`/`todayRemindersCard`/`saveDailyReportNow`/`startDailyReportVoice`/`updateSedentaryState`/`remindersToday`/`dailyReportToday`/`saveDailyReport`/`buildReportInput`/`markSedentaryMoved`（各 2 处） |
| 新 i18n | resources.index 检出 `dr_entry_title`/`dr_activity_tags`/`rem_sedentary`/`rem_title`/`dr_save` |
| i18n 一致性 | base+9 各 **1020 key**，missing/extra/dup/empty 全 0；tags 分隔符校验通过 |
| APP 内嵌 HAP | SHA256 与签名 HAP 完全一致（MATCH=True） |

## 5. 运行时验证：未验证（签名阻塞，如实）
- 设备仍在线 `63Q0225C25022158`（HUAWEI Mate 80 Pro / HarmonyOS 7.0.0.111 / API26，UDID `735D1C81…51B8B2`）；
- `bm dump -n com.lingdong.kangyang.voice` = 未安装（用户尚未完成 DevEco 自动签名）；
- 装好后真机验证清单：①首页「今日情况上报」入口/弹层填写保存→首页摘要刷新 ②语音上报（Core Speech Kit 权限/识别；不可用时键盘语音键提示）③首页/健康状态「今日提醒」卡久坐条+已起身/去上报 ④个性化提醒 2–3 条与展开 ⑤保存后档案/健康状态数据刷新 ⑥无崩溃/hilog 正常。
