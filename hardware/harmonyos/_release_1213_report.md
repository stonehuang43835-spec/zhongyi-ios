# 鸿蒙 1.2.13 交付报告（harmony-1211，2026-11-28）

> 文件只记录构建/签名/静态校验证据，不含密钥/口令/token。
> **运行时 UI 未验证**：本机无鸿蒙设备、DevEco 模拟器镜像不可下载（证据见 §5），不写"已验证"。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| 版本 | **1.2.13 / versionCode 1002013**（buildVersion 16，bundle `com.lingdong.kangyang.voice`） |
| HAP | `D:\DSH\zhongyi\hardware\harmonyos\lingdong-kangyang-harmonyos-1.2.13.hap` |
| HAP 大小 / SHA256 | 8,185,062 B / `D2193552D175D1D2CB4D50E204A027FA47DF46853FA5BBC8F5FBCF68E28E237C` |
| APP | `D:\DSH\zhongyi\hardware\harmonyos\lingdong-kangyang-harmonyos-1.2.13.app` |
| APP 大小 / SHA256 | 2,700,234 B / `2077AF7100C1155EBE844A675EBBFAC9A3DFB6A7D360E151EE863DD5ED2A52EB` |
| 签名 HAP | `release-keys\entry-default-release.hap`（与分发包 HAP 同 SHA256） |
| APP 内嵌 HAP | `entry-default.hap` SHA256 = 签名 HAP（MATCH=True） |
| 在线版本 | 1.2.12/1002012 尚未发布/或按 Lead 流程直接发 1.2.13（未动 app-version.json，Lead 负责） |

## 2. 构建 / 签名 / verify（全部通过）

| 步骤 | 结果 |
|---|---|
| `hvigorw clean`（工程根） | BUILD SUCCESSFUL 3s 550ms；clean 后 `entry/build` 不存在 |
| assembleHap（clean 后） | BUILD SUCCESSFUL 26s 851ms，0 error |
| assembleApp（clean 后） | BUILD SUCCESSFUL 29s 545ms |
| 签 HAP / 替换 APP 内 HAP / 签 APP | sign-app success |
| verify APP（脚本第 5 步） | `verify: Verify success` / `verify-app success`（13:53:00） |
| verify HAP（附加） | `verify-app success`（`_verify/verify1213_hap.cer/.p7b`） |
| HAP module.json | versionCode=1002013 / versionName=1.2.13 / bundle 正确 |

日志：`_build_1213_release.log`（关键行 `_build_1213_release_summary.log`；中文步骤名受控制台编码显示问题，英文关键行完整）。

## 3. 改动文件清单（仅 hardware/harmonyos/**）

| 文件 | 说明 |
|---|---|
| `AppScope/app.json5` | versionCode 1002013 / versionName 1.2.13 / buildVersion 16 |
| `entry/src/main/ets/services/Api.ets` | `CheckupItemAnalysis`/`CheckupRiskDetailItem` 各增 `population_comparison`/`trend_outlook`/`control_guidance`/`cohort_disclaimer`/`cohort_evidence`；`CheckupAnalysis` 增顶层 `cohort_summary`/`cohort_disclaimer`（只增不删，向后兼容） |
| `entry/src/main/ets/pages/Index.ets` | 报告详情 `riskDetailCard`（risk_detail_items 卡片）在 meaning/advice/evidence 后新增「同类案例对比/趋势参考/如何控制」三段 + 灰色免责声明；解读弹层 `item_analyses` 兜底同样追加；顶层 `cohort_summary` + 「参考声明」`cohort_disclaimer` 显示在风险摘要下方；均 `length>0` 才渲染，字段缺失整段隐藏 |
| 10 个 `string.json` | 新增 4 key（`c_cohort_compare`/`c_cohort_trend`/`c_cohort_control`/`c_cohort_note`），每语言 942→**946**，key 完全一致 |

辅助脚本：`_scratch/phase16_*.py`（可丢弃）。

## 4. 静态验证（无设备条件下可做项）

| 验证项 | 结果 |
|---|---|
| i18n parity | 10 语言各 946 key：missing/extra/dup/empty 全部 0，ALL OK |
| 编译资源 | HAP 内 `resources.index`（625,609 B）含 4/4 新 key；en/th/km/my/lo 译文抽查全部命中 |
| ArkTS 产物 | HAP 内 `ets/modules.abc`（3,048,780 B）检出 `population_comparison`/`trend_outlook`/`control_guidance`/`cohort_disclaimer`/`cohort_summary`/`riskDetailCard` |
| HAP 结构 | 19 条目、无 sourceMaps 调试符号；APP 内嵌 HAP SHA256 一致 |
| 资源引用 | 构建期资源编译通过（0 error） |

## 5. 运行时验证：未验证（如实）

- 证据 1：`hdc list targets` = `[Empty]`（本机无真机、无运行中模拟器）。
- 证据 2：Lead 侧模拟器镜像下载阻塞记录 `_scratch/cross_client_verify/harmony_emulator_blocked.md`（需 2,169,493,219 B HarmonyOS 6.1.1(24) phone_all_x86 镜像，CDN 可连通但下载持续 0 字节/停滞，重试仍失败）。
- 因此本轮 cohort UI 的运行时渲染、换行/滚动、10 语言实际显示、与后端 task-21 新字段的真实联调 **均未验证**；需在有设备环境按 §6 复测。

## 6. 复测命令与待测清单

```powershell
hdc list targets
hdc install -r D:\DSH\zhongyi\hardware\harmonyos\lingdong-kangyang-harmonyos-1.2.13.hap
hdc shell aa start -a EntryAbility -b com.lingdong.kangyang.voice
hdc shell uitest dumpLayout
hdc shell uitest uiInput click <x> <y>
hdc shell snapshot_display -f /data/local/tmp/shot.jpeg
hdc file recv /data/local/tmp/shot.jpeg D:\DSH\zhongyi\hardware\harmonyos\_verify\shots_1213\shot.jpeg
hdc shell hilog
```

1. 登录含高风险检查报告（HBV-DNA/HBsAg 等）的测试账号 → 档案 → 体检列表 → 报告深度解读；
2. `risk_detail_items` 每项：meaning/advice/evidence 之后依次显示「同类案例对比」「趋势参考」「如何控制」三段 + 灰色免责声明；
3. 顶层 `cohort_summary` 显示在风险摘要下方，`cohort_disclaimer` 前有「参考声明」标签；
4. 无 cohort 字段的旧报告：三段与免责声明整段不显示（向后兼容）；
5. `item_analyses` 兜底路径同样显示三段（当 risk_detail_items 为空时）；
6. 切换 10 语言：标签随语言变化，后端中文数据原样展示；
7. 抓 hilog 无 JS error/crash；截图存档。

## 7. 发布后在线校验

脚本：`_scratch/verify_online_harmony_1213.ps1`（只读）。期望：harmonyUrl=`/downloads/lingdong-kangyang-harmonyos-1.2.13.hap`、harmonyVersion=1.2.13、harmonyVersionCode=1002013、harmonySize=8185062、harmonySha256=`D2193552D175D1D2CB4D50E204A027FA47DF46853FA5BBC8F5FBCF68E28E237C`。
