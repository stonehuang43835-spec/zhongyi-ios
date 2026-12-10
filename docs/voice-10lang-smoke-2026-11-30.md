# 语音 10 语言 daily-brief 生产只读冒烟（2026-11-30）

## 目的

验证现有生产语音接口 `GET /api/v1/voice/daily-brief` 在 10 个语言下都能返回对应语言的文本；不调用 TTS、不产生音频费用。

## 方法

- 测试账号「语音测试」（手机号 19900007777，密码不写文档）
- `include_audio=false`
- 语言：zh-CN、en-US、th-TH、vi-VN、id-ID、ms-MY、fil-PH、km-KH、lo-LA、my-MM
- 结果文件：`_scratch/real_device/evidence_voice_10lang/*.json`、`summary.json`

## 实测结果（2026-11-30）

| 语言 | 返回 | language 字段 | 文本长度 | 非中文文本中的 CJK 数 |
|---|---|---|---|---|
| zh-CN | 有 | zh-CN | 127 | — |
| en-US | 有 | en | 324 | 23 |
| th-TH | 有 | th-TH | 261 | 23 |
| vi-VN | 有 | vi-VN | 301 | 23 |
| id-ID | 有 | id-ID | 323 | 23 |
| ms-MY | 有 | ms-MY | 334 | 23 |
| fil-PH | 有 | fil-PH | 366 | 23 |
| km-KH | 有 | km-KH | 279 | 23 |
| lo-LA | 有 | lo-LA | 271 | 23 |
| my-MM | 有 | my-MM | 358 | 23 |

**10/10 返回成功，且 `language` 字段与请求一致。**

## 关于非中文文本中 23 个中文字符

这 23 个是**测试账号的成员姓名/待办标题等用户数据**（例如成员名、健康待办中文标签），不是界面语言模板回退。需要区分：

- UI 固定文案：已按语言返回对应语言；
- 用户/档案数据：仍按原文返回（不做机器翻译），这在当前产品口径内是预期；
- 若要做到“外语用户只看到外语”，需要数据层做用户数据翻译/显示策略，不能靠 voice_i18n 解决。

## 边界

- 这是**生产只读/无 TTS** 测试；V3 提示词、interrupt、partial ASR、Agent barge-in 仍未部署。
- 未测试 10 语言 TTS 实际音频，也未测试 10 语言真人语音识别。
- Android/Web/Harmony 的 UI 词条同步另见 `docs/voice-code-update-2026-11-30.md`；本次不改客户端。
