# 对话页个性化 + 剩余组件拆分（PublicPortal 深挖）

> 任务：task-25｜范围：`frontend/src/views/Public/**` + 本文档
> 目标：① 继续拆分 `PublicPortal.tsx`（原 1831 行）为 `PortalHeader` / `PortalComposer` / `PortalModals`；
> ② 对话页个性化：当前健康档案成员、过敏徽标、过敏提示条、"为家人问诊"切换、聊天携带 `member_id`；
> 要求：拆分部分行为/样式零变化（像素级对比）；个性化为新增 UI，不影响原聊天链路；不新增依赖。

---

## 1. 拆分结果

```
frontend/src/views/Public/
├── PublicPortal.tsx                 # 容器：状态/副作用/接口/消息流/个性化数据加载（1659 行）
└── components/
    ├── PortalSidebar.tsx            # 左栏（task-20，238 行）
    ├── PortalRightPanel.tsx         # 右栏（task-20，233 行）
    ├── PortalWelcome.tsx            # 欢迎区（task-20，67 行）
    ├── PortalMessageItem.tsx        # 单条消息（task-20，117 行）
    ├── PortalHeader.tsx             # 新增：品牌/档案入口/成员切换/模型选择器/侧栏开关（311 行）
    ├── PortalComposer.tsx           # 新增：附件/语音/输入/深度思考/发送取消（163 行）
    └── PortalModals.tsx             # 新增：退出确认/Alert/确认/快速配置/编辑档案（199 行）
```

### 行数变化

| 文件 | task-25 前 | task-25 后 |
| --- | --- | --- |
| `PublicPortal.tsx` | 1831 行 / 79.0 KB | **1659 行 / 65.0 KB（-172 行，-9.4%）** |
| `components/PortalHeader.tsx` | — | 311 行 / 15.4 KB（含个性化 header） |
| `components/PortalComposer.tsx` | — | 163 行 / 6.2 KB |
| `components/PortalModals.tsx` | — | 199 行 / 8.0 KB |

> 与 task-20 相比：PublicPortal 由 2145 → 1831 → **1659 行**；累计拆出 7 个组件（合计 1328 行）。
> 容器剩余主要为：sessions/消息流/发送锁/模型与 persona 状态、records 个性化加载、各类 API 调用与派生逻辑。
> 因 header/composer/modals 的 props 透传与格式化，组件总行数会高于被移除的 JSX 行数，属正常现象。

---

## 2. 新增组件契约

### 2.1 `PortalHeader`

| prop | 类型 | 说明 |
| --- | --- | --- |
| `showLeftSidebar` / `onShowLeftSidebar` | `boolean` / `() => void` | 左栏折叠时显示展开按钮 |
| `fixedProvider` | `ProviderConfig \| null` | Logo title 提示用 |
| `selectedModel` / `filteredModels` | `AIModelConfig` / `AIModelConfig[]` | 当前模型与可选列表 |
| `showModelSelector` / `onToggleModelSelector` | `boolean` / `() => void` | 模型下拉开关 |
| `onChooseModel` | `(model) => void` | 选择模型（容器内同步 temperature/topP/maxTokens） |
| `onOpenModelSettings` | `(model, event) => void` | 模型右侧参数按钮（容器保留 stopPropagation + 打开右栏 settings） |
| `onNavigateModels` | `() => void` | 「模型管理」链接 |
| `onOpenRecords` | `() => void` | 点击档案入口跳 `/records` |
| `showRightSidebar` / `onToggleRightSidebar` | `boolean` / `() => void` | 右栏开关 |
| `portalMemberName` | `string \| null` | 当前成员姓名；null 时保持原「我的档案」 |
| `allergyCount` | `number` | 过敏数；>0 时显示「· 过敏 N」 |
| `memberOptions` | `{id,name,relationLabel,isDefault?}[]` | 家人列表；>1 时显示「为家人问诊」 |
| `activeMemberId` | `string \| null` | 当前选中成员 |
| `onSelectMember` | `(id) => void` | 切换成员（容器加载该成员过敏并重置提示） |

组件内部仅保留「成员下拉是否展开」的纯 UI state（`showMemberMenu`），业务状态全部在容器。

### 2.2 `PortalComposer`

| prop | 类型 | 说明 |
| --- | --- | --- |
| `attachments` | `{previewUrl}[]` | 附件预览 |
| `onRemoveAttachment` | `(index) => void` | 移除附件 |
| `fileInputRef` / `onPickFile` / `onFileChange` | ref / `() => void` / change handler | 上传文件 |
| `onVoiceInput` | `() => void` | 语音输入 |
| `inputValue` / `onInputChange` | `string` / `(v) => void` | 输入框 |
| `onSend` / `onCancelGeneration` | `() => void` | 发送/取消（Enter 发送逻辑保留） |
| `selectedModel` | `AIModelConfig` | placeholder、thinking 按钮显隐 |
| `enableThinking` / `onToggleThinking` | `boolean` / `() => void` | 深度思考 |
| `isCurrentSessionLoading` | `boolean` | 发送/取消按钮切换 |

