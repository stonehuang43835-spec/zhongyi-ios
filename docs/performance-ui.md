# 对话前端性能：发送即反馈 + 步骤流式无缓冲

> 任务：task-62｜范围：仅 frontend + 本文档；不新增依赖；不改 backend/compose。
> 目标：点击发送立即反馈（"正在思考…"占位）、SSE 逐事件即时渲染、步骤区高度稳定、发送按钮即时禁用/取消态；CDP Performance API 实测前端渲染延迟 <100ms。

---

## 1. 改动内容

### 1.1 发送即反馈（PublicPortal）

- `handleSendMessage` 在发起网络请求前**同步**插入用户消息、会话 loading 状态与 AI 占位消息；
- AI 占位消息直接带 `agentSteps: ['正在思考…']`：**不等 thread_init / 首个 SSE step**，点击后立即出现在消息流中（步骤 chip + 旋转 loader + 气泡 loading 三点）；
- 首个 SSE step 到达时 `currentSteps` 从空数组开始追加，占位被真实步骤替换；首个 content 到达时同样替换为正文；
- 错误/取消时沿用原有 loading 解锁逻辑（取消实测恢复发送按钮）。

### 1.2 SSE 逐事件渲染（request.ts 检查结果）

现有 `streamRequest`（`frontend/src/api/request.ts`）是**逐行即时解析**：

```
while (true) {
  const { done, value } = await reader.read();
  buffer += decoder.decode(value, { stream: true });
  const lines = buffer.split('\n');
  buffer = lines.pop() || '';
  for (const line of lines) { ... onMessage(parsed); }  // 每条 data: 立即回调
}
```

- 无 `setTimeout` / 批量缓冲 / 100ms 节流；
- 不会等待多个事件合并；每个 `data:` 行在读取到该 chunk 后立即调用 `onMessage`；
- 本轮**未修改** SSE 读取逻辑（检查确认已满足"首事件立即显示"），仅补前端占位与高度稳定。

### 1.3 发送按钮即时禁用 / 取消态

- 发送开始时 `setSessionLoadingStates(prev => ({...prev,[targetSessionId]: true}))` 在 `await` 之前同步执行；
- Composer 通过 `isCurrentSessionLoading` 立即切换为红色「取消生成」按钮；截图 `perf-ui-thinking.png` 可见发送按钮已变取消（X）；
- 取消后 loading 清除、发送按钮恢复（回归验证 `cancelGone=true, sendBack=true`）。

### 1.4 步骤区 min-height 防跳动

`PortalMessageItem` 的 agentSteps 容器加 `min-h-[28px]`，步骤插入/替换时气泡高度不塌陷；配合占位步骤，发送瞬间不会出现"空白→突然出现步骤"的布局跳动。

---

## 2. 实测渲染延迟（CDP Performance API）

测量方式（headless Edge + CDP）：

1. 进入 `/public`，新建对话；
2. 在页面注入 `MutationObserver`（监听 `document.body` 子树变化）与 `performance.now()` 基准；
3. 通过原生 setter 写入 textarea 并触发 input，等待一帧后点击「发送消息」；
4. Observer 记录：
   - 首次出现「正在思考…」的时间；
   - 首次出现后端步骤 chip（如「安全检查」）的时间；
5. 实测结果（同一环境，1440×1000）：

| 指标 | 实测 |
| --- | --- |
| 点击 → 「正在思考…」占位可见 | **38.4 ms** ✅（目标 <100ms，前端渲染层） |
| 点击 → 首个后端步骤「安全检查」可见 | **1938.3 ms**（含后端处理 + SSE 网络传输；非前端渲染开销） |
| 首个后端步骤内容 | ✅ 安全检查（随后意图识别等继续追加） |
| 占位是否立即出现 | ✅ placeholderVisible = true |
| 发送按钮取消态 | ✅ 点击后立即显示取消生成（截图） |

> 结论：前端"点击→首反馈"耗时 38.4ms，满足 <100ms；"点击→首个后端 step"的 1.9s 来自后端生成/网络首事件延迟，前端未做任何缓冲，事件到达即渲染。

---

## 3. 截图（docs/）

| 文件 | 说明 |
| --- | --- |
| `perf-ui-thinking.png` | 点击发送后立即出现「正在思考…」占位 chip + loading 三点 + 发送按钮已变红色取消态 |
| `perf-ui-steps.png` | 首个后端步骤（安全检查/意图识别）到达后立即追加展示（无节流/批量缓冲） |

---

## 4. 回归

| 项 | 结果 |
| --- | --- |
| 发消息 | ✅ 正常（占位→步骤→内容） |
| 取消生成 | ✅ 取消后取消按钮消失、发送按钮恢复、显示 [对话已取消] |
| 切模型 | ✅ 打开模型下拉、切换/关闭正常 |
| 档案入口 | ✅ 点击 header 档案徽标跳转 `/records` 200 |
| 其他页面 | ✅ `/public`、`/records` 正常；无 console.error / 未捕获异常 |
| build | ✅ `docker compose build frontend` 成功；容器 healthy |

---

## 5. 已知限制

1. **首个后端步骤延迟不属于前端**：1.9s 为后端处理/SSE 首事件到达时间；前端已无缓冲，若需进一步降低需后端提前下发 step（如安全校验开始时立即 emit）。
2. **占位步骤**：`正在思考…` 是前端虚拟占位，非后端真实步骤；首个真实 step/content 到达即替换。
3. **测量环境**：headless Edge、本机 localhost，性能受机器负载影响；38.4ms 为当前实测值。
4. **min-height**：固定 28px 可消除首步骤插入的明显塌陷，但多个步骤换行时高度仍会自然增长（不强制截断）。
5. **未改 SSE 封装**：检查确认无节流后保留原实现，避免引入回归风险。

---

## 6. 改动文件

```
frontend/src/views/Public/PublicPortal.tsx          # AI 占位消息 agentSteps=['正在思考…']（发送前同步插入）
frontend/src/views/Public/components/PortalMessageItem.tsx  # 步骤区 min-h-[28px]
docs/performance-ui.md
docs/perf-ui-thinking.png / perf-ui-steps.png
```

未改 backend/compose/依赖；SSE 读取逻辑检查后保持原样（已逐事件即时）。
