# Metalio 扫码绑定：APP 扫码 + ESP 确认（2026-12-05）

## 1. 当前 ESP 绑定已解绑

设备：`80:f1:b2:d2:ec:a7`

原 `device_bindings` 实际绑定在测试账号 demo 家庭，**不是黄磊账号**：

```
device_id=80:f1:b2:d2:ec:a7
account_id=3a862501-eff3-4f9f-8f4f-036b8896d115
family_id=0d3f8138-04f7-40a3-8ead-167893b7402b
member_id=2f0698bd-8067-4e31-b041-bab1aec79660
mode=family
```

已置 `status=unbound`，并清空 `xiaozhi_devices.member_id`。设备当前未绑定任何账号。

## 2. 后端

新增 `device_pair_sessions` 表与接口：

| 接口 | 用途 |
|---|---|
| `POST /api/v1/xiaozhi/pair/session` | ESP 取二维码会话（预留） |
| `GET /api/v1/xiaozhi/pair/request?device_id=` | ESP 轮询手机绑定请求 |
| `POST /api/v1/xiaozhi/pair/respond` | ESP 同意/拒绝 |
| `POST /api/v1/xiaozhi/pair/scan` | APP 扫码后创建请求 |
| `GET /api/v1/xiaozhi/pair/status?session_id=` | APP 轮询结果 |
| `GET /api/v1/xiaozhi/bindings` | APP 查看已绑定设备 |
| `DELETE /api/v1/xiaozhi/bindings/{device_id}` | APP 解绑 |

家庭模式规则：

- 扫码账号是某个家庭的 `owner_account_id` → `mode=family`，设备可切换全家成员；
- 否则 → `mode=single`，只绑定扫码本人；
- ESP 同意后写 `device_bindings` + `xiaozhi_devices.member_id`。

设备轮询/扫码接口目前只按 `device_id` 识别，**还没有绑定设备 token**；这是上线前必须补的安全项。

## 3. Android

新增 `RobotBindActivity`：

- 入口：**我的 → 全部服务 → 灵动机器人**（`ServiceHubActivity` 的 `robot`）；
- 点“扫码绑定灵动机器人”→ **ZXing 实时相机取景扫码**（1.5.450 起，不再调用系统拍照）；
- 解析二维码 `device_id` 后调 `/pair/scan`；
- 弹出确认框：设备地址、家庭、发起人、模式（家庭全部成员/仅本人）；
- 确认后每 2 秒轮询 `/pair/status`；
- 设备同意 → 显示“绑定成功”，刷新 `/bindings` 列表；
- 已绑定卡片可解绑。

APK 已编译成功；1.5.450 已通过 USB `adb install -r` 安装到真机（versionCode=484），**未发布**。

## 4. ESP32 固件

设置页新增 **“绑定”** Tab：

- 显示 LVGL 二维码，内容：
  `{"v":1,"type":"metalio_bind","device_id":"80:f1:b2:d2:ec:a7"}`
- 二维码下方显示设备地址；
- 后台线程每 2 秒轮询 `/api/v1/xiaozhi/pair/request`；
- 手机扫码后，Tab 显示发起人、家庭、模式，以及 **同意 / 拒绝** 按钮；
- 点同意/拒绝调 `/pair/respond`，显示“已绑定成功/已拒绝”。

已编译并烧录 app 分区：

```
idf.py build 成功
write-flash 0x200000 build/xiaozhi.bin
Hash of data verified.
```

启动后 MQTT、WakeNet 正常，内存约 104 KB 剩余，无重启；**未做触摸点击/相机扫码/双端联调验收**。

## 5. 设置页蓝屏重启修复

现场点「设置」蓝屏重启，已用自动打开设置复现并抓到 backtrace：

```text
Guru Meditation Error: Core 1 panic'ed (Load access fault)
Backtrace:
  get_selector_style_prop
  lv_obj_get_style_prop
  lv_obj_get_style_text_font
  lv_label_refr_text
  (anonymous namespace)::UpdateStatus()
      care_ring_screen.cc:83
  lv_timer_exec
  lvgl_worker
```

根因不是二维码，而是「康」页的 **500ms 状态定时器**：

- 进入设置时 `lv_obj_delete_async(old_scr)` 异步删除「康」页；
- `status_timer` 没有停，仍访问已释放的 label；
- `UpdateStatus()` 触发 Load access fault，看门狗/软件复位。

修复：

- `OpenSettings()` 在切页前先 `lv_timer_delete(status_timer)`；
- 立即清空 `alive/status/net_icon/net_label` 指针；
- 另外把「绑定」Tab 的二维码改为点击后生成，尺寸 120px，避免后续 OOM。

已用“开机 8 秒自动打开设置”的临时构建复验：

```text
CareRing: AUTO_OPEN_SETTINGS_AFTER_TIMER_FIX
SettingsScreen: load: settings_screen
→ 无 Guru / 无 Backtrace，持续运行 30 秒
```