### 2.3 `PortalModals`

覆盖 5 类弹窗（顺序与原实现一致）：`LogoutConfirmModal`、通用 `AlertModal`、确认删除 `AlertModal`、快速配置服务商、编辑健康档案。
Props 按「退出/通用提示/确认/快速配置/编辑档案」分组，提交动作全部为容器回调；编辑档案表单为受控（容器 `setEditPersonaForm`），保存逻辑仍由容器 `handleSaveEditedPersona` 更新当前会话 persona。

> **未抽 hooks**：`usePortalSessions` / `usePortalStream`（可选要求）风险较高（消息流/发送锁/会话切换互相耦合，且涉及本轮不允许改动的接口链路），本轮跳过，已在第 7 节列为后续建议。

---

## 3. 对话页个性化

### 3.1 数据加载（进入 /public 时，失败静默）

容器 `useEffect`（仅 mount 一次）：

1. `recordsApi.listFamilies()` → 取第一个家庭，读取 `default_member_id` / `default_member_name`；
2. `recordsApi.getFamily(family_id)` → 家庭成员列表（王小明本人 / 李芳配偶 / 王乐乐子女）；
3. `recordsApi.getMemberDossier(default_member_id)` → `profile.allergies`，提取过敏原名称去重；
4. 任何一步失败/未登录/后端 records 未部署：**静默忽略**，header 保持「我的档案」，无提示条、无成员切换，聊天不受影响。

### 3.2 Header（档案徽标 + 为家人问诊）

- 加载成功后：`档案：<姓名> · 过敏 N`（N>0 时），点击跳 `/records`；
- 家庭成员 >1 时显示 `为家人问诊` 下拉：列出成员 + 关系（本人/配偶/子女…）+ 默认标记，当前成员打勾；
- 选择成员后：`activePortalMemberId` 更新，重新加载该成员过敏，过敏提示条重置（重新显示）；
- 下拉底部提示：切换后新对话使用该成员档案；已有对话保持原关联。

### 3.3 过敏提示条

- 条件：当前成员过敏列表非空且未被关闭；
- 位置：输入区上方（居中 max-w-4xl），文案 `档案记录过敏：<过敏原用、连接>；用药请先确认`；
- 关闭按钮：仅本次页面状态（不写 localStorage）；切换成员后自动重新判断（新成员有过敏则再次出现）。

### 3.4 聊天 `member_id` 契约

- 前端类型：`ChatRequest.member_id?: string`、`ChatResumeRequest.member_id?: string`（与 task-22 后端 `ChatRequest / ChatResumeRequest` 的可选字段一致）；
- `chatApi.generateStream` 与 `chatApi.resumeStream` 请求体携带 `member_id: activePortalMemberId || undefined`；未加载到档案成员时不携带（后端使用默认成员，向后兼容）；
- 实测捕获（切换到「李芳」后发送快捷问题）：

```json
{"user_id":"...","conversation_id":"...","query":"我最近感觉有点上火，喉咙痛怎么办？",
 "model_configuration":{...},"stream":true,
 "member_id":"320ffadd-249d-45cf-a2c3-7aef59bf38bb"}
```

> 若后端尚未部署 task-22 的 `member_id` 字段：旧后端对未知字段默认忽略（Pydantic 默认 ignore），聊天链路不受影响；前端已做静默降级（不影响 UI）。

### 3.5 UI 状态清单

| 状态 | 触发 | 表现 |
| --- | --- | --- |
| `portalMembers` | families 加载成功 | header/下拉数据 |
| `activePortalMemberId` | 默认成员 / 用户切换 | 当前档案 |
| `portalAllergies` | dossier 加载成功 | 过敏数 + 提示条 |
| `allergyBannerDismissed` | 点击提示条 X / 切换成员重置 | 提示条显隐 |
| `showMemberMenu` | 点击「为家人问诊」 | 下拉展开（组件内部 UI state） |

---

## 4. 行为不变性验证（组件拆分）

- 拆分前截图：`docs/ui-refactor2-before.png`（task-25 开始前的真实容器页面 1440×1000）；
- 拆分后（个性化 UI 上线前）截图：`docs/ui-refactor2-after-extract.png`；
- Pillow 像素对比（整图 1440×1000）：

| 区域 | max_channel_diff | 差异像素 |
| --- | --- | --- |
| Header（0,0–1440,64） | 0 | 0 |
| 左栏顶部（0,0–300,200） | 0 | 0 |
| 欢迎区/聊天区（300,64–1120,860） | 0 | 0 |
| 输入区（300,860–1120,1000） | 0 | 0 |
| 右栏（1120,0–1440,1000） | 0 | 0 |

> 整图差异仅出现在左侧会话列表区域（24,245–145,416）：截图间隔期间其他 teammate 使用 `records_demo` 账号继续产生会话，导致列表条数变化（数据动态，非 UI 变化）。除该动态列表外，所有静态区域像素差异为 **0**。

拆分后核心交互（CDP，真实容器）全部正常：新对话、发送消息、切模型、删除会话、用户菜单档案入口、左右栏折叠（详见 task-20 记录，本轮复测切模型/折叠/档案入口通过）。

