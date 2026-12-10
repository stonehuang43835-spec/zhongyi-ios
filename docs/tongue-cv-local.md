# 舌象本地 CPU 视觉基线（TONGUE_CV_LOCAL）

> 状态：已实现、已单测、已用真实服务 `POST /api/v1/tongue/analyze`（base64 测试图）实测：
> HTTP 200 返回结构化结果，日志可见 `本地 CPU 视觉基线`；LLM 不可用时自动回退本地规则描述。
> **区域化 CV（分区 + 齿痕/裂纹）已扩展**：响应新增 `regions/tooth_marks/cracks`（可选字段，旧客户端兼容）。
> **依赖变更需重建 backend 镜像才持久生效**（本文 §6）。

## 1. 是什么

在不依赖 GPU / 外部 CV 服务的前提下，用 **Pillow + NumPy** 对舌象图片做**可解释的启发式
特征提取**，输出舌色/苔色/苔质 + 置信度 + 指标，作为：

1. 外部 CV 不可用时的**第二级视觉能力**；
2. 多模态 LLM 的**客观参考**（注入 prompt，减少模型"自由发挥"）；
3. LLM 完全不可用时的**规则化兜底结果**（保证接口不失败）。

```text
POST /api/v1/tongue/analyze  (image_url = URL / data URI / 纯 base64)
        │
        ├─ 1. 外部 CV 服务（TONGUE_CV_URL 已配置）──────────────► 成功直接返回
        │      失败/超时/未配置 ↓
        ├─ 2. 本地 CPU 视觉基线（TONGUE_CV_LOCAL 默认开启）──► 特征作为客观参考 ↓
        │      失败/关闭 ↓
        └─ 3. 多模态 LLM 视觉分析（VISION_SERVICE/VISION_MODEL）
                ├─ 成功 → 返回 LLM 结构化结果（prompt 中已含本地特征）
                └─ 失败 → 返回本地基线规则描述（含"本地 CPU 视觉基线"+免责声明）
```

## 2. 算法原理（全部为公开可解释的启发式，非深度学习）

| 步骤 | 处理 | 说明 |
| --- | --- | --- |
| 1 | 解码图片 | data URI / 纯 base64 / http(s) URL；自动纠正 EXIF 方向；失败抛 `LocalCVError` |
| 2 | 缩放 | 最长边 > 640 时等比缩到 640（CPU 友好） |
| 3 | 温和白平衡 | 灰度世界：各通道均值向整体均值靠拢，但**限幅 0.85–1.15**，避免把本身饱和的舌色/白苔校正失真 |
| 4 | 中心区域裁剪 | 图片中心 **60% × 55% 椭圆掩膜**（排除四周皮肤/背景），排除纯黑遮挡像素 |
| 5 | RGB→HSV 统计 | Pillow HSV；平均 RGB/色相（循环平均）/饱和度/明度用**白平衡后**像素；白/黄/暗/红润/紫等**比例类指标用原始像素**（防止白平衡把近白苔推向青黄） |
| 6 | 规则判定 | 按下表阈值判定舌色/苔色/苔质，输出 confidence 与质量 notes |

### 2.1 舌色（`tongue_color`）

| 判定顺序 | 条件（白平衡后 HSV） | 输出 |
| --- | --- | --- |
| 1 | 色相 250–330°，明度 <75% | 紫 |
| 2 | 明度 <32% | 绛 |
| 3 | 饱和度 <18% 且 明度 >65% | 淡白 |
| 4 | 饱和度 ≥38% 且（色相 ≤20° 或 ≥340°） | 红 |
| 5 | 其余 | 淡红 |

### 2.2 苔色（`coating_color`，原始像素比例）

| 判定顺序 | 条件 | 输出 |
| --- | --- | --- |
| 1 | yellowness ≥ 0.18 | 黄 |
| 2 | whiteness ≥ 0.30 | 白 |
| 3 | darkness ≥ 0.25 且 明度 <45% | 灰黑 |
| 4 | 其余（无明显苔） | 白 |

- `whiteness` = 饱和度<0.18 且 明度>0.62 的像素比例；
- `yellowness` = 色相 30–75°、饱和度≥0.18、明度≥0.45 的像素比例；
- `darkness` = 明度<0.28 的像素比例。

