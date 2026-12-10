# 舌象公开数据集浏览页（/tongue-datasets）

> 任务：task-71（前端数据集浏览页）｜依赖后端 task-70（数据集 API，验证时尚未部署，前端已做契约兼容与降级）
> 范围：frontend + 本文档；未改 backend/compose/依赖。

---

## 1. 页面能力

新增公开页面 **`/tongue-datasets`**（无需登录，顶部含首页 / 用户问诊 / 健康档案 / 舌象分析 / 关于导航）：

### 1.1 数据集卡片（概览）
- 名称、来源、许可、说明、图片数、标签数、年龄/性别统计；
- **标签分布 SVG 条形图**（纯内联 SVG，无新依赖；`TongueDatasetsPage.tsx` LabelBarChart）；
- "浏览样本"按钮自动筛选该数据集并滚动到样本区；
- 顶部汇总卡：数据集数 / 图片总数 / 标签总数。

### 1.2 样本浏览
- 筛选：数据集下拉 + 标签输入（datalist 联想：齿痕/白苔等）；
- 分页：每页 12 条，上一页/下一页 + 总数；
- 缩略图：`image_url` 直接展示；加载失败或无 URL 时显示**占位图 + 数据集/标签元数据**（当前 nginx 未暴露 /uploads，默认走占位）；
- 点击样本打开大图/元数据弹窗（样本 ID、数据集、split、年龄、性别、标签、原始路径、metadata）。

### 1.3 评测结果
- 模型卡片：macro F1 / micro F1 / 样本数 / 标签数；
- 规则基线 vs 轻量特征模型并排对比；
- 每标签 F1 对比表（多个模型列，自动合并标签并集）；
- 无数据时显示"暂无评测结果"空态（后端 task-70 评测脚本运行后展示）。

### 1.4 友好降级
- 数据集 API 404/未部署：整页「舌象数据集服务暂不可用」+ 错误详情 + 重试 + 返回舌象分析工具；
- 单接口失败：对应区块显示错误，其它区块不受影响；
- API 错误信息包含 HTTP 状态码，便于判断 404 / 500。

---

## 2. API 契约与归一化

### 2.1 后端接口（task-70）

| 接口 | 说明 |
| --- | --- |
| `GET /api/v1/tongue/datasets/stats` | 按 dataset 返回图片数、标签数、标签分布、年龄/性别、来源 |
| `GET /api/v1/tongue/datasets/samples?dataset=&label=&limit=&offset=` | 元数据分页（不含图片二进制，可带 `image_url` 相对路径） |
| `GET /api/v1/tongue/datasets/benchmark` | 最近一次评测指标（macro/micro F1、每标签 F1、规则/模型对比） |

前端请求为公开只读 `fetch`（不依赖登录 token），兼容 `{Data:...}` / `{data:...}` / 直接对象三种信封。

### 2.2 字段归一化（应对 task-70 字段迭代）

`tongueDatasetsApi.ts` 对以下差异做容错：
- stats：`datasets` / `items` / 数组 / `{datasetName: {...}}` 映射；`image_count|images|count`、`label_count|labels_count`、`label_distribution|label_stats|labels|tags`（对象或数组）；`source|origin|provider`、`license|licence`、`description`；
- samples：`items|samples`、`total|total_count`；`image_url|imageUrl|url|image|image_path|relative_path`；`labels` 支持数组/字符串/`[{label}]`；`dataset|dataset_name`；
- benchmark：`models` 数组 / 顶层 `rule`+`model` 键 / 单模型扁平字段 / `latest` 对象；指标支持 `macro_f1|f1_macro|macro`、`micro_f1|micro`；`per_label` 支持对象或数组；`generated_at|created_at|evaluated_at`。

### 2.3 图片访问（重要）

已检查 `frontend/nginx.conf`：**没有 `/uploads` location**，仅 `/api/` 代理后端、静态资源从 nginx html 根目录取；后端 uploads 目录未被暴露，因此：

- 前端图片 URL 解析支持：绝对 URL、`/uploads/...` 相对路径、`uploads/...`、纯相对路径；
- 图片加载失败 → 自动占位 + 元数据（缩略图/详情弹窗都有）；
- 可通过构建时环境变量 **`VITE_TONGUE_UPLOADS_BASE_URL`**（或 `VITE_UPLOADS_BASE_URL`）指定可访问的图片基址；
- **需后端/部署下一轮暴露静态目录（如 nginx `location /uploads/ { proxy_pass backend; }` 或后端挂载静态路由）**；本轮未改 backend/nginx，只在页面与文档说明。

---

## 3. 入口

