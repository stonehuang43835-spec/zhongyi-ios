# Metalio Claw4 设备绑定页（DeviceBindingScreen）

- 日期：2026-12-04
- 固件：`MetalioClaw4`（小智 xiaozhi-esp32 主线，ESP-IDF v5.5.4，ESP32-P4，720×720）
- 真机：COM4，MAC `80:f1:b2:d2:ec:a7`
- 目标：设备开机可查/显示绑定状态；未绑定可输入手机 App 生成的 6 位配对码；已绑定显示家庭、模式与当前成员。

## 1. 本轮交付

| 项 | 状态 |
|---|---|
| `DeviceBindingScreen`（查询 / 未绑定键盘 / 已绑定信息 / 错误重试） | 已实现并真机运行 |
| 开机未绑定引导（已绑定不打断聊天） | 已实现并真机验证 |
| 「系统信息 → 设备绑定」入口 | 已实现（点击路径需人工点一次） |
| i18n：新增 32 条文案（zh-CN / en-US） | 已加 |
| 开机 `lv_screen_load` 卡死 + task_wdt | 已修复（见 §5） |
| 后端接口 | 无改动，复用生产已上线接口 |

代码：

- `_scratch/MetalioClaw4/main/display/screen/device_binding_screen/device_binding_screen.h`
- `_scratch/MetalioClaw4/main/display/screen/device_binding_screen/device_binding_screen.cc`
- 入口：`main/application.cc`（开机引导）、`main/display/screen/info_screen/info_screen.cc`（系统信息入口）
- 文案：`main/i18n/catalog.json`

## 2. 后端契约（生产已上线）

统一响应外壳为 `{RequestId, Code:"Success", Message, Data, Success:true}`。

| 方法 | 路径 | 用途 |
|---|---|---|
| GET | `/api/v1/xiaozhi/device-binding?device_id=<mac>&token=<device_token>` | 查询绑定状态；未绑定返回 `Data.bound=false`；已绑定返回 `family_name/mode/default_member_id/members[]` |
| POST | `/api/v1/xiaozhi/device-bind` `{"device_id":"<mac>","code":"123456"}` | 设备提交配对码；成功返回 `bound/mode/family_id/default_member_id/device_token` |
| POST | `/api/v1/xiaozhi/device-bind-code` | **手机 App 登录态**生成 6 位配对码（5 分钟有效）；设备端无权调用 |

固件设备令牌来自 OTA 写入的 NVS `websocket/token`；绑定成功返回的 `device_token` 会写回同一 NVS。

> 现状：`device-bind-code` 还没有任何客户端接入，所以「未绑定 → 输入配对码 → 绑定成功」需要等手机 App 侧开发后才能走通；设备端页面与接口已就绪。

## 3. 交互与状态

开机：

1. `Application` 打开 `ChatScreen` 后调用 `DeviceBindingScreen::ShowAtBootIfUnbound(chat)`；
2. 后台等待 2.5s → GET 绑定状态（失败重试一次，间隔 3s）；
3. `bound=false` 且当前仍在聊天页 → 创建并加载绑定页（删除旧聊天页）；
4. `bound=true` 或查询失败 → 保持聊天页，不打断语音。

未绑定页：设备 ID、6 位配对码输入框、数字键盘（清除/删除）、确认绑定；失败提示「配对码无效或已过期」；底部提示 5 分钟有效。

已绑定页：家庭、模式（单人/家庭）、当前成员（按 `default_member_id` 匹配 `members[]`）、家庭成员列表；「刷新状态」「开始使用」。

错误态：网络/服务异常显示错误原因 + 重试；页内首次查询失败会自动 1.5s 后重试一次（开机瞬间语音 WebSocket 建连会抢占网络，实测需要重试）。

## 4. 构建 / 烧录 / 抓日志（本机）

本机 ESP-IDF 与工具链（PATH 里默认没有）：