### 2.3 苔质（`coating_texture`）

`coating_ratio = whiteness + yellowness`

| 判定顺序 | 条件 | 输出 |
| --- | --- | --- |
| 1 | coating_ratio < 0.15 | 薄 |
| 2 | texture_entropy ≥ 0.62 | 腻 |
| 3 | coating_ratio ≥ 0.45 | 厚 |
| 4 | 明度 ≥75% 且 饱和度 <20% | 燥 |
| 5 | 其余 | 厚 |

> `texture_entropy`：中心区域灰度直方图（32 bin）Shannon 熵归一到 0–1。

### 2.4 置信度与质量提示

```text
confidence = clamp(0.40 + 0.30·min(1, reddish_ratio/0.6) + 0.15·(s/100) + 0.10·min(1, v/85)
                   − (有质量提示 ? 0.10 : 0),  0.30, 0.95)
```

- 质量提示 notes：图像偏暗（明度<30%）、中心对比度低（<0.08）、苔覆盖过高（>85%）、
  有效区域偏小（<75%）等；
- `metrics` 输出：`mean_rgb`、`mean_hsv{h,s,v}`、`whiteness`、`yellowness`、`darkness`、
  `reddish_ratio`、`purple_ratio`、`texture_entropy`、`contrast`、`tongue_pixel_ratio`、
  `brightness`，以及 `image_size` / `center_crop`。

### 2.5 证型提示（保守启发式，仅供参考）

淡白→气虚；紫→血瘀；红+黄苔→湿热；黄+腻→湿热/痰湿；灰黑→寒湿；腻→痰湿。
**不做诊断**，只用于给 LLM/医生提供方向性提示。

### 2.6 区域化特征（`regions`，`TONGUE_CV_REGION` 默认开启）

以中心椭圆裁剪的归一化坐标（`nx,ny ∈ [-1,1]`，图像上方 = 舌尖）划分：

| 区域 key | 定义 | 中医含义（仅提示） |
| --- | --- | --- |
| `tip` | 纵向 0–33%（`ny < -1/3`） | 舌尖（心肺区） |
| `center` | 纵向 33–66%（`|ny| ≤ 1/3`） | 舌中（脾胃区） |
| `root` | 纵向 66–100%（`ny > 1/3`） | 舌根（肾/下焦区） |
| `left` / `right` | 左/右半区（`nx<0` / `nx≥0`） | 肝胆区（左右分候） |
| `edge` | 边缘环带（归一化半径 ≥ 0.75） | 齿痕观察带 |

每个区域输出：`mean_rgb`、`mean_hsv{h,s,v}`、`whiteness`、`yellowness`、
`texture_entropy`、`brightness`、`pixels`、`tone`（偏白/偏黄/偏红/偏暗/偏淡白/淡红）、
`hint`（区域化提示，如「舌尖偏红，可能提示心肺有热（启发式）」）。

```json
"regions": {
  "available": true,
  "layout": {"vertical": ["tip","center","root"], "horizontal": ["left","right"],
             "edge_ring": [0.75, 1.0]},
  "items": {
    "tip":   {"mean_rgb": [167.6,86.2,82.0], "mean_hsv": {"h":3.4,"s":51.2,"v":66.0},
              "whiteness": 0.0, "yellowness": 0.0, "texture_entropy": 0.11,
              "tone": "偏红", "hint": "舌尖偏红，可能提示心肺有热（启发式，仅供参考）"},
    "root":  {"tone": "偏黄", "yellowness": 0.8952, "hint": "舌根苔偏黄，可能提示下焦湿热（启发式，仅供参考）"},
    "...": "..."
  },
  "summary": "舌尖（心肺区）：偏红；舌中（脾胃区）：淡红；舌根（肾/下焦区）：偏黄；…"
}
```

区域颜色分类规则（`classify_region_tone`，纯函数）：