- 用户侧栏底部新增「舌象数据集」链接（`PortalSidebar.tsx`，ScanFace 医疗图标 + 外链小图标）；
- `public/tongue.html` 页脚新增「浏览公开舌象数据集（统计 / 样本 / 评测）」链接；
- 页面顶部导航与数据卡片"浏览样本"均提供站内入口。

---

## 4. 截图（docs/）

> 截图时后端 task-70 的 `/api/v1/tongue/datasets/*` 仍 404，因此统计/样本/评测截图使用 **CDP Fetch mock（与 task-70 契约一致的示例数据）**；降级页为真实 404。

| 文件 | 说明 |
| --- | --- |
| `tongue-datasets-ui-overview.png` | 数据集概览：3 个数据集、2847 图、15 标签；卡片含 SVG 条形图、来源/许可/年龄性别 |
| `tongue-datasets-ui-samples.png` | 样本浏览：筛选栏、缩略图占位+标签、分页（mock 数据 6 条） |
| `tongue-datasets-ui-sample-modal.png` | 样本详情弹窗：占位图 + 元数据（tb-0001 / TongueBench / 白苔·齿痕 / 原始路径） |
| `tongue-datasets-ui-benchmark.png` | 评测结果：规则基线 42% macro/55% micro，轻量模型 61%/68%，每标签 F1 对比表 |
| `tongue-datasets-ui-degrade.png` | 真实 404 降级：舌象数据集服务暂不可用 + 重试/返回舌象工具 |
| `tongue-datasets-ui-reg-public.png` | 回归：/public 正常，侧栏出现「舌象数据集」入口 |
| `tongue-datasets-ui-reg-records.png` | 回归：/records 家庭档案正常 |
| `tongue-datasets-ui-reg-tongue.png` | 回归：/tongue.html 正常（含数据集页链接） |

---

## 5. 验证

| 项 | 结果 |
| --- | --- |
| build | ✅ `docker compose build frontend` 成功；容器 healthy |
| 路由 | ✅ `/tongue-datasets`、`/`、`/public`、`/records`、`/tongue.html` 全部 200 |
| 数据集渲染 | ✅ mock stats/samples/benchmark 下卡片、SVG 分布、样本分页、弹窗、macro/micro/每标签 F1 均正常 |
| 真实降级 | ✅ 后端 API 404 时整页降级（404 Not Found + 重试） |
| 入口 | ✅ /public 侧栏「舌象数据集」可见；tongue.html 页脚入口存在 |
| 图片降级 | ✅ 无 /uploads 时缩略图/大图显示占位 + 元数据，无破图 |
| 回归 | ✅ /public、/records、/tongue.html 正常；无 console.error / 未捕获异常 |
| 图标审计 | ✅ `scripts/audit-icons.ps1` 通过（新增 ChevronLeft/ScanFace 白名单与数据集分布 SVG 允许项） |

修复记录：为侧栏入口使用 `Icons.ScanFace` 时发现 `Icons.tsx` 未导出 ScanFace，导致 /public 白屏（React #130）；已补导出并回归通过。

---

## 6. 已知限制

1. **API 未就绪**：截图时 task-70 接口 404；页面已按契约实现并做字段归一化，task-70 部署后应直接渲染真实数据（如字段名不同仍会尽量兼容；如契约大改需再适配）。
2. **图片静态目录未暴露**：nginx 无 `/uploads` location，真实图片会占位；需部署层下一轮加静态映射，或用 `VITE_TONGUE_UPLOADS_BASE_URL` 指向可访问基址。
3. **评测数据**：后端 benchmark 尚未产出；评测区块真实环境在 task-70 评测脚本运行前为空态。
4. **样本筛选**：目前按后端支持的 `dataset` + `label` 查询；更复杂的多标签/年龄筛选需后端扩展参数。
5. **分页**：每页固定 12 条；样本总数以 `total` 为准，mock 截图总数 2847 导致页码为 1/238，真实数据下按接口返回。
6. **公开页面**：/tongue-datasets 无需登录；图片与样本仅展示公开元数据，不涉及用户隐私数据。

---

## 7. 改动文件

```
frontend/src/views/Tongue/TongueDatasetsPage.tsx   # 新增数据集浏览页
frontend/src/views/Tongue/tongueDatasetsApi.ts     # API + 字段归一化
frontend/src/router/index.tsx                      # /tongue-datasets 路由
frontend/src/views/Public/components/PortalSidebar.tsx  # 侧栏入口
frontend/src/components/common/Icons.tsx           # 导出 ScanFace（修复白屏）
frontend/public/tongue.html                        # 数据集入口链接
scripts/audit-icons.ps1                            # 白名单：ChevronLeft / 数据集分布 SVG
docs/tongue-datasets-ui.md + docs/tongue-datasets-ui-*.png
```

未改 backend/compose；图片静态服务与 task-70 API 由后端下一轮提供。
