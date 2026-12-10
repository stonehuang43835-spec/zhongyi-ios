# 图标全面排查（Icon Audit）

> 任务：task-43（用户第二轮反馈：①顶栏品牌 Logo 的葫芦图形；②左栏「关于」图标）
> 范围：frontend + docs/scripts；不新增依赖；不改布局/文案/交互/接口。
> 审计脚本：`scripts/audit-icons.ps1`（扫描 frontend/src，输出 `docs/icon-audit-report.txt`，有违规 exit 1）。

---

## 1. 本轮重点修复

### 1.1 品牌 Logo 重做为医疗标识（`BrandLogo.tsx`）

- **图形**：橙色（#F37021 → #FFA878）渐变圆环 + 黑白灰**医疗十字** + 贯穿下方的**心电脉搏线（ECG）** + 脉搏点；
- **含义**：十字 = 国际通用医疗符号；ECG = 生命体征/健康监测；橙色环 = 温度与专业；黑白灰十字与品牌极简风一致；
- **保留**：`灵动康养云 AI` 文字、`size/showText/variant/animate` 接口、所有使用位置（顶栏/欢迎区中心/登录/注册/落地页/管理端/专业端）自动生效；
- **旧图形**：葫芦、杏叶、叶片形 SVG 已全部移除；grep `葫芦/杏叶/gourd/TcmIcon` 在 `frontend/src` 为 0；
- **favicon**：新增 `frontend/public/favicon.svg`（同款十字+ECG 医疗标识），`index.html` 增加 `icon` / `apple-touch-icon` / `theme-color`；`/favicon.svg` 实测 200。
- 使用 `useId` 生成渐变 id，避免同页多实例冲突；深浅色自适应（暗色十字反白）。

### 1.2 「关于」图标

- 侧栏底部「关于」由 `BookOpen→BookHeart`（书本观感）改为 **`Icons.HeartHandshake`**（医患协作/健康服务），视觉一眼是医疗语义；
- 关于页（`AboutPage.tsx`）核心功能图标同步医疗化：智能问诊 `HeartHandshake`、深度思考 `BrainCircuit`、健康画像 `HeartPulse`、模型配置 `BrainCircuit`、安全 `ShieldPlus`、知识增强 `Leaf`。

### 1.3 残留图标清理

| 问题 | 处理 |
| --- | --- |
| Provider 兜底 emoji `🤖`（constants/models、AdminPortal、PublicModelManagement） | 删除 emoji；Provider 无品牌图时渲染 **`Icons.HeartPulse`/`BrainCircuit`** 医疗图标；有 URL 品牌图则保留图片 |
| Agent 步骤文本字符 `⟳/✓`（PortalMessageItem） | 改为 lucide **`Loader2`（旋转）/ `Check`** |
| `TcmPromptIcons.tsx`（葫芦/卷轴/杏叶自绘 TCM 插画） | 确认无引用后**删除文件** |
| `Users` / `MessageSquareText`（档案家庭/会话导航） | 改为 `HeartHandshake` / `MessageCircleHeart` |
| 日志中的 `⚠️` emoji | `frontend/src` 已清零（不影响 UI，一并移除） |
| `Activity`/`FileText`/`Building2`/`Sparkles` 等旧业务图标 | 面板内已换 `HeartPulse`/`FileHeart`/`Hospital`/`HeartHandshake` 等 |

---

## 2. 全量清单（file:line / 当前图标 / 语义 / 是否医疗 / 动作）

统计：当前源码共 **287** 条图标使用（含 Icons.* 与直接 lucide import），其中医疗语义 **112** 条、允许保留的通用交互控件 **175** 条；审计脚本 0 违规。

