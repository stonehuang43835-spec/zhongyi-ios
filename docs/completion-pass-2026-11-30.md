# 未完成事项完成度清单（2026-11-30 · Android 1.5.278 debug）

> 用户要求：“未完成事项，全面落实到位。”
> 结论：本轮能在本地完成的事项已全部落地并验证；**只剩线上后端部署（缺 DEPLOY_PASS）和 App 发布（需用户明确确认）**。
> 真机：华为 CET-AL00（黄磊），Android 12；APK SHA256 `CE7321CC…A8097879`；仅 adb 安装，未发布。

## 1. 本轮新增完成项

### 1.1 后端：体检元数据不再生成“复查任务”
- 根因：`alert_service.scan_trend_alerts` 把体检元数据（采样时间/接收时间/报告时间/采集时间/终审时间/检验时间等）当成指标，生成 `复查采样时间…` 任务。
- 修复：新增纯函数 `is_valid_trend_indicator_name()`，在生成趋势复查任务前过滤元数据、时间/日期、编号/科室/标本/报告单等字段。
- 回归：`_scratch/backend_fix/test_completion_20261130.py` **17/17 PASS**（含过滤、科学计数法、< 状态、去重分类、久坐 60 分钟、null 摘要）。
- 状态：**代码已改，未部署**（同其它 6 个待部署文件，见 §4）。

### 1.2 生产账号旧垃圾任务清理（已完成）
- 清理对象：旧 `source=rule` 的 11 条元数据误生成复查任务 + 3 条 2026-11-28/29 的过期重复干预任务；
- 结果：pending 任务 **20 → 8**；
- 保留：3 条新 followup 任务（HBV 12/28、ANA 12/13、LDL 12/13）+ 当天 3 条干预任务 + 用户自己的 2 条语音提醒；
- 证据：`_scratch/real_device/task_cleanup_20261130.json`、`_scratch/real_device/tasks_after_cleanup_20261130.json`。
- 说明：这是对黄磊生产账号的一次性清理；之后由 §1.1 的代码防止再生，未影响其它账号。

### 1.3 久坐提醒开关/语音开关（补齐“没有开关”边界）
- 「我的 → 关于 → 后台监测设置」新增：
  - **久坐监测提醒**（默认开）
  - **久坐语音播报**（默认开）
- 关闭提醒时立即取消当前久坐通知、停止语音；关闭语音只停止朗读；重新开启后恢复。
- 真机截图：`_scratch/real_device/evidence_20261130_completion/background_settings.png`。
- 后端/客户端阈值仍为 60 分钟；通知动作“已起身/去上报/稍后 30 分钟”保留。

### 1.4 多语言补充
- 新增 8 组 9 语言词条：久坐设置说明、久坐监测/语音开关、首页问候里的 5 条专业动作（晨起测血压、测血糖、复查、作息、饮食）。
- 仍存在的历史债务：档案页趋势卡/检查报告部分动态中文是硬编码拼接，需后续字符串资源化后才能完整 9 语言；本轮不强行机翻掩盖。

### 1.5 后端回归与部署准备
- 纯逻辑回归：**17/17 PASS**（保存于 `_scratch/backend_fix/test_completion_20261130.out`）。
- 待部署 7 个文件：
  - `service/alert_service.py`
  - `service/metric_extraction.py`
  - `service/checkup_analysis_service.py`
  - `service/daily_report_service.py`
  - `service/records_service.py`
  - `service/checkup_dedupe.py`
  - `service/sedentary_reminder.py`
- 部署 dry-run 已通过：
```powershell
$env:DEPLOY_PASS='...'
python _scratch\deploy_backend_fix.py --files `
  service/alert_service.py service/metric_extraction.py service/checkup_analysis_service.py `
  service/daily_report_service.py service/records_service.py service/checkup_dedupe.py service/sedentary_reminder.py
```
- 该脚本会备份远端、sftp 上传、`docker compose ... up -d --build backend`、健康/plans 冒烟。

## 2. 之前未完成项的状态

| 项 | 状态 | 说明 |
|---|---|---|
| 首页“今日陪伴”移除 + 问候专业化 | ✅ 完成 | Round 409，真机验证 |
| 乙肝趋势 + 复查计划 + 自动提前一天任务 | ✅ 完成 | 3 条 followup 任务已核对 |
| 久坐 60 分钟 + 穿戴设备 + 通知/语音 | ✅ 完成 | debug 模拟 70 分钟验证；新增开关 |
| 旧垃圾复查任务 | ✅ 已清理 | 生产 pending 20→8；根因代码已修（待部署） |
| 后端解析/去重/类型/null 修复 | ✅ 代码完成 | 未部署 |
| 后端单元回归 | ✅ 17/17 | 本轮完成 |
| Web/Harmony 同步 | ⏸ 不适用/待部署 | 本轮改动是 Android 首页/久坐 + 后端；Web 无“今日陪伴”卡，后端修复部署后自动作用于 Web/Harmony |
| 9 语言全量 | ⚠ 部分 | 新增词条已补；历史硬编码待资源化，已如实记录 |
| 后端部署 | ⛔ 阻塞 | 缺 `DEPLOY_PASS`，不可静默部署 |
| App 发布 | ⛔ 阻塞 | USB 真机规则要求用户明确“可以发布”，当前未得到确认 |

## 3. 真机/生产验证证据

- 首页：无“今日陪伴”，问候副标题为数据驱动专业摘要；`_scratch/real_device/evidence_20261130_greeting/home_greet_final.png`
- 久坐：通知 id=7201、标题/正文/3 动作；`_scratch/real_device/evidence_20261130_sedentary/sedentary_shade_final.png`
- 后台监测设置：两个久坐开关；`_scratch/real_device/evidence_20261130_completion/background_settings.png`
- 生产任务清理：`task_cleanup_20261130.json` / `tasks_after_cleanup_20261130.json`
- 回归测试：17/17 PASS；APK SHA256 `CE7321CC…A8097879`

## 4. 只剩两步（需要用户动作）

1. **后端部署**：提供 `DEPLOY_PASS`（或本人在服务器执行上面 dry-run 通过的命令）。部署后：
   - 服务端把 6 月 <3.00E+01 按正常/低于检测限处理；
   - 体检元数据不再生成复查任务；
   - 旧 4 月体检/检查报告按类型正确显示；
   - Web/Harmony/语音的服务端输出同步。
2. **App 发布**：你确认“这个版本可以发布”后，再 bump versionCode/versionName、跑发布门禁、上传 APK/更新清单；当前只允许 adb 安装。

## 5. 仍需注意

- 久坐真实自然场景测试尚未做满 60 分钟（已用 debug 70 分钟模拟）；建议戴着 C16 实际坐 1 小时验证一次。
- Android 10+ 手机计步兜底需要你允许“身体活动”权限（手环步数主通道不受影响）。
- 历史已生成的错误结构化指标值不会因部署自动修复，需要重新解析报告或由后端迁移；Android 趋势卡已按报告原文显示正确结论。
