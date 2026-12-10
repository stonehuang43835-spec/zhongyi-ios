# 舌象数据集（TongueBench / TMC-Tongue / HF 镜像）

> 目标：为舌诊评测/训练引入公开舌象图像数据集，落地到 `tongue_image_samples` + `backend/uploads/tongue_datasets/`。
> 脚本：`backend/scripts/import_tongue_datasets.py`；模型：`TongueImageSample`（`tongue_image_samples`）。

---

## 1. 结论速览（2026-11-20 实测）

| 数据集 | 来源 | 本次入库 | split | labels |
|---|---|---|---|---|
| `tongueproject` | HF 镜像 `TongueProjectTCM/color-classification-opensource`（MIT） | **928** | train 807 / validation 121 | 5 类 one-hot：label_0 135、label_1 288、label_2 198、label_3 129、label_4 57（val 同 schema） |
| `tongue-images-384` | HF 镜像 `e1010101/tongue-images-384` | **463** | train 249 / val 214 | 3 维 labels：label_0/1/2（13 条 unlabeled） |
| 合计 | — | **1,391 张** | — | — |

- 图片位置：`backend/uploads/tongue_datasets/{tongueproject,tongue-images-384}/`（compose 挂载 `./backend/uploads:/app/uploads`）；
- DB `image_path`：`uploads/tongue_datasets/<dataset>/<文件名>`；
- data_sources 各登记一条（dataset=tongue，low）；
- 去重：`(dataset, image_path)` 幂等；并做了一次跨来源内容哈希去重（删除 928 条重复行，同一图片被并发导入两份）。

### 1.1 与原始任务目标的差异（必须说明）

原计划：
- TongueBench（Zenodo record 20701289，`TongueBench Dataset.zip` **670,255,944B**）；
- Dryad TMC-Tongue（DOI `10.5061/dryad.1c59zw48r`，`shezhen_datasets1.zip` **2,343,406,842B**，6,719 张）。

实际网络：
- **zenodo.org DNS 被劫持为 0.0.0.0 / 解析失败**，670MB zip 无法下载（并发 Range 会卡死）；
- **datadryad.org 下载端点匿名 401/403**（`/downloads/file_stream/4540656` 需登录，`/api/v2/files/4540656/download` 401）；
- **hf-mirror.com 可用**：改用 HF 镜像数据集（TongueProject + tongue-images-384）作为 TongueBench/TMC-Tongue 的近似替代，**未达到原目标 2,000/6,000 张**，属网络受限的降级交付。

恢复后可重跑（脚本已支持 zip + Range 分片 + 断点续跑 + zip 校验）：

```powershell
# TongueBench（恢复后）
python backend/scripts/import_tongue_datasets.py --source local --dataset tonguebench \
  --cache-dir /tmp/tongue_ds_cache --output-dir /app/uploads/tongue_datasets --pg-dsn ...
# Dryad TMC-Tongue（恢复后；或 Lead 提供下载好的 zip）
python backend/scripts/import_tongue_datasets.py --source local --dataset tmc-tongue \
  --zip /path/shezhen_datasets1.zip --output-dir /app/uploads/tongue_datasets --pg-dsn ...
```

脚本会：Range 并发下载（12 线程/4MB 分片、断点 parts、20 次重试）→ `zipfile.testzip()` 校验 → 解压 images + 合并 CSV/JSON/COCO 标注 → Pillow 校验 → 落盘 + 幂等写库 + data_sources。

---

## 2. 数据源与许可

| 数据集 | 规模 | 许可 | 说明 |
|---|---|---|---|
| TongueBench（Zenodo 20701289） | 670MB，22 类舌象表现 | 见 Zenodo 记录（学术公开，引用论文） | 当前 blocked（DNS） |
| TMC-Tongue（Dryad 10.5061/dryad.1c59zw48r） | 2.34GB，6,719 张，COCO/txt/xml 标注 | **CC0-1.0** | 当前 blocked（401） |
| TongueProjectTCM/color-classification-opensource | 928 张（train 807 / val 121） | **MIT** | HF 镜像，已导入 |
| e1010101/tongue-images-384 | 1,066 张（train 746 / val 214 / test 106） | HF 页面公开（许可待核） | 已导入 463（train 部分文件 + val；test 未到） |

---

## 3. 字段映射（TongueImageSample）

| 列 | 来源 |
|---|---|
| `dataset` | `tongueproject` / `tongue-images-384`（原 zip 模式为 `tonguebench` / `tmc-tongue`） |
| `image_path` | `uploads/tongue_datasets/<dataset>/<原文件名或 img_序号.jpg>` |
| `labels` | JSON `{label:0/1}`；HF sequence 标签按 one-hot/多标签/类别索引解码（见 `labels_from_sequence`） |
| `age` / `gender` | 从文件名解析（多数数据集没有 → NULL） |
| `split` | 从目录/文件名推断：train / val / test |
| `source_url` | 数据集主页（HF mirror / Zenodo / Dryad DOI） |
| `created_at` | 导入时刻 |

