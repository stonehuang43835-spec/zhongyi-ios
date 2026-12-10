# UI 改版：豆包风极简（黑白灰 + 爱马仕橙）

> 任务：task-12｜参考：豆包式简洁布局｜主色：黑白灰；点缀色：爱马仕橙 `#F37021`
> 验证时间：2026-11-19（frontend 容器已重建并实测）
> 范围：仅 frontend 视觉层，**未改**功能逻辑 / 接口调用 / 路由行为 / backend。

---

## 1. 设计目标

| 维度 | 旧风格（中古 / 宣纸） | 新风格（豆包式极简） |
| --- | --- | --- |
| 背景 | 米色宣纸纹理、多层渐变 | 纯白 `#ffffff` / 极浅灰 `#fafafa`，无纹理 |
| 主色 | 墨绿 + 金色 + 陶土红 | 黑 `#18181b` / 深灰 `#3f3f46` / 中灰 `#71717a` / 浅灰边框 `#ececef` |
| 点缀 | 大面积金色渐变、装饰墨迹 | 爱马仕橙 `#F37021`（按钮 / 选中态 / 进度条 / 关键标签） |
| 卡片 | 描边重、投影硬、圆角小 | 白底 + 1px 浅灰边 + 16–20px 圆角 + 轻投影 |
| 输入 | 米色底、直角小圆角 | 白底、14px 圆角、灰色占位、橙色焦点环 |
| 字体 | 衬线 + 书法混排 | Inter / 系统无衬线为主；中文标题保留 Noto Serif SC 作层级区分 |

页面骨架保持原功能结构不变，只做视觉收口。

---

## 2. 设计令牌（CSS 变量）

定义在 `frontend/index.html` 的 `<style>`（`:root` + `html.dark`），供全局与组件类复用：

| 变量 | 浅色值 | 深色值 | 用途 |
| --- | --- | --- | --- |
| `--brand-orange` | `#F37021` | `#F37021` | 主 CTA、选中态、进度 |
| `--brand-orange-hover` | `#D95F1A` | `#D95F1A` | 主 CTA hover |
| `--brand-orange-soft` | `#FFF4EC` | `#2a1a10` | 淡橙背景（用户气泡 / 标签） |
| `--brand-orange-border` | `#FFE4D1` | `#4a2a14` | 淡橙描边 |
| `--bg-page` | `#ffffff` | `#09090b` | 页面/卡片底色 |
| `--bg-subtle` | `#fafafa` | `#0f0f11` | 次级面板 |
| `--bg-hover` | `#f4f4f5` | `#18181b` | hover / 浅色填充 |
| `--text-primary` | `#18181b` | `#fafafa` | 主文字 |
| `--text-secondary` | `#3f3f46` | `#d4d4d8` | 次级文字 |
| `--text-tertiary` | `#71717a` | `#a1a1aa` | 辅助文字 |
| `--text-muted` | `#a1a1aa` | `#71717a` | 占位 / 弱化 |
| `--border-color` | `#ececef` | `#27272a` | 卡片/分割线 |
| `--border-strong` | `#e4e4e7` | `#3f3f46` | 输入框/按钮边框 |
| `--radius-card` | `18px` | — | 卡片圆角 |
| `--radius-btn` | `12px` | — | 按钮圆角 |
| `--radius-input` | `14px` | — | 输入框圆角 |
| `--shadow-soft` | `0 1px 2px rgba(0,0,0,.04)` | 加深 | 静态卡片 |
| `--shadow-hover` | `0 8px 24px rgba(0,0,0,.06)` | 加深 | hover 卡片 |

Tailwind 调色板由 Lead 预先重映射（`tcm.gold/accent`、`vintage.mustard/rust` → `#F37021`，`tcm.darkGreen` → `#111`，`tcm.lightGreen` → `#71717a`，新增 `brand.50–900`），本次**未重复修改**该调色板，仅在其上做页面级重构。

---

## 3. 统一组件类

在 `index.html` 中新增（与既有 `.glass-panel` 兼容）：

