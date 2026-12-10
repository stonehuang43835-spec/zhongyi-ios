# 舌象数据集 · HF 镜像导入（tongue-datasets-hf）

> task-69：HF 直连不可用，通过 **hf-mirror.com** 导入公开舌象数据集，图片落
> `backend/uploads/tongue_datasets/`，元数据写 `TongueImageSample(tongue_image_samples)`。
>
> - 脚本：`zhongyi-agentic/backend/scripts/import_hf_tongue_datasets.py`
> - 服务（只读 + 导入辅助）：`backend/app/src/service/tongue_dataset_service.py`
> - 测试：`backend/tests/test_hf_tongue_datasets.py`（22 条）
> - 模型：`TongueImageSample`（dataset/image_path/labels/split/source_url/age/gender）

- [1. 镜像配置](#1-镜像配置)
- [2. 数据集与规模](#2-数据集与规模)
- [3. 字段与标签映射](#3-字段与标签映射)
- [4. 导入命令](#4-导入命令)
- [5. 实测统计](#5-实测统计)
- [6. 已接入 / 受阻清单](#6-已接入--受阻清单)
- [7. 局限](#7-局限)

---

## 1. 镜像配置

HF 直连超时，统一走镜像：

```bash
export HF_ENDPOINT=https://hf-mirror.com
# 文件直链（支持 Range 206）：{HF_ENDPOINT}/datasets/{repo}/resolve/main/{path}
```

- 单连接实测约 **130-590KB/s**；脚本/下载辅助使用 **8-12 线程 Range 分片（2MB/片）+ 失败 chunk 重试**，
  实测 171MB 约 60s、95MB 约 30s、118MB 约 4min（网络波动时重试续传）。
- 缓存：`/tmp/hf_tongue_cache/*.parquet`（本机先下载后 `docker cp`，或 `--download` 直接分片下载）。
- `pyarrow==17.0.0`：**当前仅在运行容器内 `uv pip install` 临时安装**用于本轮回填；
  Dockerfile 需由 Lead 增加 `RUN uv pip install ... "pyarrow==17.0.0"`，重建后持久化。

## 2. 数据集与规模

| 数据集（HF repo） | 许可 | 入库 dataset | 样本数 | 本地图片 | 大小 |
|---|---|---|---|---|---|
| `TongueProjectTCM/color-classification-opensource` | MIT | `tongueproject` | **928**（train 807 / validation 121） | 928 | 216.1 MB |
| `e1010101/tongue-images-384` | 未标注（数据集卡） | `tongue-images-384` | **463**（validation 214 / train 239） | 463 | 17.8 MB |
| `Jiahao123/TCM-tongue-nosplit` | 未标注（数据集卡） | `tcm-tongue-nosplit` | **267**（train-00000） | 267 | 10.5 MB |
| `FreedomIntelligence/TCM-Vision-Benchmark` | Apache-2.0 | `tcm-vision-benchmark` | **768**（Tongue 类元数据） | 768（images zip 已导入） | 43.9 MB |
| `timzzyus/TCM-Ladder` | CC-BY-4.0 | `tcm-ladder` | **2,000**（visual.parquet tongue 类 2,788 行中抽样 2,000） | 2,000 | 230.1 MB |
| **合计** | — | 5 个 dataset | **4,426 条样本** | **4,426 张图片** | **~518 MB** |

图片路径：`uploads/tongue_datasets/<dataset>/<split>/<name>.<ext>`（compose 已挂载
`./backend/uploads:/app/uploads`，前端/API 通过 `/uploads/...` 访问）。

## 3. 字段与标签映射

| 数据集 | `labels`（JSON） | 说明 |
|---|---|---|
| tongueproject | `{"color": 0-4, "raw_label": [0,0,0,0,1]}` | one-hot 5 类舌色；数据集卡未给类名，按 0-4 存储 |
| tongue-images-384 | `{"classes": [0/1,0/1,0/1], "positive_classes": [...]}` | 3 类多标签（fixed_size_list<float>[3] 四舍五入为 int） |
| tcm-tongue-nosplit | `{"unlabeled": true}` | 仅图像（`image`+`pixel_values`，无标签） |
| tcm-vision-benchmark | `{"category":"Tongue", "task":"vision-benchmark", "question", "options", "answer", "answer_idx", "remote_image", "local_image"}` | JSON 元数据 + `tcm_bench_images.zip` 图片（`image_path` 已关联，Pillow 校验） |
| tcm-ladder | `{"id", "answer", "category":"tongue", "lang"}` | visual.parquet 只有 id/image/answer/category/lang（**无 question/options**，与任务描述略有差异），答案 A/B/C/D；抽样 2,000 张 |

`TongueImageSample.split`：`train` / `validation` / `benchmark`；
`source_url` = HF 镜像直链 + 行号（去重键：dataset + image_path，元数据为 source_url）；
图片落盘前用 **Pillow** 打开校验（坏图 skip），文件名 `<parquet名>_<行号>.<ext>`。

## 4. 导入命令

```bash
# 全部（需要 /tmp/hf_tongue_cache 已有 parquet/json；或加 --download 分片下载）
docker exec -w /app -e PYTHONPATH=/app zhongyi-backend \
  /app/.venv/bin/python scripts/import_hf_tongue_datasets.py --all

# 单数据集 / 限量 / 跳过已有
docker exec ... scripts/import_hf_tongue_datasets.py --only tongueproject --limit 200
docker exec ... scripts/import_hf_tongue_datasets.py --only e1010101 --skip-existing

# TCM-Ladder visual 舌象子集（默认 ≤2000）
docker exec ... scripts/import_hf_tongue_datasets.py --only ladder --ladder-limit 2000

# 补 TCM-Vision images（zip 已下载时）
docker exec ... scripts/import_hf_tongue_datasets.py --only vision-bench --vision-zip /tmp/tongue_retry/tcm_vision_images.zip

# 搜索 hf-mirror 其他舌象数据集（不写库）
docker exec ... scripts/import_hf_tongue_datasets.py --only list

# 缺缓存时按 Range 分片下载（默认 8 线程）
docker exec ... scripts/import_hf_tongue_datasets.py --all --download --download-workers 12
```

参数：`--only tongueproject|e1010101|nosplit|vision-bench|ladder|list`、`--limit`、
`--skip-existing`、`--download`、`--download-workers`。脚本输出 JSON 统计
（rows_seen/images_saved/inserted/skipped_existing/skipped_bad/bytes_saved/label_distribution）。
`data_sources` 每数据集登记一条（dataset=`tongue`，batch=`hf-tongue-2026-11`）。

> 若运行中的 backend 镜像未含 pyarrow：可临时
> `docker exec zhongyi-backend /usr/local/bin/uv pip install --python /app/.venv/bin/python \
> --no-cache-dir "pyarrow==17.0.0"`；最终由 Lead 在 Dockerfile 固定。

## 5. 实测统计（2026-11-20，容器内）

### 5.1 入库总量

```text
tongueproject       928  (train 807 / validation 121)  928 张图 / 216.1 MB
tongue-images-384   463  (validation 214 / train 249)  463 张图 / 17.8 MB
tcm-tongue-nosplit  267  (train)                       267 张图 / 10.5 MB
tcm-vision-benchmark 768 (benchmark)                   768 张图 / 43.9 MB
tcm-ladder          2000 (visual, tongue 子集)         2000 张图 / 230.1 MB
TOTAL              4426 samples / 4426 images / ~518 MB
（多轮并发导入的孤儿图已清理 654 张，DB 引用与磁盘 1:1）
```

### 5.2 标签分布

```text
tongueproject（舌色 one-hot 5 类）: color0=147, color1=311, color2=226, color3=177, color4=67
tongue-images-384（3 类多标签）:
  [1,1,1]=70  [0,1,1]=117  [1,1,0]=36  [0,0,0]=27
  [0,0,1]=65  [1,0,0]=40   [0,1,0]=62  [1,0,1]=46
tcm-tongue-nosplit: unlabeled=267
tcm-vision-benchmark: category=Tongue=768（全部已关联图片）
tcm-ladder: category=tongue=2000（答案 A=520 / B=487 / C=510 / D=483，lang=Chinese）
  答案/舌苔标签 Top: 腻苔=47、白色=41、薄苔=38、腐苔=12、黄色=12、无苔=10、苔薄白=10、白苔=10 等（中医舌诊问答）
```

### 5.3 图片文件校验

`PIL.Image.verify()` 全量校验：**4,426 张全部 0 坏图**（含 TCM-Vision 768 张、TCM-Ladder 2000 张）；
多轮并发导入的孤儿文件已清理，DB 引用与磁盘 1:1（4,426 张 / ~518MB）。

## 6. 已接入 / 受阻清单

### 已接入（本轮）

- `TongueProjectTCM/color-classification-opensource`（928 张，MIT）
- `e1010101/tongue-images-384`（463 张，validation + train0）
- `Jiahao123/TCM-tongue-nosplit`（267 张，train0，无标签）
- `FreedomIntelligence/TCM-Vision-Benchmark`（Tongue 768 条元数据 **+ 768 张图片**，images zip 775MB 已完整导入，Pillow 0 坏图）
- `timzzyus/TCM-Ladder`（visual.parquet 730MB 已下载，按 **category=tongue 抽样 2,000 张**导入；herbImage.zip 3.45GB / video 601MB 跳过）

### 受阻 / 下一轮

| 数据集/资源 | 原因 | 状态 |
|---|---|---|
| `timzzyus/TCM-Ladder` herbImage.zip 3.45GB / video 601MB | 与舌象/望诊相关性低且体量过大 | **skipped**（visual.parquet 已按 tongue 子集导入 2,000 张） |
| Zenodo（TongueBench） | 本地 DNS 被劫持为 `0.0.0.0`；`--resolve zenodo.org:443:188.185.40.132` 可连但仅 ~33KB/s，670MB 需数小时 | **blocked**（本轮不可行） |
| Dryad（舌象数据） | 返回 `Unauthorized, must have current bearer token`，匿名不可下（需登录/API token） | **blocked** |
| `e1010101/tongue-images-384` 其余 2 个 train parquet / test | 本轮只取 validation + train0（Lead 指定先导入 train0 117MB） | 可继续 `--download` 补 |
| `Jiahao123/TCM-tongue-nosplit` 其余 3 个 parquet | 本轮只取 train-00000 | 可按需补 |

### hf-mirror 其他可用舌象数据集（`/api/datasets?search=tongue`）

- `e1010101/tongue-images-384`（已接入）
- `Jiahao123/TCM-tongue-nosplit`（已接入）
- `Qipei/Task_tongue_and_groove_01..06`（视频+meta，LeRobot 格式，舌象+舌苔沟纹；视频文件大）
- `TongueProjectTCM/color-classification-opensource`（已接入）
- 其他 `tongue` 关键词结果见脚本 `--only list` 输出（含体积/下载量，可按需补充）

## 7. 局限

1. **标签语义有限**：TongueProject 5 类舌色未提供类名（只存 0-4）；e1010101 为 3 类多标签，
   数据卡未给类别含义；nosplit 无标签。评测/训练需与数据集卡或论文对齐解释。
2. **覆盖面**：只导入已下载文件（TongueProject 全量；e1010101 2/5 parquet、nosplit 1/4；TCM-Vision 全量 Tongue 768 条+图片；TCM-Ladder visual tongue 子集抽样 2,000）；
   TCM-Ladder herbImage/video、TongueBench/Dryad 受阻（见上），不能代表"全部舌象数据"。
3. **只读评测风险**：数据集来自公开研究用途，许可以 HF 数据集卡为准（部分未标注；Zenodo/Dryad 数据本轮未接入），
   内部评测/研究使用；对外发布需复核许可。
4. **无临床标注**：这些数据集是机器学习/评测用途，不能用于临床诊断；舌象判断仍以医生为准。
5. **图片冗余已清理**：多轮并发导入产生的孤儿文件已删除（440 张），DB 引用与磁盘一一对应。
6. **依赖 pyarrow**：读取 parquet 需要 pyarrow==17.0.0（Dockerfile 已固定）；若手工跑旧镜像需临时 `uv pip install`。
7. **服务文件共享**：`tongue_dataset_service.py` 与 task-70 共用（只读段 + task-69 导入辅助段），
   后续修改请仅在文件末尾追加并先备份。

---

## 2026-11-21 更新

- **Zenodo / Dryad 已由 Lead 通过 IP 直连 + Anubis PoW 解决并全量导入**：TongueBench 2,694、TMC-Tongue 6,719。
- 全库 7 数据集 / 13,839 样本 / ~1.9GB；HF 五数据集（4,426）保持不变。
- TCM-Ladder herbImage/video 仍跳过（与舌象无关）；如需全量 tongue 2,788，改 `--ladder-limit 2788` 幂等重跑。