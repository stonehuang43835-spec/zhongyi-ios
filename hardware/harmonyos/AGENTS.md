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

## AGC 测试版签名（2026-12-13 实战，勿再试错）

> 完整手册：`docs/agc-harmony-test-release-playbook-2026-12-13.md`

**993「签名证书一致性检测不通过」与包结构无关，是证书用错账号。**

| 要素 | 必须用 | 不能用 |
|---|---|---|
| keystore | `_scratch/harmony_release/release.p12`（别名 release） | `hardware/harmonyos/release-keys/lingdong-release.p12` |
| 证书 Subject | 广州灵动云科技有限公司(2096374024195028417)\Release | 黄磊(2090695282474890689)\Release |
| 证书链首 | `8752ED81…` | `DF21A3C0…`（那是根 CA，不是签名者） |
| Profile | AGC「Profile」页下载的 `.p7b` | 本地旧的 `lingdong-release-profile.p7b` |
| 内层 HAP | **unsigned**（`assembleApp` 原生产物） | 已签名的 `entry-default-release.hap` |
| 上传场景 | **测试和正式上架** | 仅测试（在测试版本里会「不可选」） |

签名命令见手册 §3。核心是**直接签 `LingdongKangyang-default-unsigned.app`**，
不要手工重组 zip 换 HAP。

profile 要求哪张证书，看它 `bundle-info.distribution-certificate` 的 SHA256；
包内签名者用 `hap-sign-tool verify-app -outCertChain` 抽出后逐张比对。

提交测试版本时必填：测试时间（**≤30 天**）、软件包加密（选**不加密**）、
测试说明（≤1000 字）、下载安装人数。备案校验可点「继续提交」跳过进预审。