```powershell
$env:IDF_PATH='C:\idf5\esp-idf-v5.5.4'
$env:IDF_TOOLS_PATH='C:\Espressif'
$env:IDF_PYTHON_ENV_PATH='C:\Espressif\python_env\idf5.5_py3.12_env'
$env:ESP_IDF_VERSION='5.5'   # esp_hosted Kconfig 的 $(ESP_IDF_VERSION) 宏需要
$env:PATH='C:\Espressif\python_env\idf5.5_py3.12_env\Scripts;C:\Espressif\tools\cmake\3.30.2\bin;C:\Espressif\tools\riscv32-esp-elf\esp-14.2.0_20260121\riscv32-esp-elf\bin;' + $env:PATH
$py='C:\Espressif\python_env\idf5.5_py3.12_env\Scripts\python.exe'
Set-Location _scratch\MetalioClaw4
& $py 'C:\idf5\esp-idf-v5.5.4\tools\idf.py' -DCMAKE_NINJA_FORCE_RESPONSE_FILE=1 build
```

- `ninja.exe` 不在 `C:\Espressif\tools`，而在 `python_env\idf5.5_py3.12_env\Scripts`；
- 只写 app 分区（约 8.3MB，~45s）：
  ```powershell
  & $py -m esptool --chip esp32p4 -p COM4 -b 921600 --before default_reset --after hard_reset write_flash 0x200000 build/xiaozhi.bin
  ```
- 抓日志：`_scratch/claw4_capture.py`（pyserial，DTR/RTS 不拉高避免 USB CDC 重枚举，读写异常会自动重连）。`idf.py monitor` 在本机 GBK 控制台可能因字符编码崩溃，不作为验收工具。

## 5. 真机验证（2026-12-04）

| 场景 | 做法 | 结果 | 证据 |
|---|---|---|---|
| 已绑定启动（最终固件） | 正常烧录重启 | 加载聊天页；`boot binding check attempt=0 ok=1 bound=1`；不弹绑定页；`task_wdt=0` | `_scratch/claw4_final.log` |
| 未绑定启动（生产分支） | QA 构建仅替换设备 ID 为 `qa-unbound-demo` | `bound=0` → 创建/加载绑定页 → 页内查询首次失败、重试后 200/140 字节 → 未绑定 UI；`task_wdt=0` | `_scratch/claw4_qa_bootbranch.log` |
| 未绑定页渲染 | QA 强制开机进入（fake ID） | `binding state: bound=0`；无崩溃；无 WDT | `_scratch/claw4_monitor5.log` |
| 已绑定页渲染 | QA 强制开机进入（真实 ID） | `binding state: bound=1 family=我的家庭 mode=family members=2`；无崩溃 | `_scratch/claw4_qa_bound2.log` |
| 开机 LVGL 卡死 | 修复前后对比 | 修复前 `lv_screen_load` 内 `lv_inv_area` 卡 10s+、`task_wdt` 连续触发；修复后 0 次 | `_scratch/claw4_monitor2.log`（修复前）/ `claw4_monitor4.log`（修复后） |

修复内容：`application.cc` 开机创建聊天页原使用 `DisplayLockGuard`，而 `LVAdapterDisplay::Lock()` 是空实现，从主事件循环直接操作 LVGL 与渲染任务竞争会在 `lv_screen_load` 卡死；改为 `esp_lv_adapter_lock(-1)` 加锁后正常。

**未采集界面截图**：设备当前没有截图/投屏通道，触摸也只能人工点。UI 以「渲染函数无崩溃 + 状态日志 + 布局代码」验证；数字键盘的实际点击路径仍需人工点一次。

## 6. 已知限制

- 手机 App 侧还没有「生成配对码 / 选择家庭与成员 / 单人-家庭模式」页面，未绑定设备目前无法完成绑定；
- 没有二维码（计划与 App 扫码一起做）；
- 没有设备端解绑：后端无解绑接口，页面提示「在手机 App 解绑后重新绑定」；
- 测试机当前绑定在测试账号 demo 的「我的家庭」（此前联调遗留）；再次 `device-bind` 会覆盖绑定（后端 upsert）；
- 开机 OTA 偶发 502 会让启动多等 ~20s（与本次改动无关）；
- 源文件保留 QA 开关 `kQaForceShowAtBoot` / `kQaDeviceIdOverride`，默认关闭，供后续回归；
- 新增文案只有 zh-CN / en-US（固件仅这两种 locale），其他语言回退中文。

