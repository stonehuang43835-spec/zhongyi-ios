# Android 端 · 域规则

> 从根 `AGENTS.md` 外移（2026-12-13）。**子目录 AGENTS.md 不占首次注入**，只在 read/write/edit 本目录时追加。
> 跨域规则（问询口径/登记册/发布门禁/ESP 对齐）在根 `../../AGENTS.md`。

## UI / 文本 / i18n

- 原生页面统一 `NativeUi`；背景 `care_bg`、卡片 `bg_card`、主色 `care_purple`；新页面注册 `exported=false`。
- 后端对象字段（`blood_pressure_latest`/`types`/`wearable`）**不得直接 `optString`**，须 `optJSONObject` 后取 `value_text`/`value`；血压优先 `value_text`。
- 所有展示位带更新时间：`WearableFreshness.updatedLabel(...)`；超过 30 分钟必须显示过期态，不得用旧时间冒充当前。
- **文本质量门禁**：不得出现 `null/None/undefined/NaN/[object Object]`、原始 JSON、内部提示词、评分公式、Markdown。统一入口 `DisplayText.clean/paragraphs`（已接入 `NativeUi` 与 `ChatAdapter`）；报告/画像优先 `friendlyHealthSummary`；叙述不出现具体血压读数。
- **长辈模式（最终口径，只此一段）**：字号 1.2、底部导航不放大、**功能不得隐藏**（健康数据/健康分/上报/待办/AI 行动/语音/档案/提醒/家庭/全部服务/三餐/紧急120）。首屏=短问候→健康数据→AI 一句→五入口→AI 行动→其他；长建议收起但保留"今日方案"入口。动态卡片周期重套字号；`elderText` normal 不得传 0。年龄≥50 且未"暂不"时显示推荐卡。
- **建档流程三端完全一致（REC-011，全局强制）**：事实来源 `docs/onboarding-parity-spec-2026-12-12.md`。固定 4 步：基本信息与家庭 / 健康情况 / 病例记录 / 体检记录（含文件上传 ≤20MB，`doc_type=exam`）；步骤名、字段、校验、文案、提交 JSON 逐字一致；**禁止**任一端硬编码 `creation_mode`/`checkups`/`cases` 为空（事故：Harmony/iOS 如此，用户填的体检病例被丢弃）。Android `OnboardingActivity` 为基准。
- **多语言**：Android 11 个 `values-*`；Harmony base+9；Web 10；后端 `voice_i18n.py` 10。用户可见中文走 `getString`/`UiTranslator.tr`；扫描 `scripts/i18n_coverage.py`；验收切 English 逐页 dump，P0 页面 CJK 为 0。

## 本地验证与踩坑

- 模拟器联网：宿主 `_scratch/emu_net/proxy_connect.py`（127.0.0.1:8899），模拟器 `adb shell settings put global http_proxy 10.0.2.2:8899`，测完置 `:0`。**同一模拟器同时只允许一个 agent 做 uiautomator dump**。
- 华为 Android 真机 CET-AL00 需 `$env:ADB_LIBUSB='1'` 后重启 adb server。
- App 语言：存 `SessionStore.language()`，入口 `AppLanguage.apply()`（API33+ 写 `LocaleManager`；**不要**在 `Application.onCreate` 调 `setApplicationLocales`，API34 静默失败）。
- Veepoo SDK 对不支持的功能会自己 Toast 英文提示，App 拦不住 → 调用前必须用 `RingCapabilities` 判断（IZ18 体温）。
- mcumgr 兼容桩在 `java/io/runtime/mcumgr/`，升级 `vpbluetooth*/vpprotocol*` 后必须重跑 `python _scratch\sdk_analysis\verify_stub_apk.py`；`packagingOptions.jniLibs.useLegacyPackaging true` 必须保留。
- 扫描列表不要边扫边排序（会点错行），停止后一次性置顶已绑定设备。
- 规范 V2.0：首屏三段、零打字单入口、可打断、不处方/不终诊、最小档案、隐私默认关可撤回、方案卡六段。

## 构建与发布

```powershell
$env:JAVA_HOME='D:\tools\jdk17'; $env:ANDROID_HOME='D:\tools\android-sdk'; $env:ANDROID_SDK_ROOT='D:\tools\android-sdk'
Set-Location hardware\android; D:\tools\gradle-8.2.1\bin\gradle.bat assembleDebug --console=plain
```

- **USB 真机调试期间：只允许 `adb install -r` 本地安装；禁止 publish_next.py、禁止上传 APK/HAP、禁止改线上 app-version.json**。每次构建后记录"仅本地安装，未发布"；等用户明确说"可以发布"再一次性发。
- 发布顺序：**APK → native 别名 → HAP → 清单最后**；`app-version.json` 的 `url` 必须是 `/downloads/<文件>.apk` 绝对路径（裸文件名会让 nginx 回落 HTML + SHA 失败）。
- 每次发版必须 bump `versionCode/versionName`，并在 `docs/i18n-progress.md` 追加 `## Round N：…`（含版本号 + 截图路径）。
