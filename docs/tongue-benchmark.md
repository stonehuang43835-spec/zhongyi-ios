# 舌象数据集基准评测（TongueBench / TongueProject / TMC-Tongue）

> 状态：数据集 API、评测脚本、轻量多标签模型与运行时启用已完成；**数据由 task-68/69 并行导入**，
> 导入完成后运行评测脚本自动生成 `docs/tongue-benchmark-report.md` 与
> `backend/app/src/agent/tongue_models/benchmark.json`（真实指标以自动报告为准）。
>
> 2026-11-20 网络现状（团队实测）：Zenodo 不可解析（TongueBench 670MB 直链不可用）、
> Dryad 下载端点 401；**hf-mirror.com 可用**，因此导入侧优先使用 HF 镜像
> （如 `TongueProjectTCM/color-classification-opensource`、`e1010101/tongue-images-384`）。

## 0. 数据来源与网络限制（2026-11-20）

| 原计划数据源 | 状态 | 替代/实际来源 |
| --- | --- | --- |
| TongueBench（Zenodo record 20701289，670MB） | ❌ `zenodo.org` DNS 不可解析 | HF 镜像 `e1010101/tongue-images-384`（1,066 张，train 746/val 214/test 106，labels 3 维）或 `Jiahao123/TCM-tongue-nosplit`（仅图片无标签） |
| TMC-Tongue（Dryad DOI 10.5061/dryad.1c59zw48r，6,719 张） | ❌ 下载端点 HTTP 401（匿名被拦） | 暂用上述 HF 镜像近似（标签维度不同，报告中注明）；数据集名建议 `tongue-images-384` |
| TongueProject（HF） | ✅ hf-mirror 可用（MIT，928 张：train 807/val 121） | `TongueProjectTCM/color-classification-opensource` |
| Kaggle 类镜像 | ❌ 需要 token | 不使用 |

HF 直链（实测 HEAD 200，`resolve/main` 后接 parquet 路径）：

```text
TongueProjectTCM/color-classification-opensource:
  data/train-00000-of-00001.parquet      (171MB)
  data/validation-00000-of-00001.parquet (38MB)
  → https://hf-mirror.com/datasets/TongueProjectTCM/color-classification-opensource/resolve/main/<path>

e1010101/tongue-images-384:
  data/train-00000-of-00003.parquet / train-00001-of-00003 / train-00002-of-00003 (108–109MB)
  data/validation-00000-of-00001.parquet (95MB)
  data/test-00000-of-00001.parquet       (46MB)
  → https://hf-mirror.com/datasets/e1010101/tongue-images-384/resolve/main/<path>
```

