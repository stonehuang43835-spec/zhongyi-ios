# 医疗能力注册中心（Capability Hub）

> 项目：灵动康养云 · 多智能体中医问诊系统（`D:\DSH\zhongyi\zhongyi-agentic`）
> 模块：`backend/app/src/capabilities/`（`registry.py` + `capabilities.yaml` + `loader.py` + `health.py`）
> + `backend/app/src/controller/capability_controller.py`
> 状态：已注册并实测（2026-11-19 首版；2026-11-20 增补 YAML 热加载与管理端 reload）
> 能力清单数据源：`capabilities.yaml`（可热加载；非法时自动回退 `registry.py` 内置默认）

---

## 1. 设计目标

系统里「会什么」原本散落在路由、service、Agent 工具、外部适配器、脚本中，Agent 和运维都无法一眼看清。
Capability Hub 把**内置医学能力**与**可接入的外部医学服务**统一登记为一份只读清单：

- **一处发现**：`GET /api/v1/capabilities` 返回能力 id、分类、提供方、许可证、调用入口、当前状态、健康探测；
- **状态可解释**：`enabled` / `disabled` / `unconfigured` 由「代码模块是否存在 + 环境变量是否配置」实时计算；
- **健康可探测**：PG 行数、Qdrant 点数、安全规则组数、外部 env 配置，单项 2 秒超时、异常一律不抛；
- **零侵入**：只新增文件，不改已有业务代码；控制器由 Lead 统一注册一次；
- **零第三方依赖**：注册表与健康模块顶层只用标准库，可离线构建与单测。

设计取舍：

| 取舍 | 选择 | 原因 |
| --- | --- | --- |
| 数据结构 | `frozen dataclass` + pydantic 响应模型 | 注册表保持零依赖（单测/脚本可离线用）；API 层用 pydantic 做结构校验与自文档化 |
| 状态存储 | 运行时计算，不落库 | 避免「注册表说 enabled、实际 404」的漂移；环境/代码变化立即反映 |
| 探测方式 | 轻量 httpx/urllib + 惰性导入 | 不引入新依赖、不发起 LLM 推理；依赖故障不影响清单返回 |
| 与 Agent 关系 | 本层只做「发现 + 描述」，不做编排 | 编排仍在 LangGraph；Hub 是 Agent 决策的**事实源** |

---

## 2. 目录与分层

```
backend/app/src/
├── capabilities/
│   ├── __init__.py        # 聚合导出（registry / loader / health / 枚举 / 查询函数）
│   ├── registry.py        # 能力数据结构 + 枚举 + 状态计算 + 自检 + 生效清单查询（零第三方依赖）
│   ├── capabilities.yaml  # 能力清单数据源（14 项；可覆盖内置、可追加新能力；支持热加载）
│   ├── loader.py          # YAML 热加载（mtime 缓存 / 非法回退 / CAPABILITIES_YAML / 强制 reload）
│   └── health.py          # 健康探测（2s 超时、异常不抛、惰性导入依赖）
├── controller/
│   └── capability_controller.py   # GET /api/v1/capabilities[/{id}]
backend/tests/
└── test_capability_hub.py         # 22 个纯单元用例
docs/
└── capability-hub.md              # 本文档
```

```
┌───────────────────────────── 调用方 ─────────────────────────────┐
│  Agent（LangGraph 节点 / 工具选择）   前端 / 运维脚本 / 验收测试     │
└───────────────┬──────────────────────────────────────────────────┘
                │ GET /api/v1/capabilities[/{id}]
        ┌───────▼──────────────────────────────────────┐
        │      capability_controller.py（只读 API）      │
        │  过滤 / 分页语义 / 统一响应信封 / 404 信封       │
        └───────┬──────────────────────────┬───────────┘
                │                          │
     ┌──────────▼─────────┐      ┌─────────▼────────────────────┐
     │    registry.py     │      │        health.py             │
     │ 能力清单 + 状态计算  │      │ PG 行数 / Qdrant 点数 /       │
     │ (env / 模块可用性)  │      │ 安全规则 / env 配置，2s 超时  │
     └──────────┬─────────┘      └─────────┬────────────────────┘
                │                          │（惰性导入，失败降级）
     ┌──────────▼──────────────────────────▼────────────────────┐
     │ PG 知识表 · Qdrant tcm_classics · SafetyEngine · 外部 HTTP │
     └───────────────────────────────────────────────────────────┘
```

