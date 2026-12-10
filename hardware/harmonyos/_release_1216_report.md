# 鸿蒙 1.2.16 交付报告（harmony-1211，2026-11-28）

> 任务：解决「HAP 下载后无安装提示/无法安装」的用户断点——App 内版本检查 + 安装帮助引导；不绕过系统安全策略。
> 边界：仅改 `hardware/harmonyos/**`；未改 app-version/docs、未发布；未 root/未尝试绕过系统安装限制。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| 版本 | **1.2.16 / versionCode 1002016**（buildVersion 19，bundle `com.lingdong.kangyang.voice`） |
| HAP | `D:\DSH\zhongyi\hardware\harmonyos\lingdong-kangyang-harmonyos-1.2.16.hap` |
| HAP 大小 / SHA256 | **8,273,039 B** / `03F3F85764E0DCCC535F1B489394E3F665445702A0126A4EAC542377FA110269` |
| APP | `D:\DSH\zhongyi\hardware\harmonyos\lingdong-kangyang-harmonyos-1.2.16.app` |
| APP 大小 / SHA256 | **2,725,946 B** / `E1820891B7191B87E7390535C98E739100AF84543BBF75F536561DCC24B4847E` |

## 2. 改动内容

### 2.1 App 内「版本更新 / 安装帮助」入口
- 「我的」页新增两个按钮：**「版本更新 / 安装帮助」**（进入安装引导页）与 **「检查更新」**（手动检查并提示）。
- 底部返回键/返回处理已接入（回到「我的」）。

### 2.2 启动时检查版本清单（不自动下载）
- 登录并进入首页后（`loadProfile` 完成）静默请求 `https://tend.ldityun.com/downloads/app-version.json?ts=…`（新增 `Api.appVersionManifest()`，免登录、no-cache）；
- 若 `harmonyVersionCode` > 当前安装包 `versionCode`（回退比较 `harmonyVersion`），弹出「**发现新版本 X**」对话框：
  - 文案明确：**鸿蒙系统不允许浏览器/文件管理器直接点击安装 HAP**，需通过电脑 hdc / DevEco Studio 或华为应用市场安装；
  - 按钮：**「查看安装方法」**（进入 App 内安装引导页，页内可再打开官方说明页 URL）/ **「稍后」**；
  - **不自动下载**，避免"下载后装不上"的困惑。
- 检查失败静默（手动检查时提示失败）；不阻塞启动。

### 2.3 安装引导页（10 语言）
- 顶部当前版本 + 「检查更新」按钮（橙色动态百分比加载）；
- **HarmonyOS NEXT / 5.x / 6.x / 7.x（安装 HAP）**：三步（开发者模式 → USB 调试 → 电脑 hdc 安装），带**可复制的完整命令**：
  `hdc install -r lingdong-kangyang-harmonyos-<版本>.hap`（版本取"检查到的最新版本"，未知时取当前版本）；
- 注明「正式分发：华为应用市场搜索『灵动康养云』安装（上架审核通过后）」，以及开发者用 DevEco Studio 自动签名直接 Run 的方式；
- **HarmonyOS 4.x 及以下 / Android（安装 APK）** 单独分节说明；
- **安装说明页 URL**：`https://tend.ldityun.com/downloads/harmony-install.html`，可一键复制链接、可外部浏览器打开；
- 安全提示：请勿 root 或绕过系统安全策略。

### 2.4 i18n
- 新增 **25 key × 10 语言**（base/en_US/th_TH/vi_VN/id_ID/ms_MY/fil_PH/km_KH/lo_LA/my_MM），key 全对齐；
- base 总数 950 → **975 key**；占位符校验一致；无空值。

### 2.5 版本
- `AppScope/app.json5`：1.2.15→**1.2.16**，1002015→**1002016**，buildVersion 18→**19**。

## 3. 构建 / 签名 / verify

| 步骤 | 结果 |
|---|---|
| 增量 assembleHap 自检 | BUILD SUCCESSFUL 28s 985ms，0 error |
| `hvigorw clean` | BUILD SUCCESSFUL 7s 417ms；clean 后 `entry/build` 不存在 |
| assembleHap（clean 后） | BUILD SUCCESSFUL 35s 921ms |
| assembleApp（clean 后） | BUILD SUCCESSFUL 27s 363ms |
| 签 HAP / 替换 APP 内 HAP / 签 APP | sign-app success |
| verify APP（第 5 步） | `verify: Verify success` / `verify-app success`（15:00:45） |
| verify HAP（附加） | `verify-app success`（`_verify/verify1216_hap.cer/.p7b`，15:00:51） |

日志：`_build_1216_release.log` + `_build_1216_release_summary.log`。

## 4. 静态核验（无设备依赖）
| 项 | 结果 |
|---|---|
| HAP module.json | versionCode=**1002016** / versionName=**1.2.16** / bundle 正确 |
| HAP 结构 | 19 条目、无 sourceMaps；`resources.index` 653,985 B；`ets/modules.abc` 3,108,252 B |
| 新逻辑产物 | abc 检出 `appVersionManifest` / `installHelpView` / `updatePromptSheet` / `openInstallHelp` / `fetchLatestVersion` / `installCommand`（各 2 处） |
| 新 i18n | resources.index 检出 `upd_found_title` / `ih_title` / `ih_cmd` / `upd_entry` / `ih_note` |
| i18n 一致性 | base+9 各 **975 key**，missing/extra/dup/empty 全 0 |
| APP 内嵌 HAP | SHA256 与签名 HAP 完全一致（MATCH=True） |

## 5. 运行时验证：未验证（签名阻塞，如实）
- 设备仍在线 `63Q0225C25022158`（HUAWEI Mate 80 Pro / HarmonyOS 7.0.0.111 / API26，UDID `735D1C81…51B8B2`）；
- `bm dump -n com.lingdong.kangyang.voice` = **未安装**；用户尚未完成 DevEco 自动签名；
- 手动 3 步：`Ctrl+Alt+Shift+S` → 签名配置 → 勾选「自动生成签名」→ `应用/确定` → Run（详见 `_scratch/harmony_device_verify/manual-autosign-guide.md`）；
- 装好后立即真机验证：①启动后无版本弹窗（当前 1.2.16 = 最新时）②我的→版本更新/安装帮助页可打开、命令可复制、URL 可打开 ③mock/旧版清单时「发现新版本」弹窗双按钮行为 ④无崩溃/hilog 正常。

## 6. AppGallery 上架材料
- 已写 `_scratch/appgallery_upload_guide.md`（材料清单/现有签名材料/AGC 步骤/合规注意），**未执行任何提交**。
