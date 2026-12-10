# 个人 / 家庭健康档案 · 前端实现说明

> 任务：task-11（前端）｜契约：`docs/records-architecture.md` 第 3/4 节（后端由 teammate 并行实现）
> 代码位置：`zhongyi-agentic/frontend/src/views/Records/`、`src/api/modules/records.ts`、`src/api/types/records.types.ts`
> 验证时间：2026-11-19（frontend 容器已重建；后端 `records` 接口已就绪）

---

## 1. 页面与路由

| 路由 | 页面组件 | 说明 | 访问控制 |
| --- | --- | --- | --- |
| `/records` | `views/Records/RecordsHome.tsx` | 家庭列表/切换、成员卡片、创建家庭、创建成员、编辑/删除家庭、设为默认成员 | `ProtectedRoute` + `UserRole.PUBLIC`，未登录跳 `/login/public` |
| `/records/member/:memberId` | `views/Records/MemberDossier.tsx` | 成员档案详情，7 个 Tab：概览/基本信息/医疗档案/体检表/文档/时间线/待确认更新 | 同上；支持 `?tab=medical` 深链 |

入口：

1. **PublicPortal 顶部导航**：用户登录后右上角出现「我的档案」按钮（带心电图标），点击进入 `/records`；
2. **PublicPortal 用户菜单**：新增「我的健康档案」菜单项；
3. **LandingPage 底部**：用户已登录时展示「我的健康档案」胶囊入口（未登录不显示）。

认证链路细节（为直达 URL 可用所必需）：

- `contexts/AuthContext.tsx` 的 `getRoleFromPath` 增加 `/records` → `PUBLIC` 映射（否则直接访问 `/records` 时上下文取不到已登录用户，会被误判未登录）；
- `api/request.ts` 的 `handleAuthFailure` 在 `/records` 路径下跳 `/login/public`（token 前缀本就走 `user_`，无需改）；
- 首页 `/` 仅在存在用户 token 时还原 PUBLIC 上下文，用于展示 LandingPage 入口，不影响未登录访客。

---

## 2. 文件清单

```
frontend/src/
├── api/
│   ├── modules/records.ts          # 档案 API 封装（families/members/profile/timeline/checkups/documents/updates/conversations）
│   └── types/records.types.ts      # 全部实体、入参、归一化类型
├── views/Records/
│   ├── RecordsHome.tsx             # 家庭与成员列表页
│   ├── MemberDossier.tsx           # 成员档案详情页（Tab 容器 + 概览）
│   ├── constants.ts                # 枚举标签、色板、档案分块表单配置、patch 摘要工具
│   ├── utils.ts                    # 时间/年龄/文件大小格式化、异常指标判断、后端时间（UTC naive）解析
│   └── components/
│       ├── RecordsLayout.tsx       # 顶部导航（家庭档案/返回问诊/用户/退出）
│       ├── RecordsUI.tsx           # Button/Field/Input/Select/Modal/Badge/SectionCard/EmptyState/Toast 等原子组件
│       ├── BasicInfoEditor.tsx     # 基本信息 Tab（成员信息 + profile.basic_info）
│       ├── ProfileEditor.tsx       # 医疗档案 Tab（体质/生活方式/7 类结构化条目/备注/标签）
│       ├── CheckupsPanel.tsx       # 体检表 Tab（列表 + 手工录入弹窗 + 异常标记）
│       ├── DocumentsPanel.tsx      # 文档 Tab（multipart 上传进度 + 解析状态轮询 + 详情/重新解析）
│       ├── TimelinePanel.tsx       # 时间线 Tab（倒序、来源标签、筛选、加载更多、手工事件）
│       └── UpdatesPanel.tsx        # 待确认更新 Tab（patch 摘要/置信度/来源，应用/忽略）
├── router/index.tsx                # 新增 /records 与 /records/member/:memberId
├── contexts/AuthContext.tsx        # /records 角色映射 + 首页登录态
├── api/request.ts                  # 401 时 /records 跳用户登录页
└── views/Home/LandingPage.tsx、views/Public/PublicPortal.tsx   # 「我的档案」入口
```

样式全部复用现有 Tailwind CDN 主题里的 `tcm-*` / `vintage-*` 色板、`glass-panel`、`font-serif-sc`、`bg-rice-paper` 等类，未引入新 UI 库；图标来自已依赖的 `lucide-react`。

---

## 3. 状态流与交互

### 3.1 数据流

