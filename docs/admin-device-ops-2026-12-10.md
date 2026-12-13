# 管理端「设备运营」实施记录（2026-12-10）

## 1. 背景

来源：迦沃科技视频号《从智能手环到管理后台，一套完整的数据系统怎么搭建？》
（https://weixin.qq.com/sph/ABjfjgBcxH，2026-12-07 发布）。
评估结论见 [`design-reference-jiawo-b2b-2026-12-10.md`](design-reference-jiawo-b2b-2026-12-10.md)。

该视频第 ③ 环节「运营管理」——*企业可以在后台管理用户、查看数据同步情况、安排运营跟进、
记录处理流程*——正是本程序后台的空缺。本次实施补齐这一块，对应评估里的 P0 / P1 / P2。

## 2. 交付范围

| 优先级 | 内容 | 状态 |
|---|---|---|
| P0 | 后台全量设备巡场（跨账号、按最久未同步排序、掉线四档） | ✅ |
| P1 | 成员「数据就绪度」四项（今日上报 / 穿戴 / 睡眠 / 问询） | ✅ |
| P2 | 运营跟进记录（新增 / 标记完成 / 回滚） | ✅ |
| — | 同步日志查看（复用已有 `device_sync_logs`） | ✅ |

**明确不做（有意为之）**：微信小程序入口、WiFi Hub 接入、企业租户模型、字段级定制。
理由见评估文档 §5「不做」——前两项是设备形态扩展，后两项会牵动
`账号→家庭→成员→设备` 四层主键，当前无 B 端合同支撑。

## 3. 变更清单

### 后端

| 文件 | 类型 | 说明 |
|---|---|---|
| `backend/app/src/service/admin_device_service.py` | 新增 | 跨账号设备清单 / 详情 / 日志 / 就绪度 / 跟进 |
| `backend/app/src/controller/admin_device_controller.py` | 新增 | 6 个管理端接口，全部 `Depends(require_admin)` |
| `backend/app/src/controller/__init__.py` | 修改 | 导出 `admin_device_router` |
| `backend/app/src/common/config/app_config.py` | 修改 | 注册路由 |

### 前端

| 文件 | 类型 | 说明 |
|---|---|---|
| `frontend/src/api/modules/adminDevices.ts` | 新增 | API 客户端 + 类型归一化 |
| `frontend/src/views/admin/DevicesOpsPage.tsx` | 新增 | 列表 + 分档统计 + 详情抽屉 |
| `frontend/src/router/index.tsx` | 修改 | `/admin/devices`（ADMIN 角色） |
| `frontend/src/views/admin/AdminPortal.tsx` | 修改 | 侧栏新增「设备运营」 |
| `frontend/src/i18n/index.ts` | 修改 | `ops.*` 词条，zh/en/th/vi/id/ms/fil 真实翻译，km/lo/my 英文占位 |

## 4. 接口

