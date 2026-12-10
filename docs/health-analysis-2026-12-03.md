# 健康分析页（YC121）实施说明（2026-12-03）

> 入口：首页「健康数据」卡标题行右侧「健康分析」按钮（截图红框位置）。
> 页面：`HealthAnalysisActivity`，把海报 1–4 的内容落到一页。
> 基线：Android 1.5.403；仅本地 debug 构建，未发布。

## 1. 页面结构

1. **综合健康评分**：`/records/members/{id}/health-overview`（评分、等级、摘要、数据充分性），优先读 2 小时 slot 预取缓存。
2. **六维健康雷达**：睡眠 / 活动 / 血氧 / 体温 / 心率 / 恢复；由 YC121 的 `/wearables/summary?days=1` 与 `/wearables/metrics?days=1` 本地计算，缺失轴标「待补」，不伪造 HRV/压力。
3. **身体信号**：心率、血氧、体温、睡眠、步数 + 更新时间 + 状态（正常/偏快/偏低/不足等）。
4. **AI 深度解读**：`/health-overview/ai`，复用 `CareOverviewAiFormatter`；2 小时 slot 预取；含“仅作参考、不构成诊断”提示。
5. **中医体质与五脏六腑**：档案 `constitution` 文本 + 九种体质 chips（关键词匹配高亮）；脏腑雷达（肝心脾肺肾胆）由体质关键词 + 睡眠/心率/血氧/体温规则映射，标注“中医健康参考，非脏器病变诊断”；无体质时提供「去测体质」入口（进入问询对话）。
6. **个性化养生方案**：`PersonalCarePlan.build(HealthContext)` 给运动/三餐/少碰；按体质追加推拿/食疗模板；按钮进入今日方案/记录三餐。
7. 底部统一免责声明。

## 2. 数据口径与边界

- YC121 能力位：`sleep/step/heart/bp/spo2/temp/ecg=true`，**`hrv=false`**，压力无能力位（`code=-4`）→ 页面不展示 HRV/压力，不用旧 C16 数据兜底。
- 睡眠 REM：YC SDK 支持 `remSleepSeconds` 字段，但本机尚未产出真实睡眠样本；当前页面睡眠只显示总时长与深/浅睡 `value_text`，REM 待设备实测后再加。
- 体温/血压/血氧为设备估算值，未与临床设备对照；页面按“趋势/参考”口径，不作诊断。
- 体质来自档案自由文本，可能为“脾虚湿困、脾肾阳虚、肝郁脾虚”等组合；脏腑分数是规则映射，不是测量值。

## 3. 代码与构建

- 新增 `RadarChartView.java`（Canvas 雷达图，负值=待补）、`HealthAnalysisActivity.java`。
- `fragment_home.xml` 健康数据标题行新增 `tvHealthAnalysis`；`HomeFragment` 绑定点击。
- `AndroidManifest.xml` 注册 `HealthAnalysisActivity`（exported=false）。
- i18n：`ui_consent_i18n.json` 补 9 语言「健康分析」（页面其余中文标签暂走中文回退，后续补齐）。
- `gradle assembleDebug` 通过；APK 已 `adb install -r` 到 `R5CY92FPJMR`。

## 4. 验证状态

- 编译通过、APK 安装成功。
- **运行时截图/交互验证待完成**：测试机当前停在锁屏（`Bouncer`），需要用户解锁后进入「健康分析」核对：雷达是否绘制、四块内容是否加载、返回键是否正常、无崩溃。
- 解锁后复测命令：
  ```powershell
  adb shell am start -n com.lingdong.kangyang.voice/.MainActivity
  # 首页下滑到健康数据，点「健康分析」
  adb logcat -b crash -d -t 40
  ```

## 5. 后续可补

- 九种体质标准量表（当前用档案文本 + 对话测评）。
- REM 睡眠：设备产出真实睡眠后，把 `remSleepSeconds` 存入 `RingDeviceStore.sleepStructure` 并在页面展示。
- 页面中文标签补 11 语言；脏腑雷达增加“为什么”依据展开。
- 入口摘要可扩展到健康分析页（如“重点 N 项 · 待办 M”）。

## 6. v2 增强（2026-12-03，已真机验证）

