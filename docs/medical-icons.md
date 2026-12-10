# 前端图标医疗化（Medical Icons）

> 任务：task-39｜用户要求：把前端画面图标统一换成医疗/健康语义（"匹配程序的"）
> 范围：只改 frontend 与本文档；不新增依赖（lucide-react 0.562，全部医疗图标已验证存在）；不改布局/文案/交互/接口。
> 方案：重写 `src/components/common/Icons.tsx` 的导出映射（保留 key，调用点少改），关键页面直接使用医疗语义图标。

---

## 1. Icons.tsx 映射表（保留 key，底层替换）

| 原 key | 原图标 | 新图标 | 医疗/健康语义 |
| --- | --- | --- | --- |
| `Edit3` | 铅笔 Edit3 | **PencilLine** | 医疗记录/书写 |
| `BookOpen` | 书本 | **BookHeart** | 医学知识/关于 |
| `MessageSquare` | 聊天气泡 | **MessageCircleHeart** | 医患沟通/会话 |
| `Coffee` | 咖啡杯 | **Salad** | 健康饮食 |
| `FileText` | 文件 | **FileHeart** | 医疗文档/病历 |
| `Package` | 包裹 | **Pill** | 药物/医疗物资 |
| `Settings` | 齿轮 | **SlidersHorizontal** | 健康/模型偏好设置 |
| `Sliders` | 滑杆 | **Gauge** | 健康参数/仪表 |
| `Camera` | 相机 | **ScanFace** | 面色/舌象影像扫描 |
| `Bot` | 机器人 | **HeartPulse** | AI 健康助手 |
| `Zap` | 闪电 | **Sparkles** | 智能能力 |
| `UploadCloud` | 上传云 | **CloudUpload** | 上传医疗文档 |
| `ShieldPlus` | 盾牌+ | 保留 ShieldPlus | 医疗安全/防护 |
| `Activity` / `Brain` / `BrainCircuit` / `Leaf` / `Stethoscope` / `Thermometer` | — | 保留 | 生命体征/画像/思考/本草/问诊/体温 |

新增医疗语义 key（供关键页面直接使用）：
`ClipboardPlus`（开启新诊疗）、`ClipboardList`（医疗档案/任务）、`UserRound`（个人资料）、`FolderHeart`（健康档案）、`ChartLine`（健康趋势）、`Flower2`（中医调养/春季养生）、`HeartHandshake`（待确认更新/医患协作）、`HeartPulse`、`Hospital`、`Search`、`MessageCircleHeart`、`FileHeart`。

保留的通用控件（交互语义而非业务语义，避免歧义）：
`Menu`、`X`、`Check`、`ChevronRight/ChevronDown`、`ExternalLink`、`LogOut`、`Send`、`Mic`、`Paperclip`、`Trash2`、`Plus`、`Sun`、`Moon`、`Image`、`Globe`、`PanelLeft`、`User`、`UserCircle2`、`RefreshCw`、`RotateCcw`。
理由：这些图标表达"关闭/发送/上传/菜单/删除"等通用操作，换成医疗符号会降低可识别性；保留不影响业务语义（任务要求中亦允许保留）。

---

## 2. 关键页面/组件改动

| 位置 | 改动 |
| --- | --- |
| `PortalSidebar` | 开启新诊疗 → `ClipboardPlus`；会话历史 → `MessageCircleHeart`（映射）；关于 → `BookHeart`（映射）；个人资料 → `UserRound`；模型管理 → `BrainCircuit`；健康档案 → `FolderHeart`；底部设置 → `SlidersHorizontal`（映射） |
| `PortalComposer` | Deep Think → `BrainCircuit`；附件/麦克风/发送保留；取消 → `X` |
| `PortalWelcome` | 6 张快捷卡：上火 `Thermometer`、体质 `HeartPulse`、气虚 `Leaf`、春季养生 `Flower2`、失眠 `Moon`、体检报告 `FileHeart`（移除旧 Tcm 插画图标） |
| `MemberDossier` Tabs | 概览 `HeartPulse`、基本信息 `UserRound`、医疗档案 `ClipboardList`、人物画像 `Brain`、健康目标 `Target`、健康趋势 `ChartLine`、体检表 `Stethoscope`、文档 `FileHeart`、时间线 `History`、待确认更新 `HeartHandshake` |
| 档案内容区 | 最近体检 `HeartPulse`、最近文档 `FileHeart`、待确认提示 `HeartHandshake` |
| `CheckupsPanel` | `Activity`→`HeartPulse`、`Building2`→`Hospital` |
| `DocumentsPanel` | `UploadCloud`→`CloudUpload`、`FileText`→`FileHeart` |
| `TrendsPanel` | 所有 `Activity`→`HeartPulse` |
| `GoalsTasksPanel` | `Activity`→`HeartPulse`、`ClipboardCheck`→`ClipboardList`、`FileText`→`FileHeart`、重建目标 `Sparkles`→`HeartHandshake` |
| `PersonaPanel` | `Activity`→`HeartPulse`、`ShieldAlert`→`ShieldPlus`、`MessageCircle`→`MessageCircleHeart`、生活方式 `Sparkles`→`Leaf`、重建画像 `HeartPulse` |
| `UpdatesPanel` | `Sparkles`→`HeartHandshake`、`FileText`→`FileHeart` |
| `LandingPage` | 功能图标 `MessageSquareText`→`HeartHandshake`（配合既有 HeartPulse/Stethoscope/ShieldCheck） |
| `AdminLoginPage` | `Zap`→`ShieldCheck`（管理入口强调安全） |

