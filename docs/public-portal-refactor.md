# PublicPortal 组件拆分（技术债重构）

> 任务：task-20｜目标文件：`frontend/src/views/Public/PublicPortal.tsx`（原 2145 行 / 103.8KB）
> 原则：**行为、文案、样式、交互零变化**；状态、副作用、接口调用全部保留在容器；不引入新依赖。
> 验证：build 成功；拆分前后截图 **像素级一致**；核心交互 CDP 回归通过；控制台无 error。

---

## 1. 拆分结果

```
frontend/src/views/Public/
├── PublicPortal.tsx                 # 容器：状态/副作用/接口调用/页面骨架（1831 行）
└── components/
    ├── PortalSidebar.tsx            # 左侧栏：折叠、搜索、新诊疗、会话列表/删除、关于、用户菜单
    ├── PortalRightPanel.tsx         # 右侧栏：智能健康画像 / 模型参数配置
    ├── PortalWelcome.tsx            # 欢迎区：问候语 + 6 个快捷问题卡
    └── PortalMessageItem.tsx        # 单条消息：用户/AI 气泡、agentSteps、Markdown、删除按钮
```

### 行数变化

| 文件 | 拆分前 | 拆分后 |
| --- | --- | --- |
| `PublicPortal.tsx` | 2145 行 / 103.8 KB | **1831 行 / 79.0 KB**（-314 行，-14.6%） |
| `components/PortalSidebar.tsx` | — | 238 行 / 10.4 KB |
| `components/PortalRightPanel.tsx` | — | 233 行 / 10.4 KB |
| `components/PortalWelcome.tsx` | — | 67 行 / 3.2 KB |
| `components/PortalMessageItem.tsx` | — | 117 行 / 5.2 KB |

> 组件文件因 props 接口 + 显式解构 + 格式化略占行数，但容器从 2145 → 1831 行；
> 剩余部分主要是**不允许改动的**状态（sessions/model/persona/theme/attachments…）、
> useEffect 副作用、API 调用与消息流逻辑（约 1300 行），以及仍内联的 header/输入区/弹窗模板。

---

## 2. 组件契约（props + 回调）

通用约定：**组件不持有业务状态、不调用接口、不读写 localStorage**；所有值来自容器，所有动作通过回调回到容器。

### 2.1 `PortalSidebar`

| prop | 类型 | 说明 |
| --- | --- | --- |
| `show` | `boolean` | 展开 280px / 收起 0 |
| `onClose` | `() => void` | 收起左侧栏 |
| `isSearchActive` / `onToggleSearch` | `boolean` / `() => void` | 搜索态及切换 |
| `searchQuery` / `onSearchQueryChange` | `string` / `(v: string) => void` | 搜索关键词（受控） |
| `searchInputRef` | `RefObject<HTMLInputElement \| null>` | 输入框 ref（容器负责聚焦时机） |
| `onNewChat` | `() => void` | 开启新诊疗 |
| `groupSessions` | `Record<string, {id,title}[]>` | 已按日期分组的会话（今天/昨天/最近7天/更早） |
| `activeSessionId` / `onSelectSession` | `string` / `(id) => void` | 当前会话与切换 |
| `onDeleteSession` | `(id, event: MouseEvent) => void` | 删除会话（容器弹确认框） |
| `showUserMenu` / `onToggleUserMenu` | `boolean` / `() => void` | 用户菜单 |
| `user` | `User` | 头像首字母与名称 |
| `isDarkMode` / `onToggleTheme` | `boolean` / `() => void` | 深浅色菜单项 |
| `onOpenRecords` / `onOpenProfileSettings` / `onOpenModels` / `onLogoutRequest` | `() => void` | 用户菜单四个动作（菜单关闭逻辑在容器回调中） |

### 2.2 `PortalRightPanel`