| 类 | 规范 |
| --- | --- |
| `.btn-brand` | 橙底白字、圆角 12px、`hover #D95F1A`、`active` 下移 1px、disabled 55% 透明 |
| `.btn-outline-clean` | 白底黑字、1px `#e4e4e7` 边框、hover 浅灰底 |
| `.card-clean` | 白底、1px `#ececef`、圆角 18px、轻投影；`.card-clean-hover` 增加 hover 阴影 |
| `.input-clean` | 白底、1px `#e4e4e7`、圆角 14px、橙色 focus 边框 + `0 0 0 3px rgba(243,112,33,.14)` 焦点环 |
| `.chip-brand` | 淡橙底 + 橙字 + 淡橙边、胶囊圆角 |
| `.brand-progress` / `.brand-progress-bar` | 8px 高灰底进度条 + 橙色渐变填充 |
| `.glass-panel` / `.glass-panel-dark` | 从毛玻璃改为白底细边卡片（保留旧类名，避免大范围改组件） |
| `.bg-rice-paper` | 从宣纸纹理改为纯白 `var(--bg-page)`（保留类名，全站自动去纹理） |

另外：滚动条统一灰色细条（`#d4d4d8`，深色 `#3f3f46`）；`:focus-visible` 统一橙色焦点环；`::selection` 淡橙；旧 `.text-gradient-gold/green` 降级为纯黑/白，避免残留金色渐变。

`frontend/src/styles/midcentury.css` 保留原 class 名（`.landing-mcm` / `.mcm-login-card` / `.mcm-pro-login-bg` 等），但实现全部改为白底 + 细灰边 + 橙色顶部细条，因此登录/注册等历史页面即使不重写结构也自动获得新主题。

---

## 4. 页面改造清单

### 4.1 用户问诊主界面 `views/Public/PublicPortal.tsx`（重点）

| 区域 | 改造 |
| --- | --- |
| 整体 | 白底 / 深色黑底；去掉纸纹；深色模式默认改为浅色，仅用户显式切换后进入深色（原先跟随系统 `prefers-color-scheme`，部分环境会直接进深色） |
| 左侧栏 | `#fafafa` 浅灰底 + 右侧 1px 灰边；「开启新诊疗」白底细边按钮；会话选中态白底细边 + 轻投影；底部「关于」/ 用户区白底 |
| 顶部 header | 白底 90% + 细灰分隔线；「我的档案」白底细边胶囊；模型选择器白底细边、展开态橙色描边 + 淡橙 focus ring |
| 欢迎区 | 移除金色光晕/渐变；Logo 改为白底圆形细边；标题黑色 30px；6 个快捷问题卡片：白底 + 1px `#ececef` + 圆角 16px + hover 轻阴影；图标底色淡橙 |
| 消息气泡 | 用户：淡橙 `#FFF4EC` 气泡 + 淡橙描边 + 右上小圆角；AI：白底 + 细灰边 + 左上小圆角 + 轻投影；AI 头像改为纯黑圆形 |
| 生成态 | 三个加载点改为「浅灰 / 中灰 / 橙」；agent 步骤 chip 活动态为淡橙 |
| 输入框 | 白底大圆角（22px）、细灰边、focus 橙色边框；发送按钮改为 36px 橙色圆形（禁用态灰）；分割线灰色 |
| 右侧「智能健康画像」 | 白底 + 左侧细灰边；健康分橙色大数字；进度条橙色渐变；画像卡片浅灰底、hover 细边；变更高亮为淡橙 |
| 弹窗 | 快速配置 / 修改档案弹窗主按钮统一橙色，标题与表单沿用中性色 |
| Markdown | 标题/加粗黑色、引用橙色左边框 + 淡橙底、链接橙色 |

### 4.2 落地页 `views/Home/LandingPage.tsx`（重写）

- 顶部：Logo +「关于系统 / 管理后台」中性导航；
- 主视觉：淡橙 radial 光晕 + 品牌胶囊标签、「简单问诊，安心调养」（“安心调养”橙色）、副标题说明；
- CTA：**用户问诊**（`.btn-brand` 橙色） + **医生工作台**（`.btn-outline-clean` 白底黑字）；
- 用户已登录时显示「继续查看我的健康档案」淡橙胶囊；
- 3 张白底特性卡（AI 问诊 / 健康档案 / 安全校验）；
- 底部灰色页脚（关于 / 系统管理）。

保留原有路由跳转：`/login/public`、`/login/professional`、`/login/admin`、`/about`、`/records`。

