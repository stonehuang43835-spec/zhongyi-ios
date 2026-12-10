# 前端性能优化：路由懒加载与首屏 Bundle（性能-4）

> 任务：task-100（前端路由懒加载/首屏 bundle）
> 范围：仅前端与本文档；不改后端/compose；不新增依赖；Windows + UTF-8。
> 目标：重页面改为 `React.lazy` + `Suspense` 路由级代码分割；图片列表懒加载；主入口 JS 明显下降；所有路由行为/权限不变。

---

## 1. 改动内容

### 1.1 路由级代码分割（`frontend/src/router/index.tsx`）

- 20 个页面组件由静态 `import` 改为 `React.lazy(() => import(...))`：
  `LandingPage / AboutPage / PublicPortal / PublicModelManagementPage / PublicLoginPage / PublicRegisterPage / ProfessionalPortal / ProfessionalLoginPage / ProfessionalRegisterPage / AdminPortal / AdminLoginPage / AdminRegisterPage / RecordsHome / MemberDossier / TongueDatasetsPage / ClinicalConsultationPage / ClinicalPreventivePage / ClinicalMentalPage / EscalationWorkbenchPage / KnowledgeHarvestPage`。
- `<Routes>` 外层包 `<Suspense fallback={<RouteFallback />}>`，fallback 为轻量骨架（品牌色加载圈 + 「加载中…」），不改变布局与权限逻辑；
- 所有路由、`ProtectedRoute` 角色限制、重定向逻辑保持不变。

### 1.2 图片懒加载

图片列表/内容图追加 `loading="lazy" decoding="async"`（不改变布局与样式）：

| 文件 | 图片 |
| --- | --- |
| `views/Tongue/TongueDatasetsPage.tsx` | 数据集样本缩略图网格、样本详情大图 |
| `views/Public/components/PortalMessageItem.tsx` | 消息附件图片列表 |
| `views/Public/components/PortalComposer.tsx` | 附件预览缩略图列表 |

### 1.3 未改动项

- 未新增依赖、未改 `vite.config.ts`、未改后端/compose/nginx 配置；
- 未改动任何页面组件内部逻辑（只新增图片属性）。

---

## 2. 构建产物体积对比

构建命令：`docker compose -f docker-compose.full.yml build frontend`（Vite 6 / Rollup）。

| 项 | 优化前 | 优化后 | 变化 |
| --- | --- | --- | --- |
| **主入口 JS**（`index-*.js`） | **1,434,107 B（约 1.37 MiB）** | **285,950 B（约 279 KiB，gzip 94.43 kB）** | **−1,148,157 B（约 −80.1%）** |
| 构建产物形态 | 单一大文件（所有页面打进 index） | 主入口 + 20 个路由 chunk + 少量共享 chunk | 按路由拆包 |

### 主要 chunk 大小（优化后）

| chunk | 原始大小 | gzip |
| --- | --- | --- |
| `index-*.js`（入口：React/路由/上下文/公共层） | 285.95 kB | 94.43 kB |
| `ProfessionalPortal-*.js` | 289.79 kB | 59.59 kB |
| `PublicPortal-*.js` | 255.34 kB | 77.13 kB |
| `MemberDossier-*.js` | 138.14 kB | 35.02 kB |
| `KnowledgeHarvestPage-*.js` | 65.74 kB | 17.03 kB |
| `iconMap-*.js`（图标映射共享 chunk） | 52.03 kB | 16.22 kB |
| `PublicModelManagementPage-*.js` | 44.58 kB | 11.23 kB |
| `AdminPortal-*.js` | 40.27 kB | 9.42 kB |
| `clinical-*.js`（临床共享） | 38.78 kB | 14.24 kB |
| `TongueDatasetsPage-*.js` | 26.65 kB | 8.34 kB |
| `EscalationWorkbenchPage-*.js` | 25.53 kB | 7.68 kB |
| `RecordsLayout-*.js` | 24.49 kB | 8.04 kB |
| `records-*.js`（档案共享） | 17.03 kB | 5.34 kB |
| `ClinicalConsultationPage-*.js` | 16.86 kB | 6.11 kB |
| `RecordsHome-*.js` | 16.34 kB | 5.95 kB |
| `ClinicalMentalPage-*.js` | 10.57 kB | 3.99 kB |
| `AboutPage-*.js` | 10.25 kB | 4.15 kB |
| `Icons-*.js` | 10.23 kB | 3.12 kB |
| `ClinicalPreventivePage-*.js` | 8.34 kB | 3.83 kB |
| `LandingPage-*.js` | 4.82 kB | 2.02 kB |
| 登录/注册页 chunk | 3.82–5.63 kB | 1.69–2.21 kB |
| CSS | 2.58 kB | — |

