# 鸿蒙 1.2.12 交付报告（harmony-1211，2026-11-28）

> 本文件仅记录构建/签名/功能同步证据，不包含任何密钥、口令或 token。
> 真机/模拟器验证状态见 §7：**本机当前无设备（hdc Empty），真测待 Lead 提供模拟器后补**。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| 版本 | **1.2.12 / versionCode 1002012**（buildVersion 15，bundle `com.lingdong.kangyang.voice`） |
| HAP（分发包） | `D:\DSH\zhongyi\hardware\harmonyos\lingdong-kangyang-harmonyos-1.2.12.hap` |
| HAP 大小 / SHA256 | 8,170,110 B / `21CC725F76651E291B5DA13D7DEF68CC8A3224C7234BF6F5A13F426A68389268` |
| APP（分发包） | `D:\DSH\zhongyi\hardware\harmonyos\lingdong-kangyang-harmonyos-1.2.12.app` |
| APP 大小 / SHA256 | 2,697,364 B / `56F7AEEE39451F0312D62FEF82658A81BF114F873D559FFE56761BDD64836FE2` |
| 签名 HAP | `release-keys\entry-default-release.hap`（与分发包 HAP 同 SHA256） |
| APP 内嵌 HAP | `entry-default.hap`，SHA256 与签名 HAP MATCH=True |
| 在线版本 | 1.2.11 / 1002011（未动；`app-version.json`、在线 HAP 由 Lead 发布） |

## 2. 构建 / 签名 / 校验（全部通过）

| 步骤 | 结果 |
|---|---|
| `hvigorw clean`（工程根 LingdongKangyang） | BUILD SUCCESSFUL 6s 353ms；clean 后 `entry/build` 不存在 |
| assembleHap（clean 后） | BUILD SUCCESSFUL 47s 964ms，0 error |
| assembleApp（clean 后） | BUILD SUCCESSFUL 45s 500ms |
| 签 HAP / 替换 APP 内 HAP / 签 APP | sign-app success |
| verify APP（脚本第 5 步） | `verify: Verify success` / `verify-app success`（11:01:15） |
| verify HAP（附加） | `verify-app success`（`_verify/verify1212_hap.cer/.p7b`） |
| HAP 内 module.json | versionCode=1002012、versionName=1.2.12、bundle=com.lingdong.kangyang.voice |

日志：`hardware\harmonyos\_build_1212_release.log`（控制台中文步骤名 GBK 重定向乱码，英文关键行完整）；关键行摘录 `_build_1212_release_summary.log`。

## 3. 改动文件清单

| 文件 | 说明 |
|---|---|
| `AppScope/app.json5` | versionCode 1002012 / versionName 1.2.12 / buildVersion 15 |
| `entry/src/main/ets/services/Api.ets` | 新类型 `ScoreRiskEvidence/ScoreRiskCap/ScoreDataAdequacy/CheckupRiskDetailItem`；HealthOverview/MemberArchive 补评分新字段；CheckupAnalysis 补 risk_detail/risk_detail_items/计数；TongueAnalysis 补 suggestions/saved/record_id/save_error；TongueHistoryItem 补 tongue_shape/coating_texture/analysis/suggestions/model_summary/member_id/analyzed_at + 分页字段；FamilyMemberInfo 补 account_id/role/is_creator/role_label；WearableTypeSummary 补 total；新增 `wearableLatest()`；`analyzeTongue()` 支持 member_id |
| `entry/src/main/ets/pages/Index.ets` | 新增 `AiProgressRow` 组件；评分 tone/label/解释区 helper；`parseBackendTime`（UTC 裸时间→本地）；首页兜底 `loadMissingRecent`/`homeMetricCells` 重写；报告实心徽标 + risk_detail_items；家庭角色徽标；舌象历史详情/本地分组/saved 重试；各处 AI 加载进度；`formatMetricTime` 改 UTC 语义 |
| 10 个 `string.json` | 新增 40 key（每语言 902→**942**），key/占位符完全一致 |

辅助脚本：`hardware/harmonyos/_scratch/phase15_*.py`（可丢弃）。

## 4. 功能同步明细（对照 Android 1.5.171–1.5.174）