### 4.3 登录页（公共 / 医生 / 管理员，重写视觉）

- 全屏极浅灰底 + 顶部淡橙光晕；居中白底 24px 圆角卡片、1px 细边、柔和投影；
- BrandLogo 居中 + 端点标识（用户端 / 医生工作台 / 系统管理）+ 标题 + 说明；
- 输入框统一 `.input-clean`；主按钮统一 `.btn-brand` 橙色；
- 错误提示红色浅底；辅助链接灰色、hover 橙色；「返回」图标 + 文案；
- **登录接口、token 存储键（`user_*`/`professional_*`/`admin_*`）、记住密码、跳转逻辑完全未改**。

### 4.4 健康档案 `/records` 主题收口

- `views/Records/constants.ts`：关系/文档状态/时间线来源标签配色重写为「橙色高亮 + 黑白灰层级」，仅保留 parsed/failed 的语义色（绿/红）用于状态可读性；
- 卡片：`glass-panel` 全站变为白底细边卡片，档案内所有 `border-tcm-gold/*` 替换为 `#ececef/#e4e4e7` 中性边框，`bg-white/60~85` 统一为纯白；
- 强调：主按钮（新建家庭/添加成员/应用到档案/保存等）统一橙色；档案完整度、上传进度、健康分进度条橙色渐变；Tab 选中态黑底白字（角色切换）/ 橙色计数角标；
- 头像渐变改为纯黑圆形；首页家庭切换选中态为淡橙底 + 淡橙边；
- 深色模式同步使用深灰面板 + 橙色点缀。

### 4.5 品牌与通用组件

- `components/common/BrandLogo.tsx`：葫芦 SVG 渐变由墨绿/金色改为黑灰渐变 + 橙色印框/腰箍/叶脉，保持图形结构不变；
- `components/common/Toast.tsx`：tcm 成功黑底白字、admin 成功橙底白字（原蓝色），错误红色。

---

## 5. 深色模式

- `html.dark` 下：页面 `#09090b`、面板 `#0f0f11`、边框 `#27272a`、文字 `#fafafa`；
- 橙色点缀保持不变（`#F37021`，弱化为 `#FFA878` 文本）；
- 入口：用户问诊侧栏用户菜单「切换到深色模式」；选择记录在 `localStorage.theme_public`；
- 截图见 `ui-redesign-chat-dark.png`（黑底 + 橙色进度/按钮，布局无破版）；
- 默认浅色：`theme_public` 无值时不再跟随系统，避免部分环境默认深色（仅视觉默认值调整，功能不变）。

---

## 6. 截图

| 文件 | 说明 |
| --- | --- |
| `ui-redesign-landing.png` | 落地页（白底 + 橙色 CTA + 特性卡） |
| `ui-redesign-login-public.png` | 用户登录 |
| `ui-redesign-login-professional.png` | 医生登录 |
| `ui-redesign-login-admin.png` | 管理员登录 |
| `ui-redesign-chat.png` | 用户问诊主界面（浅色） |
| `ui-redesign-chat-dark.png` | 用户问诊主界面（深色模式） |
| `ui-redesign-records.png` | 健康档案首页 |
| `ui-redesign-records-dossier.png` | 成员档案详情（概览） |
| `ui-redesign-records-medical.png` | 成员档案 · 医疗档案 Tab |
| `ui-redesign-models.png` | 模型管理页（回归验证，非重点改版页） |

### 6.1 入口 / 登录

![落地页](ui-redesign-landing.png)

![用户登录](ui-redesign-login-public.png)

![医生登录](ui-redesign-login-professional.png)

![管理员登录](ui-redesign-login-admin.png)

### 6.2 用户问诊

![问诊浅色](ui-redesign-chat.png)

![问诊深色](ui-redesign-chat-dark.png)

### 6.3 健康档案

![档案首页](ui-redesign-records.png)

![档案概览](ui-redesign-records-dossier.png)

![医疗档案](ui-redesign-records-medical.png)

### 6.4 回归页面

![模型管理](ui-redesign-models.png)

> 另：`docs/records-frontend.md` 中引用的 `records-*.png` 已全部按新主题重新截图（家庭首页、7 个 Tab、更新应用前后、登录跳转、入口等 13 张），保持文档截图与当前实现一致。

