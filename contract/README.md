# 契约层（Contract Layer）· 三端单一事实来源

> 2026-12-13 建立。目的：**在不重写现有原生代码的前提下，消除三端重复劳动。**

## 为什么不是 uniapp

评估结论：**本项目不适合跨端框架**。原因是核心资产在三端原生 SDK：

| 能力 | Android | HarmonyOS | 跨端框架能否覆盖 |
|---|---|---|---|
| 穿戴蓝牙协议栈 | `vpprotocol-2.3.97.15.aar` 5.8MB + `JL_Watch` 1.2MB + `ycbtsdk` | `veepoo-vpble-sdk-1.2.8.har` 4.1MB + `JL_RCSP_*` 5 个 har | ❌ 两套不同二进制，无法共用 |
| 离线语音 | `sherpa-onnx` | 无 har 封装 | ❌ |
| 实时语音 | `livekit-android` | 需 ArkTS 原生 | ❌ |
| 定位围栏 | Android Location | `geoLocationManager` | ⚠️ 需插件 |
| 代码中的原生调用 | `Context` 3748 处 / `Activity` 1630 处 | `@kit.*` 76 处 | ❌ |

uniapp 能省的是 UI 层重复（约占 30% 代码），但会在硬件接入上付出更高代价。

**契约层方案**：保留三端原生，把「可共享的部分」抽成单一事实来源 + 代码生成。

## 目录结构

```
contract/
├── README.md              本文件
├── strings/               ★ 文案单一事实来源
│   ├── _meta.json         元信息（语言清单、键数）
│   ├── zh.json            中文（基准键集）
│   ├── en.json
│   ├── fil/id/km/lo/ms/my/th/vi.json
├── api/
│   └── endpoints.json     API 端点清单（分析用，非强制）
├── generate.py            生成器：contract → 三端资源文件
└── GATE.py                门禁：校验三端与契约层一致
```

## 文案工作流

**唯一正确做法：只改 `contract/strings/*.json`，然后跑生成器。**

```powershell
# 1) 改文案
#    编辑 contract/strings/zh.json（中文）和对应语言文件

# 2) 生成到三端
python contract\generate.py

# 3) 校验
python contract\GATE.py    # 期望 CONTRACT_STRINGS_GATE PASS
```

**禁止**直接改这三类文件（会被生成器覆盖）：
- `hardware/harmonyos/.../resources/*/element/string.json`
- `hardware/android/app/src/main/res/values*/contract_strings.xml`
- `hardware/ios/.../Resources/Localizable.xcstrings`

**可以正常手改**的（生成器不碰）：
- Android 其余 23 个 `*_strings.xml`（历史分文件，901 个键）
- 各端代码

## 生成策略（为什么是安全的）

| 端 | 策略 | 风险 |
|---|---|---|
| **Harmony** | 以契约层为准**重写** `string.json` | 零风险：鸿蒙原本就用单一文件，键集与契约层完全一致 |
| **Android** | 只**新增**契约层有、Android 全库没有的键，写进独立文件 `contract_strings.xml` | 零风险：23 个历史分文件一个字节都不动 |
| **iOS** | 生成 `Localizable.xcstrings`（原本完全不存在） | 零风险：纯新增 |

Android 当前状态：
- 全库已有 901 个键（分布在 24 个 XML 文件）
- 契约层 1948 个键，其中 1937 个是 Android 缺的 → 补进 `contract_strings.xml`
- 11 个语言目录各一份，共 10 个新文件

## 当前规模

```
语言        10 种：zh en fil id km lo ms my th vi
键数      1948 个
Harmony   10 语言 × 1948 键（原生单一文件）
Android   901（历史）+ 1937（契约层新增）= 2838 键 / 11 语言
iOS       1948 键 × 10 语言（新建 xcstrings）
```

## 门禁

`contract/GATE.py` 检查 5 项：

| 编号 | 检查 |
|---|---|
| S1 | 契约层自身：10 语言键集一致、无空值 |
| S2 | Harmony `string.json` 与契约层逐键一致 |
| S3 | Android `contract_strings.xml` 与契约层一致（含转义还原） |
| S4 | iOS `xcstrings` 与契约层一致 |
| S5 | 三端代码引用的 key 都能解析 |

接入发布流程：`publish_next.py --execute` 前必须见 `CONTRACT_STRINGS_GATE PASS`。

## 转义规则（踩过的坑）

Android `strings.xml` 转义顺序**必须**是：

1. 反斜杠 `\` → `\\`（**最先**，否则后续插入的 `\` 会被二次处理）
2. XML 实体（`&` `<` `>`）
3. Android 专有：`'` → `\'`、`"` → `\"`、换行 → `\n`
4. 裸 `%` → `%%`（保留 `%1$s` / `%d` 等格式化占位符）

**历史事故**：契约层初建时，源数据里混着 `\'` 转义残留（从鸿蒙 string.json 带出），
导致生成 `\\'` → Android 报 `Invalid unicode escape sequence`。
解决：提取时先清洗（`_scratch/contract/clean_strings.py`），生成时再按正确顺序转义。

## API 契约（分析用，暂不强制）

`contract/api/endpoints.json` 记录后端 62 个归一化端点与鸿蒙 77 个调用点的差异。

**已知情况**：差异多数是路径写法不同（如后端 `/records/members/{id}` vs 鸿蒙
`/records/members`），不是真的缺失。因此**暂不作为门禁**，仅作分析参考。

后续若要做 API 契约生成，需要先把后端路由的完整签名（方法/参数/响应）导出，
工作量较大，建议单独规划。

## 维护规则

- **新增文案**：只加到 `contract/strings/zh.json` 对应键，再补其它语言，跑生成器
- **新增语言**：加 `contract/strings/<code>.json`，并在 `generate.py` 的三张映射表里登记
- **改生成器**：必须同时跑 `GATE.py` 与三端真实构建
- **不要**把平台专属文案（Android 自启动、三星电池、Health Connect）放进契约层