---

## 3. 状态语义

每条能力在注册表里的 `status` 是**默认意图**（`declared_status`），API 返回的 `status` 是**实际状态**：

| 实际状态 | 判定条件 | 调用方应如何处理 |
| --- | --- | --- |
| `enabled` | `requires_env` 全部已配置 **且** `availability_module`（若声明）对应代码文件存在 | 可调用；仍应看 `health.ok` 判断依赖当前是否真的活着 |
| `disabled` | 能力已登记，但 `availability_module` 对应模块尚未交付（并行开发中），或显式停用 | 跳过，不发起调用；显示「未启用」 |
| `unconfigured` | `requires_env` 中任一环境变量缺失或为空 | 跳过；提示运维配置 env 后自动变 `enabled` |

判定伪代码（`registry.Capability.effective_status`）：

```python
if any(env[name] 为空 for name in requires_env):  -> unconfigured
if availability_module and 文件不存在:             -> disabled
else:                                              -> declared_status（enabled）
```

补充约定：

- **代码模块存在性用文件级判断**（`registry.resolve_module_path`，按 `backend/app/...` 布局），不 import 模块，避免触发 `app.src.agent`（langchain 等）的重量级导入；
- **健康探测与状态是两层信息**：状态回答「能不能调」，`health.ok` 回答「现在是否正常」；
- **不区分运行环境**：开发机、容器内、CI 用同一套逻辑，只是 env / 依赖可用性不同。

---

## 4. 能力清单（14 项）

| # | id | 展示名 | 分类 | 提供方 | 默认状态 | 许可证 | 调用入口 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | `tcm_knowledge_pg` | 中医知识库（PostgreSQL） | knowledge | builtin | enabled | Apache-2.0（LingYi 整理）+ 公版古籍 | `GET /api/v1/knowledge/herbs\|prescriptions\|classics\|stats` |
| 2 | `tcm_classics_vector` | 古籍语义向量库（Qdrant `tcm_classics`） | knowledge | builtin | enabled | Apache-2.0（LingYi 文本）+ bge-m3（MIT） | Qdrant REST `POST /collections/tcm_classics/points/search`（经知识检索链路） |
| 3 | `safety_engine` | 中药配伍禁忌安全引擎（十八反/十九畏） | safety | builtin | enabled | Apache-2.0（移植自 LingYi） | `python: app.src.agent.tcm_safety_engine.validate_herb_combination` |
| 4 | `medical_calculators` | 临床计算器（BMI/BSA/eGFR/CHA2DS2-VASc 等） | clinical-calc | builtin | enabled（模块就绪自动启用） | 公版指南算法自建实现 | `GET /api/v1/clinical/calculators`、`POST .../{name}` |
| 5 | `icd10_lookup` | ICD-10 术语映射（常见症状/病名） | terminology | builtin | enabled（模块就绪自动启用） | 自建数据（公版编码） | `GET /api/v1/clinical/icd10?q=` |
| 6 | `fhir_export` | HL7 FHIR R4 资源导出 | interop | builtin | enabled（模块就绪自动启用） | HL7 FHIR R4 公开规范 | `GET /api/v1/interop/fhir/metadata\|Patient/{id}\|Bundle` |
| 7 | `tongue_vision_adapter` | 舌象视觉分析适配器 | vision | adapter | enabled（需 `OPENAI_BASE_URL`） | 项目自有 + APIYI 服务条款 | `POST /api/v1/tongue/analyze` |
| 8 | `external_openai_gateway` | APIYI 聚合网关（OpenAI 兼容） | external-llm | adapter | enabled（需 `OPENAI_BASE_URL`） | 商业网关，按 APIYI 条款 | OpenAI 兼容 `POST {OPENAI_BASE_URL}/chat/completions` |
| 9 | `huatuogpt` | 华佗 GPT 医学对话（OpenAI 兼容） | external-llm | external | unconfigured（需 `HUATUOGPT_BASE_URL`） | 上游代码/权重许可待确认 | `POST {HUATUOGPT_BASE_URL}/v1/chat/completions` |
| 10 | `medsam_tongue_cv` | 舌象分割 CV 服务（MedSAM） | vision | external | unconfigured（需 `TONGUE_CV_URL`） | Apache-2.0（权重另有条款） | `POST {TONGUE_CV_URL}/segment` |
| 11 | `llava_med` | LLaVA-Med 医学多模态模型 | vision | external | unconfigured（需 `LLAVA_MED_URL`） | MSR-LA / 研究用途（商用需评估） | `POST {LLAVA_MED_URL}/v1/chat/completions` |
| 12 | `hapi_fhir` | HAPI FHIR R4 服务端 | interop | external | unconfigured（需 `HAPI_FHIR_URL`） | Apache-2.0 | `GET {HAPI_FHIR_URL}/metadata` |
| 13 | `openmrs` | OpenMRS 电子病历系统 | interop | external | unconfigured（需 `OPENMRS_URL`） | MPL-2.0 | REST `{OPENMRS_URL}/ws/rest/v1` |
| 14 | `openemr` | OpenEMR 电子病历系统 | interop | external | unconfigured（需 `OPENEMR_URL`） | GPL-3.0 | `{OPENEMR_URL}/apis/default/fhir` |