---

## 7. 验证记录

### 7.1 构建与部署

```powershell
cd D:\DSH\zhongyi\zhongyi-agentic
docker compose -f docker-compose.full.yml build frontend   # ✓ Image ... Built，vite build 成功（2121 modules）
docker compose -f docker-compose.full.yml up -d frontend   # ✓ zhongyi-frontend Up (healthy)
```

仅重建 frontend 容器；backend 未动。

### 7.2 页面可访问性（HTTP 200）

`/`、`/login/public`、`/login/professional`、`/login/admin`、`/public`、`/public/models`、`/records`、`/records/member/{id}` 全部 200，无布局错位。

### 7.3 控制台检查（headless Edge CDP）

对 `/`、`/login/public`、`/public`、`/records`、`/records/member/{id}` 五个页面采集 `Runtime.consoleAPICalled` / `Log.entryAdded`：**未发现 console.error / 未捕获异常**（仅 Tailwind CDN 的官方 production 提示属于既有警告）。

### 7.4 功能回归（CDP 实测）

| 场景 | 结果 |
| --- | --- |
| 落地页点击「用户问诊」 | 跳转 `/login/public` ✓ |
| 登录页填入演示账号并点击「进入」 | 成功登录并跳转 `/public` ✓（登录逻辑未改） |
| 问诊页点击快捷问题卡片 | 消息发送、AI 步骤流式展示、输入框/取消按钮状态正常 ✓ |
| 模型管理页 | 正常打开并渲染模型列表 ✓ |
| 档案页 | 新建家庭 → 添加成员 → 设置默认 → 编辑档案/体检/文档/时间线/应用更新均可用（截图 `records-home-ui-created.png`、`records-dossier-updates-applied.png`） ✓ |

---

## 8. 改动文件

```
frontend/index.html                                   # 设计令牌 + 组件类 + 去纸纹/去金色渐变
frontend/src/styles/index.css                         # 全局 body/selection/focus/滚动条
frontend/src/styles/midcentury.css                    # 旧 mcm 类重写为白底极简
frontend/src/views/Home/LandingPage.tsx               # 重写
frontend/src/views/Public/PublicLoginPage.tsx         # 重写视觉
frontend/src/views/Professional/ProfessionalLoginPage.tsx  # 重写视觉
frontend/src/views/admin/AdminLoginPage.tsx           # 重写视觉
frontend/src/views/Public/PublicRegisterPage.tsx      # 用户注册页去背景图/统一白底 + 橙 CTA（顺带收口）
frontend/src/views/Public/PublicPortal.tsx            # 侧栏/header/欢迎区/气泡/输入框/右侧面板/深色默认
frontend/src/components/common/BrandLogo.tsx          # 品牌色改为黑灰 + 橙
frontend/src/components/common/Toast.tsx              # 成功提示配色
frontend/src/views/Records/constants.ts               # 标签/状态/时间线配色重写
frontend/src/views/Records/RecordsHome.tsx            # 家庭/成员页主题收口
frontend/src/views/Records/MemberDossier.tsx          # 详情页主题收口
frontend/src/views/Records/components/RecordsUI.tsx   # 按钮/输入/卡片/弹窗主题
frontend/src/views/Records/components/RecordsLayout.tsx
frontend/src/views/Records/components/{BasicInfoEditor,ProfileEditor,CheckupsPanel,DocumentsPanel,TimelinePanel,UpdatesPanel}.tsx
docs/ui-redesign.md                                   # 本文档
```

未修改：backend、docker-compose、路由结构、API 模块与接口调用、状态管理逻辑。

---

## 9. 已知限制 / 后续

1. 模型管理页、注册页、医生/管理门户等内容页**仅继承新色板与卡片类**，未做逐页重构；如需彻底统一可继续按本文规范收口。
2. 深色模式为「可用」级别（黑底 + 橙点缀），部分语义色（成功绿/异常红）保留以维持可读性。
3. 响应式沿用原布局（侧栏在窄屏收起、卡片单列），未新增移动端专属交互。
4. Tailwind 使用 CDN 版本（索引页脚本），生产构建虽可用但官方建议改为 PostCSS 构建（既有工程约束，本次未改构建方式）。
