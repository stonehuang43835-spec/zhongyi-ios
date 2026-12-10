# 舌象 AI 与首检专业化（2026-12-06）

> 用户要求：首检分析更专业、要使用本程序自带的舌象库；参考并内置开源舌象项目。
> 本文说明**现在已经用上的能力**、**开源项目的接入方式**、以及**尚未内置**的部分（如实标注）。

## 1. 现有舌象链路（已在生产启用）

`TongueAnalyzer.analyze_tongue_image_detailed()` 三级链路：

1. **外部 CV 服务**（可选）：`TONGUE_CV_SERVICE_URL` 指向独立部署的舌象 CV 服务，如 TongueDiagnosis；
2. **本地 CPU 视觉基线 + 内置轻量模型**（生产已开）：`TONGUE_CV_LOCAL=1`（默认开）、`TONGUE_CV_MODEL=feature_logit`；
   - 用 Pillow 提取颜色/纹理/分区/齿痕/裂纹等特征（`tongue_cv_local.py`）；
   - `feature_logit` 多标签逻辑回归（`tongue_models/feature_logit.npz`，23KB）对舌色/苔色/苔质/齿痕/裂纹等打概率，≥0.6 才覆盖规则；
   - 模型训练数据来自内置 `tongue_image_samples`：TongueBench、TMC-Tongue、TongueProject 等公开舌象集；
3. **多模态 LLM**（qwen3-vl-plus）：把本地特征与模型提示拼进 prompt 做综合描述。

模型基准（`tongue_models/tongue-benchmark-report.md`，2026-11-21）：

| 数据集 | 规则 macro F1 | 特征模型 macro F1 |
| --- | --- | --- |
| tmc-tongue | 0.00 | 0.1833 |
| tongue-images-384 | 0.7235 | 0.6326 |
| tonguebench | 0.1644 | 0.4676 |
| tongueproject | 0.321 | 0.45 |

结论：模型在部分标签（白苔 F1≈0.85、淡红≈0.80）可用，但整体仍弱，所以**只作客观参考**，不单独下证型。

## 2. 首检里如何使用（2026-12-06 新增）

`service/first_check_service.py` 的首检结论现在包含：

- 舌象基础特征（舌色/苔色/苔质/舌形）与证型倾向（来自本地基线 + LLM）；
- **舌象模型提示**：只列 ≥0.60 的标签（如“白苔 0.93、淡红 0.80”），并注明“内置舌象样本库模型，仅作客观参考”；
- **与上次首检对比**：舌色/苔色/苔质/舌形发生变化时输出“与上次首检（12-03）相比：苔质由薄转为厚”；
- **依据行**：TongueBench / TMC-Tongue / TongueProject 训练的轻量模型 + 面部观察 + 昨晚穿戴 + 个人档案；
- 免责声明不变。

对应代码：`_tongue_model_lines()`、`_trend_lines()`、`_analyze_tongue()`（保留 `model_predictions`、`local_baseline_used`、`regions`、`tooth_marks`、`cracks`）。

## 3. 开源项目接入方式（可插拔，不需改主流程）

参考项目与用途：

| 项目 | 能力 | 接入位置 |
| --- | --- | --- |
| `tqinger/tcm-multimodal-diagnosis` | 舌象+面象+红外 多模态体质预测（EfficientNet-B0 + CBAM） | 外部 CV 服务（`TONGUE_CV_SERVICE_URL`） |
| `byzhang811/RTDS-Tongue_Analysis` | U-Net++ 舌体分割 + ResNet/Swin 分类 | 外部 CV 服务 |
| `yc-zh/WSVM` | 齿痕舌弱监督检测（ViT + MIL） | 外部 CV 服务（tooth_marks 字段） |
| `TonguePicture-SKaRD/TongueDiagnosis` | YOLOv5 定位 + SAM 分割 + ResNet50 | 外部 CV 服务 |
| `TongueBench` / `TonguExpert` / `MetaLink` 数据集 | 训练/评测语料 | 导入 `tongue_image_samples` 后重跑 `scripts/evaluate_tongue_models.py` |