| 判定顺序 | 条件 | tone |
| --- | --- | --- |
| 1 | whiteness ≥ 0.45 | 偏白 |
| 2 | yellowness ≥ 0.25 | 偏黄 |
| 3 | 饱和度 ≥35 且色相偏红（≤20° 或 ≥340°） | 偏红 |
| 4 | 明度 <32% | 偏暗 |
| 5 | 饱和度 <18% 且明度 >65% | 偏淡白 |
| 6 | 其余 | 淡红 |

### 2.7 齿痕检测（`tooth_marks`）

原理（轮廓径向剖面，不依赖舌体分割模型）：

1. 以中心为原点，沿 72 个角度方向、在归一化半径 **0.85–1.10** 内逐像素采样灰度；
2. 每个角度取**梯度最大处**作为该方向舌体边界半径 `r(θ)`，得到轮廓剖面；
3. 计算：
   - `edge_contrast = std(r)/mean(r)`：边缘起伏幅度（齿痕 = 牙齿压出的周期性凹陷）；
   - `periodicity`：轮廓去低频后 FFT 在 **4–30 次/圈** 频带的能量占比；
   - `left_contrast` / `right_contrast`：左/右半圈各自的起伏幅度（用于侧别）。
4. 判定：`edge_contrast ≥ TONGUE_CV_TOOTH_MIN_CONTRAST`（默认 0.03）且
   `periodicity ≥ 0.18`（或对比特别强 1.8× 时放宽周期到 0.108）；
5. `side`：左右对比都明显 → `both`；一侧明显占优（>1.25×）→ `left`/`right`；否则 `none`。

```json
"tooth_marks": {"detected": true, "confidence": 0.73, "side": "both",
                "features": {"edge_contrast": 0.0446, "periodicity": 0.9572,
                             "left_contrast": 0.0584, "right_contrast": 0.025}}
```

### 2.8 裂纹检测（`cracks`）

原理（中心区 Sobel 边缘 + 暗线）：

1. 取中心区（归一化半径 ≤ 0.65）灰度图，用 Sobel 梯度幅值 `|∇g|`；
2. `edge_density` = 边缘像素占比（阈值 `TONGUE_CV_CRACK_EDGE_THRESHOLD` 默认 0.06）；
3. `dark_line_ratio` = 灰度低于 `mean − 0.6·std` 的暗像素占比（裂纹/暗线）；
4. `dark_edge_ratio` = 同时"暗 + 强边缘"的像素占比；
5. `score = 0.55·norm(edge_density/0.18) + 0.30·norm(dark_line_ratio/0.10) + 0.15·norm(dark_edge_ratio/0.06)`；
6. 等级：score < `TONGUE_CV_CRACK_MIN_SCORE`（默认 0.30）→ `none`；
   `mild`（<0.45）/ `moderate`（<0.65）/ `severe`（≥0.65）；`confidence = score`。

```json
"cracks": {"detected": true, "confidence": 0.87, "level": "severe",
           "features": {"score": 0.8656, "edge_density": 0.136,
                        "dark_line_ratio": 0.1759, "dark_edge_ratio": 0.0606}}
```

> `tongue_shape` 字段在检出时写入「齿痕」「裂纹」等形态参考（如 `"齿痕；裂纹"`），
> 未检出时保持空串（旧客户端含义不变）。

## 3. 代码接口

文件：`backend/app/src/agent/tongue_cv_local.py`（纯函数 + 一个异步入口）

| 接口 | 说明 |
| --- | --- |
| `is_local_cv_enabled()` | 本地基线开关（`TONGUE_CV_LOCAL` 默认 true） |
| `is_region_enabled()` | 区域化 CV 开关（`TONGUE_CV_REGION` 默认 true） |
| `local_info()` | 能力快照（source/开关/裁剪参数/区域化参数/免责声明） |
| `decode_image_payload(text)` | data URI / 纯 base64 → bytes |
| `fetch_image_bytes(url, timeout)` | 异步获取图片（http(s)/data/base64） |
| `load_image_bytes(data)` / `extract_features(image)` / `classify(features)` | 纯函数（含 regions/tooth_marks/cracks 特征） |
| `classify_region_tone(stats)` / `region_hint(region, tone)` | 区域颜色分类与提示（纯函数） |
| `detect_tooth_marks(edge_features)` / `detect_cracks(crack_features)` | 形态判定（纯函数，便于单测/env 调阈值） |
| `analyze_regions_extras(...)` | 分区 + 形态特征聚合（内部） |
| `analyze_image_bytes(data)` / `analyze_from_url(url)` | 完整分析（返回 dict，含新字段） |
| `build_local_reference_text(result)` | 生成注入 LLM prompt / 降级结果的分析文本（含分区/形态/免责声明） |