按“所有内容必须结合穿戴数据 + 个人档案”的要求补齐：

- **九种体质评分**：`computeConstitutionScores()` 用档案文本（脾虚湿困/阳虚/肝郁等）+ 慢病（高血压/冠心病/高血脂/乙肝/甲减/胃溃疡/失眠）+ 穿戴（睡眠/步数/心率/血氧/体温/血压/BMI/年龄）加权，输出 0–100 的九项评分；页面显示当前倾向 + 兼夹 + 九条评分条。
- **体质依据与调养**：新增「体质特征 / 判断依据 / 调养方向」；依据逐条列出档案、慢病、穿戴、体型；调养方向按主/兼体质 + 具体慢病给出可执行条目。
- **「结合你的档案」卡**：把高血压、冠心病、肝脏、甲减、胃肠、高血脂分别与当前血压/心率/睡眠/步数对上，不再用通用模板；有用药时追加“按医嘱、不自行停药”。
- **血压口径修复**：后端 `blood_pressure_latest.value_text` 可能是“一次异常低值”等非数值文案；页面现在只接受“收缩/舒张”数字，并回退到 `metrics` 明细里最近一条数值血压（实测显示 117/84）。
- **AI 不可用兜底**：`/health-overview/ai` 失败时用本地规则摘要（评分 + 当前数据 + 慢病要点），不再显示“AI 不可用”。
- 评分卡改为“分数 + 等级”一行、摘要全宽，四块卡片间距/字号统一。

**真机验证（R5CY92FPJMR，仅 adb 安装）**
- 评分 58「需关注」；六维雷达：睡眠 35 / 活动 32 / 血氧 95 / 心率 80 / 恢复 58 / 体温待补。
- 身体信号：血压 117/84 正常、心率 78、血氧 98%、睡眠 3.8h 不足、步数 890 不足、体温待补。
- 体质：气虚质 78（兼 痰湿质 78、气郁质 75），阳虚 73；脏腑雷达 肝 48 / 心 56 / 脾 54 / 肺 82 / 肾 64 / 胆 66。
- 截图：`_scratch/health_analysis_v2_top.png`、`_scratch/ha_v3_signals.png`、`_scratch/ha_v3_constitution.png`、`_scratch/ha_v3_organ.png`。
- crash buffer 空；**仅本地安装，未发布**。

**仍受硬件限制**
- YC121 `hrv=false`、压力无能力位：雷达/信号不展示这两项，恢复度由睡眠+心率推。
- 体温当前后端 summary 无数据，显示「待补」；设备产出体温后自动出现。
- REM 睡眠尚无真实样本，未在页面展示。

## 7. 27 题快速体质测评（2026-12-03）

- 新增 `ConstitutionTestActivity`：9 种体质 × 3 题 = 27 题，5 级（没有/很少/有时/经常/总是）。
- 计分：每种体质 3 题求和（3–15），换算 0–100；结果存 `ConstitutionStore`（本地 SharedPreferences，按成员）。
- 与穿戴/档案融合：`HealthAnalysisActivity` 读量表分后按 **量表 70% + 穿戴/档案规则 30%** 计算最终九项分；页面显示「量表测评：…」「量表：27 题快速测评（时间），占 70%」。
- 入口：体质卡按钮从「去测体质」变为「重新测体质」；返回健康分析自动重算。
- 边界：页面明确标注「不是国家标准量表，仅作康养参考，不构成诊断」；正式临床/体质判定仍需专业医师。
- 真机验证：27 题全部作答（已答 27/27）→ 提交弹窗显示「量表结果：平和质（50 分）」并保存 → 返回健康分析后出现量表依据、九项分按 70/30 融合（气虚/痰湿/气郁约 58），按钮变「重新测体质」。
- 截图：`_scratch/constitution_test_1.png`、`_scratch/constitution_test_result.png`、`_scratch/health_analysis_scaled.png`。
- **仅本地 adb 安装，未发布**。

## 8. YC121 HRV/压力核实（2026-12-03，进行中）

厂商回复 YC121 支持 HRV 与压力，与 12-01 审计的 `hrv=false` / Body `code=-4` 冲突。代码/SDK 复核结论：

