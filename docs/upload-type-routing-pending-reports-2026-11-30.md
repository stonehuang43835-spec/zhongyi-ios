# 上传类型归档错误 + "待解读"报告修复（2026-11-30）

> 用户反馈：① 上传时选的是「检查报告」，却进了「体检记录」栏目；选的类型应进入对应栏目。② 系统里还存在「待解读的报告」。
> 真机：华为 CET-AL00（黄磊账号），1.5.278/312 debug，仅 adb 安装，未发布；APK SHA256 `47581B2C…E77D00466C`。
> 证据：`_scratch/real_device/evidence_20261130_upload_category/`；生产只读核对：`_scratch/real_device/checkups_live.json`、`documents_live.json`。

## 1. 复现与根因（用生产数据核对）

拉取该账号真实数据：**12 条 checkups、22 份 documents**。22 份文档中 21 份 `doc_type=report`、1 份 `exam`；但 UI 把**所有 checkup 都塞进同一个「体检记录」卡片**（`buildCheckupsCard` 固定标题），所以用户选的「检查报告」也显示在「体检记录」下。

「待解读」来自第一条 checkup（document `e9612a59…`）：
- 这是超声/影像叙述报告，**items=0**，`analyze_checkup` 无法核对数值指标 → `risk_level=unknown`、`risk_label=待解读`；
- UI 找不到分析标签时默认显示「待解读」，且没有重新解析/查看原文的明确动作，看起来像系统一直卡在待解读。

另外还有两个类型相关缺陷：
1. 后端 `parse_document` 的 `is_checkup_document` 包含 `bool(metric_items)` / 正文出现"项目/结果"等自动推断：用户选**就诊记录/用药记录/其他**，只要正文里像报告，也会被强制建成 checkup，进入体检记录并显示待解读。
2. 后端 `DOC_TYPES` 不接受 `medication`（客户端「用药记录」会被降级成 `other`）；RecordsCenter 上传类型里也没有「用药记录」。
3. 去重层按「日期+机构」合并，未区分体检报告/检查报告，同日期同机构的不同类型报告可能互相吞并（历史体检报告因此可能被合并掉）。

## 2. 修复内容

### 2.1 客户端：按所选类型分栏
- `RecordsCenterActivity` 拆分两张卡：
  - **体检记录**：只放 `doc_type=exam`（旧数据按 checkup_type/标题/正文兜底）；
  - **检查报告**：只放 `doc_type=report`；
  - **健康文档**：放就诊记录、处方、用药记录等；已解析的体检/检查报告不再重复堆在这里，解析失败/上传中的报告仍保留便于重试。
- 分类判定优先级：`checkup.doc_type` → `documents` 列表按 `document_id` 关联用户上传时选的 `doc_type`（**后端未升级也能正确分栏**）→ 旧数据按 checkup_type + 报告标题/正文（去空白后匹配"超声/检验/检查报告/体检中心"）。
- 上传类型弹窗补齐：体检报告 / 检查报告 / 就诊记录 / **用药记录** / 其他；上传按钮改为「上传报告 / 病历」；文档卡标题改为「健康文档」并说明类型归档规则。
- `docTypeLabel` 增加用药记录。

### 2.2 「待解读」改成可解释、可操作
- 没有数值指标的 checkup 不再显示「待解读」：
  - 徽标改为 **「未识别指标」**；
  - 正文说明："这份报告没有提取到可解读的数值指标。可查看报告原文，或重新解析；超声/影像类报告通常以描述为主，需要结合医生结论阅读。"
  - 提供 **「重新解析这份报告」** 按钮（调用 `POST /api/v1/records/documents/{id}/parse`，成功后刷新）；
  - 保留「查看完整报告原文」。
- 只有真正解析中的文档才显示解析进度；历史 checkup 不再被默认标成待解读。
- 无日期/机构的记录标题改为「未标注日期的检查报告 / 体检记录」，不再用卡片名当标题。

### 2.3 后端（代码已改，未部署）
- `parse_document`：**只按用户选择的 doc_type 建 checkup**（仅 `exam`/`report`）；record/prescription/medication/discharge/vaccine/other 不再因为正文有指标/关键词而变成体检报告。
- `checkup_type` 按所选类型：exam→physical，report→lab；`raw` 保存 `doc_type`，`serialize_checkup` 暴露顶层 `doc_type`。
- `_extract_document_metadata` 不再对非 exam/report 类型自动 `is_checkup=True`。
- `DOC_TYPES` 增加 `medication`。
- `serialize_checkup`：items 为空的 unknown 报告，`risk_label` 从「待解读」改为「未识别指标」并标记 `needs_original=True`。
- `checkup_dedupe`：分组键增加类型（exam/report），同日期同机构的体检报告与检查报告不再互相合并；创建幂等判断同样按类型分离。

## 3. 真机验证（2026-11-30 11:48–11:55）

| 检查项 | 结果 |
|---|---|
| 档案页分类卡 | 出现「体检记录 0 条」「检查报告 11 条」「健康文档 0 个」三块；报告不再混入体检记录 |
| 首条历史超声报告 | 显示「未识别指标」+ 说明 + 「重新解析这份报告」+「查看完整报告原文」，**无「待解读」** |
| 重新解析按钮 | 点击后请求解析接口，成功刷新（无崩溃） |
| 上传类型弹窗 | 体检报告 / 检查报告 / 就诊记录 / 用药记录 / 其他 |
| 健康文档卡 | 明确说明报告类归档到上方栏目；就诊/处方/用药等留在此栏 |
| crash buffer | 空 |

截图：`shot_categories_header.png`（分类与未识别指标）、`shot_upload_dialog.png`（5 种上传类型）、`shot_records_categories2.png`（修复前对比：报告在检查报告卡）。

## 4. 已知边界 / 待部署
- **后端代码未部署**（无 DEPLOY_PASS）：当前服务端仍会为"就诊记录/用药记录"等自动建 checkup、同日期同机构不按类型去重。客户端已通过 documents.doc_type 关联把显示分栏正确化，并把非报告类 checkup 隐藏出报告卡，但后端评分/统计仍可能受这批隐藏 checkup 影响；部署后从源头修复，并能把历史体检/检查被合并的记录拆回。
- 历史数据中一条 2026-04-27 的体检报告与同日检查报告在旧去重逻辑下被合并，当前「体检记录 0 条」是旧合并结果；部署新的类型分离去重后应恢复为体检记录。
- 本轮新增 RecordsCenter 文案沿用页面既有中文/hardcoded 体系，未补 9 语言词典（该页面原本即大量中文硬编码）；下一轮做该页 i18n 时统一清理。
- 版本仍 1.5.278/312 debug，仅 adb 安装，未发布。
