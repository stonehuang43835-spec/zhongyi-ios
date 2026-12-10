# 玉成（Yucheng）SDK 接入记录

日期：2026-11-25

## 1. 仓库

```text
iOS:      https://gitee.com/yucheng_3/ios-sdk
Android:  https://gitee.com/yucheng_3/android-sdk
Flutter:  https://gitee.com/yucheng_3/flutter-sdk
uni-app:  https://gitee.com/yucheng_3/uniapp-sdk
小程序:   https://gitee.com/yucheng_3/mini-program-sdk
```

Android 仓库核心为 `ycbtsdk-release.aar`，文档版本 `Android_SDK_V1.0.4`，许可证 MulanPSL-2.0。

## 2. Android 已接入

- `app/libs/ycbtsdk-release.aar`
- `app/build.gradle`：
  ```groovy
  implementation fileTree(dir: 'libs', include: ['*.aar', '*.jar'])
  implementation 'com.google.code.gson:gson:2.10.1'
  implementation 'org.greenrobot:eventbus:3.3.1'
  ```
- `LingdongApp`：
  ```java
  YCBTClient.initClient(this, true, false);
  Reconnect.getInstance().init(getApplicationContext(), true);
  ```
- 新增 `YuchengRingActivity`：
  - 扫描
  - 连接
  - 断开
  - 蓝牙权限
  - 7 语言 UI
- 「我的」新增「玉成戒指」入口
- Manifest：`tools:replace="android:allowBackup"` 解决 AAR 冲突

构建：
```text
BUILD SUCCESSFUL
```

模拟器实测：
- App 正常启动
- 进入「我的 → 玉成戒指」正常
- 页面显示英文，无崩溃
- 截图：
  ```text
  docs/android-yucheng-ring.png
  ```

APK：
```text
versionCode 34
versionName 1.5.0
SHA256 A9B9DE4440EBF7876B9C28ED3E4A470E859CA348D06B3AE541EA89A993DC6B8C
```

## 3. 文档确认

- 设备类型：
  ```text
  0x00 手表/手环
  0x01 戒指
  ```
- 健康历史：运动、睡眠、心率、血压、组合数据（血氧/呼吸率/体温/体脂等）、血脂/尿酸
- ECG：历史列表、实时 ECG、诊断结果
- 需要系统蓝牙/定位权限

## 4. 尚未完成

1. 真实玉成戒指扫描/连接验证（当前无设备）
2. 健康数据映射到 `/api/v1/devices/{id}/sync`
3. iOS：
   - 仓库存在，但当前无 iOS 工程
   - 需要 Xcode 工程才能接入 `YCProductSDK.framework`
4. Flutter / uni-app / 小程序：
   - 当前是原生 Android + HarmonyOS，不使用 WebView/uni-app/小程序容器
   - 不直接合入现有 App
5. HarmonyOS：
   - 玉成没有 HarmonyOS SDK
   - HarmonyOS 继续使用 Veepoo HBandSDK HAR
   - 若 IZ18 是玉成设备，需要厂商确认 HarmonyOS 方案

## 5. 关键待确认

IZ18 到底属于：
- 玉成方案？
- Veepoo 方案？
- 其他方案？

这决定 Android 使用 `YCBTClient` 还是 HBandSDK，以及 HarmonyOS 是否有官方 BLE 路径。
