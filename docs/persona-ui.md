# 人物画像前端（档案 Tab + 对话页画像徽标）

> 任务：task-28｜范围：`frontend/src/views/Records/**`、`frontend/src/views/Public/**`、`frontend/src/api/**` + 本文档
> 后端接口（task-27，已部署）：`GET/PATCH/POST /api/v1/records/members/{id}/persona[/rebuild]`
> 约束：只改前端与本文档；不新增依赖；不改后端/compose。

---

## 1. 功能概览

1. **档案详情新增「人物画像」Tab**（`/records/member/:id?tab=persona`）：
   - 展示：summary、健康素养（低/中/高徽标）、依从性/信任度（0-100 进度条）、情绪状态、风险标签、生活方式、目标、关注点、沟通 traits（语气/篇幅/术语解释等）、version / updated_at / source；
   - 编辑：健康素养、依从性、目标、风险标签、摘要 → `PATCH /persona`；
   - 重建：`POST /persona/rebuild`（版本 +1），并 toast 提示；
   - 后端未部署 / 接口 404 时显示「人物画像暂不可用（画像服务未部署）」友好空态 + 重试，不影响其它 Tab。
2. **对话页 header 画像徽标**：在「档案：王小明 · 过敏 2」旁显示 `画像：素养中 · 风险 5`（点击跳该成员档案）。数据来自 persona 接口；无数据/未部署时不显示。

---

## 2. 组件结构

```
frontend/src/views/Records/
├── MemberDossier.tsx                 # 新增 TabKey person & TABS 项（Brain 图标）
└── components/
    └── PersonaPanel.tsx              # 新增：画像展示/编辑/重建（约 560 行）

frontend/src/views/Public/
├── PublicPortal.tsx                  # 加载当前成员画像（失败静默）；把画像字段传给 header
└── components/
    └── PortalHeader.tsx              # 新增画像徽标（紧凑标签，点击跳 /records）

frontend/src/api/
├── modules/records.ts                # 新增 getMemberPersona / updateMemberPersona / rebuildMemberPersona + normalizePersona
└── types/records.types.ts            # MemberPersona / NormalizedMemberPersona / PersonaPatchPayload
```

### 2.1 MemberDossier Tab

Tab 顺序：概览 / 基本信息 / 医疗档案 / **人物画像** / 体检表 / 文档 / 时间线 / 待确认更新。
Tab 支持 URL `?tab=persona` 直达；Tab 徽标（体检/文档/待确认）逻辑不变。

### 2.2 PersonaPanel 状态

| 状态 | 说明 |
| --- | --- |
| `loading` | GET persona 中（Spinner） |
| `persona === null + serviceUnavailable` | 后端 404/501/405：EmptyState「人物画像暂不可用」+ 重试 |
| `persona === null`（无数据） | EmptyState「暂无人物画像」+ 重建按钮 |
| 正常 | 画像卡片、编辑/重建/刷新按钮、version/updated_at/source |
| `editing` | 摘要/健康素养/依从性/目标/风险标签可编辑；保存/取消 |
| `saving` / `rebuilding` | 按钮 loading，防重复提交 |

---

## 3. 接口依赖与数据归一化

### 3.1 接口

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| GET | `/api/v1/records/members/{id}/persona` | 获取画像（后端无数据会自动规则构建；404 表示服务未部署） |
| PATCH | `/api/v1/records/members/{id}/persona` | 手工编辑（source=manual，version+1） |
| POST | `/api/v1/records/members/{id}/persona/rebuild` | 按规则重建（version+1） |

响应统一信封 `{Success, Code, Data, ...}`，本模块在 `request` 拦截器之后解包 `Data`，再经 `findPersonaObject` 兼容 `{persona:…}` / `{data:{persona:…}}` 包装。

### 3.2 后端字段差异归一化（`normalizePersona`）

| 后端原始 | 前端归一化 | 原因 |
| --- | --- | --- |
| `adherence` / `trust_level`: `0-1` 浮点（如 0.65） | `0-100` 整数（65） | UI 以百分比进度条展示 |
| `goals`: `[{name, source, priority}, …]` | `string[]`（取 name） | 展示简单，编辑以文本行 |
| `concerns`: `[{topic, count, source}, …]` | `string[]`（取 topic） | 同上 |
| `traits`: `{tone, length, explain_terms, data_preference, emotional_support}` | 原样对象，UI 按 key 映射中文标签 | 兼容不同版本 traits key |
| `risk_tags` / `lifestyle_tags`: string[] | 原样 | — |

编辑保存时反向转换：

```json
{
  "health_literacy": "medium",
  "adherence": 0.65,
  "goals": [{ "name": "控制血压", "source": "manual", "priority": 2 }],
  "risk_tags": ["高血压", "过敏体质"],
  "summary": "..."
}
```

`PersonaPatch` 后端 `adherence` 范围 0-1、goals 为对象数组，因此前端编辑值（0-100）除以 100 后提交；未修改的 concerns/traits 不提交（PATCH 只改提交字段）。

### 3.3 对话页 header 数据流