`TongueAnalyzer` 提供两个入口：
`analyze_tongue_image()`（兼容旧调用，返回 `TongueAnalysisResult`）与
`analyze_tongue_image_detailed()`（返回 `result + regions + tooth_marks + cracks + source`，
供 API 扩展字段使用）。

返回示例：

```json
{
  "source": "local_cpu_baseline",
  "source_label": "本地 CPU 视觉基线",
  "tongue_color": "淡红",
  "tongue_shape": "",
  "coating_color": "白",
  "coating_texture": "燥",
  "confidence": 0.82,
  "metrics": {
    "mean_rgb": [189.7, 188.6, 189.4],
    "mean_hsv": {"h": 357.6, "s": 18.9, "v": 82.1},
    "whiteness": 0.3788, "yellowness": 0.0, "darkness": 0.0,
    "reddish_ratio": 0.39, "purple_ratio": 0.0,
    "texture_entropy": 0.4169, "contrast": 0.12,
    "tongue_pixel_ratio": 0.98, "brightness": 0.82
  },
  "notes": [],
  "disclaimer": "本结果由本地 CPU 视觉基线（Pillow 启发式颜色/纹理特征提取）生成，仅作客观参考，不构成诊断或治疗建议；……"
}
```

## 4. 配置与开关

| 环境变量 | 默认 | 说明 |
| --- | --- | --- |
| `TONGUE_CV_LOCAL` | `true` | 本地 CPU 基线开关；`0/false/no/off/否/关闭` 关闭 |
| `TONGUE_CV_LOCAL_TIMEOUT` | `8` | 从 URL 下载图片的超时（秒） |
| `TONGUE_CV_REGION` | `true` | **区域化 CV 开关**（分区 + 齿痕 + 裂纹）；`0/false/off` 关闭后这三个字段为 `null` |
| `TONGUE_CV_TOOTH_MIN_CONTRAST` | `0.03` | 齿痕：轮廓起伏对比度阈值 |
| `TONGUE_CV_TOOTH_MIN_PERIODICITY` | `0.18` | 齿痕：周期性阈值（4–30 次/圈能量占比） |
| `TONGUE_CV_CRACK_EDGE_THRESHOLD` | `0.06` | 裂纹：Sobel 边缘阈值 |
| `TONGUE_CV_CRACK_MIN_SCORE` | `0.30` | 裂纹：判定为有裂纹的最低综合分 |
| `TONGUE_CV_URL` | 空 | **外部 CV 服务**地址（优先级最高，见 `docs/clinical-tools.md` §6） |
| `TONGUE_CV_PATH` | `/analyze` | 外部 CV 分析路径 |
| `TONGUE_CV_TIMEOUT` | `8` | 外部 CV 超时 |

链路快照（运维排查）：`TongueAnalyzer().cv_info()`

```python
{
  "configured": False,                 # 外部 CV 是否配置
  "chain": ["local_cpu_baseline", "multimodal_llm"],
  "priority": "external_cv -> local_cpu_baseline -> multimodal_llm",
  "local_baseline": {"source": "local_cpu_baseline", "available": True, "enabled": True, ...}
}
```

### 4.1 关闭本地基线

```bash
# 方式一：容器环境变量（需重启 backend 生效）
TONGUE_CV_LOCAL=0
# 方式二：仅走外部 CV + LLM 时，配置 TONGUE_CV_URL 后外部 CV 优先；本地基线仍作为
#         外部失败后的第二级（如需彻底关闭，同时设 TONGUE_CV_LOCAL=0）
```

关闭后日志：`本地 CPU 视觉基线已关闭（TONGUE_CV_LOCAL=0），直接使用多模态 LLM`。

### 4.2 切换到外部 TongueDiagnosis 服务