```
RecordsHome
  GET /families ──► 家庭 tabs（member_count / 默认成员）
  GET /families/{id} ──► 成员卡片（is_default、relation、age、blood_type…）
  创建家庭 POST /families → 自动生成「本人」成员 → 刷新列表并选中
  创建成员 POST /families/{id}/members → 刷新成员
  设为默认 POST /members/{id}/set-default → 刷新

MemberDossier
  GET /members/{id}（聚合：member + profile + checkups + documents + events + pending_update_count + conversation_count）
  ├─ 基本信息：PATCH /members/{id} + PATCH /members/{id}/profile {basic_info}
  ├─ 医疗档案：PATCH /members/{id}/profile（合并语义）
  ├─ 体检表：GET/POST /members/{id}/checkups
  ├─ 文档：GET /members/{id}/documents、POST .../documents（multipart）、GET /documents/{id}、POST /documents/{id}/parse
  ├─ 时间线：GET /members/{id}/timeline?limit&offset&event_type、POST .../events
  └─ 待确认更新：GET .../updates?status=pending、POST /updates/{id}/apply、POST /updates/{id}/reject
```

每个 Tab 的保存/创建成功后统一调用 `reload()` 重新拉取聚合档案，保证概览计数、Tab 角标、时间线同步。

### 3.2 状态处理

- **加载**：骨架式 `Spinner` / 面板级 loading；
- **错误**：`ErrorBanner` + 重试；成员不存在（404）显示「档案不存在或已被删除」；后端未就绪时首页显示「档案服务暂不可用」+ 可重试/可先建家庭；
- **空态**：无家庭、无成员、无体检、无文档、无更新均给引导按钮；
- **表单校验**：家庭名必填 ≤100、成员姓名必填 ≤50、手机号格式、体检数值/参考范围必须是合法数字、身份证仅脱敏格式 ≤32；
- **上传**：multipart（FormData）用 XHR 获取进度，响应手动做 snake_case 转换；`uploaded/parsing` 状态每 4 秒轮询刷新，`failed` 展示后端错误；
- **toast**：轻量自研 toast（右上角），无新增依赖。

### 3.3 交互清单（已实测）

| 交互 | 触发位置 | 结果 |
| --- | --- | --- |
| 未登录访问 `/records` | 直达 URL | 客户端重定向到 `/login/public`（截图 `records-login-redirect.png`） |
| 家庭切换 | `/records` 顶部 tabs | 切换家庭并刷新成员卡片 |
| 新建家庭 | `/records` 顶部「新建家庭」 | 弹窗表单 → POST → 自动选中新家庭（UI 实测：`records-home-ui-created.png`） |
| 编辑/删除家庭 | 家庭信息卡片右上 | 弹窗/确认框；删除被后端拒绝时展示后端 message |
| 添加成员 | 家庭卡片「添加成员」 | 弹窗表单（姓名/关系/性别/生日/手机/血型/link_self）→ POST → 刷新（UI 实测：`records-home-ui-created.png` 中的「张爷爷」） |
| 设为默认成员 | 成员卡片「设为默认」 | POST set-default → 默认角标移动 |
| 编辑基本信息 | 详情 · 基本信息 Tab | PATCH member + PATCH profile(basic_info)，保存/重置、脏检查 |
| 编辑医疗档案 | 详情 · 医疗档案 Tab | 体质/生活方式/7 类条目新增、已保存条目删除尝试、备注、标签 → PATCH profile（合并语义） |
| 手工录入体检 | 详情 · 体检表 Tab | 多指标动态行 → POST checkups → 列表与时间线刷新 |
| 上传文档 | 详情 · 文档 Tab | 选择文件 → 显示进度 → 上传解析 → 状态轮询 → 查看提取摘要/详情 → 重新解析 |
| 时间线筛选/加载更多 | 详情 · 时间线 Tab | `event_type` 过滤、offset 分页、来源标签（对话/文档/体检/舌象/手动/就诊） |
| 记录手工事件 | 时间线「记录事件」 | 标题/类型/时间/摘要 → POST events |
| 应用 / 忽略待确认更新 | 详情 · 待确认更新 Tab | POST apply/reject → 刷新档案与时间线（UI 实测：`records-dossier-updates-applied.png`，出现「已应用到档案」提示 + 时间线新增「应用档案更新建议」） |

---

## 4. API 封装约定

- 统一走 `api/request.ts` 的 axios 实例（相对路径、自动 Bearer、401 刷新/跳转）；
- 响应信封被拦截器转成 snake_case：`{request_id, code, message, data, success}`，模块内再按 `data` 取业务数据；
- 后端列表接口可能返回 `Data.items` / 裸数组 / `{items,total}`，`asArray()` + `unwrapEntity()` 做兼容归一（families/members/checkups/documents/events/updates/conversations）；
- 时间字段：后端为容器 UTC 的 **naive datetime**（如 `2026-11-19T09:42:54`），`utils.ts` 统一按 UTC 解析再转本地，避免 8 小时偏移；纯日期（birth_date/checkup_date）按本地日期处理；
- 上传使用 XHR（非 axios）以获得进度；字段 `file` + `doc_type` + `title`，响应同样转 snake_case。

