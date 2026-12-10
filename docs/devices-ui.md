# 设备与数据 UI + 问诊附带舌象结果

> 任务：task-44｜范围：frontend（Records / Public / tongue.html / api）+ 本文档
> 后端（task-40/41，已上线）：`/api/v1/devices`、`/api/v1/devices/pair`、`/api/v1/devices/{id}/import|logs`、`/api/v1/members/{id}/wearables/summary`
> 约束：只改 frontend 与文档；不新增依赖；不改 backend/compose。

---

## 1. 档案「设备与数据」Tab

新增 `components/DevicesPanel.tsx`（MemberDossier TabKey `devices`，标签「设备与数据」）：

- **可穿戴摘要（近 7 天）**：GET `/api/v1/members/{id}/wearables/summary?days=7`，卡片展示步数/心率/睡眠/血压/血氧/体重/体温的最新值 + 7 天均值 + 测量时间；无数据显示「绑定设备后自动同步」引导；
- **设备列表**：名称/平台/型号/状态（待配对/已连接/已撤销）/最近同步/最后指标/是否可上报；每台设备操作：导入、日志、撤销（非撤销状态）、删除（确认弹窗）；
- **新增设备**：
  1. 选择平台（Apple 健康 / Health Connect / 华为 / 小米 / Garmin / Fitbit / 通用）并填写名称/型号；
  2. POST `/api/v1/devices` → 展示 **6 位配对码** + **10 分钟倒计时** + 「在 APP/手环输入此配对码」说明；
  3. 「模拟配对」按钮 → POST `/api/v1/devices/pair` → 展示**一次性 ingest_token**（含 webhook_secret 可选）与复制按钮 + 红色安全提示（仅显示一次）；
- **导入文件**：选择 `.xml/.json/.tcx`（≤20MB）→ POST `/api/v1/devices/{id}/import`（multipart）→ 展示 adapter / parsed / inserted / skipped / 错误明细；适配器未就绪时展示后端错误并提示可用模拟配对 + API 上报验证；
- **同步日志**：GET `/api/v1/devices/{id}/logs` 表格（时间/来源/类型/总数/新增/跳过/状态/消息）；
- **降级**：设备接口 404/501 → 整 Tab「设备服务暂不可用」+ 重试。

### 接口与归一化

| 操作 | 请求 | 响应（Data） |
| --- | --- | --- |
| 设备列表 | `GET /api/v1/devices?member_id=&limit=` | `{items:[{id,name,platform,device_model,status,last_sync_at,last_metric_at,has_ingest_token,...}],total}` |
| 创建设备 | `POST /api/v1/devices` `{member_id,name,platform,device_model}` | `{device, pairing_code, pairing_expires_at, expires_in_seconds}` |
| 模拟配对 | `POST /api/v1/devices/pair` `{pairing_code, external_id?}` | `{device_id,platform,status,ingest_token,webhook_secret,paired_at,device}` |
| 撤销 | `PATCH /api/v1/devices/{id}` `{status:"revoked"}` | `{device}` |
| 删除 | `DELETE /api/v1/devices/{id}` | `null` |
| 同步日志 | `GET /api/v1/devices/{id}/logs?limit=` | `{items:[{records_total,records_inserted,records_skipped,source,data_type,status,message,created_at}],total}` |
| 导入 | `POST /api/v1/devices/{id}/import` (multipart file) | `{status,total,inserted,skipped,parsed,filename,errors?}` |
| 可穿戴摘要 | `GET /api/v1/members/{id}/wearables/summary?days=7` | `{metric_count,metric_types,types:{steps/...:{latest,mean,mean_daily,count,unit,latest_at,...}}}` |

前端对日志做了字段兼容：`total/inserted/skipped` 缺失时回退 `records_total/records_inserted/records_skipped`（真实后端正是后者）。
导入文件通过 XMLHttpRequest 手工补齐 `Authorization` 并转换响应 key（与档案文档上传同一套约定）。

---

## 2. 问诊页附带舌象结果

### 2.1 tongue.html 保存

`public/tongue.html` 分析成功（包括 regions/tooth_marks/cracks 渲染后）写入 localStorage：

- key：`lingdong_last_tongue`；
- 字段：`tongue_color/tongue_shape/coating_color/coating_texture/analysis/syndrome_hints/regions/tooth_marks/cracks/created_at`；
- 写入失败（隐私模式/存储限制）静默忽略，不影响页面。

### 2.2 PortalComposer chip

- PortalComposer 挂载时读取 `lingdong_last_tongue`，校验 `created_at` 在 **30 分钟**内；同时监听 `focus/storage` 与 60s 轮询；
- 有有效结果时在输入区上方显示「附舌象结果：淡红 · 苔白」chip + 30 分钟说明 + 移除按钮；
- 点击移除会清空缓存并从请求中移除；无结果不显示；
- 容器 `PublicPortal` 通过 `onTongueAnalysisChange` 接收有效结果，保存在 `tongueAnalysis` 状态。

### 2.3 聊天请求 `tongue_analysis`

`ChatRequest` 增加可选 `tongue_analysis?: Record<string, unknown>`；`handleSendMessage` 的 generate 请求体携带当前舌象对象（无结果不携带）：