Lead 当前把上述 parquet 下载到 `D:\DSH\zhongyi\_scratch\tongue_hf\`；
评测脚本支持**直接从 parquet 读取**（见 §3.1），无需先等 DB 导入。


## 1. 数据集与标签

样本统一存 PostgreSQL `tongue_image_samples`（Lead 建表）：

| 字段 | 说明 |
| --- | --- |
| `dataset` | 数据集名：`tonguebench` / `tongueproject` / `tmc-tongue` / `tongue-images-384` 等 |
| `image_path` | 图片相对路径（`uploads/tongue_datasets/<dataset>/...`，容器内 `/app/uploads/...`） |
| `labels` | JSON：二值 dict（`{"齿痕":1,"裂纹":0}`）、整数类别（`{"color":3}`）、字符串/list |
| `age` / `gender` / `split` | 元数据（split 支持 train/validation/test 等） |
| `source_url` | 来源直链（HF 镜像/论文/官网） |

标签归一（`app/src/service/tongue_dataset_service.py`）：

| 数据集标签写法 | 归一结果 |
| --- | --- |
| 淡白舌 / 舌淡白 / pale | 淡白 |
| 淡红舌 / 正常 / normal | 淡红 |
| 红舌 / red | 红 |
| 绛舌 / 绛红 / 暗红 | 绛 |
| 紫舌 / 紫暗 / 青紫 | 紫 |
| 白苔 / 苔白 / white coating | 白苔 |
| 黄苔 / 苔黄 / yellow | 黄苔 |
| 灰苔 / 黑苔 / 灰黑苔 | 灰黑苔 |
| 薄苔 / 厚苔 / 腻苔 / 燥苔 | 对应规范苔质 |
| 齿痕舌 / tooth marks；裂纹舌 / fissure | 齿痕；裂纹 |
| 整数类别（如 `color=3`） | 保留为类别标签（规则基线无法预测，评测体现差距） |

**规则基线可产出的标签**：舌色 5 类、苔色 3 类、苔质 4 类、齿痕、裂纹；其余标签
（胖大/瘦薄/点刺/瘀斑/TongueBench 22 标签中的非颜色类等）规则侧恒为负，属预期。

## 2. 数据集 API（只读，统一信封）

控制器：`app/src/controller/tongue_dataset_controller.py`（前缀 `/api/v1/tongue/datasets`）

| 接口 | 说明 |
| --- | --- |
| `GET /stats` | 按 dataset：图片数、标签分布、年龄/性别、split、来源、benchmark 摘要 |
| `GET /samples?dataset=&label=&limit=&offset=` | 样本元数据（**不返回图片二进制**），可带 `/uploads/...` URL |
| `GET /benchmark` | 最近一次评测结果（`tongue_models/benchmark.json` 缓存） |

示例（数据为空时的降级形态）：

```bash
curl -s "http://localhost:7640/api/v1/tongue/datasets/stats"
```

```json
{"Code":"Success","Success":true,
 "Data":{"total_samples":0,"dataset_count":0,"datasets":{},
         "benchmark":{"available":false},"generated_at":"..."},
 "Message":"共 0 个数据集 / 0 条样本"}
```

数据导入后：

```bash
curl -s "http://localhost:7640/api/v1/tongue/datasets/stats"
curl -s "http://localhost:7640/api/v1/tongue/datasets/samples?dataset=tonguebench&label=齿痕&limit=3"
curl -s "http://localhost:7640/api/v1/tongue/datasets/benchmark"
```

> **注册**（Lead 统一完成，本任务未改 `app_config.py`/`controller/__init__.py`）：
> `from app.src.controller.tongue_dataset_controller import router as tongue_dataset_router`
> 然后 `app.include_router(tongue_dataset_router)`。

## 2.5 当前真实数据与评测结果（2026-11-21 全量 DB 模式）

`tongue_image_samples` 实导（task-68/69，网络受限后用 HF 镜像 + Dryad 替代源补齐）：

| dataset | 样本 | 有监督标签 | 说明 |
| --- | --- | --- | --- |
| `tmc-tongue` | 6,719 | 16 类病理标签（baitaishe/liewenshe/hongshe…，pinyin 标签） | TMC-Tongue 替代/补齐 |
| `tonguebench` | 2,694 | 22 类舌象标签 | TongueBench 导入 |
| `tcm-ladder` | 2,000 | QA/多模态元数据（无监督） | 自动跳过 |
| `tongueproject` | 928（train 807 / val 121） | `label=0..4`（5 类舌色） | TongueProjectTCM（MIT） |
| `tcm-vision-benchmark` | 768 | QA 元数据（无本地图片） | 自动跳过 |
| `tongue-images-384` | 463（train 249 / val 214） | `label=0..2`（3 维） | e1010101 mirror |
| `tcm-tongue-nosplit` | 267 | 无（`{"unlabeled": true}`） | 自动跳过 |

评测命令（每数据集上限 1000 张，`test` 为各数据集自带 split；规则基线使用 train 上学习的
「类别标签→规则标签」映射）：

```bash
# 本次在隔离容器内执行，避免 backend 重启打断（宿主 uploads 挂载 + DB 网络）
docker run --rm --network zhongyi-agentic_zhongyi-network \
  -v "$PWD/backend/app:/app/app" -v "$PWD/backend/scripts:/app/scripts" -v "$PWD/backend/uploads:/app/uploads" \
  -e POSTGRESQL_HOST=postgres -e POSTGRESQL_USER_NAME=zhongyi -e POSTGRESQL_PASSWORD=zhongyi_2026 \
  -e POSTGRESQL_DATABASE_NAME=zhongyi_db \
  -w /app zhongyi-agentic-backend /app/.venv/bin/python scripts/evaluate_tongue_models.py \
  --db-mode --max-per-dataset 1000