首屏 `/` 实际按需加载：入口 285.95 kB + LandingPage 4.82 kB + 公共 Icons/BrandLogo 等共享 chunk（约 13 kB），
不再下载 PublicPortal/ProfessionalPortal/AdminPortal 等重页面（合计约 500+ kB 原始体积）。

---

## 3. 路由验证

HTTP 直连（nginx SPA fallback，均 200）：

`/`、`/about`、`/tongue-datasets`、`/public`、`/records`、`/clinical/consultation`、`/admin`、`/admin/knowledge-harvest`、`/professional/escalations` → **全部 200**。

Edge headless（CDP）实际渲染校验，注入对应角色登录态后逐路由打开并收集 `console.error` / uncaught exception：

| 路由 | 角色 | 渲染 | console.error | exception |
| --- | --- | --- | --- | --- |
| `/` | 游客 | ✅ 落地页 | 0 | 0 |
| `/about` | 游客 | ✅ 关于页 | 0 | 0 |
| `/tongue-datasets` | 游客 | ✅ 舌象数据集 | 0 | 0 |
| `/login/public` | 游客 | ✅ 登录页 | 0 | 0 |
| `/public` | PUBLIC | ✅ 用户问诊门户 | 0 | 0 |
| `/records` | PUBLIC | ✅ 家庭健康档案 | 0 | 0 |
| `/clinical/consultation` | PUBLIC | ✅ 结构化问诊 | 0 | 0 |
| `/clinical/preventive` | PUBLIC | ✅ 预防保健 | 0 | 0 |
| `/clinical/mental` | PUBLIC | ✅ 心理自评 | 0 | 0 |
| `/admin` | ADMIN | ✅ 管理端仪表板 | 0 | 0 |
| `/admin/knowledge-harvest` | ADMIN | ✅ 知识采集工作台 | 0 | 0 |
| `/admin/escalations` | ADMIN | ✅ 升级工单工作台 | 0 | 0 |

12/12 路由渲染正常，**0 console.error、0 uncaught exception**；懒加载 fallback 与路由切换正常。

---

## 4. 文件清单

```
frontend/src/router/index.tsx                        # React.lazy + Suspense + RouteFallback
frontend/src/views/Tongue/TongueDatasetsPage.tsx     # 缩略图/详情图 loading=lazy decoding=async
frontend/src/views/Public/components/PortalMessageItem.tsx  # 附件图 lazy/async
frontend/src/views/Public/components/PortalComposer.tsx     # 附件预览 lazy/async
docs/perf-frontend.md                                # 本文档
```

---

## 5. 回滚方式

1. `frontend/src/router/index.tsx`：把 `lazy(() => import(...))` 定义改回静态 `import`，删除 `<Suspense>` 包裹与 `RouteFallback`（保留路由表不变即可恢复原单包行为）；
2. 图片属性回滚：删除对应 `<img>` 上的 `loading="lazy" decoding="async"`（可选，对功能无影响）；
3. 重新构建并部署：
   ```bash
   docker compose -f docker-compose.full.yml build frontend
   docker compose -f docker-compose.full.yml up -d frontend
   ```
4. 本优化不涉及后端/数据库/配置变更，回滚无需数据操作。

---

## 6. 说明与后续可选优化

- 当前主入口 285.95 kB（gzip 94.43 kB）主要包含 React/ReactDOM、react-router-dom、axios、AuthContext、公共组件与公共 API 封装；
- 后续如需继续降低首屏：可对 `iconMap`/`Icons`、`react-router-dom`、`axios` 增加 `manualChunks` vendor 拆包，或把首屏公共 UI 进一步瘦身；本次未做，以免引入额外配置风险；
- 懒加载 chunk 由 Vite 自动按动态 import 切分，新增页面按同样方式 `lazy` 即可继续拆分；
- 页面级图片懒加载只影响图片下载时机，不改变布局与交互。