1. **评分新口径**（后端 `service/score_guard.py`）：`score_label` 7 档中文标签→10 语言本地化；`tone` 着色（danger #B3261E / warn #F37021 / muted #8A87A0 / good #2E9E6B）；显示 `score_delta_note`、`risk_cap`（等级实心徽标 + reason + evidence≤3）、`data_adequacy.partial_reason`（无 partial 且数据不足时 reasons[0]）；历史档案页无 `tone` 字段时按 risk_cap/score_insufficient/partial_day/分数保守推导。
2. **健康数据兜底**：summary 缺项回退 `/api/v1/members/{id}/wearables/metrics?metric_type=X&days=7&limit=1`（10 类，5 分钟内存缓存含负结果）；显示「最近记录 · 今天/昨天/MM-dd HH:mm」；BP 用 `value_text`；睡眠附 `value_text` 深睡/浅睡结构；部分指标为最近记录时显示提示；只有 DB 无记录才 `--`。累计型指标改读 summary `total`。
3. **报告风险徽标分级 + 明细**：高风险深红底白字、中风险橙、低风险灰绿、未知灰；列表/最近报告卡/体检详情统一；解读弹层优先 `risk_detail_items`（name/value/unit/reference/status/risk_label/meaning/advice/**evidence**/**verified**→待核对），无明细时 `risk_detail` 文本→`item_analyses` 兜底。
4. **家庭角色**：家庭页成员「创建者/家庭成员」徽标（role/is_creator/role_label 逐级回退）。
5. **舌象历史**：点击展开详情（含 analysis 全文/suggestions/analyzed_at 本地时间）；UTC→本地日期分组（今天/昨天/MM-dd）；进页与分析成功后刷新；真实 total 分页；`saved=false` →「本次未保存」+重试；图片体积兜底。
6. **AI 加载提示**：统一 `AiProgressRow` 爱马仕橙 + 动态百分比（5→92%，ease-out ≈25s，完成随 loading 关闭）；覆盖健康状态评分/AI 解读、今日准则、ECG AI、康养画像、报告解析、健康工具、心理量表、SOAP、AI 对话思考。
7. **i18n**：40 key × 10 语言，942 key 全对齐；HAP `resources.index` 623,791 B 实测含全部新 key。

## 5. 后端契约核对（生产已部署，本轮不改后端）

- `health-overview` / `archive`：`score/score_label/tone(overview)/score_delta_note/score_insufficient/risk_cap{level,cap,label,reason,evidence[]}/risk_level/risk_evidence/data_adequacy{sufficient,partial_day,partial_reason,reasons[]}`。
- `/wearables/metrics?metric_type=&days=7&limit=1` → `Data.items[0]{metric_type,value,value_text,unit,start_at}`。
- checkup `analysis`：`risk_detail` + `risk_detail_items[]{name,value,unit,reference,status,risk,risk_label,meaning,advice,evidence,verified}`。
- family `GET /records/families/{id}`：members 含 `role/is_creator/role_label/account_id`。
- `GET /tongue/history?page=1&page_size=20`：`total`(真实总数)/`page/page_size`/item 含 `tongue_shape/coating_texture/analysis/suggestions/model_summary/member_id/analyzed_at`（created_at/analyzed_at 为 UTC naive）。
- `POST /tongue/analyze`：返回 `saved/record_id/save_error`。

## 6. 验证范围与结论（如实）

### 6.1 已完成：编译/签名/资源编译级 + 无设备静态验证

| 验证项 | 结果 |
|---|---|
| clean 编译 | 0 error（clean → assembleHap 47s964ms → assembleApp 45s500ms） |
| 签名 | HAP、APP 均 sign-app success；APP 与 HAP 各自 `verify-app success` |
| APP ↔ HAP 一致性 | APP 内 `entry-default.hap` SHA256 与签名 HAP 完全一致（MATCH=True） |
| HAP 内版本 | module.json: versionCode=1002012 / versionName=1.2.12 / bundle=com.lingdong.kangyang.voice |
| HAP 结构完整性 | 19 个条目：`.pages.info`、`ets/modules.abc`(3,039,160 B)、6 个 so、`module.json`、`resources.index`(623,791 B)、media/profile 资源；**无 sourceMaps.map 调试符号**；与 1.2.11 相比仅版本号差异，权限/ability/deviceTypes 完全一致（INTERNET/KEEP_BACKGROUND_RUNNING/PUBLISH_AGENT_REMINDER/MICROPHONE/APPROXIMATELY_LOCATION/LOCATION/ACCESS_BLUETOOTH；EntryAbility + EntryBackupAbility；phone） |
| i18n 编译验证 | `resources.index` 内 40/40 新增 key 全部存在；en/th/vi/id/ms/fil/km/lo/my 9 语言各抽查 2 条新译文均命中（LANG_SAMPLES_OK） |
| 资源引用静态校验 | Index.ets + Api.ets 共 894 个不同 `$r('app.string.*')` 引用，base string.json 缺失 **0** |
| ArkTS 产物静态校验 | HAP 内 `ets/modules.abc` 中可检出新增符号 `AiProgressRow`/`loadMissingRecent`/`parseBackendTime`/`healthScoreLabel`/`archiveScoreLabel`/`riskDetailCard`/`familyRoleLabel`/`tongueHistoryDetail`/`checkupRiskText`/`wearableLatest` 及 `risk_detail_items`；已删除的 `chooseTongueImage` 检出 0 |
| 生产接口可达性 | `GET https://tend.ldityun.com/api/v1/membership/plans` HTTP 200（13800 B，公开接口） |