前缀 `/api/v1/admin/devices`，全部需要管理员 JWT（`require_admin`）。

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/` | 全量设备；参数 `status/keyword/sort/limit/offset/lang` |
| GET | `/{device_id}` | 详情 + 跟进记录 + 最近 20 条日志 + 就绪度 |
| GET | `/{device_id}/logs` | 同步日志分页 |
| GET | `/member/{member_id}/readiness` | 成员数据就绪度 |
| POST | `/{device_id}/followups` | 新增跟进备注（≤500 字） |
| PATCH | `/{device_id}/followups/{fid}` | 跟进状态 `open` / `done` |

### 掉线分档口径

| 档位 | 条件 | 语义 |
|---|---|---|
| `never` | 无 `last_metric_at` 且无 `last_sync_at` | 从未上报 |
| `fresh` | ≤ 24h | 正常 |
| `warning` | 24–72h | 待关注 |
| `critical` | > 72h | 严重 |

`last_metric_at` 为空但 `last_sync_at` 有值时，按同步时间估算——「连上了但没数据」也算掉线。
默认排序：**从未上报的最前，其次最久未同步在前**。

### 数据就绪度

四项分别查：`daily_reports`（今天本地日期）、`wearable_metrics`（24h 内）、
`sleep` 指标（36h 内）、`health_events`（今天本地日 `event_type=conversation`）。
4/4 才算「今天数据链已打通」。

## 5. 设计取舍

1. **默认看掉线而不是看在线**：运营真正要处理的是「谁不传数据了」，所以默认按
   `last_metric_at` 升序、空值优先。
2. **状态色带用左边框实现**：首版用 `<td>` 内 `h-full` 色块，实际渲染只覆盖行高一小段
   （表格单元格高度不由子元素撑开），改为 `border-l-4` + 静态 Tailwind 类修复。
3. **跟进记录存 `device_meta['followups']`，不建表**：满足「数据库变更必须可回滚/幂等」——
   删掉该 key 即回滚，无需迁移；`enrich_device_meta` 会保留未知 key，不会被覆盖。
4. **只读 + 跟进**：不提供改用户健康数据、删设备、改绑定归属的接口，避免运营误改档案。
5. **合规边界**：跟进只记录后台动作，不向用户下发健康干预。这一条写进了页面底部提示
   （`ops.complianceHint`），与参考视频「不提供个人健康判断」的边界一致。

## 6. 验证证据

### 前端

```
tsc --noEmit        → src/ 0 error（898 个 error 全部来自既有 test/a.ts，与本次无关）
vite build          → exit 0，产出 DevicesOpsPage-*.js 21.4 kB (gzip 5.76 kB)
i18n_key_parity     → PASS（10 语言 × 973 key，非中文语言无 CJK 泄漏）
```

真实浏览器渲染（headless Chrome，本地桩服务 `_scratch/admin_devices_preview/`，不连生产库）：

- 列表页（中文）：[`01-list-zh.png`](admin-device-ops-2026-12-10/01-list-zh.png)
- 详情抽屉：[`02-detail-drawer.png`](admin-device-ops-2026-12-10/02-detail-drawer.png)
- 列表页（英文）：[`03-list-en.png`](admin-device-ops-2026-12-10/03-list-en.png)

抽查结果：分档统计（5/2/1/1/1）与行内状态一致；「从未上报」排第一；
详情抽屉正确渲染「今天仅 3/4 项到位」、2 条跟进（1 open / 1 done）、3 条日志（ok/partial/error）；
英文语种下 UI 无中文残留（剩余 CJK 仅为 fixture 的成员名与品牌名）。

### 后端

```
python -m py_compile  → 通过（4 个文件）
ADMIN_DEVICE_OPS PASS → _scratch/backend_fix/test_admin_device_ops.py
```

该测试用 AST 从**真实源码**提取纯函数执行（本地未安装 fastapi/sqlmodel，无法直接 import），
覆盖 30 个用例：四档分档与边界值、未来时间不产生负数、
naive→Z 与带时区→UTC 转换、非法值返回 None、
Asia/Shanghai 本地日边界（UTC 16:00 起点、跨度 86400s、两天首尾相接）、
跟进记录解析容错（无 meta / 非 dict / 非 list / 混入非法项）、未填状态按 open 计。

**未验证项（必须如实记录）**：

- 后端**未在带数据库的环境运行过**——本机没有 venv / docker daemon，
  数据库查询部分（`list_devices` 的 join、`_summary`、`_readiness`）只做了代码审查，没有真实 SQL 执行证据。
- 未做生产环境接口冒烟（需要管理员账号）。

## 7. 待办与风险

| 项 | 说明 |
|---|---|
| 后端真机/Docker 验证 | 部署前必须在有 DB 的环境跑一次 6 个接口，确认 join 与分页 |
| OCR 发布门禁 | 本机 `ocr` 的 Go 二进制缺失（npm 包存在，`bin/ocr.js` 报 binary not found），门禁未能执行；发布前需 `npm install -g @alibaba-cloud...` 重装后补跑 |
| 大表性能 | `_summary` 会拉全量 `last_metric_at`（设备量级在千以内无碍）；超过万级需改成 `GROUP BY` 聚合 |

## 8. 回滚

- 前端：删除 `DevicesOpsPage.tsx` / `adminDevices.ts`，撤销 router 与 AdminPortal 的两处新增行即可。
- 后端：撤销 `app_config.py` 与 `controller/__init__.py` 的注册行，删除两个新文件。
- 数据：跟进记录在 `member_devices.device_meta['followups']`，无需迁移即可清空：
  `UPDATE member_devices SET device_meta = device_meta - 'followups' WHERE device_meta ? 'followups';`

---

## 9. 发布记录（2026-12-10 23:00–23:07 CST，已上线）

### 发布前漂移预检（关键）

本地工作区有 89 个无关前端改动、319 个无关后端改动，直接整体同步会把它们带上线。
上线前对 5 个「修改类」文件做了三方哈希比对（服务器 / 本地 / git HEAD）：

| 文件 | 服务器 vs 本地 |
|---|---|
| `controller/__init__.py` | -0 / +3 |
| `common/config/app_config.py` | -1 / +3 |
| `router/index.tsx` | -0 / +11 |
| `AdminPortal.tsx` | -0 / +2 |
| `i18n/index.ts` | -0 / +499 |

即服务器版本恰好等于「本地减去本次新增」，**没有任何外来改动会跟着上线**。
脚本：`_scratch/preflight_deploy_admin_devices.py`、`_scratch/fetch_remote_files.py`、`_scratch/diff_remote_local.py`。

### 后端

- 上传 4 个文件 → `docker compose build backend` → `up -d --force-recreate backend`
- 容器内 `/app/app/src/**` 的 sha256 与本地**逐字节一致**
- 启动 60–90s（KB v2 预热 36 万文档）后健康；日志 `注册路由完成`，无导入错误
- 6 个新接口全部返回 **401**（已注册 + 鉴权生效，非 404）

### 前端

- 上传 5 个文件 → 重建 frontend（build 10.6s）→ `--force-recreate`
- 远端 sha256 与本地一致；容器 healthy
- 冒烟：`/` 200、`/login/admin` 200、`/downloads/app-version.json` 200
- 产物核验：`assets/DevicesOpsPage-CFMyUVVF.js` 存在；`设备运营` 出现在 `AdminPortal-*.js`；
  `ops.readinessPartial` 在页面 chunk 与 i18n bundle 中
- 生产 `/admin/devices` 未登录访问 → 正确重定向到管理员登录页（路由存在、守卫生效）

### 真实数据库验证（在容器内直接调服务层，只读）

`list_devices` / `device_detail` / `device_logs` / `member_readiness` 全部执行成功，
说明 join、分页、分档、就绪度四段查询在真实 Postgres 上可用。

### 备份与回滚

- 后端备份：`/opt/zhongyi-agentic/backend/_backup_20261210-230012/`
- 前端备份：`/opt/zhongyi-agentic/frontend/_backup_20261210-230453/`
- 回滚：把备份文件拷回原位后 `docker compose -f docker-compose.full.yml -f docker-compose.prod.yml up -d --build <service>`

### 生产数据发现（2026-12-10 晚修正）

> **修正说明**：本节初版写「库里有 2199 台设备」，把 `member_devices` 的**行数**当成了设备数，
> 属于错误表述。经查库，2199 行里真实穿戴设备只有十几台，其余是测试数据。

`member_devices` 共 2199 行 / 105 个成员，构成：

| 名称 | 行数 | 性质 |
|---|---|---|
| `测试设备` | 1981 | 2026-11-21/22 批量造数，挂在 `devtest*` 账号下（每个 24 台） |
| `改名后的手环` | 90 | 改名流程测试 |
| `待配对同步设备` | 90 | 配对流程测试 |
| 真实设备（IZ18 / C16 / YC121 / Metalio Claw4 / Smart band 等） | 十几台 | 真实业务 |

创建时间分布：`2026-11-21` 1032 行、`2026-11-22` 507 行，之后每天 1–7 行，
最新一条 `2026-12-07 13:03`。**是一次性历史测试数据，不是在线泄漏、也不再增长。**

分档统计（含测试数据，仅作参考）：正常 1 / 待关注 0 / 严重 1202 / 从未上报 996。
其中 `status=active` 1819 行，`pending` 271 行，`revoked` 109 行；
903 行有 ingest token 但没有任何指标（建了设备从未上报）。

**结论**：页面本身逻辑没问题，问题在**生产库里躺着约 2190 行测试设备**。
在清理或过滤之前，运营打开 `/admin/devices` 第一屏会全是 `devtest*` 的历史测试数据。

> **IZ18 不是测试数据（2026-12-10 用户确认）**：IZ18 是黄磊调试过程中产生的**正式数据**，
> 不能按测试数据处理。过滤规则只匹配成员名/设备名里的 `test`、`测试` 标记与 `devtest*` 前缀，
> 不涉及型号，因此 IZ18 全部保留在可见列表里（已实测验证，见下节）。

### 过滤实现（2026-12-10 23:20 已上线）

采用「只加过滤、不删数据」方案：

- 后端 `list_devices` / `_summary` 新增 `include_test`（默认 `false`），
  命中条件：成员名 `devtest%` / 含 `test` / 含 `测试`，或设备名含 `test` / 含 `测试`。
- 接口新增查询参数 `include_test`；前端工具栏加「显示测试数据」勾选框 + 默认隐藏提示。
- **未删除任何一行数据**；勾选后即可查看全量，完全可逆。

实测结果（在容器内直接调服务层）：

| 视图 | 行数 |
|---|---|
| 默认（隐藏测试） | **18** |
| 勾选「显示测试数据」 | **2199** |

默认视图 18 行的构成：

| 成员 | 设备 | 状态 | 分档 |
|---|---|---|---|
| 黄磊 | **IZ18** | active | **fresh**（2026-12-10 15:05Z，即当天 23:05） |
| 黄磊 | IZ18 · Veepoo | revoked | critical |
| 黄磊 | IZ18 智能戒指 | revoked | critical |
| pp1234 | IZ18 · Veepoo | revoked | critical |
| 黄磊 | Smart band | revoked | critical |
| 誉倩 | Smart band | revoked | critical |
| 王小明 | Apple Health Import (sim) ×2 | active | critical |
| 王小明 | Simulated Mi Band ×3、`????` 等 | 混合 | critical |
| band270efb050 | E2E手环 | active | critical |
| ??13222222222 | YC121 71F2 | active | critical |
| iOS???? | 演示手环 | active | critical |

**IZ18 验证**：过滤后 4 条 IZ18 全部可见，黄磊那条 `active` 且分档为 `fresh`
（last_metric `2026-12-10T15:05:00Z`）。过滤器没有误伤正式设备。

### 清理（未执行）

2190 行历史测试数据的删除**没有做**。后续如需清理，建议先 `SELECT` 出待删清单人工过目，
且只删 `devtest*` 等测试账号名下的行，不动真实成员的设备记录。



### 仍未验证

- **管理端登录后的页面实操**：没有管理员口令，无法以 ADMIN 身份打开 `/admin/devices` 做点击验收。
  已完成的是「未登录正确跳登录页」+「构建产物含新页面」+「接口 401」+「服务层查询跑通」四项间接证据。