| prop | 类型 | 说明 |
| --- | --- | --- |
| `show` | `boolean` | 展开 320px / 收起 0 |
| `mode` | `'health' \| 'settings'` | 智能健康画像 / 模型参数配置 |
| `onCloseSettings` | `() => void` | settings 模式右上角 X → health |
| `temperature` / `onTemperatureChange` | `number` / `(v: number) => void` | Temperature 滑块 |
| `topP` / `onTopPChange` | `number` / `(v: number) => void` | Top P 滑块 |
| `maxTokens` / `onMaxTokensChange` | `number` / `(v: number) => void` | 最大 Token 滑块 |
| `onResetDefaults` | `() => void` | 恢复当前模型默认参数（容器读取 selectedModel） |
| `healthScore` | `number` | 体质健康分（橙色进度条） |
| `persona` | `UserPersona` | 画像字段数据 |
| `changedFields` | `string[]` | 变更高亮字段 |

原容器内的 `PERSONA_FIELD_LABELS` 常量随组件迁移到 `PortalRightPanel.tsx`（仅此处使用）。

### 2.3 `PortalWelcome`

| prop | 类型 | 说明 |
| --- | --- | --- |
| `onSelectPrompt` | `(text: string) => void` | 点击 6 个快捷问题之一；容器 `handlePromptSelect` 保留原「发送锁判断 + console 日志 + handleSendMessage」逻辑 |

6 个快捷问题与对应 `TcmIcon*` 静态数据迁移到组件内部（原为 render 内联数组，展示完全一致）。

### 2.4 `PortalMessageItem`

| prop | 类型 | 说明 |
| --- | --- | --- |
| `message` | `ChatMessage` | 含 role/text/agentSteps/attachments |
| `userAvatar` | `string` | 用户消息右侧头像 |
| `onDelete` | `(messageId: string) => void` | 删除消息（容器弹确认框） |

保留：用户淡橙气泡 / AI 白底细边气泡、agentSteps 状态标签动画、Markdown（react-markdown + remark-gfm）、生成中三点动画、hover 出现删除按钮。

### 2.5 容器新增的具名回调（仅从原内联 JSX 收敛，逻辑逐字一致）

| 回调 | 原实现位置 | 说明 |
| --- | --- | --- |
| `handlePromptSelect` | 欢迎区按钮 onClick 内联 | 发送锁检查 + 日志 + `handleSendMessage(text)` |
| `handleOpenRecords` | 用户菜单按钮内联 | `navigate('/records')` + 关闭菜单 |
| `handleOpenProfileSettings` | 用户菜单按钮内联 | 打开资料弹窗 + 关闭菜单 |
| `handleOpenModelsPage` | 用户菜单按钮内联 | `navigate('/public/models')` + 关闭菜单 |
| `handleLogoutRequest` | 用户菜单按钮内联 | 打开退出确认 + 关闭菜单 |
| `handleResetModelParams` | 右栏「恢复默认设置」内联 | 使用 `selectedModel` 默认值重置三个参数 |

`PublicPortal` 仍保留：sessions/currentSession、模型与 Provider 数据、persona/healthScore/editPersonaForm、主题、attachments/inputValue、发送锁与流式请求取消、所有 API 调用（chat/conversation/provider）、header（含模型选择器）、输入区、快速配置/退出/确认/编辑档案弹窗。

---

## 3. 行为不变性验证

### 3.1 拆分前后截图（像素级对比）

| 文件 | 说明 |
| --- | --- |
| `docs/ui-refactor-before.png` | 拆分前 `/public`（用户登录、左右栏展开、欢迎区） |
| `docs/ui-refactor-after.png` | 拆分后同一页面/同一状态 |

用 Pillow 对比两张 1440×1000 PNG：

```
size before/after: (1440, 1000) (1440, 1000)
bbox: None
max_channel_diff: 0
changed_sample_ratio: 0.0 %
```

结论：**像素完全一致**（视觉/布局/样式零变化）。

### 3.2 核心交互回归（headless Edge + CDP，真实容器）