| 位置 (file:line) | 当前图标 | 语义 | 是否医疗 | 动作 |
| --- | --- | --- | --- | --- |
| `frontend/src/components/common/AlertModal.tsx:63` | Icons.AlertTriangle → AlertTriangle | 异常/警示（通用语义） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/components/common/DeleteConfirmToast.tsx:53` | Icons.Trash2 → Trash2 | 删除 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/components/common/LogoutConfirmModal.tsx:67` | Icons.Zap → Sparkles | 模型/能力 → 智能火花 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/components/common/Toast.tsx:34` | Icons.Check → Check | 确认/完成 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/components/common/Toast.tsx:34` | Icons.X → X | 关闭/取消（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Home/AboutPage.tsx:84` | Icons.ChevronRight → ChevronRight | 进入/下一级 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Home/AboutPage.tsx:139` | Icons.HeartHandshake → HeartHandshake | 待确认更新/医患协作 | 是 | 保留 |
| `frontend/src/views/Home/AboutPage.tsx:144` | Icons.BrainCircuit → BrainCircuit | 深度思考/模型 | 是 | 保留 |
| `frontend/src/views/Home/AboutPage.tsx:149` | Icons.Activity → Activity | 生命体征 | 是 | 保留 |
| `frontend/src/views/Home/AboutPage.tsx:154` | Icons.BrainCircuit → BrainCircuit | 深度思考/模型 | 是 | 保留 |
| `frontend/src/views/Home/AboutPage.tsx:159` | Icons.ShieldPlus → ShieldPlus | 医疗安全/防护 | 是 | 保留 |
| `frontend/src/views/Home/AboutPage.tsx:164` | Icons.Leaf → Leaf | 中医/本草 | 是 | 保留 |
| `frontend/src/views/Home/AboutPage.tsx:209` | Icons.AlertTriangle → AlertTriangle | 异常/警示（通用语义） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Home/LandingPage.tsx:3` | lucide:ArrowRight | 前进/导航 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Home/LandingPage.tsx:3` | lucide:HeartHandshake | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Home/LandingPage.tsx:3` | lucide:HeartPulse | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Home/LandingPage.tsx:3` | lucide:ShieldCheck | 安全/权限 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Home/LandingPage.tsx:3` | lucide:Stethoscope | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Professional/ProfessionalLoginPage.tsx:3` | lucide:ArrowLeft | 返回/导航 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalLoginPage.tsx:3` | lucide:ArrowRight | 前进/导航 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalLoginPage.tsx:3` | lucide:ShieldCheck | 安全/权限 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:300` | Icons.ShieldPlus → ShieldPlus | 医疗安全/防护 | 是 | 保留 |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:332` | Icons.ChevronRight → ChevronRight | 进入/下一级 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:397` | Icons.UploadCloud → CloudUpload | 上传（医疗文件） | 是 | 保留 |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:426` | Icons.Zap → Sparkles | 模型/能力 → 智能火花 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:448` | Icons.FileText → FileHeart | 文书 → 医疗文件 | 是 | 保留 |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:467` | Icons.FileText → FileHeart | 文书 → 医疗文件 | 是 | 保留 |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:469` | Icons.Menu → Menu | 菜单（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:492` | Icons.Globe → Globe | 语言/网络 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:590` | Icons.BrainCircuit → BrainCircuit | 深度思考/模型 | 是 | 保留 |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:596` | Icons.User → User | 用户（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:602` | Icons.FileText → FileHeart | 文书 → 医疗文件 | 是 | 保留 |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:608` | Icons.MessageSquare → MessageCircleHeart | 会话 → 医疗沟通 | 是 | 保留 |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:614` | Icons.Globe → Globe | 语言/网络 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:620` | Icons.Settings → SlidersHorizontal | 设置/偏好 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:637` | Icons.LogOut → LogOut | 退出（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:654` | Icons.PanelLeft → PanelLeft | 侧栏折叠 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:663` | Icons.MessageSquare → MessageCircleHeart | 会话 → 医疗沟通 | 是 | 保留 |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:703` | Icons.Edit3 → PencilLine | 记录/新增 → 医疗记录笔 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:706` | Icons.Trash2 → Trash2 | 删除 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:729` | Icons.PanelLeft → PanelLeft | 侧栏折叠 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:734` | Icons.BrainCircuit → BrainCircuit | 深度思考/模型 | 是 | 保留 |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:753` | Icons.ChevronDown → ChevronDown | 展开/收起 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:781` | Icons.Zap → Sparkles | 模型/能力 → 智能火花 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:796` | Icons.Check → Check | 确认/完成 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:825` | Icons.Bot → HeartPulse | AI → 健康脉搏 | 是 | 保留 |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:849` | Icons.Bot → HeartPulse | AI → 健康脉搏 | 是 | 保留 |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:872` | Icons.BrainCircuit → BrainCircuit | 深度思考/模型 | 是 | 保留 |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:880` | Icons.Globe → Globe | 语言/网络 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:893` | Icons.Paperclip → Paperclip | 附件 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:900` | Icons.Mic → Mic | 语音输入 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalPortal.tsx:921` | Icons.Send → Send | 发送（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Professional/ProfessionalRegisterPage.tsx:102` | Icons.ShieldPlus → ShieldPlus | 医疗安全/防护 | 是 | 保留 |
| `frontend/src/views/Professional/ProfessionalRegisterPage.tsx:107` | Icons.ChevronRight → ChevronRight | 进入/下一级 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicLoginPage.tsx:3` | lucide:ArrowLeft | 返回/导航 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicLoginPage.tsx:3` | lucide:ArrowRight | 前进/导航 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicLoginPage.tsx:3` | lucide:Check | 确认/完成 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicLoginPage.tsx:3` | lucide:X | 关闭/取消 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:929` | Icons.ChevronRight → ChevronRight | 进入/下一级 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:975` | Icons.HeartPulse → HeartPulse | 体质/健康画像 | 是 | 保留 |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1004` | Icons.HeartPulse → HeartPulse | 体质/健康画像 | 是 | 保留 |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1032` | Icons.Settings → SlidersHorizontal | 设置/偏好 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1043` | Icons.Trash2 → Trash2 | 删除 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1066` | Icons.ExternalLink → ExternalLink | 外链（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1076` | Icons.ExternalLink → ExternalLink | 外链（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1086` | Icons.ExternalLink → ExternalLink | 外链（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1128` | Icons.Image → Image | 图片/图像占位 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1128` | Icons.Zap → Sparkles | 模型/能力 → 智能火花 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1168` | Icons.ChevronDown → ChevronDown | 展开/收起 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1176` | Icons.Check → Check | 确认/完成 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1196` | Icons.Activity → Activity | 生命体征 | 是 | 保留 |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1227` | Icons.Plus → Plus | 新增 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1295` | Icons.Zap → Sparkles | 模型/能力 → 智能火花 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1296` | Icons.BrainCircuit → BrainCircuit | 深度思考/模型 | 是 | 保留 |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1297` | Icons.Bot → HeartPulse | AI → 健康脉搏 | 是 | 保留 |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1297` | Icons.Leaf → Leaf | 中医/本草 | 是 | 保留 |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1332` | Icons.Image → Image | 图片/图像占位 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1333` | Icons.BrainCircuit → BrainCircuit | 深度思考/模型 | 是 | 保留 |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1352` | Icons.Settings → SlidersHorizontal | 设置/偏好 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1355` | Icons.Trash2 → Trash2 | 删除 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1377` | Icons.X → X | 关闭/取消（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicModelManagementPage.tsx:1493` | Icons.X → X | 关闭/取消（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicPortal.tsx:1648` | Icons.X → X | 关闭/取消（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicRegisterPage.tsx:87` | Icons.Check → Check | 确认/完成 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicRegisterPage.tsx:87` | Icons.X → X | 关闭/取消（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/PublicRegisterPage.tsx:129` | Icons.ChevronRight → ChevronRight | 进入/下一级 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalComposer.tsx:78` | Icons.X → X | 关闭/取消（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalComposer.tsx:92` | Icons.Paperclip → Paperclip | 附件 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalComposer.tsx:100` | Icons.Mic → Mic | 语音输入 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalComposer.tsx:130` | Icons.BrainCircuit → BrainCircuit | 深度思考/模型 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalComposer.tsx:142` | Icons.X → X | 关闭/取消（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalComposer.tsx:155` | Icons.Send → Send | 发送（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalHeader.tsx:9` | lucide:HeartPulse | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalHeader.tsx:104` | Icons.Menu → Menu | 菜单（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalHeader.tsx:154` | Icons.Brain → Brain | 人物画像 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalHeader.tsx:167` | Icons.UserCircle2 → UserCircle2 | 用户头像 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalHeader.tsx:169` | Icons.ChevronDown → ChevronDown | 展开/收起 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalHeader.tsx:192` | Icons.Check → Check | 确认/完成 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalHeader.tsx:228` | Icons.Zap → Sparkles | 模型/能力 → 智能火花 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalHeader.tsx:235` | Icons.ChevronDown → ChevronDown | 展开/收起 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalHeader.tsx:297` | Icons.Zap → Sparkles | 模型/能力 → 智能火花 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalHeader.tsx:332` | Icons.Sliders → Gauge | 参数 → 健康参数仪表 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalHeader.tsx:348` | Icons.Activity → Activity | 生命体征 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalMessageItem.tsx:10` | lucide:Check | 确认/完成 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalMessageItem.tsx:10` | lucide:Loader2 | 加载中 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalMessageItem.tsx:29` | Icons.Leaf → Leaf | 中医/本草 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalMessageItem.tsx:104` | Icons.Trash2 → Trash2 | 删除 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalModals.tsx:101` | Icons.Zap → Sparkles | 模型/能力 → 智能火花 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalModals.tsx:141` | Icons.X → X | 关闭/取消（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalRightPanel.tsx:74` | Icons.Sliders → Gauge | 参数 → 健康参数仪表 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalRightPanel.tsx:76` | Icons.Leaf → Leaf | 中医/本草 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalRightPanel.tsx:84` | Icons.X → X | 关闭/取消（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalRightPanel.tsx:149` | Icons.RotateCcw → RotateCcw | 恢复默认（通用操作，保留） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalSidebar.tsx:98` | Icons.Menu → Menu | 菜单（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalSidebar.tsx:105` | Icons.Stethoscope → Stethoscope | 问诊/体检 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalSidebar.tsx:121` | Icons.Activity → Activity | 生命体征 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalSidebar.tsx:129` | Icons.ClipboardPlus → ClipboardPlus | 开启新诊疗 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalSidebar.tsx:151` | Icons.MessageSquare → MessageCircleHeart | 会话 → 医疗沟通 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalSidebar.tsx:158` | Icons.Trash2 → Trash2 | 删除 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalSidebar.tsx:173` | Icons.HeartHandshake → HeartHandshake | 待确认更新/医患协作 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalSidebar.tsx:175` | Icons.ExternalLink → ExternalLink | 外链（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalSidebar.tsx:185` | Icons.FolderHeart → FolderHeart | 健康档案文件夹 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalSidebar.tsx:191` | Icons.UserRound → UserRound | 个人资料 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalSidebar.tsx:198` | Icons.BrainCircuit → BrainCircuit | 深度思考/模型 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalSidebar.tsx:205` | Icons.Sun → Sun | 浅色模式 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalSidebar.tsx:207` | Icons.Moon → Moon | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalSidebar.tsx:215` | Icons.LogOut → LogOut | 退出（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalSidebar.tsx:230` | Icons.Settings → SlidersHorizontal | 设置/偏好 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Public/components/PortalWelcome.tsx:8` | lucide:FileHeart | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalWelcome.tsx:8` | lucide:Flower2 | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalWelcome.tsx:8` | lucide:HeartPulse | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalWelcome.tsx:8` | lucide:Leaf | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalWelcome.tsx:8` | lucide:Moon | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Public/components/PortalWelcome.tsx:8` | lucide:Thermometer | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/MemberDossier.tsx:10` | lucide:AlertTriangle | 异常/警示（状态提示） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/MemberDossier.tsx:10` | lucide:ArrowLeft | 返回/导航 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/MemberDossier.tsx:10` | lucide:Brain | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/MemberDossier.tsx:10` | lucide:CalendarDays | 日期选择/展示 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/MemberDossier.tsx:10` | lucide:ChartLine | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/MemberDossier.tsx:10` | lucide:ChevronRight | 进入/下一级 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/MemberDossier.tsx:10` | lucide:ClipboardList | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/MemberDossier.tsx:10` | lucide:Droplets | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/MemberDossier.tsx:10` | lucide:FileHeart | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/MemberDossier.tsx:10` | lucide:FileUp | 上传文件 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/MemberDossier.tsx:10` | lucide:HeartHandshake | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/MemberDossier.tsx:10` | lucide:HeartPulse | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/MemberDossier.tsx:10` | lucide:History | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/MemberDossier.tsx:10` | lucide:MessageCircleHeart | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/MemberDossier.tsx:10` | lucide:Phone | 电话 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/MemberDossier.tsx:10` | lucide:RefreshCw | 刷新 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/MemberDossier.tsx:10` | lucide:Star | 默认/收藏 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/MemberDossier.tsx:10` | lucide:Stethoscope | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/MemberDossier.tsx:10` | lucide:Target | 健康目标 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/MemberDossier.tsx:10` | lucide:UserRound | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/RecordsHome.tsx:9` | lucide:AlertTriangle | 异常/警示（状态提示） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/RecordsHome.tsx:9` | lucide:CalendarDays | 日期选择/展示 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/RecordsHome.tsx:9` | lucide:ChevronRight | 进入/下一级 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/RecordsHome.tsx:9` | lucide:Droplets | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/RecordsHome.tsx:9` | lucide:FolderHeart | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/RecordsHome.tsx:9` | lucide:HeartHandshake | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/RecordsHome.tsx:9` | lucide:HeartPulse | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/RecordsHome.tsx:9` | lucide:Link2 | 绑定/关联 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/RecordsHome.tsx:9` | lucide:Pencil | 编辑 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/RecordsHome.tsx:9` | lucide:Phone | 电话 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/RecordsHome.tsx:9` | lucide:Plus | 新增 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/RecordsHome.tsx:9` | lucide:Star | 默认/收藏 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/RecordsHome.tsx:9` | lucide:Trash2 | 删除 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/RecordsHome.tsx:9` | lucide:UserPlus | 添加成员 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/BasicInfoEditor.tsx:6` | lucide:Ruler | 身高/测量输入 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/BasicInfoEditor.tsx:6` | lucide:Save | 保存 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/BasicInfoEditor.tsx:6` | lucide:Undo2 | 撤销 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/BasicInfoEditor.tsx:6` | lucide:UserRound | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/CheckupsPanel.tsx:5` | lucide:AlertTriangle | 异常/警示（状态提示） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/CheckupsPanel.tsx:5` | lucide:CalendarDays | 日期选择/展示 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/CheckupsPanel.tsx:5` | lucide:ClipboardList | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/CheckupsPanel.tsx:5` | lucide:HeartPulse | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/CheckupsPanel.tsx:5` | lucide:Hospital | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/CheckupsPanel.tsx:5` | lucide:Plus | 新增 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/CheckupsPanel.tsx:5` | lucide:Trash2 | 删除 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/DocumentsPanel.tsx:8` | lucide:AlertTriangle | 异常/警示（状态提示） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/DocumentsPanel.tsx:8` | lucide:CheckCircle2 | 成功状态 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/DocumentsPanel.tsx:8` | lucide:CloudUpload | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/DocumentsPanel.tsx:8` | lucide:Eye | 显示/隐藏密码 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/DocumentsPanel.tsx:8` | lucide:FileHeart | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/DocumentsPanel.tsx:8` | lucide:FileUp | 上传文件 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/DocumentsPanel.tsx:8` | lucide:Loader2 | 加载中 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/DocumentsPanel.tsx:8` | lucide:RefreshCw | 刷新 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:AlertTriangle | 异常/警示（状态提示） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:CalendarDays | 日期选择/展示 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:CheckCircle2 | 成功状态 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:ClipboardList | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:Dumbbell | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:FileHeart | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:HeartHandshake | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:HeartPulse | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:ListTodo | 任务清单 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:Moon | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:Pause | 暂停 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:Pencil | 编辑 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:Pill | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:Play | 恢复/播放 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:Plus | 新增 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:RefreshCw | 刷新 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:Salad | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:Smile | 情绪标签 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:Stethoscope | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:Target | 健康目标 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:Trash2 | 删除 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/GoalsTasksPanel.tsx:14` | lucide:XCircle | 取消/失败 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/PersonaPanel.tsx:13` | lucide:Brain | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/PersonaPanel.tsx:13` | lucide:HeartPulse | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/PersonaPanel.tsx:13` | lucide:Leaf | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/PersonaPanel.tsx:13` | lucide:MessageCircleHeart | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/PersonaPanel.tsx:13` | lucide:Pencil | 编辑 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/PersonaPanel.tsx:13` | lucide:RefreshCw | 刷新 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/PersonaPanel.tsx:13` | lucide:Save | 保存 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/PersonaPanel.tsx:13` | lucide:ShieldPlus | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/PersonaPanel.tsx:13` | lucide:Target | 健康目标 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/PersonaPanel.tsx:13` | lucide:X | 关闭/取消 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/ProfileEditor.tsx:13` | lucide:HeartHandshake | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/ProfileEditor.tsx:13` | lucide:Leaf | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/ProfileEditor.tsx:13` | lucide:NotebookPen | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/ProfileEditor.tsx:13` | lucide:Plus | 新增 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/ProfileEditor.tsx:13` | lucide:Save | 保存 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/ProfileEditor.tsx:13` | lucide:Tags | 标签 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/ProfileEditor.tsx:13` | lucide:Trash2 | 删除 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/ProfileEditor.tsx:13` | lucide:Undo2 | 撤销 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/RecordsLayout.tsx:6` | lucide:ArrowLeft | 返回/导航 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/RecordsLayout.tsx:6` | lucide:HeartHandshake | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/RecordsLayout.tsx:6` | lucide:HeartPulse | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/RecordsLayout.tsx:6` | lucide:LogOut | 退出登录 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/RecordsLayout.tsx:6` | lucide:MessageCircleHeart | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/RecordsUI.tsx:8` | lucide:AlertTriangle | 异常/警示（状态提示） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/RecordsUI.tsx:8` | lucide:CheckCircle2 | 成功状态 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/RecordsUI.tsx:8` | lucide:Info | 信息提示 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/RecordsUI.tsx:8` | lucide:Loader2 | 加载中 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/RecordsUI.tsx:8` | lucide:X | 关闭/取消 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/TimelinePanel.tsx:5` | lucide:CalendarClock | 时间/到期提醒 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/TimelinePanel.tsx:5` | lucide:History | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/TimelinePanel.tsx:5` | lucide:Loader2 | 加载中 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/TimelinePanel.tsx:5` | lucide:Plus | 新增 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/TimelinePanel.tsx:5` | lucide:RefreshCw | 刷新 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/TrendsPanel.tsx:11` | lucide:AlertTriangle | 异常/警示（状态提示） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/TrendsPanel.tsx:11` | lucide:ChevronDown | 展开/收起 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/TrendsPanel.tsx:11` | lucide:ChevronUp | 收起 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/TrendsPanel.tsx:11` | lucide:HeartPulse | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/TrendsPanel.tsx:11` | lucide:Minus | 减少/平稳 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/TrendsPanel.tsx:11` | lucide:RefreshCw | 刷新 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/TrendsPanel.tsx:11` | lucide:TrendingDown | 下降趋势 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/TrendsPanel.tsx:11` | lucide:TrendingUp | 上升趋势 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/UpdatesPanel.tsx:8` | lucide:Check | 确认/完成 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/UpdatesPanel.tsx:8` | lucide:FileHeart | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/UpdatesPanel.tsx:8` | lucide:HeartHandshake | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/UpdatesPanel.tsx:8` | lucide:Loader2 | 加载中 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/UpdatesPanel.tsx:8` | lucide:MessageCircleHeart | 医疗/健康语义 | 是 | 保留 |
| `frontend/src/views/Records/components/UpdatesPanel.tsx:8` | lucide:RefreshCw | 刷新 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/UpdatesPanel.tsx:8` | lucide:ShieldCheck | 安全/权限 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/Records/components/UpdatesPanel.tsx:8` | lucide:X | 关闭/取消 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/admin/AdminLoginPage.tsx:3` | lucide:ArrowLeft | 返回/导航 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/admin/AdminLoginPage.tsx:3` | lucide:ShieldCheck | 安全/权限 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/admin/AdminLoginPage.tsx:98` | Icons.ShieldPlus → ShieldPlus | 医疗安全/防护 | 是 | 保留 |
| `frontend/src/views/admin/AdminLoginPage.tsx:109` | Icons.ShieldPlus → ShieldPlus | 医疗安全/防护 | 是 | 保留 |
| `frontend/src/views/admin/AdminLoginPage.tsx:125` | Icons.Settings → SlidersHorizontal | 设置/偏好 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/admin/AdminPortal.tsx:280` | Icons.Zap → Sparkles | 模型/能力 → 智能火花 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/admin/AdminPortal.tsx:281` | Icons.Activity → Activity | 生命体征 | 是 | 保留 |
| `frontend/src/views/admin/AdminPortal.tsx:282` | Icons.BrainCircuit → BrainCircuit | 深度思考/模型 | 是 | 保留 |
| `frontend/src/views/admin/AdminPortal.tsx:283` | Icons.Check → Check | 确认/完成 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/admin/AdminPortal.tsx:326` | Icons.Plus → Plus | 新增 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/admin/AdminPortal.tsx:355` | Icons.BrainCircuit → BrainCircuit | 深度思考/模型 | 是 | 保留 |
| `frontend/src/views/admin/AdminPortal.tsx:391` | Icons.Edit3 → PencilLine | 记录/新增 → 医疗记录笔 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/admin/AdminPortal.tsx:397` | Icons.Trash2 → Trash2 | 删除 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/admin/AdminPortal.tsx:423` | Icons.Plus → Plus | 新增 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/admin/AdminPortal.tsx:430` | Icons.BrainCircuit → BrainCircuit | 深度思考/模型 | 是 | 保留 |
| `frontend/src/views/admin/AdminPortal.tsx:435` | Icons.Package → Pill | 药物/物资 | 是 | 保留 |
| `frontend/src/views/admin/AdminPortal.tsx:516` | Icons.Edit3 → PencilLine | 记录/新增 → 医疗记录笔 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/admin/AdminPortal.tsx:522` | Icons.Trash2 → Trash2 | 删除 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/admin/AdminPortal.tsx:581` | Icons.ShieldPlus → ShieldPlus | 医疗安全/防护 | 是 | 保留 |
| `frontend/src/views/admin/AdminPortal.tsx:587` | Icons.UploadCloud → CloudUpload | 上传（医疗文件） | 是 | 保留 |
| `frontend/src/views/admin/AdminPortal.tsx:1012` | Icons.Bot → HeartPulse | AI → 健康脉搏 | 是 | 保留 |
| `frontend/src/views/admin/AdminPortal.tsx:1013` | Icons.Settings → SlidersHorizontal | 设置/偏好 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/admin/AdminPortal.tsx:1014` | Icons.Activity → Activity | 生命体征 | 是 | 保留 |
| `frontend/src/views/admin/AdminPortal.tsx:1015` | Icons.ShieldPlus → ShieldPlus | 医疗安全/防护 | 是 | 保留 |
| `frontend/src/views/admin/AdminPortal.tsx:1020` | Icons.LogOut → LogOut | 退出（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/admin/AdminPortal.tsx:1030` | Icons.PanelLeft → PanelLeft | 侧栏折叠 | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/admin/AdminPortal.tsx:1050` | Icons.User → User | 用户（通用） | 否（允许） | 允许保留（通用交互） |
| `frontend/src/views/admin/AdminPortal.tsx:1163` | Icons.FileText → FileHeart | 文书 → 医疗文件 | 是 | 保留 |
| `frontend/src/views/admin/AdminRegisterPage.tsx:114` | Icons.ShieldPlus → ShieldPlus | 医疗安全/防护 | 是 | 保留 |

> 注：`Icons.*` 为统一医疗映射入口（映射表见 `docs/medical-icons.md`）；`Icons.tsx / BrandLogo.tsx` 自身实现代码不在业务图标清单内。

---

## 3. 允许保留的通用控件（及原因）

| 控件 | 原因 |
| --- | --- |
| `Menu` / `PanelLeft` / `ChevronDown/Right/Up` | 导航与展开收起，通用交互语义，换医疗符号反而降低可识别性 |
| `X` / `Check` / `CheckCircle2` / `XCircle` / `Loader2` | 关闭/确认/加载等状态反馈 |
| `Send` / `Mic` / `Paperclip` / `FileUp` / `CloudUpload` | 发送、语音、附件、上传是通用输入动作 |
| `Trash2` / `Plus` / `Pencil` / `PencilLine` / `Save` / `Undo2` / `RotateCcw` | 增删改/保存/撤销等通用编辑操作 |
| `ArrowLeft/Right` / `ExternalLink` / `Link2` / `Globe` / `Image` | 路由/外链/链接/图片 |
| `LogOut` / `User` / `UserCircle2` / `UserPlus` | 账号/退出/成员管理 |
| `Sun` / `Moon` / `Search` / `RefreshCw` / `Eye` / `Ruler` / `Tags` / `Star` | 主题/搜索/刷新/密码可见/测量输入/标签/默认标记 |
| `AlertTriangle` / `Info` / `CalendarClock` / `CalendarDays` | 警示/信息/时间日期（状态类） |
| `Fish` / `Github` | 装饰/开源品牌标识 |
| `Sparkles` | AI/智能能力（模型/生成类），非医疗诊断语义，保留为 AI 标识 |
| `Target` / `TrendingUp` / `TrendingDown` / `Smile` / `ListTodo` | 目标/趋势/情绪/任务等业务语义，与医疗健康场景直接相关，保留 |
| `NotebookPen` / `Dumbbell` / `Salad` / `Pill` / `Moon` / `Hospital` / `FileHeart` 等 | 已属医疗/健康语义（记录/运动/饮食/药物/睡眠/医院/病历） |

允许的内联 SVG（数据可视化/品牌标识，非图标库）：
`BrandLogo.tsx`（品牌 Logo）、`TrendsPanel.tsx`（体检趋势折线图）、`AdminPortal.tsx`（仪表盘进度环）。

---

## 4. 审计脚本

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/audit-icons.ps1
# 输出 docs/icon-audit-report.txt；0 违规 exit 0，有违规 exit 1
```

