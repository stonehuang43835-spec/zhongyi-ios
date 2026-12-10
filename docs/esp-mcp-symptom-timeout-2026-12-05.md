# ESP 小安“暂时查不到”定位与修复（2026-12-05）

## 1. 现象

用户对 **ESP（Metalio Claw4 / 小智）** 说：

> 我今天腰疼，眼睛有点干涉，帮我分析下原因

小安回答“暂时查不到”。

## 2. 实际链路（与手机不同）

- ESP 固件保留 **原厂 xiaozhi 语音/激活 token**，连接 `api.tenclass.net` 官方 agent；
- 官方 agent 通过 **MCP `kangyang_qa`** 调本后端 `service/xiaozhi_mcp.py`；
- 后端返回文本，官方 agent 用原厂 TTS 播报。

因此这类“答案质量/查不到”属于 **后端 MCP 工具**，不需要为它烧 ESP 固件。
固件那边另一个会话正在做「康」主界面 / 配对 / 唤醒词，属于独立工作，互不影响。

## 3. 根因（已复现）

在容器里直接调 `xiaozhi_mcp._answer`，返回“我这边暂时没查到”，耗时 14.3s。拆解：

| 项 | 结果 |
|---|---|
| `max_tokens` | 320 |
| 模型 | `deepseek-v4-flash`（推理模型） |
| completion_tokens | 320 |
| reasoning_tokens | 320 |
| content | `''`（空） |
| finish_reason | `length` |

即：**320 个 token 全被 reasoning 吃掉，模型没有输出任何正文**；代码 `if answer:` 不成立，落到兜底句
“我这边暂时没查到”。不是知识库没有答案，也不是急症/数据缺失。

额外耗时：

- `preanswer` 6.7s（`_voice_kb_direct_answer` 对个人症状句仍先跑 KB v2）；
- 向量 KB 检索 2.5s，症状句 0 命中；
- LLM 4–7s。

## 4. 修复

### 4.1 语音短答参数（`xiaozhi_mcp.py`）

```python
ChatOpenAI(
    model=model_name,
    temperature=0.5,
    max_tokens=600,
    timeout=15,
    streaming=False,
    extra_body={"thinking": {"type": "disabled"}},  # 关闭 reasoning
)
```

生产容器 A/B 实测：

| 配置 | 耗时 | 正文 | reasoning tokens |
|---|---|---|---|
| max_tokens=1600 | 18.8s | 73 字（被截断） | 1546 |
| max_tokens=1600 + reasoning_effort=low | 8.0s | 138 字 | 342 |
| **max_tokens=1000 + thinking disabled** | **2.4s** | **103 字** | **0** |

选 `thinking disabled`，兼顾速度与内容完整。

### 4.2 症状句跳过慢漏斗

- `xiaozhi_mcp._answer`：`is_symptom_question(text)` 为真时**跳过 `preanswer`**（省 3–6s），
  直接进健康 LLM；
- 症状句**跳过向量 KB**（省 2.5s），改用内置症状常识卡；
- 其它健康问题仍走 `preanswer` + KB（带 2.5s 超时）。

### 4.3 空答兜底

新增 `service/symptom_consult_service.py`：腰疼、眼干、头晕、腹胀、失眠、心慌、咳嗽、便秘、
腹泻、麻木等常见症状的「常见诱因 / 先做什么 / 什么情况就医」安全卡。
LLM 空答或超时时返回该卡，**不再返回“我这边暂时没查到”**。

### 4.4 其它链路

- `xiaozhi_gateway.py` 的语音 LLM 同步 `max_tokens=600` + 关闭 thinking + 空流症状兜底；
- `voice_controller._direct_voice_prompt_and_llm` 语音模式 `max_tokens=900` + 关闭 thinking；
- `_voice_kb_direct_answer`：先判断“定义型/个人句”，个人症状句不再跑 KB v2（preanswer 6.7s → 毫秒级）。

## 5. 验证

- 生产容器直接调 `_answer("我今天腰疼，眼睛有点干涉，帮我分析下原因")`：
  - 修复前：14.3s，返回“我这边暂时没查到”；
  - 修复后（**已预热进程**，与线上 MCP 服务一致）：**3.8s**，返回 118 字正文；
  - 冷进程（`docker exec` 新 Python 进程、未预热）仍会先付 10–15s 模块导入成本，
    这是测量方式导致的，不是线上路径；线上 `start_xiaozhi_mcp` 启动时已执行
    `_warm_answer_stack()`，日志 `[xiaozhi-mcp] answer stack warmed`（2026-12-05 12:09:15）。
- 修复后回答示例：
  > 腰疼和眼睛干涩，今天确实有点遭罪。腰疼可能和您久坐开会、玩手机有关，眼睛干涩也常连着用眼疲劳。
  > 今天先试着热敷腰部十五分钟，眼睛多闭目休息会儿。要是腰疼加重或腿发麻，就得去医院看看了。
- `symptom_consult_service` 单测 4/4 通过；Java 语音路由 14/14；后端症状路由 8/8。
- ESP 真机由用户复测（固件无需为本次修改烧录）。

## 6. 回滚

- 备份目录：`/opt/zhongyi-agentic/backend/_backup_20261205-190303/`（本次 MCP 修改前）；
- 回滚后 `docker compose -f docker-compose.full.yml -f docker-compose.prod.yml up -d --build backend`。

## 7. 与 ESP 专项会话的边界

- 本修复只改后端 `xiaozhi_mcp` / `symptom_consult_service` / `xiaozhi_gateway` / `voice_controller`；
- **不修改** `_scratch/MetalioClaw4` 固件，不烧录 COM4，不影响「康」界面/配对/唤醒词那条线；
- 若 ESP 专项会话也要调 `xiaozhi_mcp.py`，请保留：
  - `MAX_TOKENS=600` + `thinking disabled`；
  - 症状句跳过 `preanswer`/向量 KB；
  - 空答走 `build_symptom_answer()`，不要恢复“没查到”兜底。
