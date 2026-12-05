# Metalio Claw4：官方固件 + 康 UI + MCP 问答（2026-12-04）

## 1. 已打通：原厂语音 + 本程序问答

链路：

```
设备原厂语音（小智 AI） → xiaozhi agent（xiaozhi.me）
  → MCP 工具 kangyang_qa → 我方后端
  → 安全闸门/真实数据/知识库/V3 LLM → MCP text
  → 原厂 TTS 播报
```

- MCP endpoint 由小智控制台「智能体 → 配置 → 扩展能力 → MCP 接入点」生成；
  我方向该 endpoint 主动建立 WSS，作为 MCP Server。
- 工具：`kangyang_qa(question)`；后端实现 `backend/app/src/service/xiaozhi_mcp.py`。
- 账号映射：`XIAOZHI_MCP_ACCOUNT_ID` / `XIAOZHI_MCP_MEMBER_ID` / `XIAOZHI_MCP_MEMBER_NAME`，
  另支持 `XIAOZHI_MCP_BINDINGS`（JSON：agentId → account/member/name）。
- 当前生产映射：黄磊 `7d6a50f8-a153-4f2d-b812-eff5aaac9656` /
  `8830ddb9-8ccc-4f0c-8dcd-ba906d94e598`。
- 真机验证（小智 AI 聊天页）：问“我最近血压记录是多少”，设备播报
  “最近一次血压 118/85 mmHg（记录时间 12-04 08:23）”，截图
  `_scratch`/用户提供。
- MCP 工具调用在固件聊天页会显示 `% kangyang_qa...` 占位气泡；已在官方
  `ChatScreen::AddMessage` 过滤（`text[0]=='%'` 或包含 `kangyang_qa`）。

## 2. 官方 + 康 UI 分支

官方源码 worktree：`_scratch/MetalioClaw4_official`，分支 `kang-official`
（基于 `CloudZao/MetalioClaw4` `origin/main` ca3aa3f）。

改动：

- 复制 `CareRingScreen` + `care_mode` 到官方源码；
- `LVAdapterDisplay::SetupUI` 开机 2 秒后加载 `CareRingScreen` 而不是
  `HomeScreen`，保留官方 xiaozhi 协议/agent/语音；
- `Application` 增加 `SendCareModeToServer()` 空实现（官方 agent 不消费 A/B/C）；
- 开机 Logo 改为灵动资源（`ic_boot_logo_320.spng`）；
- 唤醒词改为 **“你好小安”**：使用 ESP-SR 内置 `wn9_nihaoxiaoan_tts2` 模型
  （没有 “Hi 小安” 内置模型），打包为新 `srmodels.bin` 写 `0x111000`，
  启动日志确认 `AfeWakeWord: Model 0: wn9_nihaoxiaoan_tts2`；
- 官方启动流程会在 idle 后关闭 WakeNet：康界面每 2.5s 调
  `EnsureVoiceUiActive()` 兜底拉起；`AudioService` 增加 `wake_word_running_`
  幂等保护，已运行时不重复 `Start`；串口已验证
  `wake word already running, skip Start`，引擎在 idle 后持续运行；
- 中间「康」圆环可点击，直接 `Application::StartListening()`，作为唤醒模型
  之外的确定性入口；圆环内层与“康”图均移除 `LV_OBJ_FLAG_CLICKABLE`，避免
  子对象吞点击；底部提示“点圆环或说‘你好小安’”；
- 康界面点圆环不再直接在康页聆听，而是加载官方 `ChatScreen`（原厂语音页），
  并在 350ms 后 `StartListening()`；真机日志
  `ring clicked -> open ChatScreen` → `ChatScreen: load` → `STATE: connecting` →
  `STATE: listening`。此前“康页聆听中但无响应”是因为官方语音页不在前台。
- **传输层优先 WebSocket（关键修复）**：OTA 同时下发 `mqtt` 和 `websocket`；
  官方旧代码先选 MQTT，导致语音进了旧通道。改为
  `if (ota.HasWebsocketConfig()) WebsocketProtocol; else MqttProtocol`。
  真机/生产验证：用户说“帮我看一下我的血压记录”，后端日志
  `[xiaozhi-mcp] llm q=帮我看一下我的血压记录 len=72`、
  `tools/call ... ms=7024`，证明 WebSocket → agent → MCP 已通。
- 康界面右上角新增 WiFi/4G 信号图标，每 500ms 按
  `Board::GetInstance().GetNetworkStateIcon()` 刷新。
- 官方 `ChatScreen::AddMessage` 过滤工具占位气泡；
- CMake 加入 care_ring_screen/care_mode。

构建：

```
IDF_PATH=C:\idf5\esp-idf-v5.5.4
python C:\idf5\esp-idf-v5.5.4\tools\idf.py -DCMAKE_NINJA_FORCE_RESPONSE_FILE=1 build
```

结果：`build/xiaozhi.bin` 8,323,472 字节；`resources.bin` 3,276,965 字节
（已把 `ic_kang_220` / `ic_logo_56` / `ic_boot_logo_320` 加入官方
`xingzhi-assets` 并重新生成，app 与 resources 的资源表/checksum 匹配）。
官方 ota_0 9MB 可放；构建末尾可能仍有 `ota_1 too small` 警告
（ota_1 4MB 是 ESP-Claw 分区，不是本 app），不影响 ota_0 启动。

烧录（保留原厂 NVS/激活 token）：

```
python -m esptool --chip esp32p4 -p COM4 -b 921600 write_flash --flash_size 32MB \
  0x200000 build/xiaozhi.bin \
  0xf00000 build/mmap_build/xingzhi-assets/resources/resources.bin
```

资源镜像包含灵动 Logo/「康」图；官方 resources 分区在 0xf00000（4MB），
本镜像 3.1MB，fits。NVS 在 0x3c000，不覆盖。

自动化脚本：`_scratch/flash_official_kang.ps1 -Port COM4`（会检查串口、
写 app+resources、抓 25 秒启动日志）。

## 3. 当前阻塞

2026-12-04 17:10 设备 COM4 消失（USB 被拔/换口），无法烧录和真机验收
“无气泡 + 康 UI”。设备重新连接后按上节烧录，然后：

1. 开机应进入「康」圆形界面；
2. 小智 AI 页问血压，不再出现 `% kangyang_qa...`；
3. 回答 118/85 仍来自 MCP。

## 4. 待办

- 真机验收官方+康 UI（A/B/C 按钮、设置、状态刷新）；
- A/B/C 服务端语义：官方 agent 目前不消费，需要在小智控制台角色提示词或
  MCP 参数里带 mode，才能实现 A 主动/B 纠错/C 问答；
- 动态映射表（agentId/设备）落库，当前 env/JSON；
- 康 UI 资源/官方资源冲突检查（如果官方其他 App 使用被替换资源）。
