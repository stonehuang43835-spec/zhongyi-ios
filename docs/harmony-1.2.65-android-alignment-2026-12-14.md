# 鸿蒙 1.2.65：与 Android 对齐（第一批 P1）

> 2026-12-14 · 基于 `docs/harmony-android-gap-audit-2026-12-14.md` 的审计结果执行第一批。

## 交付内容

### 1. 复查计划提前 7 天进首页待办（P1-13，AND-009）

**Android 改动**：`PlanUrgency.todoVisible` 从 `due.minusDays(1)` 改为 `due.minusDays(7)`。

理由（Android 注释原文）：
> 原实现只在计划日前一天中午才出现，用户看到时已来不及抽血/挂号/请假。

**鸿蒙此前完全缺失该逻辑**（`TODO` 只在页面静态展示）。

**新增**（`Index.ets`）：
- `planTodoVisible(dueDateIso)` — 提前 7 天 12:00 起可见
- `planUrgencyLevel(dueDateIso)` — 0 正常 / 1 临近 / 2 超期
- `planTodoColor(dueDateIso)` — 紧迫度映射到颜色令牌
- `parsePlanDate(raw)` — YYYY-MM-DD 解析

### 2. 体温提示 + 设备型号合规（P1-14）

**Android**：`IZ18 不支持体温` → `部分型号不支持体温`。

**鸿蒙额外发现**：代码里有 **3 处写死 IZ18** 的用户可见文案，违反 `AGENTS.md`
「设备归属禁止张冠李戴」规则：

| 位置 | 原文案 | 改为 |
|---|---|---|
| 注释 | `IZ18 能力位不支持时提示` | `设备能力位不支持时提示` |
| `ecgError` | `...扫描并连接 IZ18。` | `...扫描并连接智能穿戴设备。` |
| `womenStatusText` | `...连接 IZ18。` | `...连接智能穿戴设备。` |
| 语音回执 | `...扫描并连接 IZ18。` | `...扫描并连接智能穿戴设备。` |

### 3. 血压校准换机恢复（P1-11）

**Android 1.5.479 修复的问题**：
> 校准此前只上传不下载，换新手机或在他端校准后本机仍用旧偏移。

**鸿蒙此前同构缺陷**：`BpCalibration` 只有 `syncToServer`，无下载。

**新增**：
- `Api.ets`: `getBpCalibration(memberId)` + 端口接口方法
- `BpCalibration.ets`: `pullFromServer()` —— 拉取并合并，本地更新的不覆盖
- `Index.ets`: 进首页时**先拉后传**（顺序关键，避免本机旧偏移覆盖服务端）

### 4. 定位采集三级降级（P1-12）

**Android 2026-12-14 修复**：室内/车内 GPS 常 20 秒拿不到点，网络定位几秒就有
（40–80 米精度对「离家 100 米」判定足够）；死等 GPS 会导致「用户看到已开启、实际永远没有记录」。

**鸿蒙此前**：只用 `ACCURACY` 优先级 + 20s 超时，失败就放弃。

**新增** `acquireLocation()` 三级降级：
1. `ACCURACY` 优先级，20s 超时
2. `LOW_POWER`（网络定位），12s 超时
3. 上一次成功点 `lastGood` 兜底

### 5. MAC 规范化与校验（P1-9）

**Android 2026-12-13 修复的真实 bug**：
> 手输 MAC 常是 `41421DC09CBA`（无分隔符），厂商 SDK 只认 `AA:BB:CC:DD:EE:FF`。
> 旧实现原样透传 → connectDevice 无回调 → 20 秒后报「设备无响应」，用户以为设备坏了。

**鸿蒙此前**：`trim().toLowerCase()` 后直接比对扫描列表，无分隔格式必然匹配不上，
提示「当前扫描列表没有该 MAC」，用户不知道是格式问题。

**新增**：
- `normalizeMac(raw)` —— 去分隔符 → 校验 12 位十六进制 → 每 2 位插冒号
- `ringConnectByMac` 先规范化再比对，非法格式当场提示

### 6. 先绑定后上报（P1-7，WEAR-011）

**Android 修复**：
> 旧流程「连上 → 读指标 → 顺手 bind」，`sync()` 一开头就 `if (metrics.length()==0) return;`
> → 这次没读到指标就永远不绑定，用户看到「连接成功，但设备没进我的设备」。

