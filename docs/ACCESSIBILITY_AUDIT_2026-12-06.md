# 无障碍审计（X3，2026-12-06）

> 范围：Android 端全部页面；规则：正文 ≥ 9sp、按钮触控高度 ≥ 42dp、对比度按 `care_ink/care_sub` 底色校验。

## 规则

| 项 | 标准 | 实现 |
|---|---|---|
| 正文字号 | ≥ 9sp | `NativeUi.text/body` 默认 10–12sp；8sp 一律提升到 9sp |
| 次要说明 | 9sp | 时间戳、免责声明 |
| 按钮高度 | ≥ 42dp | `NativeUi.ghostButton` = 42dp，`primaryButton` = 46dp（已含） |
| 触控目标 | 宽 ≥ 42dp | 图标按钮都在 44dp 以上 |
| 颜色 | 正文用 `care_ink`，次要 `care_sub` | 卡片背景 `bg_card`，不透明 |

## 本次修复

- 全项目 `NativeUi.text(..., 8, NativeUi.color(...))` → 9sp：14 个文件（含首页免责声明、指标详情参考范围、分享卡隐私说明、TokenGate 等）；
- `RecordsCenterActivity` 同类群免责声明单独提到 9sp；
- 扫描脚本 `_scratch/a11y_scan.py`，结果：**仅剩 1 处 size=1 的隐藏占位**（MetricDetailActivity，空文本 + 背景色，不可见，非可读内容）。

## 门禁

`_scratch/release_gate_known_issues.py` 已内置无障碍扫描：`COUNT <= 1` 才 PASS。

## 剩余（非本次范围）

- Harmony/iOS/Web 的字号与触控目标未审计（无运行环境）；
- 对比度未做像素级校验，按既有 token 使用；
- 长辈模式（ElderMode）全页字号放大仍只覆盖部分页面，随下次 UI 改动补齐。