分类型说明：

- **知识层（1–2）**：PG 三表 + Qdrant 古籍向量。当前数据量 `herbs=614`、`prescriptions=1855`、`classic_texts=5034`；Qdrant 集合 5034 点、1024 维 Cosine。
- **临床安全层（3）**：纯 Python 确定性规则，不依赖 LLM，处方链路硬校验；健康探测离线加载规则表并统计「十八反=6 组、十九畏=12 组」。
- **临床工具层（4–6）**：由并行任务 `clinical-tools` 交付。注册表用 `availability_module` 门控：**文件不存在 → disabled；文件出现 → 自动 enabled**，无需改注册表。
- **视觉层（7、10、11）**：内置适配器（qwen3-vl-plus 经 APIYI）+ 两个可选外部 CV/多模态服务。
- **外部 LLM（8、9）**：默认走 APIYI 聚合网关；HuatuoGPT 为可选的医学对话对照/备选模型。
- **互操作/EMR（6、12–14）**：本系统导出 FHIR R4；外部 HAPI FHIR / OpenMRS / OpenEMR 为「可对接但不内置」的部署目标。

外部系统**不随本仓库分发**，只登记对接协议与 env；GPL/研究用途许可证已在表格标注，商用前需法务确认。

---

## 5. 健康探测（health.py）

| 探测器 | 适用能力 | 做什么 | 成功样例 |
| --- | --- | --- | --- |
| `pg_knowledge` | `tcm_knowledge_pg` | 复用 `knowledge_service.stats()` 查三表行数 | `herbs=614, prescriptions=1855, classic_texts=5034` |
| `qdrant_tcm_classics` | `tcm_classics_vector` | `GET /collections/tcm_classics` 取点数/维度 | `集合 tcm_classics 点数=5034，向量维度=1024` |
| `safety_engine` | `safety_engine` | 按文件路径独立加载规则模块，统计规则组数（不触发 Agent 包导入） | `规则表就绪：十八反=6 组，十九畏=12 组` |
| `clinical_module` | 4–6 | 模块文件是否存在（`availability_module`） | `模块 app.src.clinical.calculators 已就绪` / `尚未交付` |
| `env` | 7–14 | 检查 `requires_env` 是否配置，只回显变量名、不回显值 | `环境变量已配置：HUATUOGPT_BASE_URL` |
| `static` | 其余 | 静态内置能力，无需运行时探测 | `静态内置能力，无运行时探测项` |

保障机制：

- **2 秒硬超时**：`health.PROBE_TIMEOUT_SECONDS = 2.0`，`asyncio.wait_for` 包裹单个探测；超时返回 `ok=False, detail="探测超时（>2s）"`；
- **异常不抛**：`probe_capability` 捕获全部 `Exception`（含导入失败、连接失败、DNS 失败、超时），转为 `{"ok": False, "detail": "探测异常: ..."}`，因此依赖全挂时列表接口仍 200；
- **并发执行**：`probe_all` 用 `asyncio.gather` 并发探测，列表接口总耗时≈最慢单项（实测 < 30ms，慢项为 PG 计数）；
- **可关闭**：`?health=false` 跳过全部探测（高频轮询/首屏用），摘要中 `health.checked=0`。

---

## 6. API 说明

### 6.1 `GET /api/v1/capabilities`

Query 参数：

