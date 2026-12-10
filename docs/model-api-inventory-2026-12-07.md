# API 大模型清单与业务场景（2026-12-07 复核）

> 本文是「程序当前实际调用哪些大模型 / 各自用在什么业务场景 / 管理端能否查看与配置」的单一事实来源。
> 依据：`backend/app/src` 生产代码检索 + 生产环境管理端实测（2026-12-07 10:5x）。
> 密钥只写环境变量名，不落值。

## 0. 一句话结论

- **生产实际在用的厂商**：腾讯云（语音识别/合成）、API易 APIYI 聚合网关（DeepSeek、通义视觉、向量、重排）、
  阿里云百炼 Qwen Live（实时语音，独立 Key）。
- **管理端入口正常**：`/admin/capabilities`（模型配置中心，8 项业务能力）与 `/admin` →「模型编排」（供应商/模型库）均可用；
  生产实测 8/8 连通性通过、模型列表可抓取、页面无控制台报错。
- **但"模型名"并非全部生效**：`chat_llm`、`image_gen` 两项的主模型字段在运行时代码里**没有任何读取方**，
  页面提示的"保存并立即生效"只对 Key / ASR 引擎 / TTS 音色 / 视觉 / Embedding / Rerank / 实时语音接入点成立。
  （`voice_realtime` 已于 2026-12-07 修复：主模型改为阿里云 Qwen-Audio-Live 接入点并真正被运行时读取。）

## 1. 管理端两个入口

| 入口 | 路径 | 后端接口 | 作用 |
|---|---|---|---|
| 模型配置中心（BYOK） | `/admin/capabilities`（侧边栏「模型配置」） | `/api/v1/admin/capabilities`（GET/`save`/`models`/`test`/`health`，DELETE `/{capability}`） | 按业务能力配置服务商、Key、Base URL、主模型/备选模型；保存后注入进程环境 |
| 模型编排（供应商/模型库） | `/admin` → 侧边栏「模型编排」 | `/api/v1/providers_with_models` 等 | 维护 `system_model_providers` / `system_model_configurations`；聊天与语音实际取这里的模型 |

鉴权：两处均要求 `account_type=admin`（`require_admin`），未带 token 返回 401。
启动时 `capability_config.load_into_env()` 把库里的 BYOK 配置重新注入环境，重启不丢。

## 2. 模型配置中心 8 项能力（生产实测值）

| 能力 id | 当前生产模型 | 服务商 | 业务场景 | 运行时是否读取该模型名 |
|---|---|---|---|---|
| `voice_asr` | `16k_zh`（流式 `16k_zh_large`） | 腾讯云 | 语音识别：App/鸿蒙/ESP 语音输入、`/voice/realtime` 边说边出字 | ✅ `service/tencent_voice.py`、`tencent_stream_asr.py` |
| `voice_tts` | `101002`（默认 `101001`） | 腾讯云 | 语音合成：回复播报、问候/提醒/离线包、`/voice/tts` | ✅ `service/tencent_voice.py`、`tencent_stream_tts.py` |
| `voice_realtime` | 接入点 `qwen-audio-3.1-live` / 会话 `qwen-audio-4.0-realtime-preview` | 阿里云百炼（API易为备选服务商） | 实时语音（Qwen-Audio-Live，端到端可打断） | ✅ `QWEN_LIVE_ENDPOINT_MODEL`（URL）/ `QWEN_LIVE_MODEL`（session.model）；`qwen_realtime.py`、`voice_controller.py` |
| `chat_llm` | `deepseek-v4-flash` | API易 | 主对话/Agent/语音畅聊/综合评估 | ❌ `LLM_DEFAULT_MODEL` 无读取方；实际取 DB 系统模型（`gitcc / deepseek-v4-flash`）或客户端 `model_configuration` |
| `vision` | `qwen3-vl-plus` | API易 | 舌象分析、检查/体检报告图片 OCR、面色观察 | ✅ `records_service`、`tcm_image_analyzer`、`face_analysis_service` |
| `embedding` | `bge-m3` | API易 | 康养/个人知识库向量化、记忆向量 | ✅ `knowledge_service`、`agent/memory` |
| `rerank` | `bge-reranker-v2-m3` | API易 | 知识库召回重排 | ✅ `knowledge_service` |
| `image_gen` | `gpt-image-2.6` | API易 | 运营配图（目录项） | ❌ 后端没有图像生成调用（`IMAGE_MODEL` 无读取方） |

> API易的同一把 Key 会镜像到 `OPENAI_API_KEY` / `LLM_DEFAULT_API_KEY` / `DEEPSEEK_API_KEY`，
> 因此换 Key 对对话、视觉、向量、知识库全链路立即生效；下表中的模型则由各自 `*_MODEL` 环境变量控制。

## 3. 按业务场景分别指定的模型（不在配置中心目录里）

