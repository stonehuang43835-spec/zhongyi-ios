# HarmonyOS 端 · 域规则

> 从根 `AGENTS.md` 外移（2026-12-13）。**子目录 AGENTS.md 不占首次注入**。
> 跨域规则在根 `../../AGENTS.md`；UI 细则与 Android 同源，见 `../android/AGENTS.md`。

## 构建

```powershell
$env:DEVECO_SDK_HOME='C:\Program Files\Huawei\DevEco Studio\sdk'
$env:JAVA_HOME='C:\Program Files\Huawei\DevEco Studio\jbr'
$env:PATH='C:\Program Files\Huawei\DevEco Studio\tools\node;C:\Program Files\Huawei\DevEco Studio\jbr\bin;' + $env:PATH
Set-Location hardware\harmonyos\LingdongKangyang
& 'C:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.bat' --mode module -p product=default -p buildMode=release assembleHap --no-daemon
```

- 产物 `entry-default-signed.hap`；**未被任何页面 import 的 `.ets` 不会被编译**；`@Builder` 不能被挤压到新方法上。
- 发版须 `buildMode=release`（`products.default.signingConfig=release`）；`debug` 包装不进已上架设备。

## ⚠️ app_gallery 证书不能 USB 直装

- `_scratch/harmony_release/release.p7b` 是市场发布类型（`app_gallery`、**不含设备 UDID**），`hdc install` 必报 `9568322 not trusted app source`。
- **官方已发布的版本同样装不上**，卸载旧版/换证书都无效。
- 只能：①市场/AGC 在线升级；或②另配含本机 UDID 的**调试类型** profile。
- 判据 `bm dump -n <bundle>`：`appDistributionType=app_gallery`。

## 覆盖范围

- Harmony 覆盖准则 + 健康概览；**无本地表**（不同于 Android）。
- 建档流程必须与 Android 逐字一致（REC-011）：4 步 = 基本信息与家庭 / 健康情况 / 病例记录 / 体检记录（含文件上传 ≤20MB，`doc_type=exam`）。
- **禁止**硬编码 `creation_mode`/`checkups`/`cases` 为空（历史事故：用户填的体检病例被丢弃）。
