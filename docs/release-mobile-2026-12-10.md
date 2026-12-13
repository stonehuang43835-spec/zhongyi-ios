# 移动端发布记录（2026-12-10）

## 已发布

### Android

```text
1.5.465 / 498
APK: lingdong-kangyang-1.5.465.apk
size: 91728014 bytes
sha256: B14DD073307E6AB47673C7A8835742051716E0D0FCBA9A18FE52E95E22FE8986
```

### HarmonyOS

```text
1.2.55 / 1002055
HAP: lingdong-kangyang-harmonyos-1.2.55.hap
size: 9515723 bytes
sha256: C125182DC38282658BB31B658AC348F3817A051076AA5CE0610A2D271061CBA1
```

用 DevEco Studio 自带 hvigor 6.24.7 在 Windows 构建：
- 修复 ArkTS 报错：对象字面量类型声明改为显式 interface；
- 签名配置 release 成功；
- 输出 `entry-default-signed.hap` 后复制为版本化 HAP。

服务器核对：

```text
GET /downloads/app-version.json
=> 1.5.465 / 1.2.55，sha 与本地一致

GET /downloads/lingdong-kangyang-harmonyos-1.2.55.hap
=> 200, 9515723 bytes, sha256 C125182D…
```

## 未发布

- iOS：Windows 无 Xcode，没有 IPA，未上传 TestFlight/App Store；
- iOS 仍为空 `iosUrl`；
- 语音门禁：ADB 设备不在线，未生成 `voice_gate_pass.json`，按用户明确要求继续发布；
- 更新提示门禁：设备不在线，未执行；
- 未在鸿蒙真机运行验证 HAP。

## 结论

- Android + HarmonyOS 已更新；
- iOS 未更新；
- 因此仍不是三端 100% 一致。