| 参数 | 类型 | 默认 | 说明 |
| --- | --- | --- | --- |
| `category` | string | 空 | 按分类过滤（knowledge/clinical-calc/terminology/interop/vision/external-llm/data/safety） |
| `provider` | string | 空 | 按提供方过滤（builtin/adapter/external） |
| `status` | string | 空 | 按**实际状态**过滤（enabled/disabled/unconfigured） |
| `health` | bool | `true` | 是否执行健康探测 |
| `reload` | bool | `false` | **仅管理员可用**：强制重载 `capabilities.yaml`（绕过 mtime 缓存） |

响应 `Data` 结构（新增 `registry` 加载元信息）：

```json
{
  "capabilities": [
    {
      "id": "tcm_classics_vector",
      "display_name": "古籍语义向量库（Qdrant tcm_classics）",
      "category": "knowledge",
      "provider": "builtin",
      "status": "enabled",
      "declared_status": "enabled",
      "license": "Apache-2.0（LingYi 文本整理）+ bge-m3 向量模型（MIT）",
      "source_url": "https://github.com/gstaryu/LingYi",
      "invoke": "Qdrant REST POST /collections/tcm_classics/points/search（经知识检索链路调用）",
      "notes": "5034 条古籍段落，1024 维 Cosine，集合名 tcm_classics；语义检索失败时可降级关键词检索。",
      "requires_env": [],
      "env_hint": "QDRANT_HOST=qdrant, QDRANT_PORT=6333（或直接给 QDRANT_URL）",
      "probe": "qdrant_tcm_classics",
      "availability_module": "",
      "health": {"ok": true, "detail": "集合 tcm_classics 点数=5034，向量维度=1024", "elapsed_ms": 1.78, "probe": "qdrant_tcm_classics"}
    }
  ],
  "summary": {
    "total": 14,
    "registered_total": 14,
    "by_status": {"enabled": 5, "disabled": 3, "unconfigured": 6},
    "by_provider": {"builtin": 6, "adapter": 2, "external": 6},
    "health": {"checked": 14, "ok": 5, "failed": 9, "timeout_seconds": 2.0}
  },
  "registry": {
    "source": "yaml",
    "yaml_path": "/app/app/src/capabilities/capabilities.yaml",
    "yaml_mtime": 1795000000.123,
    "error": null,
    "loaded_at": 1795000000.456,
    "capability_count": 14
  },
  "generated_at": "2026-11-19T09:24:25+00:00"
}
```

`registry.source` 取值：`yaml`（正常从数据文件加载）/ `builtin`（文件缺失、语法非法或无有效条目时回退代码内置）；
`registry.error` 非空时表示发生了回退或跳过了部分非法条目，便于运维定位。

### 6.2 `GET /api/v1/capabilities/{id}`

单个能力详情（`Data = {capability, generated_at}`），支持 `?health=false`。
id 不存在时返回统一错误信封（HTTP 200 + `Code=NotFound`，与项目其它接口一致）：

```json
{"RequestId":"407a2787-...","Code":"NotFound","Message":"未找到能力: not_a_real_capability","HostId":"127.0.0.1","Data":null,"Success":false,"ErrorCode":null,"Details":null,"Retryable":false}
```

### 6.3 curl 示例

```bash
# 全量清单（含健康探测）
curl -s http://localhost:7640/api/v1/capabilities

# 只看看已配置/未配置分布，跳过探测（更快）
curl -s 'http://localhost:7640/api/v1/capabilities?health=false' | python -m json.tool

# 外部能力子集
curl -s 'http://localhost:7640/api/v1/capabilities?provider=external&health=false'

# 单个能力
curl -s http://localhost:7640/api/v1/capabilities/safety_engine

# 管理员强制重载 YAML（先登录取 admin token）
curl -s 'http://localhost:7640/api/v1/capabilities?health=false&reload=true' \
  -H "Authorization: Bearer <admin_access_token>"
# 未带管理员 token 时返回统一信封 Code=Forbidden（HTTP 200）
```

对外承诺：列表接口在任一依赖故障时**仍返回 200 + 全量清单**，故障信息落在各条 `health.detail`。

---

## 7. 能力注册表 YAML 热加载（loader.py）

### 7.1 数据文件

- 默认路径：`backend/app/src/capabilities/capabilities.yaml`（容器内 `/app/app/src/capabilities/capabilities.yaml`）；
- 可用环境变量 **`CAPABILITIES_YAML`** 指定其它路径（相对路径优先按 backend 根目录解析）；
- 文件与 `registry.Capability` 字段一一对应：