```
PublicPortal 进入 /public
  → listFamilies/getFamily 取当前成员
  → getMemberPersona(member.id)（失败静默 → portalPersona = null）
  → PortalHeader props: personaHealthLiteracy / personaRiskCount
  → 有 health_literacy 时显示「画像：素养中 · 风险 N」；点击 onOpenRecords 跳 /records
  → 切换「家人」成员时重新加载该成员画像
```

> header 紧凑文案为「画像：素养中 · 风险 N」（完整说明在 title 与档案 Tab 中）；原定示例「画像：健康素养中」因 header 空间（左右栏占 600px）做压缩，避免品牌/模型选择器换行。

---

## 4. 截图（docs/）

| 文件 | 说明 |
| --- | --- |
| `persona-ui-tab.png` | 档案详情「人物画像」Tab（真实后端数据：v7、摘要、健康素养/依从性、风险 5、目标/关注点、traits） |
| `persona-ui-edit.png` | 编辑保存后（toast「人物画像已保存」、摘要追加「（前端编辑验证）」、version v11、来源 手工调整） |
| `persona-ui-rebuild.png` | 点击「重建画像」后（toast「人物画像已重建」、version v12） |
| `persona-ui-header.png` | 对话页 header：`档案：王小明 · 过敏 2` + `画像：素养中 · 风险 5` + `家人` 切换 + 模型选择 |
| `persona-ui-degrade.png` | 后端 persona 接口未部署时的友好降级（历史截图，接口就绪前采集）：「人物画像暂不可用」+ 重试 |

---

## 5. 验证结果（真实容器 + CDP）

| 项 | 结果 |
| --- | --- |
| 构建 | ✅ `docker compose build frontend` 成功，容器 healthy |
| 页面 | ✅ `/`、`/public`、`/records` 均 200 |
| 人物画像 Tab | ✅ `?tab=persona` 可打开；summary/健康素养/依从性/风险标签/生活方式/目标/关注点/traits/version 全部渲染 |
| 编辑保存 | ✅ 修改摘要 → PATCH → toast、version v11、来源「手工调整」、摘要回显 |
| 重建 | ✅ POST rebuild → toast、version v12 |
| 降级 | ✅ 接口 404 时显示「人物画像暂不可用」，其它 Tab/对话不受影响 |
| header 徽标 | ✅ `画像：素养中 · 风险 5`，点击跳 `/records`；无数据时不显示 |
| 其它 Tab 回归 | ✅ 概览/基本信息/医疗档案/体检表/文档/时间线/待确认更新 全部可打开、无错误 |
| 对话页回归 | ✅ 切换「家人」到李芳后 header 变为 `档案：李芳 · 过敏 1 | 画像：素养中 · 风险 1`；发送快捷问题正常、可取消 |
| 控制台 | ✅ 无 console.error（最终稳定态） |

---

## 6. 已知限制

1. **header 不自动刷新画像**：画像在进入 /public 时加载；在档案 Tab 编辑/重建后返回对话页需刷新页面（或重新进入 /public）才会更新 header 徽标。后续可在 visibilitychange/focus 时重取。
2. **header 文案压缩**：为适配左右栏占用，徽标显示「画像：素养中 · 风险 N」而非完整「健康素养」；完整信息见 title 与档案 Tab。
3. **编辑范围有限**：按 task-28 要求仅开放 health_literacy/adherence/goals/risk_tags/summary；trust_level/emotional_state/lifestyle/traits 在 Tab 只读（后端 PATCH 实际支持，可按需扩展）。
4. **PATCH 语义**：后端 goals/concerns 为对象数组，前端保存 goals 时统一以 `source=manual, priority=2` 提交；后续 rebuild 会按规则重新生成，可能覆盖手工目标。
5. **无数据/未部署**：GET 404 显示降级空态；未部署时重建按钮会提示「画像服务未部署」。
6. **画像性质**：规则生成，仅用于沟通风格与健康管理参考，不构成临床评估（UI 已加免责声明）。
7. **演示数据**：验证期间对 demo 默认成员执行了编辑/重建（version 递增到 v12），截图中的版本号与时间随验证过程变化；最终版 Tab 截图使用 v7 以展示规则构建状态。

---

## 7. 改动文件

```
frontend/src/views/Records/MemberDossier.tsx              # 新增「人物画像」Tab
frontend/src/views/Records/components/PersonaPanel.tsx    # 新增画像面板（展示/编辑/重建/降级）
frontend/src/api/modules/records.ts                       # 新增 persona API + normalizePersona
frontend/src/api/types/records.types.ts                   # 新增 MemberPersona 等类型
frontend/src/views/Public/PublicPortal.tsx                # 加载当前成员画像（静默降级）
frontend/src/views/Public/components/PortalHeader.tsx     # 新增画像徽标（紧凑标签）
docs/persona-ui.md                                        # 本文档
docs/persona-ui-tab.png / -edit.png / -rebuild.png / -header.png / -degrade.png
```

未改后端、docker-compose、路由与其它页面；未新增依赖。