| 业务场景 | 环境变量 | 默认模型 | 代码位置 |
|---|---|---|---|
| 健康概览 AI 解读（缓存 30 分钟） | `AI_OVERVIEW_MODEL` | `deepseek-v4-flash` | `service/records_service.py::get_health_overview_ai` |
| 每日行动指南 | `DAILY_GUIDANCE_MODEL` → `AI_OVERVIEW_MODEL` | `deepseek-v4-flash` | `controller/daily_guidance_controller.py` |
| 穿戴/设备数据解读 | `DEVICE_INTERPRET_MODEL` → `AI_OVERVIEW_MODEL` | `deepseek-v4-flash` | `controller/device_interpret_controller.py` |
| 用药安全咨询 | `MEDICINE_CONSULT_MODEL` → `AI_OVERVIEW_MODEL` | `deepseek-v4-flash` | `service/medicine_consult_service.py` |
| 康养师咨询 AI 复核 | `COACH_REVIEW_MODEL` | `deepseek-v4-flash` | `service/coach_review_service.py` |
| 知识库每日采集抽取 | `HARVEST_LLM_MODEL`（`HARVEST_LLM_EXTRACT=1` 才启用） | `deepseek-v4-flash` | `knowledge_harvest/llm_extract.py` |
| 知识库自动审核 | `HARVEST_REVIEW_MODEL` | `deepseek-v4-flash` | `knowledge_harvest/auto_review.py` |
| 网页链接导入摘要（DeepSeek 分享页→病例） | `IMPORT_SUMMARY_MODEL` | `deepseek-v3` | `service/web_import_service.py` |
| ESP/小智设备语音短答 | `resolve_voice_model()`（DB 系统模型，Key 兜底 `LLM_DEFAULT_API_KEY`） | `deepseek-v4-flash`（该链路必须 `thinking=disabled`、`max_tokens>=600`） | `service/xiaozhi_mcp.py`、`xiaozhi_gateway.py` |
| Qwen Live 实时语音（`/voice/companion/stream`、手机 `/voice/qwen`、ESP） | `QWEN_LIVE_ENDPOINT_MODEL`（接入点，默认 `qwen-audio-3.1-live`）+ `QWEN_LIVE_MODEL`（会话，默认 `qwen-audio-4.0-realtime-preview`）+ `QWEN_API_KEY`/`DASHSCOPE_API_KEY` | `qwen-audio-3.1-live` / `qwen-audio-4.0-realtime-preview` | `service/qwen_realtime.py`、`controller/voice_controller.py` |
| 语音快速兜底 | `VOICE_FAST_MODEL` | `gpt-4o` | `controller/voice_controller.py` |
| Agent 旧链路/意图分类 | `DEEPSEEK_MODEL` / `OLLAMA_MODEL` | `deepseek-chat` / `qwen2.5:7b` | `agent/tcm_builder.py`、`final_agent/builder.py` |

非 API 的本地模型：`TONGUE_CV_MODEL=feature_logit`（舌象本地特征）、RapidOCR（本地报告 OCR）。

## 4. 管理端验收结果（生产，2026-12-07）

| 验收项 | 结果 |
|---|---|
| 页面 `/admin/capabilities` | 200，显示「模型配置中心」「已配置 8 / 8」 |
| 清单接口 | `GET /api/v1/admin/capabilities` → 200，8 项，当前模型与上表一致 |
| 未登录访问 | 401（鉴权正常） |
| 模型抓取 | `chat_llm` 194 个、`vision` 87 个、`embedding` 6 个（API易 `/models`） |
| 整体健康检查 | **8 / 8 通过**（ASR/TTS 腾讯合成 5568 字节、实时语音 Qwen Live 握手、其余 `/models` 可访问） |
| 实时语音修复（11:42） | `voice_realtime` 改为阿里云百炼 + `qwen-audio-3.1-live`，单项握手 3.0s 通过；详见 [`realtime-voice-admin-2026-12-07.md`](realtime-voice-admin-2026-12-07.md) |
| 单项向导 | 打开「对话大模型」显示当前主模型、来源「服务器环境变量」、Base URL、Key 掩码与「备选模型」编辑区 |
| 控制台错误 | 0 |
| 另一入口「模型编排」 | `GET /api/v1/providers_with_models` → 2 个供应商；`gitcc`（APIYI 聚合网关）含 `deepseek-v4-flash / deepseek-v4-pro / qwen3.5-plus / gpt-4o / qwen3-vl-plus` |

截图：`_scratch/admin_capabilities_20261207.png`（清单）、`_scratch/admin_capabilities_20261207_item.png`（对话大模型向导）；
修复后：`_scratch/admin_capabilities_20261207_fixed.png`（清单）、`_scratch/admin_capabilities_20261207_realtime.png`（实时语音向导）。

## 5. 发现的问题（按影响排序）

1. **主模型字段对 2 项不生效**：`LLM_DEFAULT_MODEL`、`IMAGE_MODEL` 全仓库无读取方。
   管理员在配置中心改「对话大模型 / 图像模型」不会改变实际调用模型（改 Key 仍有效）。
   （`voice_realtime` 的 `QWEN_LIVE_ENDPOINT_MODEL` 已于 2026-12-07 接入运行时。）
2. **备选模型不参与切换**：保存后注入 `<CAP>_FALLBACK_MODELS`，但无任何代码读取；实际 fallback 是
   `tcm_builder.py` 里写死的 `deepseek:deepseek-chat, openai:gpt-4o-mini`。
3. **「最近测试」永不显示**：`health_check()` 只对已有 DB 行的能力调用 `record_test`；
   生产 8 项均为 `source=env`（无 DB 行），实测健康检查 8/8 通过后 `last_test_at` 仍为 `None`。
4. **ASR 健康检查实际测的是 TTS**：`voice_asr` 与 `voice_tts` 共用 `test: tencent_voice`（TextToVoice 合成），
   消息同为「合成成功（5568 字节）」，没有真正验证语音识别。
5. **健康检查对 chat/vision/embedding/rerank 只测 `/models`**：只能证明 Key 可用，不能证明模型可推理。

## 6. 复现命令

```powershell
# 接口级只读探测（清单 / 模型抓取 / 健康检查 / 供应商）
python _scratch\capability_admin_live_probe.py
# 页面级验收（Edge headless 登录后截图 + 断言）
node _scratch\admin_capabilities_ui_check_20261207.js
```

> 本文件生成的脚本：`_scratch/capability_admin_live_probe.py`、`_scratch/admin_capabilities_ui_check_20261207.js`。
