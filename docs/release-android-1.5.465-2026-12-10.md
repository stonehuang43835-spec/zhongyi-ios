# Android 1.5.465 发布记录（2026-12-10）

## 发布范围

用户选择：只发 Android 最新版；iOS/HarmonyOS 不发布。

## 产物

```text
versionName: 1.5.465
versionCode: 498
APK: lingdong-kangyang-1.5.465.apk
size: 91728014 bytes
sha256: B14DD073307E6AB47673C7A8835742051716E0D0FCBA9A18FE52E95E22FE8986
```

## 服务器核对

```text
GET https://tend.ldityun.com/downloads/app-version.json
=> 200, versionName=1.5.465, versionCode=498,
   sha256=B14DD073…E8986, harmonyVersion=1.2.54

GET https://tend.ldityun.com/downloads/lingdong-kangyang-1.5.465.apk
=> 200, 91728014 bytes, sha256=B14DD073…
```

## 本次内容

- 我的菜单重排、常用工具、其他二级菜单、康养服务/关于顺序、全部服务恢复原 52dp；
- 全局称呼黄叔叔等；
- 无简短/详细选择，详细+分段；
- 睡眠回答聚焦、无关化验不再硬塞；
- 转介单 Python dict 清洗；
- 外出定位实时查询、AMap 楼宇名、一周保留；
- 血压校准、语音播报开关。

## 未同步/未验证

- HarmonyOS 发布清单仍为 1.2.54，**没有上传新 HAP**；
- iOS 仍为空，没有 IPA；
- 语音门禁未通过：ADB 设备 `R5CY92FPJMR` 不在线；
- 更新提示门禁同样因设备断开未执行；
- 未在真机截图验证菜单；
- 因此不能称为三端 100% 一致。

## 回滚

服务器每次上传前已备份 `app-version.json.bak-<timestamp>`；把备份覆盖回
`/opt/zhongyi-agentic/updates/app-version.json` 即可回到上一版清单
（1.5.462/495，HAP 1.2.54）。