```yaml
version: 1
capabilities:
  - id: "tcm_knowledge_pg"              # 必填，snake_case，全局唯一
    display_name: "中医知识库（PostgreSQL）"
    category: "knowledge"               # knowledge/clinical-calc/terminology/interop/vision/external-llm/data/safety
    provider: "builtin"                 # builtin/adapter/external
    status: "enabled"                   # enabled/disabled/unconfigured（实际状态还会结合 env/模块计算）
    license: "Apache-2.0（LingYi 整理）+ 公版古籍原文"
    source_url: "https://github.com/gstaryu/LingYi"
    invoke: "GET /api/v1/knowledge/herbs|prescriptions|classics|stats"
    notes: "本草 / 方剂 / 古籍三表只读检索……"
    requires_env: []                    # 未配置时实际状态自动变 unconfigured
    env_hint: ""
    probe: "pg_knowledge"               # health.py 探测器名，可空
    availability_module: ""             # 代码模块门控（存在则 enabled，否则 disabled）
```

### 7.2 覆盖与追加语义

- YAML 中**同 `id`**：覆盖 `registry.py` 内置默认；支持**只写要修改的字段**，未写字段继承内置默认；
- YAML 中**新 `id`**：直接追加，无需改 Python 代码即可注册新能力；
- 也支持 `capabilities` 写成 `id: {字段...}` 的映射形式；
- 加载顺序：以内置 `CAPABILITIES` 为基础，按 YAML 条目顺序覆盖/追加，返回不可变快照。

### 7.3 缓存与热加载

- **mtime 缓存**：每次请求读取 YAML 的文件 mtime，与缓存快照比较；未变化直接复用（开销极小，无锁竞争）；
- **自动热加载**：修改 YAML 后，下一次 `GET /api/v1/capabilities` 即读到新内容，无需重启后端；
- **管理员强制重载**：`GET /api/v1/capabilities?reload=true`（需管理员 token）强制绕过 mtime 缓存重新解析；
  未认证/非管理员返回统一信封 `Code=Forbidden`：

```json
{"Code":"Forbidden","Message":"?reload=true 仅管理员可调用（请使用管理员 token）", ...}
```

- 相关 Python API：

```python
from app.src.capabilities import loader

loader.load_registry()                 # mtime 缓存加载（返回 RegistrySnapshot）
loader.load_registry(force=True)       # 强制重读（管理员 reload 同款）
loader.invalidate_cache()              # 清空缓存（测试/运维脚本）
loader.resolve_yaml_path()             # 解析实际读取路径（含 CAPABILITIES_YAML）
loader.get_registry_meta()             # 供 API 展示的元信息 dict
```

### 7.4 非法回退策略

| 情况 | 行为 |
| --- | --- |
| YAML 文件不存在 | 回退内置 `CAPABILITIES`，`error` 记录「文件不存在」 |
| 未安装 PyYAML | 回退内置清单（不影响服务启动） |
| YAML 语法错误 / 顶层结构非法 / 无有效条目 | 回退内置清单，`error` 记录解析原因 |
| 部分条目字段非法（缺必填、枚举非法、id 重复） | 跳过非法条目、保留合法覆盖项，`error` 中列出被跳过条目 |
| 任一条目非法导致整体不可用 | 回退内置清单，服务不中断 |

加载结果通过接口 `Data.registry` 暴露：`source`（`yaml`/`builtin`）、`yaml_path`、`yaml_mtime`、`error`、`loaded_at`、`capability_count`。

### 7.5 单元测试

`backend/tests/test_capability_hub.py` 的 `CapabilityLoaderTest` 覆盖：默认 YAML 加载、覆盖+追加、部分字段继承、
mtime 缓存与热重载、`force=True` 重载、`CAPABILITIES_YAML` 路径、缺失文件/语法错误/结构错误回退、
非法条目跳过、映射写法、meta 字段（PyYAML 缺失的宿主环境自动 skip）。

```bash
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_capability_hub -v
# Ran 34 tests ... OK
```

---

## 8. 注册方式（已注册，供参考）

能力路由已在 Lead 合并时注册进仓库，无需重复操作：

```python
# 1) backend/app/src/controller/__init__.py
from .capability_controller import router as capability_router   # 已在仓库中
# __all__ 列表："capability_router"                                # 已在仓库中

# 2) backend/app/src/common/config/app_config.py
from app.src.controller import (..., capability_router)           # 已在仓库中
...
app.include_router(capability_router)                              # 已在仓库中
```