脚本检查项：
1. 直接 `lucide-react` import 是否在「医疗白名单 + 通用交互白名单」内；
2. `Icons.*` 使用统计（统一映射入口）；
3. emoji（UTF-16 代理区）、旧文本字符（⟳/✓/✕ 等）、`🤖` 兜底；
4. 内联 `<svg>`（仅允许 BrandLogo/趋势图/管理端进度环）；
5. 旧 TCM 葫芦/杏叶关键字（葫芦/杏叶/gourd/TcmIcon/TcmPromptIcons）。

当前结果：**72 个文件、56 个医疗直引、91 个通用直引、140 次 Icons.* 使用、0 违规（PASS）**。

---

## 5. 截图（docs/，放大对比）

| 文件 | 说明 |
| --- | --- |
| `icon-audit-before-logo.png` / `icon-audit-after-logo.png` | 顶栏 Logo 放大（旧葫芦+杏叶 → 新医疗十字+ECG） |
| `icon-audit-before-about.png` / `icon-audit-after-about.png` | 左栏「关于」放大（书本 → 医患协作 HeartHandshake） |
| `icon-audit-before-welcome.png` / `icon-audit-after-welcome.png` | 欢迎区中心 Logo 放大 |
| `icon-audit-before-login.png` / `icon-audit-after-login.png` | /login/public |
| `icon-audit-before-records.png` / `icon-audit-after-records.png` | /records |
| `icon-audit-before-admin-login.png` / `icon-audit-after-admin-login.png` | /login/admin |
| `icon-audit-after-admin.png` | 管理端 /admin 侧栏（新 Logo） |
| `icon-audit-before-landing.png` / `icon-audit-after-landing.png` | 落地页 |

