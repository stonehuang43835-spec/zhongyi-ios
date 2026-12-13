# iOS / HarmonyOS 对齐 Android（2026-12-10）

用户要求：iOS 和鸿蒙都要更新，与 Android 保持一致，100%。

## 本轮已完成（代码级）

### iOS

- 问询称呼：新增 `Features/Chat/MemberSalutation.swift`，按性别/年龄生成
  「黄叔叔 / 张奶奶 / 李阿姨 / 王哥」；未知年龄/性别回退全名。
- 开场白：`ChatTabView` 改为同一句欢迎语，仍只显示一个问候气泡。
- 问询链路：继续 `/voice/turn/text-stream`，与 Android/鸿蒙同一详细输出。
- 血压校准：`ChatService.stream` 增加 `bp_calibration`，从 `BpCalibrationStore.load()` 注入。
- 实时位置：外出设置页新增「实时查询当前位置」入口，进入已有 `LiveLocationView`。
- 外出记录：已有 `hours=168&limit=500`，与 Android 一周口径一致。

### HarmonyOS

- 问询称呼：新增 `salutationOf()`，聊天开场白使用称呼。
- 开场白资源：`hp_chat_welcome` 在 base + 9 语言同步为
  「今天身体和心情怎么样？可以按自己的节奏描述，和我沟通康养相关问题。」
- 问询链路：聊天从 `/voice/turn`（非流式短答）改为
  `/voice/turn/text-stream`（详细），失败回退 `/voice/turn`。
- 血压校准：`Api.chatTurn/chatStream` 增加 `bp_calibration`，聊天携带 `bpCalib`。
- 实时位置：外出设置页新增「实时查询当前位置」，调用
  `/live-request` 并轮询结果，显示地址/手机精度。
- 外出记录保留一周：后端统一 `hours=168` 并清理 7 天前点位，鸿蒙无需单独改。

### 后端共用

- 取消简短/详细、睡眠相关数据筛选、分段排版、校准注入、AMap 反查、外出记录保留一周，
  iOS/Harmony 走同一套后端接口。

## 未完成/未验证

- Windows 没有 Xcode / DevEco，**iOS 与 HarmonyOS 本轮未编译、未真机运行**；
  只能做源码级对齐，不能写成已验证。
- HarmonyOS 仍未补齐 Android 的外出记录列表/地图页、部分 AI 栏目 2 小时预取、
  天气穿衣卡等历史差异；本轮只对齐问询、称呼、校准、实时查询入口。
- iOS 新增 Swift 文件由 `project.yml` 的 `sources: LingdongKangyang` 自动纳入，需 Xcode 重新生成工程后编译确认。
- 未发布；Android APK `F8348F1D…`/`6193CAC1…` 仅本地安装记录。

## 复测命令（有环境时）

iOS：

```bash
cd hardware/ios/LingdongKangyang
xcodegen generate
xcodebuild -project LingdongKangyang.xcodeproj -scheme LingdongKangyang -sdk iphonesimulator build
```

HarmonyOS：

```bash
# DevEco Studio 打开 hardware/harmonyos/LingdongKangyang，Build Hap
```


## 13:32 继续补全

- HarmonyOS `ElderLocationTracker` 增加每 15 秒拉取 `/locations/live-request/pending`，
  取一次 GPS、反查 AMap 地址后带 `request_id` 上报，实时查询不再只能靠 Android 老人机。
- HarmonyOS 外出设置页增加「查看一周外出记录」，读取 `hours=168` 的点位，显示最近 30 条。
- iOS `LiveLocationView` 发请求后轮询 `live-request/{id}`，显示地址和手机精度；
  之前只发请求、不显示结果。
- HarmonyOS 资源 `hp_chat_welcome` 10 语言解析通过。
- iOS 修改文件 `swiftc -frontend -parse` 通过（仍不是 Xcode 完整编译）。