## 7. 手机 App 生成配对码（2026-12-04，已本地安装验证）

设备端键盘需要「手机 App 生成的 6 位码」。本轮补上 Android 端：

- 入口：`我的 → 设备与数据同步 → 小智语音设备 → 生成配对码`
- 页面：[XiaozhiBindActivity.java](hardware/android/app/src/main/java/com/lingdong/kangyang/voice/XiaozhiBindActivity.java)
  - 自动选「当前成员所在家庭」，列出 active 家庭成员，默认选本人；
  - 模式：单人 / 家庭（单成员家庭默认单人）；
  - `POST /api/v1/xiaozhi/device-bind-code`，展示 6 位码 + 5 分钟倒计时 + 设备输入指引；
  - 重新选择成员/模式会作废旧码并隐藏，避免“码和选择不一致”；
  - 入口卡片在 [DevicesActivity.java](hardware/android/app/src/main/java/com/lingdong/kangyang/voice/DevicesActivity.java)。
- i18n：26 条中文文案补进 [ui_consent_i18n.json](hardware/android/app/src/main/assets/ui_consent_i18n.json) 的 9 门外语（en/th/vi/id/ms/fil/km/lo/my）。

真机验证（华为 CET-AL00，Android 12，`adb install -r` 本地安装，版本 1.5.426/460，**未发布**）：

| 项 | 结果 |
|---|---|
| 入口与页面 | `设备与数据 → 小智语音设备 → 生成配对码` 可进入，页面渲染正常 |
| 生成配对码 | 点击后接口成功返回 6 位码 `929103`，倒计时 `有效期 00:51` 正常递减 |
| 中文界面 | 页面完整（截图 `_scratch/xiaozhi_bind_screen.png`） |
| 英文界面 | 全部 UI 标签为英文；仅家庭名/成员名（服务端数据）保持中文（截图 `_scratch/xiaozhi_bind_en.png`） |
| 约束 | 测试账号「语音测试」只有 1 个成员，因此只覆盖单人模式；多成员家庭/家庭模式仍需用 demo 账号复测 |

**尚未完成**：用该码在 Metalio 设备键盘上完成一次绑定。当前设备绑定在 demo 账号家庭，app 登录的是另一个测试账号，绑定会覆盖设备归属；需要人工在设备上输入一次或等后端部署后再做联合验收。

补充（同日 09:0x）：已用 demo 账号生成新码，并以**真实设备 ID** 调用 `POST /device-bind`（与设备键盘提交的 payload 相同）完成一次端到端绑定：

- `bound=true, mode=family, family=0d3f8138…, member=2f0698bd…（王小明）`；
- 设备重启后 WS 连接无 4401、`GET /device-binding` 200（`bound=1`），见 `_scratch/claw4_after_bind.log`；
- 设备当前归属 = demo / 我的家庭 / 王小明 / family 模式（家庭成员里还有 32 个 `空历史成员-*` 测试数据，语音反问只列前 3 个名字）。

**仍未做**：在设备屏幕数字键盘上实际点一次（无人值守环境无法注入触摸）。接口链与设备端 POST payload 已按等价方式验证。

## 8. 下一步

1. Android / HarmonyOS App 接入 `device-bind-code`：选家庭、成员、`single|family` → 显示 6 位配对码（Android 已完成）；
2. 家庭语音成员选择：后端代码已完成（`xiaozhi_member.py` + `xiaozhi_gateway.py`，19 条单测），**待部署 + 真机验收**，见 `docs/xiaozhi-metalio-claw4-gateway.md` §4.1；
3. 声纹注册/验证：腾讯云 VPR（优先，已有腾讯云账号）或 WeSpeaker/ECAPA 本地 CPU；
4. 二维码、解绑、绑定状态推送。