> 若新增独立能力控制器需要挂载，按上述方式在 `controller/__init__.py` + `register_routers()` 增加两行即可。

---

## 9. 扩展一条新能力（步骤）

以新增 `some_external_service` 为例（**优先只改 YAML，不改 Python**）：

1. **登记（YAML）**：在 `backend/app/src/capabilities/capabilities.yaml` 的 `capabilities` 列表追加条目：
   - `id` 唯一、snake_case；`category` / `provider` / `status` 必须取枚举值；
   - `license` / `source_url` / `invoke` / `notes` 写实（许可证不明先标注待确认）；
   - 外部服务：写 `requires_env`（如 `["SOME_BASE_URL"]`）与 `env_hint`；
   - 并行开发中的内置能力：写 `availability_module="app.src.xxx.yyy"`，模块出现前后自动 disabled/enabled。
   - 若能力与既有内置项高度相似，可只写差异字段（同 id 覆盖时未写字段继承内置默认）。
2. **热加载生效**：保存 YAML 后直接请求 `GET /api/v1/capabilities` 验证（mtime 自动热加载）；
   如遇缓存/多实例问题，用管理员 `?reload=true` 强制刷新。
3. **实现调用入口**：内置能力落 service/controller/Agent 工具；外部服务写适配器（OpenAI 兼容优先）。
4. **探测（可选）**：在 `health.py` 增加 `_probe_xxx()`（**async**、内部吞异常、2s 内返回），
   在 `_run_probe` 中加一行分派 + YAML 条目填 `probe="xxx"`（纯 YAML 无法表达探测函数，需少量代码）。
5. **补测试**：`backend/tests/test_capability_hub.py` 的 `REQUIRED_CAPABILITY_IDS` /
   `EXTERNAL_ENV_EXPECTATIONS` 视需要补充；`registry.validate_registry()` 自动校验生效清单。
6. **更新文档**：本文第 4 节表格、第 5 节探测器表、第 10 节 env 约定。

> 代码内置 `registry.CAPABILITIES` 仍保留为「保底默认」：即使 YAML 被误改/丢失，服务也能以 14 项基础能力运行。
7. **注册（可选）**：若能力有独立 HTTP 控制器，按第 8 节方式挂载（本项目 Hub 本身只注册一次）。

评审检查点：`python -m unittest tests.test_capability_hub -v` 全绿；`curl /api/v1/capabilities/{新id}` 返回正确状态与健康详情。

---

## 10. 外部适配器 env 约定

| 环境变量 | 对应能力 | 期望协议/格式 | 示例 | 未配置时 |
| --- | --- | --- | --- | --- |
| `HUATUOGPT_BASE_URL` | `huatuogpt` | OpenAI 兼容基址（含 `/v1` 前缀则按其实际路径） | `http://host.docker.internal:8100` | `unconfigured` |
| `TONGUE_CV_URL` | `medsam_tongue_cv` | HTTP 服务基址，`POST /segment` | `http://host.docker.internal:8200` | `unconfigured` |
| `LLAVA_MED_URL` | `llava_med` | OpenAI 兼容基址 | `http://host.docker.internal:8300` | `unconfigured` |
| `HAPI_FHIR_URL` | `hapi_fhir` | FHIR R4 基址（含 `/fhir`） | `http://host.docker.internal:8080/fhir` | `unconfigured` |
| `OPENMRS_URL` | `openmrs` | OpenMRS REST 基址（含 `/openmrs`） | `http://host.docker.internal:8090/openmrs` | `unconfigured` |
| `OPENEMR_URL` | `openemr` | OpenEMR 基址 | `http://host.openemr.local:8300` | `unconfigured` |
| `OPENAI_BASE_URL` / `OPENAI_API_KEY` | `external_openai_gateway`、`tongue_vision_adapter` | OpenAI 兼容网关（APIYI） | `https://api.apiyi.com/v1` | `unconfigured` |
| `QDRANT_HOST` / `QDRANT_PORT` / `QDRANT_URL` | `tcm_classics_vector`（不参与状态判定，仅探测用） | Qdrant HTTP | `qdrant:6333` / `http://localhost:7645` | 状态仍 `enabled`，健康探测报连接失败 |

约定：

- 容器内访问宿主机服务用 `host.docker.internal`（Docker Desktop 已支持）；同 compose 网络用服务名；
- 这些变量**不写进 docker-compose**（不需要时保持未配置即可），需要时通过 compose 环境变量或 `.env` 注入；
- env 只决定「是否可调用」，不校验服务是否真的活的——真实存活由健康探测/运行时调用报错体现；
- 敏感信息（API Key）只在 env 存在性判断中使用，**API 输出不回显其值**。

