# 腾讯云语音 SDK/接口更新与流式 ASR 引擎修复（2026-12-13）

> 触发：用户提供腾讯云「实时语音识别 V2」文档与截图，要求按最新 SDK 接口和 `engine_model_type` 参数调整。
> 结论先行：**链接和截图讲的都是 ASR（语音识别），不是 TTS**；TTS 实测正常，无需改。
> 改完后修掉一个 P0：线上流式识别此前**一直是坏的**。

## 1. 到底改的是什么（别搞混）

| 项 | 用户给的链接 | 实际内容 | 本次动作 |
|---|---|---|---|
| `product/1093/131127` | 实时语音识别 **V2**（WebSocket） | ASR，带说话人分离，`sentences[].sentence` 结构 | ✅ 按它改 |
| 截图文字 | `engine_model_type` 要写 `16k_zh_en_2.0` | 同上，且讲资源包抵扣 | ✅ 照做 |
| TTS | 未提供 | `tts.cloud.tencent.com/stream_ws` | ✅ 实测正常，未动 |

## 2. 发现的 P0：线上流式识别一直是坏的

生产 `.env` 里 `TENCENT_ASR_STREAM_ENGINE=16k_zh_large`。用同一段 16k mono PCM、同一套密钥实测：

| engine_model_type | 事件数 | 结果 |
|---|---|---|
| `16k_zh_large`（原线上配置） | **1** | `ConnectionClosedError: no close frame received or sent`，**无 code、无文本** |
| `16k_zh` | 12 | 正常，`result.voice_text_str` |
| `16k_zh_en_2.0`（新默认） | 12 | 正常，另带 `result.engine_version` |

即：**服务端不认 `16k_zh_large`，握手后直接断开**。旧代码把 `ConnectionClosed` 当普通异常上抛，
日志里看不出原因，用户侧表现就是「唤醒后说话没反应」。

## 3. 代码改动（3 个文件）

| 文件 | 改动 |
|---|---|
| `service/tencent_stream_asr.py` | ① `DEFAULT_ENGINE` → `16k_zh_en_2.0`；② 新增 `_resolve_engine()`，配置成 `_BROKEN_ENGINES`（`16k_zh_large`/`16k_zh_en_large`）时自动纠正并 warning；③ 新增 `_text_of()`，兼容 V2 的 `sentences[].sentence`（原实现只认 `result.voice_text_str`，换 V2 引擎会取不到文本）；④ `_recv()` 单独捕获 `ConnectionClosed`，错误信息写明引擎名与 code |
| `service/capability_config.py` | 默认流式引擎与下拉项改 2.0（`16k_zh_en_2.0` 排最前），placeholder 说明区分一句话/流式 |
| `service/tencent_voice.py` | 去掉 3 处过期的 `16k_zh_large（后续接入）` 说明，改为指向 2.0 |

生产 `.env` 已改：`TENCENT_ASR_STREAM_ENGINE=16k_zh_en_2.0`（改前自动备份 `.env.bak-asr-<时间戳>`）。

## 4. 验证证据（全部实跑）

```text
本地  _scratch/verify_asr_fix.py
      故意配 16k_zh_large → 实际引擎 16k_zh_en_2.0，partials=10，
      final=今天早餐吃了燕麦和鸡蛋，感觉有点乏力。 RESULT: PASS

生产容器  docker exec zhongyi-backend python /tmp/_probe.py
      ENGINE=16k_zh_en_2.0  PARTIALS=10  FINAL=今天早餐吃了燕麦和鸡蛋，感觉有点乏力。

配置生效  docker exec zhongyi-backend printenv → TENCENT_ASR_STREAM_ENGINE=16k_zh_en_2.0
代码生效  docker exec zhongyi-backend grep DEFAULT_ENGINE → 16k_zh_en_2.0
一致性    DEPLOY_CONSISTENCY_GATE PASS（10 文件 × 宿主机 + backend/worker/xiaozhi-mcp）
TTS       _scratch/probe_tts.py → 首包 562ms、31 块、14688 字节（未受影响）
```

## 5. 部署记录

- 后端 3 文件：`service/tencent_stream_asr.py`、`service/capability_config.py`、`service/tencent_voice.py`
- 顺带补部署了本轮早先改的 `controller/voice_controller.py`（CHOICE-003）。
  **一致性门禁先报了 FAIL**——`zhongyi-xiaozhi-mcp` 容器里还是旧版，正是 ESP-035 那类「只部署调用方」的坑；
  重建 MCP 容器后才 PASS。
- 备份：`/opt/zhongyi-agentic/backend/_backup_20261213-174029`

### 5.1 重建 MCP 容器时踩到两个坑（已修脚本）

`_scratch/rebuild_mcp_container.py` 原先有两处隐患，重建时都会立刻发作：

1. **把引擎写死成 `16k_zh_large`**：脚本里是独立的一份 ENVS 字典，不读 `.env`。
   重建会把「刚修好的引擎」再改回坏值 → 已改为 `16k_zh_en_2.0` 并注明原因。
2. **重建时丢掉健康探针**：该容器是独立进程、**不监听任何端口**，
   旧探针 `curl localhost:8000/health` 必然失败 → 容器长期 `unhealthy`，运维会习惯性无视告警。
   脚本已改为读 `/app/data/xiaozhi_mcp_status.json`（至少一个接入点 `state=ready` 才算健康），
   重建后实测 `Up (healthy)`。

```text
重建前: zhongyi-xiaozhi-mcp Up 4 minutes (unhealthy)   ← 探针探错端口
重建后: zhongyi-xiaozhi-mcp Up 57 seconds (healthy)
容器内: TENCENT_ASR_STREAM_ENGINE=16k_zh_en_2.0
```

## 6. 未验证（不得写成已验证）

- **2.0 资源包是否真的开始抵扣**：只能在腾讯云控制台「资源包管理」看那 60 小时包的「已使用」是否增长。
  API 侧看不到记账结果；实测响应里的 `engine_version` 返回 `1`，**不能**当作计费版本证据。
- 真机声学验收（对着 ESP/手机说话）：本次是用 PCM 文件在服务端链路验证，不等于现场喊话通过。
- `resource pack` 的历史用量按腾讯云规则**无法追溯抵扣**，此前已产生的用量仍需按实际引擎补包。

## 7. 相关登记

`docs/ISSUE_REGISTER.json` / `.md` → `VOICE-006`（P0，fixed）。