```json
{
  "user_id": "...",
  "conversation_id": "...",
  "query": "我最近感觉有点上火，喉咙痛怎么办？",
  "model_configuration": {...},
  "stream": true,
  "member_id": "2f0698bd-...",
  "tongue_analysis": {
    "tongue_color": "淡红",
    "coating_color": "白",
    "analysis": "舌体略胖、边有齿痕，苔薄白腻，提示脾虚湿盛可能。",
    "regions": {"tip": {"feature": "舌尖偏红"}, "center": {"feature": "舌中苔薄白腻"}},
    "tooth_marks": true,
    "cracks": "舌中浅裂纹",
    "created_at": "2026-11-20T12:06:59+08:00"
  }
}
```

> 后端 task-44 并行实现 `tongue_analysis`；未就绪时旧 ChatRequest 会忽略该字段（前端仍不可用时不会阻塞发送）。

---

## 3. 截图（docs/）

| 文件 | 说明 |
| --- | --- |
| `devices-ui-tab.png` | 真实设备 Tab：可穿戴摘要 64 条指标（步数/心率/睡眠/血压/血氧/体重/体温）+ 设备列表（12 台，含已连接/已撤销） |
| `devices-ui-pairing.png` | 新增设备后 6 位配对码 + 倒计时 + 配对说明 |
| `devices-ui-token.png` | 模拟配对后一次性 ingest_token + 复制 + 安全提示 |
| `devices-ui-import.png` | 导入 Apple Health XML 成功：adapter=apple_health、parsed=2、inserted=2、skipped=0 |
| `devices-ui-logs.png` | 同步日志表格：import / export.xml / 总数 2 / 新增 2 / 跳过 0 / ok |
| `devices-ui-degrade.png` | 设备接口 404（CDP mock）时「设备服务暂不可用」+ 重试 |
| `tongue-attach-chip.png` | 问诊页输入区上方「附舌象结果：淡红 · 苔白」chip（可移除，30 分钟有效） |
| `tongue-attach-saved.png` | 舌象页分析成功后本地保存结果（区域分析 + 齿痕/裂纹；用于生成 chip） |

---

## 4. 验证

| 项 | 结果 |
| --- | --- |
| 构建 | ✅ `docker compose build frontend` 成功；容器 healthy |
| 页面 | ✅ `/`、`/public`、`/records`、`/records/member/...?tab=devices`、`/tongue.html` 正常 |
| 设备列表/摘要 | ✅ 真实后端 12 台设备；可穿戴摘要 64 条指标、7 类指标正常渲染 |
| 配对流程 | ✅ POST /devices 返回 6 位码 + 倒计时；模拟配对返回 `dev_...` token，安全提示/复制可用 |
| 导入 | ✅ 真实 Apple Health XML：adapter=apple_health、parsed=2、inserted=2、skipped=0 |
| 日志 | ✅ 日志表格显示 records_total/inserted/skipped（2/2/0） |
| 舌象 chip | ✅ localStorage 有效期内显示 chip；点击发送后捕获请求体包含 `tongue_analysis`（含 regions/tooth_marks/cracks） |
| tongue.html 保存 | ✅ 分析成功后 `lingdong_last_tongue` 写入；区域分析/齿痕/裂纹正常展示 |
| 降级 | ✅ 设备接口 404 mock 显示友好降级 |
| 其他 Tab | ✅ 人物画像/健康趋势/设备与数据切换正常；发消息/取消正常；无 console.error |
| 清理 | ✅ 验证创建的 2 台 `task44 测试手表` 已通过 API 删除（导入测试指标按后端约定保留、设备解绑） |

---

## 5. 已知限制

1. **设备列表为真实 demo 数据**：包含历史模拟设备/重复设备，截图中的 12 台设备是数据库现状；正式环境可按成员清理。
2. **导入适配器**：格式需匹配设备平台（Apple XML / 通用 JSON / TCX 等）；适配器未实现或解析失败时展示后端错误（本次用 Apple Health XML 验证成功）。
3. **一次性 token**：ingest_token/webhook_secret 只在模拟配对时返回一次；关闭弹窗后无法再次查看，需要重新创建/配对。
4. **舌象有效期**：chip 只展示 30 分钟内结果；过期自动隐藏，需重新在舌象页分析。
5. **后端未部署 tongue_analysis 时**：旧 ChatRequest 会忽略该字段，前端不阻塞发送；同步更新后端后自动生效。
6. **可穿戴摘要睡眠均值**：后端 demo 数据中睡眠 mean_sleep_hours 异常（111.46h），前端按接口原样展示；属数据问题非 UI 问题。
7. **舌象页保存**：localStorage 受隐私模式/浏览器策略限制，失败静默；不影响分析展示。

---

## 6. 改动文件

```
frontend/src/views/Records/components/DevicesPanel.tsx   # 新增设备/数据面板
frontend/src/views/Records/MemberDossier.tsx             # 新增「设备与数据」Tab
frontend/src/views/Public/components/PortalComposer.tsx  # 舌象 chip + 30 分钟检测
frontend/src/views/Public/PublicPortal.tsx               # tongueAnalysis 状态 + 请求体 tongue_analysis
frontend/src/api/modules/records.ts                      # devices/wearables API + 日志归一化 + multipart 导入
frontend/src/api/types/records.types.ts                  # Device/Wearable 类型
frontend/src/api/types/chat.types.ts                     # ChatRequest.tongue_analysis
frontend/public/tongue.html                              # 保存 lingdong_last_tongue
docs/devices-ui.md
docs/devices-ui-*.png / tongue-attach-*.png
```

未改 backend/compose/依赖；设备端 API 与可穿戴数据全部走真实后端。
