# 每日知识采集改为程序自带定时 + 管理端开关（2026-12-10）

## 背景与决定

用户要求：知识库每日采集**改为程序自带定时功能**，在管理员设置页可开关，不再依赖 DSH 会话执行。

盘点的关键事实：

- **程序其实早已有定时采集**：Celery beat 每天 03:00 触发 `harvest_knowledge_task`，生产已有 **19 次** `triggered_by='scheduler'` 记录（最近 `2026-12-09 19:00 UTC`）；
- 但**没有开关、也不能在页面改时间**（只能改 `HARVEST_HOUR/HARVEST_MINUTE` 环境变量并重启）；
- DSH 里每天手动跑的那套 bulk 脚本与程序调度是**两条并行管线**，前者不入 `knowledge_harvest_runs`，属于重复劳动。

因此本次做的是：把「是否执行 / 几点执行」变成**管理员可在页面维护的配置**，并把调度粒度改细以便改时间立即生效。

## 管理端入口

| 项目 | 值 |
|---|---|
| 生产站点 | https://tend.ldityun.com |
| 管理员登录 | `/login/admin` |
| 设置页 | **`/admin/settings`（系统设置）→「每日知识采集」卡片**（在会员定价上方） |
| 采集记录/待审 | `/admin/knowledge-harvest` |

> 之前 `/admin/settings` 只有会员定价

## 账号

- 生产管理员：**`ldy-admin@qq.com`**（全库唯一 `account_type='admin'`）
- 旧文档里的 `admin@qq.com` 已于 **2026-12-01 改名 `ldy-admin@qq.com` 并重置密码**，生产上不存在该账号；`database/postgresql/init.sql` 的 seed 仍会在**全新库**创建它，企业部署前必须删掉该 seed。
- 本次按用户要求把密码重置为指定值，**未写入仓库/文档/日志**（只在对话中给出）。

## 实现

### 配置存储

新增 3 个 `system_configs` 键（复用既有表，无需迁移）：

| 键 | 类型 | 含义 |
|---|---|---|
| `knowledge_harvest_enabled` | boolean | 是否启用每日自动采集 |
| `knowledge_harvest_hour` / `_minute` | number | 每天执行时刻（Asia/Shanghai） |
| `knowledge_harvest_last_run_date` | string | 当天是否已执行（防重复） |
| `knowledge_harvest_updated_by` / `_at` | string | 审计留痕 |

未配置时回退 `HARVEST_ENABLED` / `HARVEST_HOUR` / `HARVEST_MINUTE`，保持既有部署行为。

### 调度语义

beat 从「每天 03:00 一次」改为 **每 15 分钟触发**，任务内判断三个条件全满足才执行：

1. 开关开启；
2. 当前本地时间 ≥ 配置时刻；
3. 当天尚未执行（`knowledge_harvest_last_run_date`）。

好处：管理员在页面改时间**无需重启 beat**；执行前先写占位避免长任务被下一个 15 分钟窗口重复触发；**明确失败时清空占位**，当天后续窗口可重试（避免一次失败整天不采）。读配置异常一律按“不执行”（fail-closed）。

手动补跑不受开关限制：`harvest_knowledge_task(force=True)`。

### 改动文件

- 新增 `backend/app/src/service/knowledge_harvest_schedule.py`（读写配置 + `should_run_now` / `mark_ran_today` / `clear_ran_today`）
- 新增 `backend/app/src/controller/knowledge_harvest_schedule_controller.py`（`GET/PUT /api/v1/admin/knowledge-harvest/schedule`）
- 改 `controller/clinical_safety_router.py`（注册新路由）
- 改 `worker/tasks.py`（任务入口判断开关；beat 改 `crontab(minute="*/15")`）
- 新增 `frontend/src/api/modules/harvestSchedule.ts`
- 改 `frontend/src/views/admin/AdminSettingsPage.tsx`（开关 + 时/分 + 状态徽章）

## 验证（生产实测）