> 未改布局尺寸/文案/交互逻辑；图标尺寸沿用原 `size`，视觉大小一致。

---

## 3. 截图（docs/）

| 文件 | 说明 |
| --- | --- |
| `medical-icons-before-public.png` / `medical-icons-after-public.png` | 用户 /public：侧栏新诊疗（ClipboardPlus）、会话（MessageCircleHeart）、关于（BookHeart）、欢迎卡医疗图标、输入区 |
| `medical-icons-before-records.png` / `medical-icons-after-records.png` | /records 家庭档案页（图标医疗化） |
| `medical-icons-after-dossier.png` | 成员档案页 Tab 图标（HeartPulse/UserRound/ClipboardList/Brain/Target/ChartLine/Stethoscope/FileHeart/History/HeartHandshake） |
| `medical-icons-before-landing.png` / `medical-icons-after-landing.png` | 落地页（HeartHandshake/HeartPulse/Stethoscope/ShieldCheck） |
| `medical-icons-before-tongue.png` / `medical-icons-after-tongue.png` | 舌象工具页（沿用医疗页面风格，无新增图标） |

---

## 4. 验证

| 项 | 结果 |
| --- | --- |
| 构建 | ✅ `docker compose -f docker-compose.full.yml build frontend` 成功；容器 healthy |
| 页面 | ✅ `/`、`/public`、`/records`、`/records/member/...`、`/login/admin`、`/tongue.html` 正常渲染 |
| 核心交互 | ✅ 开启新诊疗、模型下拉、发送消息/取消生成、左栏折叠、档案「查看档案」、切换档案 Tab（体检表）均正常 |
| 控制台 | ✅ 无 console.error / 未捕获异常（曾发现 `PanelLeft` 漏导入导致白屏，已修复并复测） |
| 视觉 | ✅ /public 侧栏/欢迎区、档案 Tabs、面板与登录页图标均为医疗语义；布局/尺寸无变化 |

**回归范围**：用户问诊（/public 新对话、发送、切模型、折叠侧栏）、档案（/records 首页 → 成员档案 → 体检表等 Tab）、落地页、管理登录页、舌象页；均通过。

---

## 5. 已知限制

1. **通用控件保留**：Menu/X/发送/上传/删除等仍为通用图标（交互语义优先），未强行替换成医疗符号。
2. **少数后台管理页**：AdminPortal 等管理端内部图标由 Icons 映射自动医疗化，但其信息密度高，未逐个改为医疗专属图标（保留可读性）。
3. **TcmPromptIcons**：PortalWelcome 已改用 lucide 医疗图标；旧 `TcmPromptIcons` 文件仍保留（其它历史引用可能继续使用，不影响本任务）。
4. **图标语义**：医疗图标仅表达功能语义（如"会话=医患沟通"），并非诊断/临床符号；不改变原有功能与接口。
5. **未新增依赖**：全部图标来自既有 lucide-react 0.562；未改后端/compose。

---

## 6. 改动文件

```
frontend/src/components/common/Icons.tsx
frontend/src/views/Public/components/PortalSidebar.tsx
frontend/src/views/Public/components/PortalWelcome.tsx
frontend/src/views/Records/MemberDossier.tsx
frontend/src/views/Records/components/CheckupsPanel.tsx
frontend/src/views/Records/components/DocumentsPanel.tsx
frontend/src/views/Records/components/TrendsPanel.tsx
frontend/src/views/Records/components/GoalsTasksPanel.tsx
frontend/src/views/Records/components/PersonaPanel.tsx
frontend/src/views/Records/components/UpdatesPanel.tsx
frontend/src/views/Home/LandingPage.tsx
frontend/src/views/admin/AdminLoginPage.tsx
docs/medical-icons.md
docs/medical-icons-*.png
```


---

## 7. 第二轮全面排查（task-43）

用户反馈仍残留：①顶栏品牌 Logo 的葫芦/杏叶图形；②左栏「关于」书本图标。本轮补充：

- **BrandLogo 重做**：医疗十字 + 心电脉搏线（ECG）+ 橙色渐变圆环，保留「灵动康养云 AI」文字；顶栏/欢迎区中心/登录/注册/落地页/管理端/专业端统一生效；旧葫芦/杏叶 SVG 全部移除；
- **favicon**：新增 `frontend/public/favicon.svg`（同款医疗标识），`index.html` 增加 icon/apple-touch-icon/theme-color；
- **关于**：侧栏「关于」改用 `HeartHandshake`（医患协作），AboutPage 核心功能图标同步医疗化；
- **残留清理**：
  - Provider 兜底 emoji `🤖` → 医疗图标（HeartPulse/BrainCircuit），品牌图片 URL 保留；
  - Agent 步骤 `⟳/✓` 文本字符 → lucide `Loader2`/`Check`；
  - 删除无引用的 `TcmPromptIcons.tsx`（葫芦/卷轴/杏叶自绘插画）；
  - `Users`/`MessageSquareText` 等档案导航图标 → HeartHandshake/MessageCircleHeart；日志中的 ⚠️ 一并清理；
- **全站审计**：新增 `scripts/audit-icons.ps1`（lucide 白名单/emoji/文本符号/内联 SVG/旧 TCM 关键字），当前 72 文件、0 违规 PASS；全量清单见 `docs/icon-audit.md`；
- **截图**：`docs/icon-audit-before/after-*.png`（Logo/关于/欢迎区/登录/records/管理端/落地页放大对比）。

详细映射、允许保留清单与统计见 `docs/icon-audit.md`。