```

| dataset | 样本(used/test) | 标签数 | 规则 macro F1 | 规则 micro F1 | 特征模型 macro F1 | 特征模型 micro F1 |
| --- | --- | --- | --- | --- | --- | --- |
| `tonguebench` | 1000/153 | 22 | 0.1644 | 0.4985 | **0.4676** | **0.5274** |
| `tongueproject` | 928/159 | 5 | 0.321 | 0.3323 | **0.45** | **0.5022** |
| `tongue-images-384` | 463/80 | 3 | **0.7235** | **0.7335** | 0.6326 | 0.6496 |
| `tmc-tongue` | 1000/553 | 16 | 0.0 | 0.0 | 0.1833 | 0.4203 |

结论（诚实呈现）：
- 22 类 TongueBench 上，轻量特征多标签模型显著优于颜色规则基线（macro 0.47 vs 0.16）；
- 5 类舌色任务同样模型更好（0.45 vs 0.32）；
- 3 维 384 图标签上规则基线反而更好（0.72 vs 0.63）——该数据标签与颜色规则高度相关，
  100 维手工特征信息不足/过拟合；
- TMC-Tongue 16 类 pinyin 病理标签与规则标签空间完全不对应，规则 F1=0 属预期；
  特征模型可学（micro 0.42，baitaishe F1 0.85 / hongshe 0.48），整体仍偏低；
- 以上均为离线工程基准，非临床性能结论。

产物：
- `backend/app/src/agent/tongue_models/benchmark.json`（最近一次完整结果）
- `docs/tongue-benchmark-report.md`（自动生成每标签指标表）
- `backend/app/src/agent/tongue_models/feature_logit.npz`（含 `class_map`：类别标签→规则标签，
  供 `TONGUE_CV_MODEL=feature_logit` 运行时覆盖规则结果）
- 数据集 API（已注册并实测 200）：`/api/v1/tongue/datasets/stats`、`/samples`、`/benchmark`

## 3. 评测脚本

`backend/scripts/evaluate_tongue_models.py`（容器内运行，DB/图片均可用）：

```bash
# 只统计可读样本/标签（不跑模型）
docker exec -w /app zhongyi-backend /app/.venv/bin/python scripts/evaluate_tongue_models.py --dry-run

# 全量评测（默认每数据集最多 2000 张，可调大）
docker exec -w /app zhongyi-backend /app/.venv/bin/python scripts/evaluate_tongue_models.py

# 单数据集 / 调整训练超参
docker exec -w /app zhongyi-backend /app/.venv/bin/python scripts/evaluate_tongue_models.py \
  --dataset tonguebench --max-per-dataset 2000 --epochs 400 --lr 0.5 --l2 1e-3 --min-pos 3
```

参数：

| 参数 | 默认 | 说明 |
| --- | --- | --- |
| `--dataset` | 全部 | 只评测指定数据集 |
| `--max-per-dataset` / `--limit` | 2000 | 每数据集最多使用图片数（0=全部） |
| `--epochs` / `--lr` / `--l2` | 300 / 0.5 / 1e-3 | 逻辑回归训练参数 |
| `--min-pos` | 3 | 每标签最少训练正样本（不足则跳过该标签） |
| `--threshold` | 0.5 | 多标签判定阈值 |
| `--seed` | 42 | 确定性切分种子 |
| `--dry-run` | — | 只统计，不跑模型 |
| `--no-save-model` | — | 不保存 `feature_logit.npz` |
| `--parquet` / `--parquet-dir` | 自动探测 `/tmp/hf_tongue` 等 | **直接从 HF parquet 读取**（优先于 DB，无需导入） |
| `--no-auto-parquet` / `--db-mode` | — | 关闭 parquet 自动探测，强制 DB 模式 |

### 3.1 Parquet 直读模式（网络受限期间的推荐方式）

```bash
# 1) 把 Lead 下载的 parquet 放进容器（宿主 _scratch/tongue_hf）
docker cp "D:\DSH\zhongyi\_scratch\tongue_hf" zhongyi-backend:/tmp/hf_tongue

