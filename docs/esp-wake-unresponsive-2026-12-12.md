# ESP Claw4「小安唤不醒」排查（2026-12-12 12:40）

> 用户报障：「ESP 设备小安无法唤醒，尽快核查恢复。目前连接是 lemon 网络，是否网络没通？」

## 结论

**不是网络问题，设备本身也没有故障。** 两个真实原因：

1. **COM4 被并发 `esptool` 长期占用**（主因）：同一时刻有成对的 `write-flash` / `read-flash`
   进程打开同一个串口，互相干扰并卡死 30 分钟以上，设备被反复复位/擦写，期间喊「小安」自然没反应。
2. **排查时设备正在真实对话中**：它不断在 `listening ↔ speaking` 之间切换，看上去像「卡住 / 叫不应」，
   实际有人在和它说话，且会话结束后能正常回到 `idle`。

## 实测证据

### 网络正常

```
I CareRing: net status online=1 icon=
I 系统监控: @@@电池 | 电量: 90% | 电压: 4108 mV | 充电: 是
```
连续 271 秒 `online=1`，与 lemon / 任何路由器无关。

### 唤醒引擎正常、且真实唤醒成功

```
I AudioService: Enabling wake word detection (initialized=1)
I Application: Wake word detected: nihaoxiaoan
I Application: ensure voice UI active (epoch=5)
I Application: STATE: listening
I Application: << 你好呀，
I Application: << 小安在呢，
I Application: << 有什么想聊的？
```
`nihaoxiaoan` 能被识别 → 进入会话 → 正常 TTS 应答。

### 会话语音识别正常（真人说话被识别）

```
I Application: >> 天吃了什么，你知不知道？
I Application: >> 我昨天也没有。
I Application: << % kangyang_qa...
I Application: << 今天记录里有早餐：两个鸡蛋、两个馒头、一碗粥，
```

### 会话能正常收尾并恢复唤醒

```
I MQTT: Received goodbye message, session_id: 4ceeeb20
I Application: STATE: listening
I Application: STATE: idle
I AudioService: Enabling wake word detection (initialized=1)
```

### 空闲省电没有关麦（历史 P0 未复发）

```
I METALIO_CLAW_4: idle power save on: backlight=30% mic=kept wakeword=kept(1) (idle 60s)
```

## 已处理

- 终止 4 个卡死的 `esptool` 进程（12:07:45 起的 write-flash 父子对、12:17:06 起的 read-flash 父子对）
- 释放 COM4，恢复可读写

## 遗留（非本次故障，但需注意）

- **I2C 总线持续超时**（不影响语音，影响触摸与电量计读数）：
  ```
  E i2c.master: I2C transaction timeout detected
  E i2c.master: clear bus failed.
  W Bq27220Gauge: BQ27220 read reg 0x08 failed: 0x107 (consecutive=351)
  W TouchFeed: I2C read fail, backoff 80 ms
  ```
- **`STATE: listening` 时会 `Disabling wake word detection`**：这是 `SetDeviceState(kDeviceStateListening)`
  里的既有逻辑（听的时候不跑 WakeNet，省算力）。属设计行为，但意味着**会话中必须再说一句才会应答**，
  如果用户唤醒后沉默，会一直停在 listening。

## 复现/验收命令

```powershell
# 1. 确认没有并发烧录（必须先做，否则串口打不开）
Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -match 'COM4|esptool' }

# 2. 被动抓日志（不复位）
python _scratch/claw4_listen.py 40 _scratch\_claw4_wake_check.log

# 3. 真人说「小安」，核对这几行
#    Wake word detected: nihaoxiaoan
#    STATE: listening
#    >> <你的问句>
#    << <回答>
```