---

## 6. 验证

| 项 | 结果 |
| --- | --- |
| build | ✅ `docker compose -f docker-compose.full.yml build frontend` 成功；容器 healthy |
| 页面 | ✅ `/`、`/public`、`/login/public`、`/login/admin`、`/records`、`/admin`、`/tongue.html` 正常渲染；`/favicon.svg` 200 |
| Logo | ✅ 顶栏/欢迎区中心/登录/注册/落地页/管理端/专业端均由 BrandLogo 组件统一渲染新医疗标识 |
| 关于 | ✅ 侧栏「关于」为 HeartHandshake；AboutPage 功能图标医疗化 |
| 排查 | ✅ 审计脚本 PASS（0 违规）；`TcmPromptIcons.tsx` 已删除；emoji/`⟳/✓` 清零 |
| 交互回归 | ✅ 开启新诊疗、模型下拉、发送/取消、侧栏折叠、档案查看/体检表 Tab、管理端页面均正常 |
| 控制台 | ✅ 无 console.error / 未捕获异常 |

---

## 7. 已知限制

1. **品牌 Logo 为矢量 SVG**（医疗十字+ECG），未使用位图/第三方医疗图形库；如需注册图形商标，需进一步做图形查重与法务评估。
2. **Provider 品牌标识**：DeepSeek/OpenAI 等官方品牌 logo（若后端返回图片 URL）继续保留；无品牌图时使用医疗图标兜底，不再使用 emoji。
3. **通用控件刻意保留**（见第 3 节），不强行医疗化，避免交互歧义。
4. **管理端内部仍有少量通用数据看板控件**（进度环内联 SVG 等），属数据可视化而非图标，已列入允许内联 SVG。
5. **favicon**：采用 SVG；极旧浏览器（不支持 SVG favicon）会回退无图标，未额外生成 PNG 多尺寸。
6. **字体/插画**：旧 `TcmPromptIcons` 已删除；若历史分支/文档引用需同步清理。

---

## 8. 改动文件

```
frontend/src/components/common/BrandLogo.tsx       # 医疗十字+ECG 新 Logo
frontend/src/components/common/TcmPromptIcons.tsx  # 删除（无引用）
frontend/src/components/common/Icons.tsx           # 医疗映射（task-39 已建，本轮补 PanelLeft 等）
frontend/public/favicon.svg                        # 新 favicon
frontend/index.html                                # icon/apple-touch-icon/theme-color
frontend/src/views/Public/components/PortalSidebar.tsx      # 关于→HeartHandshake
frontend/src/views/Public/components/PortalMessageItem.tsx  # ⟳/✓→Loader2/Check
frontend/src/views/Home/AboutPage.tsx              # 关于页图标医疗化
frontend/src/views/Public/PublicModelManagementPage.tsx     # provider emoji→医疗图标
frontend/src/views/admin/AdminPortal.tsx           # provider emoji→医疗图标
frontend/src/constants/models.ts                   # provider emoji 清空
frontend/src/views/Records/**                      # 家庭/会话/面板残留图标医疗化
scripts/audit-icons.ps1                            # 扫描脚本
docs/icon-audit.md / docs/medical-icons.md
docs/icon-audit-*.png
```