```bash
TONGUE_CV_URL=http://tongue-cv:8081
TONGUE_CV_PATH=/analyze
TONGUE_CV_TIMEOUT=8
```

外部 CV 配置后**优先于本地基线**；其返回字段映射、TongueDiagnosis 独立部署与
**AGPL-3.0** 注意事项见 `docs/clinical-tools.md` §6（不要在仓库内嵌 AGPL 代码）。

### 4.3 关闭区域化（分区/齿痕/裂纹）

```bash
TONGUE_CV_REGION=0   # 需重启 backend 生效
```

关闭后：`extract_features` 跳过区域计算（省 CPU），本地结果/API 响应中
`regions/tooth_marks/cracks` 均为 `null`，**原有舌色/苔色/苔质/analysis 字段不受影响**。
仍可通过 `extract_features(image, include_regions=True)` 在代码里显式开启（单测用）。

## 5. 与 LLM 的协作方式

- 本地基线命中时，`_analyze_with_llm` 会把它拼进 HumanMessage：

  ```text
  【本地 CPU 视觉基线（客观参考）】
  - 舌色：淡红
  - 苔色：白
  - 苔质：燥
  - 置信度（启发式）：0.82
  - 指标：mean_rgb=..., mean_hsv=..., whiteness=..., yellowness=..., texture_entropy=...
  - 分区特征：舌尖（心肺区）偏红（white=0.0, yellow=0.0）；舌根（肾/下焦区）偏黄（...）；……
  - 区域提示：舌尖偏红，可能提示心肺有热（启发式，仅供参考）；……
  - 齿痕：检出（左右侧，置信度 0.73）
  - 裂纹：重度（confidence=0.87）
  - 说明：本结果由本地 CPU 视觉基线……不构成诊断或治疗建议……
  请结合上述【本地 CPU 视觉基线】的客观颜色/纹理特征给出专业分析；若你的观察与这些
  特征不一致，请说明可能原因（如光线、拍摄角度）。
  ```

- LLM 初始化/调用失败（缺 Key、401、超时、模型不可用）时：**不再抛错**，返回
  `TongueAnalysisResult`，其中 `analysis` 为本地基线文本 + `（多模态 LLM 不可用：…；已回退本地 CPU 视觉基线）`，
  `tongue_color/coating_color/coating_texture` 取本地规则值，`syndrome_hints` 取规则提示。
- 本地基线不可用（图片损坏/下载失败/无 Pillow）时：仅记录 WARNING，继续 LLM，
  不阻断舌诊接口。

## 6. 依赖与部署（Dockerfile 变更）

`backend/Dockerfile` 在 `uv sync` 之后新增一行（uv.lock 不动，venv 无 pip 故用 uv pip）：

```dockerfile
RUN uv pip install --python /app/.venv/bin/python --no-cache-dir "pillow==11.3.0"
```

重建并验证：

```bash
docker compose -f docker-compose.full.yml up -d --build backend
docker exec zhongyi-backend /app/.venv/bin/python -c "import PIL; print('Pillow', PIL.__version__)"
# Pillow 11.3.0
```

> 本次验证为不改镜像的临时方式：容器内 `uv pip install pillow==11.3.0` + `docker cp`
> 新文件 + `docker restart zhongyi-backend`；**最终需 Lead 重建镜像持久生效**。

## 7. 验证记录（2026-11-20 实测）

### 7.1 单元测试（容器内全绿）

```bash
docker exec zhongyi-backend /app/.venv/bin/python -m unittest \
  tests.test_tongue_cv tests.test_tongue_cv_local tests.test_tongue_cv_regions
# Ran 62 tests ... OK   （15 + 23 + 24 区域化新增）
# 另与 clinical tools 一起回归：Ran 99 tests ... OK
```

- `test_tongue_cv_local.py`：纯色/两色图、损坏图、规则表、开关、外部 CV 优先、
  本地特征注入 prompt、LLM 回退；
- `test_tongue_cv_regions.py`（24 项）：分区结构/三带颜色/左右差异/边缘环带、
  区域开关与 env、齿痕（平滑不误报/周期边缘检出/左侧/右侧/纯函数阈值/env 覆盖）、
  裂纹（平滑无裂纹/暗线检出/等级映射 none-mild-moderate-severe/env 最低分）、
  analysis 与 LLM prompt 区域形态参考、detailed 接口/旧接口兼容、API 响应扩展字段。

