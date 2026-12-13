# 转介单原始 dict 与问询称呼修复（2026-12-10）

## 用户截图

1. 就医转介单「近期检查/化验资料」出现：
   `低风险: {'risk_level': 'low', 'risk_label': '低风险', 'risk_summary': ...}`
2. 康养问询回答开头仍是「中午好，黄磊。」，要求全局改「黄叔叔」。

## 根因

- `referral_pack._checkup_conclusion()` 直接 `str(row.get("analysis"))`，
  `analysis` 是 dict，被转成 Python 字面量字符串。
- `_companion_profile_text()` 把“称呼”写成 `黄磊`，模型照着直呼全名。

## 修复

### 转介单

- 新增 `_plain_text()`：递归处理 dict/list/JSON 字符串，优先取
  `risk_summary / summary / conclusion / analysis / text / result`。
- `_risk_label`、`_checkup_title`、`_checkup_conclusion`、异常项全部走它。
- Android `DisplayText` 增加 `RAW_RISK_DICT` 兜底，历史返回即使带 dict 也不展示。
- 生产 `/api/v1/care/referral` 实测不再包含 `risk_level/risk_summary` 原始 dict；
  示例：
  `2026-06-29 和祐医院检验报告单门诊 低风险：本次报告整体为低风险：已解读的指标未见明显异常…`

### 称呼

- `_member_salutation()`：51 岁男 → 黄叔叔；65+ → 爷爷/奶奶；50+ → 叔叔/阿姨；30+ → 哥/姐；
  未知 → 全名。
- `_companion_profile_text()` 写入：
  `称呼：黄叔叔（不要直呼全名）`。
- `dialog_voice_bridge` 注入用户档案，ESP 快速详细回答同样受称呼约束。
- Android `ChatFragment.withSalutation()`、iOS `ChatTabView.withSalutation()`、
  Harmony `withChatSalutation()` 对回答前 48 字再做兜底替换。

## 验证

- 真实账号生产 text-stream 回答：
  `黄叔叔，半夜断了就续不上，这种夜最磨人…`（744 字）
- `/api/v1/care/referral` 返回 200，无原始 dict；
- Android APK `839A18D67FF58FF827CC2257A6E91F2E54750D51271C5F1A98397E9B6C63BDE6` 已安装；
- iOS 修改文件 `swiftc -frontend -parse` 通过；鸿蒙未编译；
- 未发布。

## 边界

- “全面所有页面”这次覆盖转介单来源和 Android 展示兜底；没有逐页截图所有客户端。
- iOS/Harmony 需 Xcode/DevEco 才能完整编译验证。