---

## 11. 与 Agent 按需调用的关系

Hub 本身不执行医疗逻辑，它回答 Agent 三个问题：**有哪些能力、现在能不能调、怎么调**。

推荐调用链（后续接入 LangGraph 工具选择时）：

```
用户问题
  └─> Agent 意图识别
        └─> 能力发现：GET /api/v1/capabilities（或进程内 registry，可缓存）
              ├─ 过滤 status=enabled 且 health.ok=true
              ├─ 按 category 选择候选（knowledge / clinical-calc / interop / vision）
              └─ 读取 invoke 描述 → 映射到本地工具或外部 HTTP 调用
                    ├─ 成功 → 返回结构化结果（可带 citations / 免责声明）
                    └─ 失败/超时 → 记录降级，回退 LLM 或关键词检索
```

落地建议：

- **进程内复用**：Agent 节点直接 `from app.src.capabilities import registry, health`，避免 HTTP 往返；
- **工具注册表联动**：`final_agent/tools/registry.py` 的工具可声明 `capability_id`，由 Hub 统一提供状态/许可证/健康，
  形成「工具 → 能力」的双向映射；不能调用（`unconfigured`/`disabled`）的工具在提示词里直接隐藏，减少模型幻觉调用；
- **降级策略**：`tcm_classics_vector` 健康失败时自动回退关键词检索（与向量 RAG 任务的降级一致）；
  `safety_engine` 是确定性硬约束，不参与「按需发现」，处方链路始终调用；
- **合规展示**：前端/报告展示能力来源时，直接使用 `license` + `source_url`，避免许可证信息二次维护。

---

## 12. 验证记录（2026-11-19 首版 / 2026-11-20 增补）

### 12.1 单元测试

宿主（`backend` 目录，仅标准库）：

```
cd zhongyi-agentic/backend
python -m unittest tests.test_capability_hub -v
Ran 22 tests in 0.073s
OK
```

容器内（依赖实际环境）：

```
docker cp backend/tests/test_capability_hub.py zhongyi-backend:/app/tests/test_capability_hub.py
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_capability_hub -v
Ran 22 tests in 0.057s
OK
```

覆盖：注册表字段完整性、id 唯一/格式、category/provider/status 枚举、必需 id 覆盖、env 状态语义、
模块可用性 disabled/enabled、`to_dict` 结构、查询过滤、2 秒超时常量、Qdrant URL 解析、
env 探测、安全规则离线加载、mock 异常收敛、mock 慢探测超时、控制器路由契约。

### 12.2 接口实测（docker cp + restart 后）

```bash
# 容器内 curl（宿主 7640 映射到容器 8000）
curl -s -o /tmp/capabilities.json -w '%{http_code}' http://localhost:8000/api/v1/capabilities
# -> 200，10626 bytes（2026-11-19 最终实测；clinical-tools 交付前为 10721 bytes/shape 相同）

curl -s http://localhost:8000/api/v1/capabilities/tcm_classics_vector
# -> {"Code":"Success","Message":"能力 tcm_classics_vector（enabled）", ...,
#     "health":{"ok":true,"detail":"集合 tcm_classics 点数=5034，向量维度=1024","elapsed_ms":1.78,...}}

curl -s http://localhost:8000/api/v1/capabilities/not_a_real_capability
# -> 200，{"Code":"NotFound","Message":"未找到能力: not_a_real_capability","Success":false,...}

curl -s 'http://localhost:8000/api/v1/capabilities?provider=external&health=false'
# -> total=6, health.checked=0
curl -s 'http://localhost:8000/api/v1/capabilities?status=unconfigured&health=false'
# -> total=6
curl -s 'http://localhost:8000/api/v1/capabilities?category=knowledge&health=false'
# -> total=2
```

列表接口关键数字（真实响应，分两次采集）：