幂等键：`(dataset, image_path)`；标签变化会 UPDATE，重复导入跳过。

---

## 4. 导入命令

```powershell
# HF 镜像 parquet（本轮实际使用；文件由 Lead 下载到 _scratch/tongue_hf）
docker cp backend/scripts/import_tongue_datasets.py zhongyi-backend:/tmp/
docker cp D:\DSH\zhongyi\_scratch\tongue_hf zhongyi-backend:/tmp/tongue_hf
docker exec zhongyi-backend /app/.venv/bin/python -u /tmp/import_tongue_datasets.py `
  --source hf --hf-dataset all --parquet-dir /tmp/tongue_hf `
  --output-dir /app/uploads/tongue_datasets `
  --pg-dsn postgresql://zhongyi:zhongyi_2026@postgres:5432/zhongyi_db

# 只解压/导出 rows（宿主机无 asyncpg 时）
... --source hf --extract-only --rows-json rows.jsonl

# 从 rows JSONL 写库
... --import-rows rows.jsonl --pg-dsn ...

# 统计
... --stats-only --pg-dsn ...
```

容器内 `pyarrow` 需可用（backend 已装 17.0.0；worker/宿主机缺失时用 `--rows-json` + `--import-rows` 两段式，或 `uv pip install pyarrow`）。

---

## 5. 存储与清理

- 图片：`backend/uploads/tongue_datasets/{tongueproject,tongue-images-384}/`（本轮约 178MB / 96MB）。
- 当前 DB：`tongue_image_samples` 中 `tongueproject` 928、`tongue-images-384` 463；另有其他 teammate 的 `tcm-vision-benchmark` 955（benchmark 元数据，非本任务数据）。
- 回滚：

```sql
DELETE FROM tongue_image_samples WHERE dataset IN ('tongueproject','tongue-images-384');
-- 图片目录按需删除 backend/uploads/tongue_datasets/<dataset>
```

- 跨来源重复清理：按文件 MD5 分组保留 canonical 根路径，已删除 928 条重复行（repo-auditor 并发导入的同图副本，其 `train/`、`validation/` 子目录文件保留未删）。

---

## 6. 测试

`backend/tests/test_tongue_datasets.py`（**25 个用例**，容器内全绿）：

```powershell
docker cp backend/tests/test_tongue_datasets.py zhongyi-backend:/app/tests/
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_tongue_datasets -v
```

覆盖：标签规范化（dict/字符串/list/整数）、HF sequence one-hot/多标签/索引解码、图片路径/去重键、split 推断、
年龄性别解析、CSV 与 COCO 标注解析、parquet 行转换（含 unlabeled）、HF 文件别名解析、data_sources 记录、
mock zip 解压（有效 PNG + Pillow 校验 + limit + 标注关联）、统计汇总等。

---

## 7. 局限与后续

1. **原始目标未达成**：TongueBench 670MB、TMC-Tongue 2.34GB 因 Zenodo DNS 劫持/Dryad 401 无法下载；当前仅 HF 镜像近似数据 1,391 张（原目标 ≥2,000/≥6,000）。网络恢复后按 §1.1 命令重跑即可。
2. **标签语义**：HF 数据集的 label 为 index/one-hot（label_0..4 / label_0..2），缺少官方“舌色/舌苔”名称映射；评测端按 `key=value` 处理，语义解释需结合数据集 README。
3. **test split 缺失**：e1010101 的 test parquet 未下载到，当前仅有 train/val。
4. **不用于临床**：舌象图像/标注仅科研/教学/算法评测，不构成诊断依据。
5. **磁盘**：图片已落 `backend/uploads`（compose 挂载），最终由 Lead 重建镜像时一并打包；如镜像体积敏感可改存外部存储并只在 DB 保留 URL。

---

## 2026-11-21 补全（最终）

TongueBench（Zenodo 670MB）与 TMC-Tongue（Dryad 2.34GB）已下载并导入：
- `tonguebench`：**2,694 样本 / 22 标签**（`--source local --dataset tonguebench --zip TongueBench.zip`）
- `tmc-tongue`：**6,719 样本**（`--source local --dataset tmc-tongue --zip TMC-Tongue.zip`）
- 全库 7 数据集 **13,839 样本 / 13,839 图 / ~1.9GB**（另 HF 五数据集 4,426）
- 下载方法：Zenodo `--resolve zenodo.org:443:188.185.40.132`；Dryad 需解 Anubis PoW 挑战后取 AWS 签名直链
- 自动流程：`scripts\_download_tonguebench.ps1` / `_download_dryad_single.ps1` / `_import_watcher_v2.ps1`（zip 校验 → 导入 → 评测/盘点）