# 2) 先看 schema/行数/标签样例（不提取图片）
docker exec -w /app zhongyi-backend /app/.venv/bin/python scripts/evaluate_tongue_models.py --dry-run

# 3) 全量/限量评测
docker exec -w /app zhongyi-backend /app/.venv/bin/python scripts/evaluate_tongue_models.py \
  --parquet-dir /tmp/hf_tongue --max-per-dataset 2000

# 也可显式指定文件
docker exec -w /app zhongyi-backend /app/.venv/bin/python scripts/evaluate_tongue_models.py \
  --parquet /tmp/hf_tongue/tongueproject_train.parquet \
  --parquet /tmp/hf_tongue/tongueproject_validation.parquet
```

parquet 标签解析（`decode_parquet_labels`，纯函数）：

| parquet 标签列 | 解析规则 | 示例 |
| --- | --- | --- |
| 单值整数（TongueProject `label`） | `color=N` | `[3]` → `color=3` |
| one-hot 数值列表（仅一个 1） | 类别标签 | `[0,0,1,0]` → `label=2` |
| multi-hot 数值列表（多个 1） | 每个正位一个标签 | `[1,0,1]` → `labels=0, labels=2` |
| 连续数值向量 | argmax 类别 | `[0.1,0.7,0.2]` → `label=1` |
| 字符串/list | 归一化标签 | `["裂纹舌"]` → `裂纹` |

文件名推断：`tongueproject_train.parquet` → dataset=`tongueproject`, split=train；
`e1010101_validation.parquet` → dataset=`tongue-images-384`, split=val。


输出：

- `backend/app/src/agent/tongue_models/benchmark.json`（供 `/benchmark` API 读取）
- `docs/tongue-benchmark-report.md`（自动生成的指标表；容器内运行时报告写入 `/app/docs/`，
  由部署方 `docker cp` 回宿主仓库，或用 `TONGUE_BENCHMARK_REPORT` 指定挂载路径）
- `backend/app/src/agent/tongue_models/feature_logit.npz`（合并各数据集 train 样本训练）

## 4. 两种模型

### 4.1 规则基线（a）

直接调用 `tongue_cv_local.analyze_image_bytes`（Pillow 启发式：中心椭圆裁剪 → HSV 规则 →
舌色/苔色/苔质 + 齿痕/裂纹），把结果映射为规范标签集合。优点：零训练、可解释、CPU 毫秒级；
缺点：只覆盖色彩/形态少数标签，对 TongueBench 22 标签等覆盖有限。

### 4.2 轻量特征多标签模型（b）

- 特征（`tongue_models/feature_logit.py::flatten_features`，约 100 维）：
  全局 RGB/HSV/白度/黄度/暗度/红润度/纹理熵/亮度/舌体占比；
  6 个区域（tip/center/root/left/right/edge）的 RGB/HSV/白度/黄度/纹理熵/亮度；
  齿痕特征（edge_contrast/periodicity/左右对比）；裂纹特征（Sobel 边缘密度/暗线/暗边缘）；
  区域/形态可用标志与裂纹等级；
- 训练：**NumPy 实现的 one-vs-rest 逻辑回归**（全批量梯度下降 + L2 + 正类加权，
  无 sklearn）；特征按训练集 z-score 标准化；
- 切分：优先用样本 `split` 字段（train/val/test）；缺失或 test<5 时按 sample id
  哈希确定性切分 70/15/15（`--seed` 可复现）；
- 指标：逐标签 precision/recall/F1/support 与混淆计数；macro F1（support>0 标签平均）、
  micro F1（TP/FP/FN 求和）。

## 5. 运行时启用（可选）

训练完成后：

```bash
# backend 环境变量（需重启 backend 生效）
TONGUE_CV_MODEL=feature_logit
# 可选：自定义模型路径
TONGUE_CV_MODEL_PATH=/app/app/src/agent/tongue_models/feature_logit.npz
```

`tcm_image_analyzer` 的三级链路变为：外部 CV → 本地规则特征 → **轻量模型覆盖高置信度标签** →
LLM；模型预测结果写入本地 context 的 `model` 字段并拼入 LLM prompt（`- 轻量特征模型…`），
高置信度（≥0.6）的舌色/苔色/苔质/齿痕/裂纹会覆盖规则值；模型缺失/格式错误/推理异常时
**自动回退规则结果**（WARNING 日志），不影响接口可用性。

## 6. 指标口径与局限

1. **规则标签映射噪声**：数据集标签体系与本地规则并不完全一一对应（如 TongueBench 的
   胖大/瘦薄/点刺等），规则侧恒为负会拉低规则 macro F1，属真实能力差距而非代码错误；
2. **类别不平衡**：部分标签正样本极少，`--min-pos` 会跳过无法训练的标签，macro F1 只对
   support>0 的标签平均；
3. **切分差异**：各数据集自带 split 口径不同（train/validation/benchmark/visual…），
   无 test 时用 val/train 代替会在报告中标注"指标偏乐观"；
4. **规则/特征模型共用同一 CPU 特征**，模型上限受启发式特征表达力限制；
5. **非临床结论**：数据集多为公开研究数据（许可各异，以各数据集卡为准），指标仅用于
   工程回归与模型选型，不能代表临床诊断性能；
6. 图像来自不同设备/人群，跨数据集泛化未做严格评测（报告中按数据集分别给出）。

## 7. 复现与排障

| 现象 | 处理 |
| --- | --- |
| `/stats` 为空 | 数据集尚未导入（`tongue_image_samples` 0 行）；先跑 task-68/69 导入 |
| 评测 skipped_images 多 | `image_path` 与容器内 `/app/uploads/...` 不匹配，检查导入侧相对路径 |
| 保存模型失败 | 容器内目录不可写或训练样本 <10；检查 `--no-save-model` 与样本量 |
| `/benchmark` 无结果 | 先跑评测脚本；或检查 `TONGUE_BENCHMARK_JSON` 覆盖路径 |
| `TONGUE_CV_MODEL` 未生效 | 未重启 backend / 模型文件不存在；日志有 `feature_logit 模型加载失败` |

## 8. 相关文件

| 文件 | 说明 |
| --- | --- |
| `backend/app/src/service/tongue_dataset_service.py` | 数据集只读服务 + 标签归一（task-68/69 可追加导入辅助函数） |
| `backend/app/src/controller/tongue_dataset_controller.py` | 数据集只读 API |
| `backend/scripts/evaluate_tongue_models.py` | 评测脚本（规则 vs 特征模型） |
| `backend/app/src/agent/tongue_models/feature_logit.py` | 特征拍平 + 模型推理/启用/回退 |
| `backend/tests/test_tongue_benchmark.py` | 37 个单测（标签/指标/训练/API/模型开关/parquet 直读/class_map 覆盖） |
| `docs/tongue-benchmark-report.md` | 评测自动生成的指标报告（数据导入后产生） |

---

## 2026-11-21 全量数据评测（7 数据集 / 13,839 样本）

| 数据集 | 标签 | macro F1（规则 / 特征模型） | micro F1（规则 / 模型） |
|---|---|---|---|
| tonguebench（22 类舌象表现） | 22 | 0.164 / **0.463** | 0.164 / 0.463 |
| tmc-tongue（病理证候） | 18 | 0.0 / **0.230** | 0.0 / 0.430 |
| tongue-images-384 | 3 | 0.724 / 0.633 | 0.734 / 0.650 |
| tongueproject（舌色 5 类） | 5 | 0.321 / 0.450 | 0.332 / 0.502 |

- TongueBench 标签已改为从 `tongue_labels_2694.xlsx` 解析的 22 个中文标签（原导入只有占位标签，已修正 2,694 行）。
- 说明：规则基线对病理标签无映射，0 为预期；特征模型对 22 类舌象表现优于规则（0.46 vs 0.16），对病理证候仍弱（0.23），后续可引入 CNN 与更多标注数据。
