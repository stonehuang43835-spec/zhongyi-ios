# 企业 BYOK · 模型配置中心（PC 管理端）

> 面向「程序交付给企业集团、由企业自备 Token」的场景。管理员在 PC 管理端按**业务能力**逐项配置服务商与密钥；
> 保存后加密落库并**立即注入后端进程环境**，现有服务（语音、对话、视觉、知识库）读取同一份配置。

## 1. 入口与页面

- 页面：`/admin/capabilities`（需管理员登录）
- 代码：`frontend/src/views/admin/CapabilityCenterPage.tsx`、`frontend/src/api/modules/capabilityAdmin.ts`
- 导航：管理后台侧边栏「模型配置」

向导流程：**选业务 → 选服务商（带申请链接）→ 粘贴 Key / 填 BaseURL 与模型 → 测试连接 → 保存并生效 → 下一项**。

已配置的环境变量会直接显示在页面上：每个能力显示「服务商 · 主模型」，打开后顶部有
「当前主模型 / 来源（企业配置或环境变量）/ Base URL / Key 掩码」；主模型可从服务商模型列表下拉选择，
并可添加多个**备选模型**（存 `capability_credentials.extra.fallbacks`，同时注入 `<CAP>_FALLBACK_MODELS` 环境变量）。

模型列表来源：
- 聚合平台（APIYI 等 OpenAI 兼容）：调用 `GET {base_url}/models` **自动抓取**，按能力过滤
  （embedding 只留 embed/bge，rerank 只留 rerank，vision 留 vl/vision/多模态，realtime 留 realtime/omni，图像留 image/flux 等）；
- 腾讯云：内置引擎/音色列表（ASR：`16k_zh_large/16k_zh/...`；TTS：`101001…`）。

新客户首次打开时这些字段为空，按向导申请；粘贴 Key 后点「测试连接」，成功后会自动抓取模型并下拉可选。

## 2. 业务能力清单

| 能力 | 目录 id | 已知服务商 | 运行时读取的变量 |
|---|---|---|---|
| 语音识别 ASR | `voice_asr` | 腾讯云 | `TENCENTCLOUD_APP_ID/SECRET_ID/SECRET_KEY` |
| 语音合成 TTS | `voice_tts` | 腾讯云 | 同上 + `TENCENT_TTS_*` |
| 实时语音（Qwen-Audio-Live） | `voice_realtime` | 阿里云百炼（主）、API易（备选） | `QWEN_API_KEY`/`DASHSCOPE_API_KEY`、`QWEN_WORKSPACE_ID` + `QWEN_LIVE_ENDPOINT_MODEL`（接入点）+ `QWEN_LIVE_MODEL`（会话） |
| 对话大模型 | `chat_llm` | API易 | `OPENAI_*`、`LLM_DEFAULT_*`、`DEEPSEEK_*` + `LLM_DEFAULT_MODEL` |
| 视觉（舌象/OCR） | `vision` | API易 | `OPENAI_*` + `VISION_MODEL` |
| Embedding | `embedding` | API易 | `OPENAI_*` + `EMBEDDING_MODEL` |
| Rerank | `rerank` | API易 | `OPENAI_*` + `RERANK_MODEL` |
| 图像生成（可选） | `image_gen` | API易 | `OPENAI_*` + `IMAGE_MODEL` |

> API易的同一把 Key 会镜像到 `OPENAI_API_KEY`、`LLM_DEFAULT_API_KEY`、`DEEPSEEK_API_KEY`，因此现有对话/知识库链路无需改代码。

## 3. 后端实现

| 文件 | 说明 |
|---|---|
| `backend/app/src/service/capability_config.py` | 静态目录、Fernet 加密、环境注入、保存/清除、连通性测试、整体健康检查 |
| `backend/app/src/model/capability_models.py` | `capability_credentials` 表（密文 + 最近测试结果） |
| `backend/app/src/controller/capability_config_controller.py` | `/api/v1/admin/capabilities` 管理接口（复用 admin 鉴权） |
| `backend/app/src/common/config/app_config.py` | 启动时 `load_into_env()` 把库里的配置注入环境 |

