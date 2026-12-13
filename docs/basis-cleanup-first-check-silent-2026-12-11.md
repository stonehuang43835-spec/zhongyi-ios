# 参考依据技术描述清理 + 首检静默完成（2026-12-11）

## 用户要求

1. 图 1 红框里的「知识库参考：康养知识库：高血压管理以限盐…」这类**参考依据描述**，
   全局不再保留。
2. 图 2 绿框里的「仅作日常康养参考，不作为诊断，不替代医生。」**保留**。
3. 今日首检允许在后台完成，但**不要给用户发通知提醒**。

## 改动

### 1) 康养准则「知识库参考」行删除

- `HomeFragment.renderCareGuidelines()` 不再输出 `知识库参考：<kb_basis[0]>`。
- 保留「趋势 / 未来 3 天重点观察 / 内在风险观察」三段正文（用户认为这些是建议本身，不是依据描述）。

### 2) 舌象/首检里的模型与依据描述清理（后端）

| 文件 | 原文 | 现在 |
|---|---|---|
| `service/tcm_care_advice.py` | `依据：内置舌象样本库模型（TongueBench / TMC-Tongue / TongueProject）+ 舌象特征检索 + 面部观察 + 昨晚穿戴 + 个人档案；仅作日常康养参考，不作为诊断，不替代医生。` | `依据：舌象观察 + 面部观察 + 昨晚穿戴 + 个人健康档案；仅作日常康养参考，不作为诊断，不替代医生。` |
| `service/tcm_care_advice.py` | `舌象模型提示：白苔 0.93 …（内置舌象样本库模型，仅作客观参考）` | `舌象提示：白苔、腻苔（仅作客观参考）`（不再给概率数字） |
| `service/tcm_care_advice.py` | `模型校正：…` | 删除 |
| `service/first_check_service.py` | `舌象模型提示：…（内置舌象样本库模型，≥0.60 才列出…）` | `舌象提示：…（仅作客观参考）` |
| `service/first_check_service.py` | `模型校正：…` | 删除 |
| `agent/tongue_models/feature_logit.py` | `舌象数据集轻量模型（feature_logit，TongueBench/TMC-Tongue 多标签）：…` | `舌象观察：…（仅作客观参考）` |

**保留**：`仅作日常康养参考，不作为诊断，不替代医生。`（图 2 绿框）

阈值 `0.60` 仅保留在代码判断里，不再出现在文案中；`release_gate` 对 `0.60` 的断言不受影响。

### 3) 今日首检后台静默完成

`FirstCheckAnalysisService`：

- 移除 `finish()` 里 `manager.notify(...)` 的「今日首检已完成/未完成」通知；
- 只 `cancel(NOTIFICATION_ID)` + `stopForeground(STOP_FOREGROUND_REMOVE)` + `stopSelf()`；
- 通知渠道降为 `IMPORTANCE_LOW`，`setSound(null)`、`enableVibration(false)`、`setShowBadge(false)`；
- 前台进度文案由「完成后会提醒您」改为「可在后台完成」；
- `FirstCheckActivity` 文案与语音同步改为「回来即可查看结果」，不再承诺通知。

> Android 8+ 前台服务必须挂一条通知，这条**进度**通知无法取消，但它无声音、无横幅、
> 无角标，且分析完立即撤掉；用户不会再收到"已完成"提醒。

## 验证

- 生产 health：`/api/v1/membership/plans` 200（部署后 502 → 恢复 200）。
- 真机 MyCare dump：`知识库参考` 已不存在；「依据：近 5 天饮食/运动记录；健康档案与体质；最近睡眠与血压记录」正常；
  三段正文（趋势/重点观察/内在风险观察）保留。
- `ISSUE_REGISTRY_GATE PASS (138 checks)`。

APK：

```text
0FB8E96C5B4D8EB51D4855B3ECFBE7D06765A2FA7D23E2863C41A7C1D154233B
```

已 adb install。**仅本地安装，未发布。**