### 7.2 真实接口 `POST /api/v1/tongue/analyze`（base64 测试图）

测试图：320×280 合成舌象（肤色背景 + 淡红舌体 + 中央薄白苔，含轻微噪声），纯 base64
作为 `image_url` 传入。

```text
POST /api/v1/tongue/analyze -> HTTP 200 (time 7.3s)
{
  "tongue_color": "淡红",
  "coating_color": "白",
  "coating_texture": "燥",
  "analysis": "舌质淡红，……舌苔呈白色，分布均匀，但质地偏燥……结合用户主诉'乏力、纳差'……",
  "syndrome_hints": ["脾胃虚弱", "气阴两虚（轻证）"]
}
```

后端日志（证明本地基线先于 LLM 执行，且特征已作为参考注入）：

```text
INFO [app.src.agent.tongue_cv_local] 本地 CPU 视觉基线: 舌色=淡红 苔色=白 苔质=燥 confidence=0.82 notes=[]
INFO [app.src.agent.tcm_image_analyzer] 本地 CPU 视觉基线命中: 舌色=淡红 苔色=白 苔质=燥 confidence=0.82
```

### 7.3 LLM 不可用时回退本地规则（容器内演示，真实 401 触发）

```json
{
  "tongue_color": "淡红",
  "tongue_shape": "无法识别",
  "coating_color": "白",
  "coating_texture": "燥",
  "analysis": "【本地 CPU 视觉基线（客观参考）】\n- 舌色：淡红\n- 苔色：白\n- 苔质：燥\n- 置信度（启发式）：0.82\n- 指标：mean_rgb=[189.7, 188.6, 189.4], mean_hsv=h357.6 s18.9 v82.1, whiteness=0.3788, ...\n- 说明：本结果由本地 CPU 视觉基线……不构成诊断或治疗建议……\n（多模态 LLM 不可用：AuthenticationError；已回退本地 CPU 视觉基线）",
  "syndrome_hints": []
}
```

日志：

```text
WARNING [app.src.agent.tcm_image_analyzer] 多模态 LLM 视觉分析失败（AuthenticationError: ... 401 ...），回退本地 CPU 视觉基线
```

### 7.4 区域化扩展字段实测（`POST /api/v1/tongue/analyze`，合成图）

合成图：320×280（肤色背景 + 淡红舌体、左侧齿痕幅度 0.09/右侧 0.03、舌尖偏红/舌根偏黄
三带、中心 3 条暗线裂纹），纯 base64 传入。

```text
POST /api/v1/tongue/analyze -> HTTP 200 (8.8s)
响应字段: tongue_color, tongue_shape, coating_color, coating_texture, analysis,
          syndrome_hints, suggestions, regions, tooth_marks, cracks   ← 旧字段全部保留
tongue_shape: 胖大、齿痕、裂纹      # LLM 结合本地参考后给出的形态
analysis: ...明显齿痕（置信度0.73），舌面见裂纹（重度，置信度0.87）……
          舌根苔黄显著（yellowness=0.8952）……      ← LLM 采纳了本地区域指标
regions.items:
  tip   : tone=偏红  mean_rgb=[167.6,86.2,82.0]  hsv={h:3.4,s:51.2,v:66.0}  white=0.0 yellow=0.0 entropy=0.1114
  center: tone=淡红  mean_rgb=[162.4,111.1,108.1] hsv={h:3.4,s:33.8,v:63.7}  white=0.0 yellow=0.0 entropy=0.1154
  root  : tone=偏黄  mean_rgb=[173.1,202.9,134.3] hsv={h:84.1,s:34.0,v:79.8} white=0.0 yellow=0.8952 entropy=0.1175
  left/right/edge: 淡红/偏黄/偏黄（whiteness/yellowness/entropy 均输出）
  summary: 舌尖（心肺区）：偏红；舌中（脾胃区）：淡红；舌根（肾/下焦区）：偏黄；……
tooth_marks: {"detected": true, "confidence": 0.73, "side": "both",
              "features": {"edge_contrast": 0.0446, "periodicity": 0.9572,
                           "left_contrast": 0.0584, "right_contrast": 0.025}}
cracks: {"detected": true, "confidence": 0.87, "level": "severe",
         "features": {"score": 0.8656, "edge_density": 0.136,
                      "dark_line_ratio": 0.1759, "dark_edge_ratio": 0.0606}}
```