设置页打开后内存约 77KB，未触发复位。临时自动打开代码已删除，最终固件已重新编译并烧录；需要用户正常点一次“设置”做最终验收。

## 6. 未完成 / 风险

1. **未真机验收**：APP 1.5.450 已安装，但 ESP 二维码页未点击打开、未做相机扫码；不能写成“绑定流程已通过”。
2. **ESP 轮询无设备鉴权**：任何人知道 device_id 就能伪造请求；上线前需要把 `XiaozhiDevice.token` 写入设备 NVS 并校验。
3. **二维码是静态 device_id**：没有一次性 nonce；建议后续由 ESP 调 `/pair/session` 生成带 token 的二维码。
4. **相机拍照扫码**不是实时取景扫码；当前用系统相机拍二维码后本地解码。
5. **绑定页需要用户手动打开设置→绑定**；手机扫码时 ESP 必须停留在该页。
6. 固件 `ota_1` 分区容量警告存在，但 app 分区足够；本次仅写 app。

## 6.1 首次实机联调发现的两个问题

1. **同意/拒绝按钮文字看不清**
   - 原因：按钮 label 没有设置字体和文字颜色；
   - 已改为 `font_puhui_20_4` + 白色。

2. **设备点同意后 APP 仍一直等待**
   - ESP 日志：
     ```text
     HttpClient: Wait for HTTP headers receive timeout
     PairTab: http status=-1 url=.../pair/respond
     ```
   - 原因：`Http::Open("POST", url)` 之前没有 `SetContent`，底层没有生成
     `Content-Length`，服务端收不到请求体；
   - 已改为：
     ```cpp
     if (!body.empty()) http->SetContent(std::string(body));
     http->Open(method, url);
     ```
   - 已重新编译并烧录。
   - 验证时由后端 API 直接调用 `pair/respond` 确认了绑定数据链路：
     `device_bindings` 已有黄磊之家 family 模式 active 记录；**这不是 ESP 按钮完成，
     不能写成设备确认已验收**。

## 6.2 设置返回蓝屏与“重启后没有绑定记录”

### 设置返回蓝屏

`SettingsPairTab_Stop()` 原来在 LVGL 线程里 `join()` 轮询线程；该线程可能正在等 HTTPS
（超时 10 秒），主线程被阻塞，触发 task watchdog/蓝屏。

已改为：

- `s_stop=true` + `s_generation++`；
- 清空 UI 指针；
- `detach()` 轮询线程，不在 LVGL 线程等待；
- 旧线程通过 generation 检查退出，`lv_async_call` 回调也校验 generation，
  不再访问已删除的 label。

### 再次点设置蓝屏（Stack protection fault）

自动打开设置复现，抓到：

```text
Guru Meditation Error: Core 1 panic'ed (Stack protection fault)
...
mbedtls_ctr_drbg_seed
esp_tls_conn_new_sync
HttpClient::Open
HttpRequest
PollTask
```

绑定页的轮询原来用 `std::thread`，默认栈只有数 KB；mbedTLS 握手时栈溢出。

已改为 **FreeRTOS 独立任务 `pair_poll`，16KB 栈**；停止时不 join/delete，
用 generation 让任务自行退出。自动打开设置复验 33 秒无 panic。

### 重启后绑定记录不显示

绑定 Tab 原来只显示二维码/等待扫码，不读取已有绑定。

已改为打开绑定 Tab 就请求：

```text
GET /api/v1/xiaozhi/device-binding?device_id=80:f1:b2:d2:ec:a7
```

显示：

```text
已绑定：黄磊之家 · 家庭全部成员
```

或“当前未绑定”。轮询线程也在 Build 时启动，不再要求先点“显示绑定二维码”。

当前数据库中绑定确实为 active：

```text
device_id=80:f1:b2:d2:ec:a7
account=黄磊
family=黄磊之家
mode=family
```

## 6.3 APP 解绑后 ESP 仍显示已绑定

原因：ESP 只读取一次 `/device-binding`，而 `/pair/request` 还会返回旧
`approved` 会话；APP 解绑没有刷新设备本地状态。

修复：

- ESP 每 10 秒重新拉 `/device-binding`；
- 数据库 `bound=false` 时清空 `requested/approved/rejected`，显示“当前未绑定”；
- APP 解绑接口同步把该设备 `pending/requested/approved` 的绑定会话置为
  `unbound`，轮询不会再把旧 approved 当已绑定；
- 后端已部署。

当前设备 DB 状态确认为：

```text
status=unbound
```

## 6.4 外部资料与 LVGL 9.3 跨核问题

- Metalio 官方 README 明确：蓝屏=固件崩溃，必须接串口看 crash details
  （https://github.com/CloudZao/MetalioClaw4）。
