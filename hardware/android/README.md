# 灵动康养云 · 原生 Android APP（v1.3.0）

原生 Android 重构版，面向手机与桌面陪伴设备。界面参考「对话式交互」产品拆解重新设计：
柔和薰衣草色、圆角卡片、对话优先、底部原生导航与中央语音入口。

## 这是什么

- **100% 原生 Android**：Java + XML 布局，AndroidX AppCompat / Material Components；
- **不是 WebView / H5 / uni-app / Flutter / React Native**，不加载网页；
- 原生 `Fragment` 多页面、`RecyclerView` 对话列表、`MaterialCardView`、`BottomAppBar`/FAB；
- 原生 Android `SpeechRecognizer`（优先离线中文） + `TextToSpeech` 本地播报；
- 后端调用使用 `HttpURLConnection` 与 SSE，无第三方网络 SDK。

APK 体积约 **6.36 MB**（debug，含 AndroidX/Material 运行时），与早期 34KB 的裸平台控件示例版不是同一套实现。

## 页面

1. **登录**：手机号/邮箱 + 密码；可展开「连接设置」修改服务地址；原生注册入口。
2. **注册**：用户名（允许重名）、手机号（唯一登录账号）、可选邮箱、密码、个人/家庭模式、家庭名称与家庭人数。
3. **今日（首页）**：问候、对话 Hero、语音陪伴/档案/提醒/家庭/全部服务入口、今日状态、家人空间、最近记录。
4. **对话**：原生 RecyclerView 消息流、快捷话题、附件/语音/发送操作栏；后端流式回答 + 本地 TTS。
5. **全部服务（用户端）**：健康档案、完善资料、会员中心、转人工求助、邀请家人、康养师咨询、我的咨询、康养工具、舌象观察、计划与任务、设备与数据、历史对话、知情同意、隐私与数据。
6. **会员中心**：原生套餐/权益/试用状态/开通支付。
7. **康养师**：列表、详情、发起咨询、咨询会话、消息收发。
8. **健康档案**：家庭、成员、默认成员、体检记录、报告上传（系统文件选择器 + multipart）、目标/任务。
9. **康养工具**：PHQ-9 / GAD-7 原生量表、预防建议、结构化工具入口。
10. **舌象观察**：相册选择、base64 上传、舌色/苔色/形态/调养提示展示。
11. **我的**：账号、家庭、服务入口、知情同意、设备、关于、退出。
12. **语音陪伴**：全屏深色语音页、原生录音识别、逐句播报、紧急拨号 120。
13. **康养师工作台（role=coach）**：工作台概览、咨询列表与会话、升级工单、康养师资料/认证、原生注册与退出。

## 构建

```powershell
$env:JAVA_HOME = 'D:\DSH\zhongyi\.toolchain\android\jdk17\jdk-17.0.17+10'
$env:ANDROID_HOME = 'D:\DSH\zhongyi\.toolchain\android\sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
& 'D:\DSH\zhongyi\.toolchain\android\gradle\gradle-8.2\bin\gradle.bat' `
  -p 'D:\DSH\zhongyi\hardware\android' assembleDebug
```

APK 输出：
```
hardware/android/app/build/outputs/apk/debug/app-debug.apk
hardware/android/lingdong-kangyang-native.apk
```

当前构建：`versionCode 15 / versionName 1.3.0`，大小约 6.1 MB。

安装：
```
adb install -r hardware/android/lingdong-kangyang-native.apk
```
或在手机上允许安装未知来源后直接点击 APK。

## 首次使用

1. 打开 APP → 进入登录页；
2. 若连接测试服，默认服务地址已是 `http://tend.ldityun.com`，可在「连接设置」修改；
3. 输入手机号（或旧账号邮箱）+ 密码登录；
4. 没有账号时点「注册新账号」原生注册；
5. 登录后首页、对话、档案、我的即可使用；中央紫色麦克风进入语音陪伴。

## 原生能力

- **语音识别**：系统 `SpeechRecognizer`，优先离线；
- **语音播报**：系统 `TextToSpeech`，中文、逐句队列；
- **网络**：`HttpURLConnection` + SSE 流式文本；
- **会话持久化**：`SharedPreferences`；
- **离线包**：保留 `OfflineStore`，支持每日照顾提示/药盒提醒缓存；
- **SOS**：原生拨号盘 `tel:120`。

## 说明

- 当前为 debug 签名，正式发布需要 release keystore、HTTPS、设备级 token 与 OTA；
- `usesCleartextTraffic=true` 仅用于测试服 HTTP；生产需改为 HTTPS；
- 生产环境建议把语音识别升级为本地 sherpa-onnx 模型（约 50–150MB）。

## 目录

- `app/src/main/java/com/lingdong/kangyang/voice/`：Activity / Fragment / Adapter / 网络 / TTS / 离线缓存；
- `app/src/main/res/layout/`：全部原生 XML 布局；
- `app/src/main/res/drawable/`：原生渐变、圆角、矢量图标；
- `app/src/main/res/values/`：色彩、主题、字符串。


## 在线更新

- 服务端更新清单：`/downloads/app-version.json`
- APK 与清单放在 `zhongyi-agentic/updates/`，由前端 nginx 的 `/downloads/` 只读挂载提供；
- APP 启动自动检查，也可在「我的 → 关于 → 检查更新」手动检查；
- 下载后校验 SHA256，再调用系统安装器；首次需在系统设置中允许「安装未知来源应用」；
- 当前版本：`versionCode 15 / versionName 1.3.0`。
