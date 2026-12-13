# 契约层建立记录（2026-12-13）

## 背景：为什么不做 uniapp

用户提出「用 uniapp 一套代码生成三端」的设想。经实测评估，**本项目不适合跨端框架**：

| 能力 | Android | HarmonyOS | uniapp 能否覆盖 |
|---|---|---|---|
| 穿戴蓝牙协议栈 | `vpprotocol-2.3.97.15.aar` 5.8MB、`JL_Watch_V1.13.1.aar` 1.2MB、`ycbtsdk-release.aar` | `veepoo-vpble-sdk-1.2.8.har` 4.1MB、5 个 `JL_RCSP_*.har` | ❌ 两套不同二进制 |
| 离线语音 | `sherpa-onnx` AAR | 无对应 har | ❌ |
| 实时语音 | `livekit-android` | ArkTS 原生 | ❌ |
| 原生调用密度 | `Context` 3748 / `Activity` 1630 / `Intent` 1234 处 | `@kit.*` 76 处 | ❌ |
| 代码规模 | 261 文件 3.89MB | 30 文件 1.50MB | — |

结论：uniapp 能省的是 UI 重复（约 30% 代码），但会在硬件接入（核心资产）上付出更高代价。

**替代方案**：保留三端原生，把可共享部分抽成单一事实来源 + 代码生成。

## 已落地：文案契约层

### 目录

```
contract/
├── README.md                      使用说明
├── strings/                       ★ 单一事实来源
│   ├── _meta.json
│   └── zh|en|fil|id|km|lo|ms|my|th|vi.json   各 1974 键
├── api/endpoints.json             API 端点分析（暂不强制）
├── generate.py                    生成器
└── GATE.py                        门禁（5 项）
```

### 生成策略（零回归设计）

| 端 | 策略 | 风险 |
|---|---|---|
| Harmony | 以契约层为准重写 `string.json` | 零：原本就是单一文件 |
| Android | **只新增**缺键，写进独立 `contract_strings.xml`；23 个历史分文件一字节不动 | 零 |
| iOS | 新建 `Localizable.xcstrings`（原本不存在） | 零 |

### 当前规模

```
语言    10：zh en fil id km lo ms my th vi
键数  1974
```

Android：全库 901 历史键 + 26 契约层新增 = 927 键 / 11 语言目录
Harmony：10 语言 × 1974 键
iOS：1974 键 × 10 语言的 xcstrings

### 门禁

`contract/GATE.py`：

| 编号 | 检查 | 当前 |
|---|---|---|
| S1 | 契约层键集一致、无空值 | PASS 10×1974 |
| S2 | Harmony 与契约层一致 | PASS |
| S3 | Android contract_strings.xml 一致 | PASS 26 键 |
| S4 | iOS xcstrings 一致 | PASS 1974 键 |
| S5 | 三端引用键可解析 | PASS（Harmony 1771，Android 2 个历史缺键非本次引入）|

## 本轮同时完成的 UI 一致性

见 `hardware/harmonyos/AGENTS.md` 与 `_scratch/harmony_parity/`：

- `Tokens.ets` 设计令牌：28 颜色 / 6 字号 / 3 按钮高 / 3 圆角
- 602 处色值、1972 处字号、200 处按钮高、503 处圆角全部令牌化
- `HARMONY_ANDROID_FULL_PARITY_GATE`（6 项）：79 个 Android 页面全部有鸿蒙视图
- `HARMONY_UI_PARITY_GATE`（7 项）

本轮新增 5 个鸿蒙页面：
`liveLocationView` / `healthAnalysisView` / `xiaozhiBindView` /
`coachEscalationsView` / `medicationRecordView`

## 踩坑记录

### 1. Android 转义顺序（重要）

`strings.xml` 转义**必须**按此顺序：

1. `\` → `\\`（**最先**）
2. XML 实体 `& < >`
3. Android 专有 `'` → `\'`、`"` → `\"`、换行 → `\n`
4. 裸 `%` → `%%`（保留 `%1$s` / `%d`）

**事故**：初版把 `sax.escape` 放在最前，导致 `\'` 变 `\\'`，Android 报
`Invalid unicode escape sequence in string`。

**二次事故**：契约层源数据本身带 `\'` 残留（从鸿蒙 string.json 带出），
需在提取时清洗（`_scratch/contract/clean_strings.py`）。

### 2. 生成器幂等性

生成器首次运行后，`contract_strings.xml` 会被计入「Android 已有键」，
导致第二次运行「需补 0 键」。**修改生成逻辑后必须删除旧文件再生成。**

### 3. ArkTS 的 any 限制

`const items = (data?.items ?? []) as X[]` 会触发 `arkts-no-any-unknown`。
必须改为显式收集：

```typescript
const collected: X[] = [];
const raw = data?.items;
if (raw !== undefined) {
  const list = raw as X[];
  for (const one of list) { collected.push(one); }
}
```

### 4. 局部变量与模块名冲突

`const picker = new picker.DocumentViewPicker()` 报
`Block-scoped variable 'picker' used before its declaration`。
改局部变量名为 `docPicker`。

## 后续可做

1. **API 契约生成**：`contract/api/endpoints.json` 已有端点清单，
   但需先导出后端完整签名（方法/参数/响应），工作量较大
2. **页面路由契约**：把 79 个页面映射固化成 JSON，三端代码生成
3. **UI 快照对比**：同页面三端截图做图像 diff

## 如何在发版时使用

```powershell
# 发版前必须全部 PASS
python contract\GATE.py                                    # CONTRACT_STRINGS_GATE
python _scratch\harmony_parity\FULL_PARITY_GATE.py         # HARMONY_ANDROID_FULL_PARITY_GATE
python _scratch\harmony_parity\HARMONY_UI_PARITY_GATE.py   # HARMONY_UI_PARITY_GATE
```