### 6.2 未完成：运行时 UI 未验证（无设备、模拟器镜像不可下载）

- 证据 1：`hdc list targets` = `[Empty]`（本机无真机、无运行中模拟器）。
- 证据 2：Lead 侧模拟器镜像下载尝试失败记录：`_scratch/cross_client_verify/harmony_emulator_blocked.md`（DevEco Emulator 需 2,169,493,219 B 的 HarmonyOS 6.1.1(24) phone_all_x86 镜像；到 `contentcenter-drcn.dbankcdn.cn:443` 可连通但 zip 持续 0 字节/0.8% 停滞，清空重试 1 次仍 0 字节；已 `-license accept`）。
- **结论：本报告不宣称任何运行时/真机验证结论。** 所有功能结论仅代表源码实现 + 编译/资源编译 + 静态产物校验通过；评分口径展示、数据兜底、风险明细、家庭角色、舌象详情、AI 进度等 UI 行为必须在有 Harmony 设备/可用模拟器时按 §7 实测确认。

## 7. 复测命令与待测清单（环境就绪后执行）

```powershell
# 1) 启动模拟器（DevEco Device Manager 或 Emulator.exe -start <实例名>），确认设备
& 'C:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe' list targets
# 2) 安装并启动（-r 覆盖安装）
hdc install -r D:\DSH\zhongyi\hardware\harmonyos\lingdong-kangyang-harmonyos-1.2.12.hap
hdc shell aa start -a EntryAbility -b com.lingdong.kangyang.voice
# 3) 截图/控件定位/日志
hdc shell uitest dumpLayout
hdc shell uitest uiInput click <x> <y>
hdc shell snapshot_display -f /data/local/tmp/shot.jpeg
hdc file recv /data/local/tmp/shot.jpeg D:\DSH\zhongyi\hardware\harmonyos\_verify\shots_1212\shot.jpeg
hdc shell hilog
```

逐项验证清单：
1. 安装/启动无崩溃；登录测试账号（需含检查报告 + 可穿戴数据的成员）。
2. 首页健康数据卡：summary 缺项时「最近记录 · 今天/昨天/MM-dd HH:mm」；睡眠含深睡/浅睡；BP 显示 value_text；「部分指标为最近记录，非实时值」提示；只有无记录才 `--`。
3. 健康状态页：新 `score_label`（高风险优先处理/数据不足，待完善/今日数据未完整/需关注等）+ tone 颜色；`score_delta_note`；risk_cap reason/evidence；`data_adequacy.partial_reason`；AI 分析橙色动态百分比。
4. 历史健康档案：日/周/月/年切换，新评分口径与 tone；10 分钟自动刷新与 600s 缓存。
5. 档案 → 体检列表/详情/医学解读：实心分级徽标；`risk_detail_items` 优先；evidence 原文行；`verified=false` 显示「待核对」；risk_detail 文本兜底。
6. 家庭页：成员「创建者/家庭成员」徽标正确（创建者仅 owner 账号成员）。
7. 舌象：进入页面自动刷新历史；条目点击展开（舌色/舌形/苔色/苔质/analysis/syndrome_hints/suggestions/analyzed_at 本地时间）；今天/昨天分组；分析进度橙色百分比；`saved=false` 时「本次未保存」+重试。
8. 报告解析 / 今日准则 / ECG AI / 康养画像 / 健康工具 / 心理量表 / SOAP / AI 对话：加载态均为爱马仕橙动态百分比。
9. 抓 `hilog` 无 JS crash/error；截图存档 `hardware\harmonyos\_verify\shots_1212\`。

## 8. 结论

- 交付物有效：1.2.12 HAP/APP 已 clean 构建并签名，verify success，版本 1002012/1.2.12，SHA256 见 §1；
- 六项功能同步（评分新口径/数据兜底/风险徽标与明细/家庭角色/舌象详情/AI 进度）源码与 10 语言文案完成，并通过编译与资源编译级验证；
- 运行时 UI **未验证**（无设备、模拟器镜像不可下载，证据见 §6.2），不写"已验证"；
- 建议发布前用上述 §7 命令在有设备环境补做真测；发布后由 harmony-1211 核对在线清单 harmony 字段与 HAP SHA256。