- 12-01 只查了 **历史能力位** `isHasHrv`（`ISHASHRV`）与 `isHasPressure`（`IS_HAS_PRESSURE`），并只读过一次 `Health_History_Body_Data`（`code=-4` = 无数据，不等于不支持）。
- YC SDK 实际有两套以上能力：
  - HRV：`isHasHrv`（历史）、`isHasHrvMeasurement`（测量）、`IS_HAS_MF_HRV`（测量功能）；ECG 通道还有 `Real_UploadECGHrv` / `AITools.getHRV()`。
  - 压力：`isHasPressure`（历史）、`isHasPressureMeasurement`（测量）、`IS_HAS_HENGAI_EMOTION_PRESSURE`（情绪压力）；另有 `settingHRVMonitor` / `settingBloodPressureMonitor` 监测配置。
- 因此**不能再用“YC121 不支持 HRV/压力”下结论**；更准确的说法是“历史 HRV/压力未取到，测量/ECG/情绪压力通道待真机验证”。

新增只读探测（不解绑、不绑定、不上报）：`YcCapabilityProbeActivity` + `MainActivity` 的 `debug_yc_caps` extra，打印上述全部能力位、`getMeasurementFunction` 原始 map、`getDeviceInfo`。

- 首次探测：直连 `C4:F7:DD:1A:71:F2` 返回 `code=1`（戒指不在附近/在充电盒/被其他 App 占用），尚未取到能力位。
- 待戒指拿出充电盒、靠近手机、关闭厂商 App 后重试；若测量位为 true，健康分析接入 HRV/压力测量，雷达恢复 HRV/压力维度。
- 在实测前，页面仍不展示 HRV/压力，避免把未验证值当真。

## 9. 舌象必填 + 每日数据佐证（2026-12-03）

按用户要求：健康分析的体质结论**必须**参考“最新舌象 + 每日健康数据 + 健康档案”。

- **舌象来源**：舌象工具已在「我的 → 舌象观察」（`TongueActivity`），健康分析**不再放第二套拍摄/上传入口**，只读 `/api/v1/tongue/history?member_id=` 最新一条。
- **舌象必填门槛**：未上传、或最近一条是“未能可靠识别/无法识别/非舌面”时，体质分析锁定，提示“请先到「我的 → 舌象观察」完成拍摄/上传，返回本页自动更新”，不生成九项分数与脏腑雷达；`去测体质` 按钮同时隐藏。
- **舌象入口**：使用现有「我的 → 舌象观察」，返回健康分析后 `onResume` 自动重载；不在本页重复拍照/相册按钮。
- **舌象→体质映射**：`computeTongueScores()` 用舌色/舌形/苔色/苔质/`syndrome_hints`/`analysis`/`model_summary` 关键词给九种体质打分（脾虚湿/痰、阳虚、阴虚、湿热、血瘀、气郁、特禀、平和）。
- **每日健康数据佐证**：新增「每日健康数据（体质佐证）」卡，读取 `/api/v1/records/members/{id}/daily-reports?limit=7`，展示最近一次症状/睡眠感受/情绪/备注 + 近 7 天记录天数；`computeDailyScores()` 把腹胀/便溏/乏力/怕冷/口干/失眠/口苦/情绪低落/过敏/刺痛等映射到体质。
- **融合权重**（舌象最高）：
  - 舌象 + 每日 + 量表 + 穿戴/档案：40% / 20% / 25% / 15%；
  - 无每日：50% / 30% / 20%；
  - 无量表：舌象 50% + 每日 25% + 档案/穿戴 25%（无每日则 60/40）。
  - 判断依据逐条列「舌象 / 每日上报 / 量表 / 档案 / 慢病 / 穿戴 / 体型」；调养方案增加「舌象调养」块。
- **验证**：模拟器实测「每日健康数据」显示 `最近上报：2026-12-03 · 症状：头晕 · 睡眠：一般 · 情绪：平稳`；未上传舌象时体质卡显示锁定提示；真机 R5CY92FPJMR 掉线，舌象上传→体质重算尚未真机回归。
- 注意：舌象/体质均标注“非诊断、非国家标准量表”；识别失败不得用来算分。