外部 CV 服务契约（`tcm_image_analyzer._analyze_with_cv`）：HTTP POST JSON
`{"image_url": "data:image/jpeg;base64,..."}` → 返回 `TongueAnalysisResult` 字段
（tongue_color/tongue_shape/coating_color/coating_texture/analysis/syndrome_hints）即可直接替换本地基线，失败自动回退。

部署步骤：
1. 把开源项目打成容器（CPU 即可），暴露 `POST /analyze`；
2. 设置后端环境变量 `TONGUE_CV_SERVICE_URL=http://<container>:<port>/analyze`（需与 compose 同网络）；
3. 重建 backend 容器，首检与舌象页自动使用外部 CV 结果（无需改代码）。

## 4. 尚未内置（如实说明）

- 上述开源**模型权重与训练代码未打包进本仓库/镜像**：仓库体积、GPU 依赖、许可与模型质量需要单独评估；
- 现阶段“内置”的是：自训练轻量模型（feature_logit）+ 内置舌象样本库 + 规则基线 + 多模态 LLM；
- 若要把 `tcm-multimodal-diagnosis` 等真正内置，需要：下载权重 → 容器化 → 契约适配 → 用内置数据集复评（macro F1、不同设备照片）→ 再决定是否替换本地基线。

## 5. 验证

- 单测 `test_first_check` 17/17（模型高置信过滤、与上次对比、依据行）；
- 门禁包含首检质量与证据检查项；
- 真机首检已能输出舌象特征 + 面象 + 穿戴综合结论（2026-12-06 实测）。

## 6. 2026-12-06 15:00 评估启动（用户确认两个项目都要）

### 6.1 资源与网络实测

- 服务器：2 vCPU / 3GB RAM（可用约 1GB）/ 74GB 空闲磁盘；无 GPU。
- 服务器可访问 GitHub（200）、PyPI（200）、download.pytorch.org（200）；
  **GitHub Release 资产下载会卡住**（objects.githubusercontent.com 不可达），需从本地中转上传。
- TongueDiagnosis 权重（Release `V1.0_Beta`）：`yolov5.pt` 165MB、
  `tongue_color.pth`/`tongue_coat_color.pth`/`thickness.pth`/`rot_and_greasy.pth` 各约 109MB、
  `unet.pth` 118MB、SAM `sam_vit_b_01ec64.pth` 约 375MB。

### 6.2 可行性判断（如实）

- 官方 `TonguePredictor` 同时常驻 YOLOv5 + SAM vit_b + 4 个 ResNet：估算峰值内存 > 3GB，
  **在当前 3GB 服务器上不可行**（会挤占 backend 并可能 OOM）。
- 可落地的分级方案：
  1. **YOLOv5 舌体定位**（约 165MB 权重，CPU 单张 1–3s）：先做“是否有舌头 + ROI 裁剪”，
     直接替换现在的 LLM 有无判断，提升首检质量门禁；
  2. **ResNet 分类按需加载**（4 个模型逐个加载/释放，单模型约 110MB）：用于舌色/苔色/厚薄/腐腻，
     需把它们的标签映射到我们的字段；
  3. **SAM 分割**：vit_b 常驻内存过高，优先评估 MobileSAM（同接口、权重约 40MB）或用 OpenCV
     GrabCut/椭圆掩膜替代；不阻塞 1/2 上线；
  4. 服务化：`TONGUE_CV_SERVICE_URL` 指向独立小容器（`--memory=1.5g`），失败自动回退现有本地基线。

### 6.3 当前进度

- 已克隆 TongueDiagnosis 到服务器 `/tmp/td2` 并确认权重/许可证（AGPL-3.0，权重按其原始许可）。
- 权重从本机中转下载（服务器 Release 下载卡住），随后上传到 `/opt/zhongyi-agentic/tongue_cv/weights`。
- 评估脚本 `_scratch/tongue_cv/eval_host.py`：YOLOv5 检测 3 张内置舌象样本 + ResNet 舌色分类，
  记录单张耗时/峰值内存；结果写入服务器 `/tmp/tongue_eval_result.json`。
- tcm-multimodal-diagnosis：需要面象+舌象+**红外胸部**三模态与 EfficientNet 权重，红外数据我们不具备；
  先复用其“跨模态融合+体质得分”的思路做规则/模型融合评估，暂不承诺端到端复现。