- LVGL issue #9401（ESP32-S3 + LVGL 9.3）定位：**主任务与 LVGL 任务不同核**时，
  `lv_event_mark_deleted` 会踩无效事件链表，表现为退出页面偶发崩溃；
  `lv_async_call` 从任务线程直接调用属于同一类风险。
  https://github.com/lvgl/lvgl/issues/9401
- LVGL PR #9276（2025-12-05 合并）修复了切换 screen 时 double free；
  本工程 LVGL 9.3.0 不包含该 master 补丁，因此不能依赖库内修复。
  https://github.com/lvgl/lvgl/pull/9276
- 本项目已做：
  1. `pair_poll` 的 `lv_async_call` 全部加 `esp_lv_adapter_lock`；
  2. 返回前先 `SettingsPairTab_Stop()`，删除 QR/请求控件，降低峰值内存；
  3. `OnSwipeBack` 加 reentry guard，先 load 新屏再 async delete 旧屏；
  4. 常驻单 `pair_poll` 任务（16KB 栈），不再每次开关设置重建任务。
- 由于最新 backtrace 仍待抓取，以上按已知机制修复，**不能写成“已彻底解决”**；
  若再蓝屏必须用串口日志确认 PC。

## 6.5 设置返回第 8 次蓝屏的最终根因（2026-12-05）

串口抓到：

```text
Guru Meditation Error: Core 1 panic'ed (Load access fault)
PC: dl_esp32p4_sr_pointwise_conv1d_qacc_i16o16k8b16_loop_t
    (esp_sr_lib / WakeNet 卷积)
```

不是 LVGL 绘图崩溃，而是 **ESP-SR WakeNet 访问了已释放的 AFE 数据**。

链路：

- 每次打开设置：`CareRing unload` → `SetVoiceUiDesired(false)`；
- `SetDeviceState(Idle)` 在 `voice_ui_active_=false` 时调用
  `ReleaseWakeWordEngine()`；
- 每次返回：`SetVoiceUiDesired(true)` 重新 `Initialize` AFE/WakeNet；
- 连续 6–10 次 destroy/create 后，WakeNet 卷积仍在用旧指针 → Load access fault。

修复：

- `SetDeviceState(Idle)` 只 `EnableWakeWordDetection(false)`，**不再 Release AFE**；
- `ApplyVoiceUiStop()` 只停 Feed/WakeNet，不 destroy AFE；
- AFE 常驻只占少量内部内存；设置页任意次数往返不再走 destroy/create。
- 自动连续 20+ 次“设置 ↔ 返回”压力测试：无 Guru、无 Backtrace，内存稳定
  63–95KB，日志中不再出现 `Releasing wake word engine`。

## 6.6 官方升级前保留本地补丁

本地固件基于 `_scratch/MetalioClaw4_official`（HEAD `826371e`），官方升级可能覆盖
`main/display/screen/settings_screen/`、`application.cc` 等本地改动。

升级前已保存：

- `_scratch/metalio_upgrade_local.patch`：全部 tracked 修改（含 binary diff）；
- `_scratch/metalio_upgrade_overlay/`：新增文件
  `settings_pair_tab.cc/.h`、`record_wait.ogg`、康字/开机 logo 资源。

官方升级后必须先把补丁/overlay 合到最新源码，再构建烧录；不能直接用官方包覆盖，
否则会丢：设置绑定页、1.2 秒垫句、康页、AFE 不释放修复。

## 6.7 50 轮设置往返压力测试（2026-12-05）

- 测试固件基于本地源码（含 AFE 不销毁修复），加临时自动 600ms 打开/返回；
- 实测 **64 次打开 / 65 次返回**（超过要求的 50 轮）：
  - `Guru=0`、`Backtrace=0`、`Load access fault=0`；
  - 内存最低 58KB，稳定在 66–98KB。
- 测试前已备份官方 app 分区 `_scratch/official_app_after_upgrade.bin`；
- 测试后已把官方 app 分区写回（Hash verified），设备当前运行官方最新固件；
- 临时自动打开/返回代码已从源码删除，并重新做了 clean build；
- 本地补丁更新到 `_scratch/metalio_upgrade_local.patch`。

注意：50+ 轮是在“本地 AFE 修复版”上自动跑的，不是官方原版自动跑；
官方原版没有自动按键入口。官方原版的真机压力测试需人工点，或把官方最新源码给我合入测试代码。

## 7. 复测顺序

1. 手机安装最新 debug APK（本地 `adb install -r`，未发布）；
2. ESP 打开 **设置 → 绑定**，保持页面；
3. 手机 **我的 → 全部服务 → 灵动机器人 → 扫码绑定**，拍 ESP 二维码；
4. 核对确认框地址/家庭/模式；
5. ESP 页面出现发起人，点 **同意**；
6. 两端应分别显示“已绑定成功”和“绑定成功”，APP 列表出现设备；
7. 用家庭创建者和普通成员各测一次，确认 family/single 模式。
