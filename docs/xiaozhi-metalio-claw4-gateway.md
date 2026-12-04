# Metalio Claw4（小智协议）接入灵动康养网关

> 目标：Claw4 只做“耳朵和嘴”，ASR / LLM / TTS / 档案与日报都由我们的后端负责。
> 设备固件基于 [CloudZao/MetalioClaw4](https://github.com/CloudZao/MetalioClaw4)（小智 xiaozhi-esp32 主线）。

## 1. 已实现（2026-12-02）

| 能力 | 端点 / 说明 |
|---|---|
| OTA 配置 | `GET/POST https://tend.ldityun.com/api/v1/xiaozhi/ota/` → 返回 `websocket.url` 与 `token` |
| 语音 WebSocket | `wss://tend.ldityun.com/api/v1/xiaozhi/v1/?token=…&device_id=…` |
| 协议 | `hello` → `listen start/stop/detect` → Opus 16k/60ms 二进制帧 → `stt` partial/final → `tts start/sentence_start/stop` + Opus 音频 |
| ASR | 复用腾讯云流式 ASR（`tencent_stream_asr.StreamingAsr`） |
| LLM | 复用 V3 康养师提示词（`voice_prompt_v3`）+ APIYI `deepseek-v4-flash` 直连 |
| TTS | 复用腾讯云流式 TTS（PCM 16k）→ libopus 编码 60ms 帧 |
| 打断 | 设备 `listen state=detect` → 取消回答并立即停发音频（实测停后 0 字节） |
| 首音垫句 | 默认先播“嗯，我在听。”（`XIAOZHI_FILLER=0` 关闭），实测首音 **1002ms** |
| 流量 | `xiaozhi_traffic` 表按设备/天累计；`GET /xiaozhi/usage/{device_id}` |
| 设备鉴权 | `xiaozhi_devices` 表：OTA 首次登记设备 → 下发独立 token；WS 按 token 查设备，可绑定 `member_id`；旧全局 token 仅联调兼容 |
| 管理页 | PC 管理端「小智设备」`/admin/xiaozhi`：设备列表、本月流量百分比、绑定成员、重置 token、复制 OTA 地址（截图 `_scratch/admin_xiaozhi.png`） |
| 语音记指标 | “记一下血压 130/80 / 心率 78 / 体重 65.5 / 血氧 96 / 体温 36.5” → `wearable_metrics`（source=voice）+ 语音确认；没有“记一下/记录/上报”等指令词不触发 |
| 配额 | `XIAOZHI_MONTHLY_MB`（默认 300）；≥80% 告警日志，≥95% 只回一句“流量用完，连 Wi-Fi”（实测 95.4% → blocked=true） |

> 路径说明：nginx 只把 `/api/` 反向代理到后端（含 WebSocket Upgrade），所以网关挂在
> **`/api/v1/xiaozhi/`** 下；如果直接用 `/xiaozhi/...` 会落到 SPA 静态路由并返回 405。

管理员接口（Bearer admin token）：

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/api/v1/admin/xiaozhi/devices` | 设备列表 + 本月流量/百分比 |
| PUT | `/api/v1/admin/xiaozhi/devices/{id}/member` | 绑定/解绑成员（`{"member_id": "..."}`，空=解绑） |
| POST | `/api/v1/admin/xiaozhi/devices/{id}/reset-token` | 重置设备 token（设备重新 OTA 生效） |

设备绑定（2026-12-04，设备端页面已上线固件）：

| 方法 | 路径 | 说明 |
|---|---|---|
| POST | `/api/v1/xiaozhi/device-bind-code` | 手机 App 登录态生成 6 位配对码（5 分钟） |
| POST | `/api/v1/xiaozhi/device-bind` | 设备提交配对码，绑定家庭/成员/模式并返回设备 token |
| GET | `/api/v1/xiaozhi/device-binding` | 查询绑定状态、家庭名、模式、成员列表（固件开机/刷新时调用） |

固件页面、构建/烧录与真机验证见 `docs/metalio-device-binding-2026-12-04.md`。

代码：

- `backend/app/src/controller/xiaozhi_controller.py`
- `backend/app/src/service/xiaozhi_gateway.py`
- `backend/app/src/service/opus_codec.py`（libopus ctypes，无第三方包）
- `backend/app/src/model/xiaozhi_models.py`
- Dockerfile 增加 `libopus0`

## 2. 环境变量

| 变量 | 默认 | 说明 |
|---|---|---|
| `XIAOZHI_DEVICE_TOKEN` | `lingdong-device-dev` | 设备鉴权令牌（OTA 下发给设备，WS 校验）；**上线前必须改强随机值** |
| `XIAOZHI_WS_URL` | `wss://tend.ldityun.com/api/v1/xiaozhi/v1/` | OTA 下发的 WS 地址 |
| `XIAOZHI_MONTHLY_MB` | `300` | 月流量配额 |
| `XIAOZHI_FIRMWARE_VERSION` | `1.0.0` | OTA 返回的版本号（不做真 OTA 升级） |

## 3. 设备侧（固件）

1. 克隆主线并按 ESP-IDF **v5.5.4** 编译（`idf.py build`，无需 set-target）；
2. 改 OTA 地址（两处默认值 + 强制写 NVS，避免旧 NVS 继续用 tenclass）：
   - 用脚本一键改（推荐）：
     ```powershell
     git clone https://github.com/CloudZao/MetalioClaw4.git
     python _scratch/patch_claw4_ota.py --repo .\MetalioClaw4
     ```
   - 手工改：
     - `main/application.cc` 第 477 行 `kDefaultOtaUrl` 改成 `https://tend.ldityun.com/api/v1/xiaozhi/ota/`，
       并把“NVS 为空才写默认”的分支改成**每次启动强制写入**（否则已烧录设备会沿用 NVS 里的旧地址）；
     - `main/ota.cc` 第 75 行同样改默认值，`GetCheckVersionUrl()` 直接返回常量（忽略旧 NVS）。
3. 烧录：`idf.py -p <PORT> flash monitor`；日志出现 `OTA URL forced: https://tend.ldityun.com/api/v1/xiaozhi/ota/` 即生效；
4. 想切回官方云：`git checkout main/application.cc main/ota.cc` 后重编译烧录；
5. 4G：保持原厂 NT26 + 内置卡，设备「网络配置」切 4G 模式；APN 一般自动，异常按运营商填。

## 4. 实测结果（模拟客户端，生产容器内）

| 项 | 结果 |
|---|---|
| OTA | 200，返回 `wss://tend.ldityun.com/api/v1/xiaozhi/v1/` + **设备独立 token**（同设备重复请求 token 不变） |
| 鉴权 | 本设备 token 握手成功；伪造 token 被 4401 拒绝 |
| hello | 服务器回 `hello`，`audio_params=opus/16000/1/60ms` |
| ASR | 5.1s 问题音频 → partial 逐步出字，final 完整 |
| LLM | V3 口吻：“最近睡不好，白天确实没精神，挺难受的。您一般是躺下睡不着，还是半夜总醒？” |
| TTS | Opus 音频下发，文字无 `[[p=]]` 标记 |
| 打断 | `detect` 后 `audio_after_detect = 0` |
| 首音 | 垫句“嗯，我在听”后 **551ms**（另一次 1002ms），随后 V3 正式回答 |
| 流量 | 单轮约 46–69KB（含 partial 文本与垫句）；300MB ≈ 20–27 小时/月；95.4% 配额实测 `blocked=true` |
| 语音记录 | “记一下血压 130/80” → 语音“记下了，血压 130/80 mmHg”，DB 落 `blood_pressure/130-80/source=voice`；7 条解析用例全过（含“我最近血压 130/80”不触发） |
| 公网链路 | 容器内走 `https://…/api/v1/xiaozhi/ota/` 拿 token → 公网 `wss://…/api/v1/xiaozhi/v1/` 完整对话：`first_audio_ms=1088` |
| 重启不丢 | 重启 backend 后同一设备 OTA token 不变（`same_token_after_restart=True`） |
| 管理接口 | 列表/绑定成员/重置 token 均 200，重置后 OTA 立即返回新 token |

## 4.1 家庭语音成员选择（2026-12-04，已部署验证）

设备绑定为 `family` 模式时，一次语音会话内可以直接说：

- “我是黄磊” / “我叫黄磊”
- “换成妈妈” / “切换到爸爸” / “用老婆的档案”
- “我是家属” / “我是谁” → 反问“请问是哪位？”并报出家庭成员名字

实现（后端，不需要改固件）：

| 文件 | 内容 |
|---|---|
| `app/src/service/xiaozhi_member.py`（新） | 纯逻辑：姓名/关系词（爸妈、老公老婆、儿子女儿、家属）匹配、意图解析、同句剩余问题、提示词拼装 |
| `app/src/service/xiaozhi_gateway.py` | 会话开始加载绑定家庭与成员；每轮先做成员选择，再走统一前置回答（安全→真实数据→知识库→日期），最后把“当前成员 + 今日真实上下文”注入 LLM |
| `backend/tests/test_xiaozhi_member.py`（新） | 19 条纯逻辑单测，标准库 `unittest` |

关键行为：

- 切换成功后先说“好，现在按黄磊来说。”；同一句话里还有问题（“我是黄磊，我血压高吗”）会接着回答，且用新成员的数据；
- 当前成员写回 `xiaozhi_devices.member_id`，同时同步 `device_bindings.default_member_id`，设备端「系统信息 → 设备绑定」刷新即可看到新的“当前成员”；
- `single` 模式不允许多成员切换（避免串档）；
- 未绑定设备没有档案，仍执行安全闸门；具体指标问题会返回“暂时没有记录”，不编造；
- 所有回答复用 `chat_preanswer_service.preanswer`（急症/自伤/用药安全、真实数据、知识库、日期/时间），这正是 2026-12-03 P0 规则要求的统一入口。

**部署状态：已部署（2026-12-04 09:0x）。** `deploy_backend_fix.py` 上传 2 个文件并重建 backend，备份目录
`/opt/zhongyi-agentic/backend/_backup_20261204-085351`；容器 healthy，plans/manifest 200；无数据库迁移。

部署后验证（生产）：

| 项 | 证据 |
|---|---|
| 设备会话加载绑定上下文 | `[xiaozhi] session device=80:f1:b2:d2:ec:a7 member=2f0698bd… family=我的家庭 mode=family members=35` |
| 语音切换成员 | 用设备 token/device_id 模拟设备走完整 WS（hello → 31 帧 Opus → listen stop）：ASR `我是李芳。` → TTS `好，现在按李芳来说。`；`member switch … member=李芳` |
| 切换持久化 | `xiaozhi_devices.member_id` 与 `device_bindings.default_member_id` 都变为 `320ffadd…（李芳）`；下一会话 `session … member=320ffadd…` |
| 统一前置回答 | 李芳下问“我最新血压多少” → `preanswer … type=data_local member=320ffadd…` → TTS `没有查到血压记录。`（不编造） |
| 反向切换 | “我是王小明” → `member switch … member=王小明`，持久化回 `2f0698bd…`（恢复原状态） |

验证脚本在 `_scratch/run_ws_member_test.py` + `_scratch/ws_member_test.py`（容器内运行，音频由 Windows TTS 生成 16k WAV）。
**真人对着 Metalio 设备说话尚未验证**：设备在现场会拾取环境人声（串口可见 `Application: >>` 转写），本轮 PC 扬声器播放未能可靠触发；需人工对设备说“我是李芳”再核对绑定页当前成员。

人工对设备验收（待做，结果同样会写日志/文档）：

1. 设备绑定为 `family` 模式（≥2 个成员）；
2. 对设备说“我是李芳”，应听到“好，现在按李芳来说。”；
3. 紧接着问“我最新血压多少”，回答只能引用李芳的数据；
4. 「系统信息 → 设备绑定」刷新，当前成员应为李芳。

声纹识别按用户 2026-12-04 决定**暂不做**；当前“口头报名 + 持久化 + 设备显示当前成员”即为可验收闭环，以后要加再按腾讯云 VPR / WeSpeaker 方案评估。

## 5. 已知限制（下一轮）

- 首音约 4–5s：ASR final + LLM 首 token + TTS 首包；已用垫句压到 1s，正式回答仍受 LLM 首 token 限制；
- 鉴权已改为设备独立 token（`xiaozhi_devices`），管理页 `/admin/xiaozhi` 可绑定成员/重置 token；
- 未接 MCP（设备拍照/定位等能力）；日报目前是“记指标”级别，未做自然语言生成日报；
- 设备绑定页已上线（2026-12-04），但还没有用 App 生成的码在设备键盘上完成一次联合绑定；
- 家庭语音成员选择代码已完成（2026-12-04），**后端未部署**，真机尚未验收；声纹识别未开始；
- **固件补丁已生成但未编译**：本机没有 ESP-IDF v5.5.4，`_scratch/patch_claw4_ota.py` 只做了源码替换（diff 仅 2 个文件），
  需要你在有 ESP-IDF 的机器上 `idf.py build` 验证后烧录；
- **未上真机**：以上全部为容器内模拟客户端，设备到货后需改 OTA 地址联调；
- 未做 4G 断线重连/心跳（xiaozhi 自带 ping/pong，需真机验证）。

## 6. 回滚

- 设备：OTA 地址改回官方 `https://api.tenclass.net/xiaozhi/ota/`（或原厂固件）；
- 后端：移除 `xiaozhi_router` 注册即可（不影响现有 App/语音接口）；
- 流量表可保留，不影响其他业务。