### API

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/api/v1/admin/capabilities` | 业务清单 + 当前状态（db/env/none） |
| POST | `/api/v1/admin/capabilities/save` | `{capability,provider,values,base_url,model}`，加密落库 + 立即生效 |
| POST | `/api/v1/admin/capabilities/test` | 未保存也可测：OpenAI 兼容测 `/models`，腾讯测 TTS 合成，实时语音测 WSS 握手 |
| POST | `/api/v1/admin/capabilities/models` | 抓取可选模型：`{capability,provider,values,base_url}`；返回 `{models,total,source}` |
| POST | `/api/v1/admin/capabilities/health` | 逐个测试已配置能力，汇总通过数 |
| DELETE | `/api/v1/admin/capabilities/{capability}` | 清除企业凭证（环境变量保留到下次重启） |

### 安全

- 凭证用 Fernet 加密，密钥由 `CAPABILITY_CONFIG_SECRET`（缺省回退 `JWT_SECRET_KEY`）派生；接口不回显密钥。
- 仅 `account_type=admin` 可访问；保存记录 `updated_by`。
- 保存顺序：先注入环境 → 再落库（注入失败不保存）。

## 4. 企业交付步骤

1. 管理员登录 PC 管理端 → 模型配置；
2. 按「语音 ASR → 语音 TTS → 实时语音 → 对话 LLM → 视觉 → Embedding → Rerank」逐项配置；
3. 每项先「测试连接」，通过后「保存并生效」；
4. 全部完成后点「整体健康检查」，要求全部通过（未配置的可选项会显示“未配置”）；
5. 打开 App/Web 做一轮真实对话、舌象上传、语音播报验证。

## 5. 回退

- 单项回退：删除该能力凭证（DELETE），重启后回到服务器环境变量；
- 全局回退：保留服务器 `.env` 原值即可（DB 配置优先，删除后自动回落）；
- 代码回退：后端镜像回滚上一版本（`/opt/zhongyi-agentic/backend/_backup_*`）。

## 6. 验收清单（部署后执行）

- [ ] `GET /api/v1/admin/capabilities` 返回 8 项能力与状态；
- [ ] 保存测试 Key → 状态变 `db/已生效`，`POST /test` 通过；
- [ ] 保存后 `/voice/health` 的 `streaming` 仍为 true；
- [ ] 语音合成、对话、Embedding 各做一次真实请求；
- [ ] 清除凭证后回落到环境变量。

> 当前状态：**已上线并通过生产验证**（2026-12-01 16:xx）。
>
> | 验收项 | 结果 |
> |---|---|
> | 能力清单 | `GET /api/v1/admin/capabilities` 返回 8 项；页面显示「已配置 8/8」 |
> | 环境变量兜底 | 8 项初始来源均为 `env`（腾讯云语音 + APIYI） |
| 当前主模型展示 | 8 项均显示服务商 + 主模型（ASR `16k_zh`、TTS `101001`、L3 `qwen3.5-omni-flash-realtime`、LLM `deepseek-v4-flash`、视觉 `qwen3-vl-plus`、Embedding `bge-m3`、Rerank `bge-reranker-v2-m3`、图像 `gpt-image-2.6`）与 Key 掩码 |
| 模型自动抓取 | APIYI：chat 197 个、embedding 6 个、realtime 7 个；腾讯：TTS 音色 7 个 |
> | 单个测试 | `voice_tts` 合成成功（5568 字节）、`voice_realtime` WSS `session.created` |
> | 整体健康检查 | 后台 API 与页面均 **8/8 通过** |
> | 保存并生效 | 保存 `image_gen` 后状态 `db`、`IMAGE_MODEL` 注入；`/models` 测试通过 |
> | 重启不丢 | 重启 backend 后仍为 `db`，启动日志 `[capability] 启动注入 1 个业务能力配置` |
> | 清除回落 | 清除后状态回到 `env` |
>
> 截图：`_scratch/admin_capabilities.png`（清单）、`_scratch/admin_capabilities_wizard.png`（向导）、
> `_scratch/admin_capabilities_health.png`（健康检查 8/8）。

## 7. 安全风险（交付前必须处理）

- 生产默认管理员 `admin@qq.com` **已于 2026-12-01 改名为 `ldy-admin@qq.com` 并重置密码**；
  新密码不写入本仓库/文档，交付企业时再按企业要求改一次。
- 初始化脚本 `database/postgresql/init.sql` 仍会在**全新数据库**上创建 `admin@qq.com`（密码=邮箱）；
  企业部署前必须删除该 seed 或改成一次性随机密码。
- 管理员若把 Key 粘贴到不可信终端，仍会泄露；页面已做密码框与不回显，但不做二次加密传输之外的保护。
- 健康检查会真实调用各服务商（产生少量费用），建议交付时执行一次即可。

## 8. 2026-12-07 生产复验与已知缺口

复验结论：页面、接口、模型抓取、整体健康检查均正常（8/8），详情见
[`docs/model-api-inventory-2026-12-07.md`](model-api-inventory-2026-12-07.md)；
实时语音已改为阿里云 Qwen-Audio-Live 并完成生产验证，见
[`docs/realtime-voice-admin-2026-12-07.md`](realtime-voice-admin-2026-12-07.md)。

复验同时确认以下缺口（均为"页面能配、运行时不生效"或统计不落库，按影响排序）：

1. `chat_llm` 的 `LLM_DEFAULT_MODEL`、`image_gen` 的 `IMAGE_MODEL`
   在运行时代码里**没有读取方**：主对话实际取 `system_model_configurations`（`gitcc / deepseek-v4-flash`），
   图像生成没有实现。改这两项的模型名不会改变实际调用。
   `voice_realtime` 已修复：主模型改为阿里云 Qwen-Audio-Live 接入点 `qwen-audio-3.1-live`，
   运行时读取 `QWEN_LIVE_ENDPOINT_MODEL`；会话模型 `QWEN_LIVE_MODEL` 默认 `qwen-audio-4.0-realtime-preview`（duplex 必需）。
2. 备选模型写入 `<CAP>_FALLBACK_MODELS` 环境变量，但**没有代码读取**；实际 fallback 仍是
   `agent/tcm_builder.py` 里写死的 `deepseek:deepseek-chat` / `openai:gpt-4o-mini`。
3. `health_check()` 只对已有 `capability_credentials` 行的能力记录 `last_test_*`；
   生产 8 项均为 `source=env`，因此健康检查通过后页面「最近测试」仍为空。
4. `voice_asr` 与 `voice_tts` 共用腾讯 TTS 合成测试，ASR 连通性并未真正验证。
5. `chat/vision/embedding/rerank` 的单项测试只请求 `/models`，只能证明 Key 有效，不能证明模型可推理。

复验脚本：`_scratch/capability_admin_live_probe.py`、`_scratch/admin_capabilities_ui_check_20261207.js`；
截图：`_scratch/admin_capabilities_20261207.png`、`_scratch/admin_capabilities_20261207_item.png`。