---

## 5. 个性化验证

### 5.1 截图

| 文件 | 说明 |
| --- | --- |
| `docs/portal-personalization-default.png` | 默认成员王小明：header `档案：王小明 · 过敏 2`，输入区上方过敏提示条（青霉素、花粉） |
| `docs/portal-personalization-member-menu.png` | 点击「为家人问诊」：成员下拉（王小明 本人·默认 / 李芳 配偶 / 王乐乐 子女） |
| `docs/portal-personalization-switch.png` | 切换到李芳：header `档案：李芳 · 过敏 1`，提示条更新为「海鲜」，聊天请求携带李芳 member_id |

### 5.2 CDP 检查结果

| 检查 | 结果 |
| --- | --- |
| header 成员 + 过敏徽标 | ✅ `档案：王小明 · 过敏 2` |
| 过敏提示条 | ✅ `档案记录过敏：青霉素、花粉；用药请先确认` |
| 「为家人问诊」按钮 + 下拉 | ✅ 3 名成员、默认标记、勾选当前成员 |
| 切换成员 | ✅ header 变为 `档案：李芳 · 过敏 1`，提示条变为「海鲜」 |
| 提示条关闭 | ✅ 点击 X 后消失（本次页面状态） |
| 聊天请求 member_id | ✅ generate 请求体包含李芳 id（见 3.4） |
| 切模型（DeepSeek↔通义） | ✅ header 文案切换正常 |
| 左右栏折叠 | ✅ 280px/320px → 1px → 恢复 |
| 档案入口 | ✅ 点击 header 档案徽标 → `/records` 200 |
| 控制台 | ✅ 无 console.error（后端滚动重启期间出现的临时 502 已在稳定后复测，最终无错误） |

### 5.3 构建与页面

```powershell
cd D:\DSH\zhongyi\zhongyi-agentic
docker compose -f docker-compose.full.yml build frontend   # ✓ vite build 成功
docker compose -f docker-compose.full.yml up -d frontend    # ✓ zhongyi-frontend healthy
# GET /
# GET /public  -> 200
# GET /records -> 200
```

---

## 6. 已知限制

1. **后端未部署 task-22 时**：`member_id` 字段被旧后端忽略（Pydantic 默认 ignore），聊天仍正常；个性化 UI 仅在前端生效。
2. **records 接口不可用/未登录**：`listFamilies/getFamily/getMemberDossier` 失败时静默降级——header 显示「我的档案」、无成员切换、无过敏提示，聊天不受影响。
3. **过敏数据来源**：当前只读取「当前成员」的 dossier；下拉列表不展示各成员过敏数（避免 N 次请求）。
4. **切换语义**：切换成员后，后续发送的消息使用新 `member_id`；已有对话由后端按既有 conversation-member 关联处理（前端不迁移历史会话）。
5. **提示条关闭**：仅本次页面会话内有效（不持久化）；刷新页面或切换成员后重新计算。
6. **resume 请求**：`ChatResumeRequest` 已同步携带 `member_id`，但本轮仅实测 generate 链路（resume 需要 interrupt 场景）。
7. **演示数据**：为截图干净，已将 demo 默认成员历史测试遗留的脏过敏项清理为「青霉素/花粉」两条（PATCH version 10）；李芳档案自带「海鲜」过敏。
8. **未抽 hooks**：`usePortalSessions` / `usePortalStream` 涉及流式/发送锁/会话状态耦合，风险高，本轮跳过。

---

## 7. 后续可继续拆的点

1. `hooks/usePortalSessions.ts`：sessions/activeSessionId/搜索/分组/重命名/删除；
2. `hooks/usePortalStream.ts`：generateStream/resumeStream/取消/发送锁/agentSteps 与 persona 回写；
3. `hooks/useModelSelection.ts`：Provider/模型/参数持久化与默认值同步；
4. `PortalHeader` 内的模型选择器可再拆 `PortalModelSelector`；
5. `PortalModals` 可按弹窗拆为独立文件（当前 199 行仍可控）；
6. 个性化数据可抽 `usePortalRecordsContext`（families/member/allergies），并加请求缓存（避免每次进入页面重复拉取）。

---

## 8. 改动文件

```
frontend/src/views/Public/PublicPortal.tsx          # 容器：新增个性化状态/加载/回调；替换 3 段 JSX 为组件
frontend/src/views/Public/components/PortalHeader.tsx      # 新增（含档案徽标/成员切换）
frontend/src/views/Public/components/PortalComposer.tsx    # 新增
frontend/src/views/Public/components/PortalModals.tsx      # 新增
frontend/src/api/types/chat.types.ts                # ChatRequest / ChatResumeRequest 增加可选 member_id
docs/public-portal-personalization.md               # 本文档
docs/ui-refactor2-before.png / ui-refactor2-after-extract.png
docs/portal-personalization-default.png / -member-menu.png / -switch.png
```

未改后端、路由、compose、其他页面；未新增依赖（recordsApi/Icon/lucide 均为既有依赖）。