接口映射速查：

| 方法 | 路径 | 前端调用 |
| --- | --- | --- |
| GET/POST | `/api/v1/records/families` | `recordsApi.listFamilies / createFamily` |
| GET/PATCH/DELETE | `/api/v1/records/families/{id}` | `getFamily / updateFamily / deleteFamily` |
| GET/POST | `/api/v1/records/families/{id}/members` | `listMembers / createMember` |
| GET/PATCH | `/api/v1/records/members/{id}` | `getMemberDossier / updateMember` |
| PATCH | `/api/v1/records/members/{id}/profile` | `patchProfile` |
| POST | `/api/v1/records/members/{id}/set-default` | `setDefaultMember` |
| GET | `/api/v1/records/members/{id}/timeline` | `getTimeline` |
| POST | `/api/v1/records/members/{id}/events` | `createEvent` |
| GET/POST | `/api/v1/records/members/{id}/checkups` | `listCheckups / createCheckup` |
| GET/POST | `/api/v1/records/members/{id}/documents` | `listDocuments / uploadDocument` |
| GET/POST | `/api/v1/records/documents/{id}`、`/parse` | `getDocument / reparseDocument` |
| GET | `/api/v1/records/members/{id}/updates` | `listUpdates` |
| POST | `/api/v1/records/updates/{id}/apply`、`/reject` | `applyUpdate / rejectUpdate` |
| GET | `/api/v1/records/members/{id}/conversations` | `listConversations` |
| POST | `/api/v1/records/conversations/{id}/link` | `linkConversation` |

---

## 5. 截图

### 5.1 入口与登录保护

未登录访问 `/records` → 客户端重定向到用户登录页：

![未登录跳登录](records-login-redirect.png)

首页（LandingPage）用户登录后出现「我的健康档案」入口：

![首页入口](records-landing-entry.png)

用户问诊首页（PublicPortal）顶部「我的档案」入口：

![问诊页入口](records-public-portal-entry.png)

### 5.2 家庭档案首页

![家庭档案首页](records-home.png)

通过 UI 实测「新建家庭 + 添加成员」（toast「成员已创建」，新家庭 tab 与成员卡片可见）：

![UI 创建家庭与成员](records-home-ui-created.png)

### 5.3 成员档案详情（7 个 Tab）

概览（档案完整度、过敏/用药/既往史/体检/文档/待确认统计、最近体检/文档/动态）：

![档案概览](records-dossier-overview.png)

基本信息（成员信息 + 基础健康信息，含脱敏证件号约定）：

![基本信息](records-dossier-basic.png)

医疗档案（体质/标签、生活方式、结构化条目新增、合并语义提示）：

![医疗档案](records-dossier-medical.png)

体检表（手工录入与文档解析的体检，异常指标红色标记）：

![体检表](records-dossier-checkups.png)

文档（上传进度、解析状态、提取摘要、详情/重新解析）：

![文档](records-dossier-documents.png)

时间线（来源标签、倒序、详情展开、加载更多）：

![时间线](records-dossier-timeline.png)

待确认更新（patch 摘要、来源、置信度，「忽略 / 应用到档案」）：

![待确认更新](records-dossier-updates.png)

UI 点击「应用到档案」后的状态（toast「已应用到档案」，待确认列表清空，时间线新增应用事件）：

![应用更新后](records-dossier-updates-applied.png)

---

## 6. 验证记录

### 6.1 构建与部署

```powershell
cd D:\DSH\zhongyi\zhongyi-agentic
docker compose -f docker-compose.full.yml build frontend   # ✓ Image zhongyi-agentic-frontend Built
docker compose -f docker-compose.full.yml up -d frontend   # ✓ Container zhongyi-frontend Started
```

`vite build` 结果：`✓ 2121 modules transformed`、`dist/assets/index-*.js 1,111.68 kB`、无编译错误（仅有 chunk >500kB 的既有提示）。

### 6.2 页面可访问性（HTTP 200，SPA 客户端路由）

| 路径 | 结果 |
| --- | --- |
| `/records`（未登录） | 200 → 客户端跳 `/login/public`（CDP 实测 `location.pathname=/login/public`） |
| `/records`（用户登录） | 200，渲染家庭档案页 |
| `/records/member/{id}` | 200，渲染 7 Tab 详情 |
| `/records/member/{无效id}` | 200，页面显示「成员档案不存在或已被删除」 |
| `/`、`/login/public`、`/login/admin`、`/public/models` | 200（回归通过，模型管理页正常渲染） |