| 项 | 结果 |
|---|---|
| 管理员登录 | 200，token 正常 |
| `GET /schedule`（首次） | 200，`enabled=true 03:00 source=env`（未配置时回退） |
| `PUT /schedule`（关闭 04:20） | 200，`enabled=false 04:20 source=database` |
| 回读一致 | 200，关闭状态持久 |
| 恢复默认（开启 03:00） | 200 |
| 未认证调用 | **401** |
| **worker 实跑跳过** | 关闭后直接调用任务 → `{'ok': True, 'skipped': True, 'reason': 'disabled_by_admin'}` |
| 单元测试 | **10/10 通过**（默认值/越界钳制/到点/未到点/当天只跑一次/失败解锁/非 UUID 审计） |
| 真实浏览器 UI | 面板存在、开关可切、保存提示正确、关闭时时间输入禁用、04:30 保存生效、恢复 03:00、**console error 0** |
| 生产健康 | `/api/v1/membership/plans` 200、`/api/v1/knowledge/health` 200、`/` 200、`/admin/settings` 200 |
| beat 调度（生产实测） | `crontab: */15 * * * *`（原为 `0 3 * * *`） |
| 容器规范名 | `zhongyi-backend` / `zhongyi-worker` / `zhongyi-beat` 均健康 |

截图：`_scratch/kb_daily_20261210/admin_settings_harvest.png`、`admin_settings_harvest_disabled.png`、`admin_settings_harvest_re_enabled.png`、`admin_settings_harvest_restored.png`；证据 JSON `ui_check_admin.json`。

## 事故与修复（自查发现）

1. **审计静默失败**：`append_event(user_id=非UUID)` 抛 `badly formed hexadecimal UUID string` 并被 `except` 吞掉，审计记录会悄悄丢失。已先规范化 UUID 再写，并补测试。
2. **一次失败整天不采**：最初“执行前占位”没考虑失败回退。已加 `clear_ran_today()`，失败/异常时释放占位。
3. **部署期间 502**：backend + worker 重建期间公共接口短暂 502（约 1 分钟），恢复后 healthy、`restarts=0`。
4. **前端部署脚本会带上他人改动**：`_scratch/deploy_frontend.py` 同步整个 `src` 树，本工作区有大量其他会话未提交改动，因此改用只上传本次 2 个文件的 `deploy_frontend_switch.py`。
5. **beat 未随首次部署重建**：`zhongyi-beat` 是 27 小时前启动的，仍跑旧 `0 3 * * *`。必须把 beat 一起重建，否则“改时间立即生效”不成立。
6. **容器名冲突（生产风险，已修复）**：我中止了一次进行中的部署，留下
   `d8d7caa5947a_zhongyi-backend` 这类“哈希前缀 + 原名”的残留容器，导致下一次
   `compose up` 报 `Conflict. The container name "/zhongyi-backend" is already in use`，
   backend 一度处于 Stopped/Removed 中间态。
   **修复**：`docker rm -f` 掉所有 `^[0-9a-f]{12}_zhongyi-(backend|worker|beat)$` 残留，
   再 `compose up -d --force-recreate --no-deps backend worker beat`，三个服务恢复规范名。
   **教训**：不要中途杀部署进程；`docker compose up` 被中断会留下改名残留，必须显式清理。

## 回滚

- 后端/worker：`/opt/zhongyi-agentic/backend/_backup_20261210-101915/`，复制回 `backend/app/src` 后
  `docker compose -f docker-compose.full.yml -f docker-compose.prod.yml up -d --build backend worker`
- 前端：`/opt/zhongyi-agentic/frontend/_backup_switch_20261210-102747/`，复制回后 `build frontend` + `up -d --force-recreate frontend`
- 关闭功能而不回滚代码：管理员把开关关掉即可（任务直接跳过）

## 未做/边界

- 未改 `docs/` 之外的发布物；未发布 APK/HAP，未改 `app-version.json`；
- 未做多管理员权限细分（仍沿用 `account_type='admin'`）；
- DSH 侧的每日 bulk 脚本**未删除**，后续若仍需要 B/C 级公版批量采集，建议改为调用管理端 `/run` 接口，避免两套管线。