**鸿蒙此前完全同构**：`syncRingData` 里 `if (!snapshot) { status=无数据; return; }`。

**新增** `ensureRingBound()`：
- 幂等（同 MAC 直接返回已绑定）
- 守卫：未登录 / 已绑其他设备 → 明确提示，不悄悄覆盖归属
- 用 `createRingDevice`（不需要指标），不伪造 `RingSyncSnapshot`
- `syncRingData` 在连接建立时先绑定，守卫失败透传到 `ringSyncStatus`

### 7. 文案进契约层（P2）

新增 **8 个 key × 10 语言 = 80 条**：

| key | 中文 |
|---|---|
| `ui_plan_todo_7d` | 复查计划已进入待办 |
| `ui_bound_need_login` | 未登录或缺少成员信息，无法绑定智能穿戴设备 |
| `ui_bound_ok` | 设备已绑定 |
| `ui_bound_other` | 当前账号已绑定其他设备，请先解绑 |
| `ui_binding_now` | 正在绑定，请稍候… |
| `ui_mac_invalid` | MAC 应为 12 位十六进制，例如 41:42:1D:C0:9C:BA |
| `ui_mac_format_wrong` | MAC 格式不对：请输入 12 位，如 41:42:1D:C0:9C:BA |
| `ui_wearable_generic` | 智能穿戴设备 |

生成链路：`contract/strings/*.json` → `contract/generate.py` → Harmony
`string.json`（base + 9 语言）/ Android `contract_strings.xml` / iOS `Localizable.xcstrings`。
`Index.ets` 里已全部改为 `$r('app.string.xxx')` + `textOf()`。

## 踩到的两个 ArkTS 坑

1. **`arkts-no-untyped-obj-literals`**：不能用对象字面量伪造 `RingSyncSnapshot`
   （19 个必填字段）。改用 `createRingDevice` 走专用绑定接口。
2. **`$r()` 返回 `Resource` 不是 `string`**：给 `@State ringStatus: string` 赋值必须包
   `this.textOf($r(...))`，否则类型不匹配。

## 验证

```
CONTRACT_LAYER_ALL_GATES       PASS（6/6）
  STRINGS  文案契约            10 语言
  API      API 契约            411 端点
  PAGES    页面路由            82 页面 / 80 路由
  UI       结构不退化          5 项 PASS
  A11Y     无障碍              5/5 PASS
  IOS      Swift 语法          142/142

HARMONY_ANDROID_FULL_PARITY     PASS（6/6）
  颜色 28 个令牌 / 字号 6 档 / 圆角 506 处 / 按钮高度 249 处 / 104 视图

鸿蒙 release 构建               BUILD SUCCESSFUL
产物                            entry-default-signed.hap 10.4 MB
版本                            1.2.65 / 1002065
```

## 契约层顺带修正

`/api/v1/locations/search` 此前未进契约（契约 409 端点，实际 411）。
重新生成后已收录，说明是**契约滞后**而非缺失。API 门禁由 FAIL 转 PASS。

## 诚实登记的缺口（不阻塞本批）

`contract/pages/pages.json` 新增两条 `pending: true` 记录，
`FULL_PARITY_GATE` 的 P1 检查会区分「意外缺失（FAIL）」与「已知待办（计入 pending）」：

| 页面 | 说明 | 计划 |
|---|---|---|
| `VoiceRecordActivity` | 一个按钮搞定上报/用药/提醒（UI-003） | 1.2.66 |
| `VoiceReportActivity` | 首页「今日情况上报」→ 语音上报 | 1.2.66 |

鸿蒙现有 `realtimeVoiceView` 可复用录音与 ASR，但缺这两套交互。
后端 `/api/v1/voice/command` 鸿蒙已在 `chatTurn` 中调用。

## 下一批（1.2.66）

- P0-5 每日四版块（饮食/运动/用药/其他 近 7 天汇总）
- P0-6 地址搜索反查（外出定位）
- 上述两个语音页面

## 发布状态

**仅本地构建，未发布。** 线上仍是 1.2.64 / Android 1.5.479。
按 `AGENTS.md` 规则，等用户确认后再执行 `publish_next.py --execute`。