旧客户端兼容性：`tongue_color/tongue_shape/coating_color/coating_texture/analysis/
syndrome_hints/suggestions` 字段全部保留；`regions/tooth_marks/cracks` 为 schema
`Optional[...] = None` 的可选字段。关闭 `TONGUE_CV_REGION=0` 时三者返回 `null`。

## 8. 能力中心状态说明

- 能力注册表里的 `tongue_vision_adapter`（`app/src/capabilities/registry.py`）notes 仍描述
  "VISION_SERVICE/VISION_MODEL、未配置视觉模型时降级报错" 的旧行为；
- **本任务只新增/修改舌象模块与文档**（不改 capability 注册表，避免与 capability owner 冲突）：
  实际状态以 `TongueAnalyzer().cv_info()` 与本文为准——
  **local baseline 默认可用；外部 CV 未配置时链路为 `local_cpu_baseline → multimodal_llm`**；
- 建议后续由 capability owner 把该条 notes 更新为：
  "外部 TONGUE_CV_URL 可选；本地 CPU 基线（Pillow）默认启用，含分区/齿痕/裂纹启发式；
  LLM 不可用时回退本地规则（非诊断）"。

## 9. API 响应扩展（可选字段，向后兼容）

`POST /api/v1/tongue/analyze` 的 `TongueAnalysisResponse` 新增三个可选字段
（`backend/app/src/schema/tongue_analysis_schema.py`）：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `regions` | `Optional[dict]` | 分区特征与区域化提示（tip/center/root/left/right/edge） |
| `tooth_marks` | `Optional[dict]` | 齿痕 `{detected, confidence, side, features}` |
| `cracks` | `Optional[dict]` | 裂纹 `{detected, confidence, level, features}` |

- 默认 `None`：旧客户端不解析这些字段也不会报错；未显式返回时由 Pydantic 序列化为 `null`；
- 控制器调用 `analyze_tongue_image_detailed()`，把本地 CV 的 extras 映射到响应；
  外部 CV 命中时 extras 为 `None`（外部服务可自行扩展）；
- `TONGUE_CV_REGION=0` 时三者均为 `null`。

## 10. 局限与免责声明

**局限**

1. 受**光线、白平衡、拍摄角度、手机厂商色彩科学**影响大；不同设备/环境下结果可能漂移；
2. 区域划分基于**固定中心椭圆**（60%×55%），不是真实舌体分割：拍摄偏移、舌头未居中、
   伸舌不足时分区会偏移；未做舌体轮廓分割模型；
3. 齿痕检测基于**轮廓径向剖面周期性**（0.85–1.10 径向带），对边缘模糊、舌体贴边、
   光照不均敏感；真实齿痕的凹陷幅度/周期个体差异大，阈值需按设备校准；
4. 裂纹检测基于 Sobel 边缘 + 暗线，易受**反光、阴影、舌苔裂纹/地图舌**干扰；
   `level` 为启发式分级，非临床分级标准；
5. 阈值是经验启发式，未在临床数据集上做大规模校验；仅作**客观参考/兜底**；
6. 本地处理不依赖外部模型（图片仍会按原逻辑发送给外部 CV/LLM 做进一步分析）；
7. 不是医疗器械软件，不能用于诊断、处方或替代医生四诊合参；`regions`/`tooth_marks`/
   `cracks` 均不能单独作为辨证依据。

**免责声明**

> 本结果由本地 CPU 视觉基线（Pillow 启发式颜色/纹理特征提取）生成，仅作客观参考，
> 不构成诊断或治疗建议；受光线、白平衡、拍摄角度与设备色彩影响，结果可能存在偏差，
> 临床判断须由具备资质的医务人员结合四诊信息综合决定。