### 6.3 接口联调（宿主 Python 标准库脚本，针对 `http://127.0.0.1:7640`）

1. `GET /families`：自动建档生效（默认家庭「我的家庭」+ 本人成员）；
2. `PATCH /members/{id}`：王小明基本信息保存成功（含脱敏证件号）；
3. `PATCH /members/{id}/profile`：医疗档案写入成功（version 2，过敏/用药/既往史/家族史/手术/疫苗/体质/生活方式/补充/备注/标签）；
4. `POST /families/{id}/members`：李芳（配偶）、王乐乐（子女）创建成功；
5. `POST /members/{id}/checkups`：6 项指标（2 项异常）保存成功；文档解析又生成 1 次体检（5 项，3 项异常）；
6. `POST /members/{id}/documents`（multipart）：文本体检单/门诊病历上传成功，解析 `parsed`，提取出 5 项指标与「青霉素过敏 / 氯沙坦用药 / 高血压」档案建议；
7. `GET /members/{id}/timeline`：文档事件、体检事件、更新应用事件倒序返回；
8. `GET /updates?status=pending` → `POST /updates/{id}/apply`：应用成功（时间线新增事件、pending 清空）；
9. `POST /families`：第二个家庭「父母健康档案」创建成功（家庭切换截图可见）。

证据文件（临时，未入库）：`_verify_records/integration.py`、`api_*.json`、`integration.log`（工作区根目录，交付前已清理）。

### 6.4 浏览器截图（headless Edge 157 + CDP）

本文第 5 节全部截图均为真实运行中的容器页面（1440×1000，Tailwind CDN 样式生效）。

### 6.5 task-16 增补截图（档案删除 / PDF 上传）

| 文件 | 说明 |
| --- | --- |
| `records-profile-delete.png` | 医疗档案删除条目保存后的页面（已保存条目删除走 `remove` 指令，实测条目消失、version+1） |
| `records-pdf-upload.png` | 文档 Tab 上传 PDF：后端无解析库时状态 `失败`，前端展示「改用图片/文本 + 安装 pypdf/pdfplumber」友好提示 |

![档案删除](records-profile-delete.png)

![PDF 上传](records-pdf-upload.png)

---

## 7. 已知限制 / 待后端支持

1. **档案数组删除（已支持）**：后端 `PATCH profile` 支持 `remove` / `replace` 操作指令（task-13 落地）。前端「已保存条目」删除会先在本地标记为「待删除」（可撤销），保存时以 `remove: { block: [条目] }` 提交；实测删除 `allergies` 条目成功（version 8→9、条目从档案消失）。标签（`tags`）删除同样走 `remove.tags`。`replace` 类型已预留，当前 UI 未使用（避免误覆盖）。
2. **文档解析质量**：文本/图片解析产物由后端决定，个别条目命名/分类可能不够准确（例如门诊病历被解析出一条非体检指标），前端按后端数据原样展示；可在后端解析规则上继续优化。
3. **`updated_by` / `confidence` 等**：前端只做展示，不参与合并决策。
4. **PDF 上传**：前端已接受 PDF 并纳入文件选择（单文件 ≤20MB）；当前后端镜像未安装 PDF 解析库（pypdf/pdfplumber），PDF 解析会返回 `failed`，前端展示友好提示（改用图片/文本、安装解析库说明）。后端安装解析库后无需改前端即可解析。
5. **轮询**：文档解析状态在页面打开期间每 4 秒轮询（仅存在 uploaded/parsing 文档时），关闭页面即停止；未做 WebSocket 推送。
6. **分页**：时间线每页 20 条「加载更多」；体检/文档依赖聚合接口返回的最近 N 条，更多历史暂由后端接口约束。
7. **时间显示**：后端 naive datetime 统一按 UTC 解析；若未来后端改为带时区/本地时间，需要同步调整 `views/Records/utils.ts` 的 `parseBackendDate`。
8. **移动端**：布局响应式（Tab 横向滚动、卡片单列），但未做专属移动端交互优化。

---

## 8. 回归影响面

- 修改文件均在前端：新增 `views/Records/**`、`api/modules/records.ts`、`api/types/records.types.ts`；改动 `router/index.tsx`、`contexts/AuthContext.tsx`、`api/request.ts`、`views/Public/PublicPortal.tsx`、`views/Home/LandingPage.tsx`；
- 未修改 backend / docker-compose / 其他 teammate 文件；
- 已验证登录（`/login/public`、`/login/admin`）、问诊首页（`/public`）、模型管理（`/public/models`）均可正常打开与渲染。
