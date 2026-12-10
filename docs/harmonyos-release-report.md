# 灵动康养云双端发布说明（2026-11-24）

## 版本

### Android
- 版本：1.3.1 / versionCode 16
- APK：`hardware/android/lingdong-kangyang-native-1.3.1.apk`
- SHA256：`032598D028FFFA03B754D99E08BB4F3A5F73D09EF29987425CBED918EF9ED389`
- 在线更新：已上传测试服，`app-version.json` 为 1.3.1/16

### HarmonyOS
- 版本：1.0.0 / versionCode 1000000
- 工程：`hardware/harmonyos/LingdongKangyang`
- HAP：`hardware/harmonyos/lingdong-kangyang-harmonyos-1.0.0.hap`
- SHA256：`BA62908F8EC0B864D5D7A3490D5EC654D10260ABB4E1D35326881558B1F8AA60`
- 包名：`com.lingdong.kangyang`
- 调试自动签名，真机 Mate 70 安装/启动成功

## 已真机验证（HarmonyOS）
- 安装/启动
- 登录
- 首次引导
- 首页真实档案（姓名/完整度/缺失项）
- 健康档案页
- 知情同意
- 问询回复（修复 ForEach key 后）
- 键盘避让（输入栏在键盘上方）
- BLE 扫描（权限弹窗 + 发现 18 台设备）

## 已接口验证（测试账号 13900000001）
- 登录、档案、体检、文档、历史
- 目标、任务、时间线、趋势、设备
- 知情同意、预防建议、SOAP、PHQ-9、用药安全、症状分级
- 康养师、会员、模型列表
- 文档上传：HTTP 200，生成文档记录
- 目标创建/更新/删除：200

## 待完成
- 文档上传/解析/原文真机 UI 验证
- 问询图片附件/舌象真机验证
- 临床工具提交结果真机验证
- 会员/康养师完整链路真机验证
- BLE 实际外设连接与指标同步
- 模型 API Key 验证/供应商增删
- AppGallery release 签名 `.app`

## 构建命令
### Android
```powershell
$env:JAVA_HOME='D:\DSH\zhongyi\.toolchain\android\jdk17\jdk-17.0.17+10'
$env:ANDROID_HOME='D:\DSH\zhongyi\.toolchain\android\sdk'
gradle -p hardware\android assembleDebug
```

### HarmonyOS
```powershell
$env:DEVECO_SDK_HOME='C:\Program Files\Huawei\DevEco Studio\sdk'
$env:JAVA_HOME='C:\Program Files\Huawei\DevEco Studio\jbr'
hvigorw --mode module -p product=default -p module=entry@default assembleHap --no-daemon
```