```json
// ① clinical-tools 模块 docker cp 进容器之前
"summary": {
  "total": 14, "registered_total": 14,
  "by_status": {"enabled": 5, "disabled": 3, "unconfigured": 6},
  "by_provider": {"builtin": 6, "adapter": 2, "external": 6},
  "health": {"checked": 14, "ok": 5, "failed": 9, "timeout_seconds": 2.0}
}

// ② clinical-tools 模块写入 /app/app/src/clinical 之后（无需改注册表，自动 enabled）
"summary": {
  "total": 14, "registered_total": 14,
  "by_status": {"enabled": 8, "disabled": 0, "unconfigured": 6},
  "by_provider": {"builtin": 6, "adapter": 2, "external": 6},
  "health": {"checked": 14, "ok": 8, "failed": 6, "timeout_seconds": 2.0}
}
```

各能力实测状态与健康（② 为最终状态）：

| 能力 | 状态 | health.ok | 健康详情 |
| --- | --- | --- | --- |
| `tcm_knowledge_pg` | enabled | true | herbs=614, prescriptions=1855, classic_texts=5034 |
| `tcm_classics_vector` | enabled | true | 集合 tcm_classics 点数=5034，向量维度=1024 |
| `safety_engine` | enabled | true | 规则表就绪：十八反=6 组，十九畏=12 组 |
| `medical_calculators` / `icd10_lookup` / `fhir_export` | enabled（① 为 disabled） | true（① false） | 模块 `app.src.clinical.*` 已就绪；未交付时自动 disabled，交付后自动 enabled |
| `tongue_vision_adapter` / `external_openai_gateway` | enabled | true | 环境变量已配置：OPENAI_BASE_URL |
| huatuogpt / medsam_tongue_cv / llava_med / hapi_fhir / openmrs / openemr | unconfigured | false | 未配置环境变量（见第 10 节） |

`/openapi.json` 已包含两条路由：`/api/v1/capabilities`、`/api/v1/capabilities/{capability_id}`。

### 12.3 复现命令

```powershell
# 宿主
cd D:\DSH\zhongyi\zhongyi-agentic\backend
python -m unittest tests.test_capability_hub -v

# 容器（先 docker cp 新增文件与注册补丁，再 restart）
docker cp app/src/capabilities zhongyi-backend:/app/app/src/
docker cp app/src/controller/capability_controller.py zhongyi-backend:/app/app/src/controller/
docker cp tests/test_capability_hub.py zhongyi-backend:/app/tests/
docker restart zhongyi-backend
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_capability_hub -v
```

### 12.4 YAML 热加载 / 管理员 reload 实测（2026-11-20）

| 场景 | 结果 |
| --- | --- |
| 普通 `GET /api/v1/capabilities?health=false` | 200，`total=14`、`registry.source=yaml`、`error=null` |
| 未认证 `GET ?reload=true` | 统一信封 `Code=Forbidden`，消息「仅管理员可调用」 |
| 管理员登录后 `GET ?reload=true` | 200，`source=yaml`，正常返回 14 项 |
| 在容器内 YAML 追加 `hot_reload_probe` 一条 → 普通 GET | 200，`total=15`，新能力出现在清单（mtime 热加载生效，无需重启） |
| 容器内 YAML 改为非法内容 → 普通 GET | 200，`source=builtin`、`error` 记录 YAML 解析错误，仍返回 14 项内置能力 |
| 恢复原 YAML → 普通 GET | 200，`source=yaml`、`error=null`、14 项 |
| 详情 `GET /capabilities/tcm_knowledge_pg?health=false` | 200，`registry.source=yaml` |
| 容器内 unittest | `Ran 34 tests ... OK`（含 12 项 YAML 加载测试） |

---

## 13. 已知限制 / 后续可做

- 能力清单已改为 **YAML 数据源**（`capabilities.yaml` + `loader.py` 热加载），新增能力通常无需改代码；
  仅 `probe`（自定义健康探测函数）与新的调用实现仍需少量 Python 代码；
- 健康探测只覆盖「行数/点数/env/模块存在」，未做端到端调用探测（避免产生费用/副作用）；如需，可加 `?deep=true` 只读调用；
- `external_openai_gateway` 健康只判断 env，未验证 API Key 有效性（验证会产生真实调用费用）；
- 尚未与 `final_agent/tools/registry.py` 做能力 ↔ 工具双向映射，建议作为下一步（见第 11 节）；
- 临床工具（4–6）通过 `availability_module` 自动门控：clinical-tools 交付前实测 `disabled`，交付后无需改注册表即自动 `enabled`（见 12.2 两次采集）；
- YAML 热加载多实例部署时各自按本机 mtime 缓存；跨实例一致性可用共享卷/配置中心 + 管理员 reload 解决（当前单实例运行）。