| # | 回归项 | 操作 | 结果 |
| --- | --- | --- | --- |
| 1 | 初始结构 | 打开 `/public` | ✅ 左右 aside 均存在（280px / 320px），欢迎区渲染，会话列表 2 条 |
| 2 | 新对话 | 点击「开启新诊疗」 | ✅ 按钮回调触发，欢迎区保持正常 |
| 3 | 切模型 | 打开模型选择器 → 选「通义千问 3.5 Plus」→ 再切回「DeepSeek V4 Flash」 | ✅ header 文案依次变为通义/DeepSeek，选择器交互正常 |
| 4 | 发消息 | 点击快捷问题「我最近感觉有点上火…」 | ✅ 用户消息渲染、agentSteps（安全/意图）出现、「取消生成」按钮出现 |
| 5 | 取消生成 | 点击取消按钮 | ✅ 取消触发、按钮状态恢复 |
| 6 | 删除会话 | 会话行删除按钮 → 确认「删除」 | ✅ 会话数 3 → 2 |
| 7 | 左栏折叠 | 点击侧栏收起 → header 菜单按钮展开 | ✅ 宽度 280px → 1px（含 1px 边框）→ 280px |
| 8 | 右栏折叠 | 点击 header 右侧 Activity 按钮两次 | ✅ 宽度 320px → 1px → 320px |
| 9 | 用户菜单 | 点击用户头像 → 「我的健康档案」 | ✅ 菜单展示，跳转 `/records`（路由正常） |
| 10 | 控制台 | 采集 Runtime.consoleAPICalled / Log.entryAdded | ✅ 无 console.error / 未捕获异常（仅资源 404 等既有日志） |

> 注：折叠后 aside 宽度为 `1px` 而非 0，是原实现中 `border-r/border-l` 边框的既有表现（拆分前后一致，非回归）。

### 3.3 构建

```powershell
cd D:\DSH\zhongyi\zhongyi-agentic
docker compose -f docker-compose.full.yml build frontend
# ✓ vite build 成功（built in ~4s，无编译错误；无新增依赖）
docker compose -f docker-compose.full.yml up -d frontend   # ✓ Container zhongyi-frontend Started (healthy)
```

`http://localhost:7641/`、`/public`、`/records` 均可正常打开。

---

## 4. 复现验证

```powershell
# 1) 构建 + 部署
cd D:\DSH\zhongyi\zhongyi-agentic
docker compose -f docker-compose.full.yml build frontend
docker compose -f docker-compose.full.yml up -d frontend

# 2) 截图（headless Edge，需先登录用户账号；脚本见验证时的临时 CDP 脚本）
#    /public 同一状态截图 before/after，用 Pillow 做像素对比

# 3) 回归：开启新诊疗 / 发送快捷问题 / 切模型 / 删除会话 / 用户菜单档案入口 / 左右栏折叠
```

---

## 5. 后续可继续拆的点

1. **PortalHeader**（约 160 行，含模型选择器下拉）：props 较多（selectedModel / filteredModels / showModelSelector / 三个切换回调 / 我的档案 / 右栏开关），可进一步把「模型选择器」单独拆 `PortalModelSelector`。
2. **PortalComposer**（输入区约 95 行）：inputValue / attachments / 上传、语音、Deep Thinking、发送/取消回调，天然适合独立组件。
3. **PortalModals**：快速配置、编辑档案、退出确认、Alert/Confirm 弹窗（约 120 行）可合并为一个 `PortalModals`，由容器传 open/onClose/onConfirm。
4. **状态逻辑 Hooks 化**：`useSessions`（会话 CRUD/分组/搜索）、`useModelSelection`（Provider/模型/参数持久化）、`useChatStream`（发送/流式/取消/画像更新）——可把容器进一步降到 800 行以内；需单独回归。
5. **共享类型文件**：`ChatSession` / `Attachment` 可移到 `views/Public/types.ts`（当前组件用结构兼容的最小 props 类型，避免跨层 import 循环）。
6. **样式抽离**：气泡/卡片重复的 Tailwind 长类名可提取为 `constants` 或 CSS 组件类（需保持像素一致）。

---

## 6. 改动文件

```
frontend/src/views/Public/PublicPortal.tsx            # 容器（移除 4 段 JSX + 收敛 6 个具名回调）
frontend/src/views/Public/components/PortalSidebar.tsx      # 新增
frontend/src/views/Public/components/PortalRightPanel.tsx   # 新增
frontend/src/views/Public/components/PortalWelcome.tsx      # 新增
frontend/src/views/Public/components/PortalMessageItem.tsx  # 新增
docs/public-portal-refactor.md                              # 本文档
docs/ui-refactor-before.png / ui-refactor-after.png         # 拆分前后对比截图
```

未修改：后端、接口、路由、compose、其他页面；未新增任何依赖（react-markdown/remark-gfm/lucide 均为既有依赖）。
