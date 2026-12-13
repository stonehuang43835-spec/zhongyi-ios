# 规则梳理补遗（2026-12-13）——已被 `rules-unified` 取代

> **不要从本文取规则。** 现行唯一规则总表是 **[`rules-unified-2026-12-13.md`](rules-unified-2026-12-13.md)**
> （根 `AGENTS.md` 文档索引第一行已指向它）。本文只保留一份"我今天独立复核出来的数字与差异"，
> 供对照该总表时核对，性质是**证据**，不是规则。

## 1. 本文与总表的关系

同一天有两条并行梳理线：本文件与 `rules-unified-2026-12-13.md`。两者结论一致，
**已合并为一份**：规则条文、冲突裁定、缺口清单全部只在 `rules-unified` 维护；
`CHOICE-003` 的修正也已写入其 §3（第 4 项）。本文不再重复。

## 2. 独立复核到的可验证事实（2026-12-13，本地实跑）

| 项 | 复核结果 | 判定方式 |
|---|---|---|
| 线上 Android / HarmonyOS | **1.5.478 / 511**、**1.2.63 / 1002063**，`iosVersion` 空 | 拉线上 `app-version.json` + 比对 `build.gradle` / `app.json5` |
| 血压校准调用点 | `metrics_summary(..., calibrate_bp=True)` **17 处 / 15 个文件**（全库 `calibrate_bp=True` 19 处） | 脚本遍历 `app/src/**/*.py` |
| Android 语言 | `values` + 10 个 `values-*` = **11 个语言** | 列 `res/values-*` 目录 |
| Harmony 语言 | `base` + 9（`en_US/fil_PH/id_ID/km_KH/lo_LA/ms_MY/my_MM/th_TH/vi_VN`） | 列 `resources/` 目录 |
| 后端语音语言 | 10 个语言码（另有 `cn/zh/in/tl/hr` 等历史别名） | 解析 `voice_i18n.py` |
| 解绑语义 | 代码只置 `status=revoked`，**无 `session.delete`** | 读 `device_unbind.py` |
| 死代码 | `stopWakeByVoice()` 有定义、**0 调用点**；`setEnabled(false)` 全库 0 处 | grep `WakeWordService.java` |
| 门禁实跑 | `test_esp_app_parity` **51 passed**、`test_bp_calibration_global` **24 passed**、`test_consultation_quality` **21 OK**、`ISSUE_REGISTRY_GATE PASS (138 checks)** | 本地执行 |
| 未跑（不伪造） | `release_gate_voice.py`、`voice_routing_regression.py`（需真机+登录态，当时 USB 设备已拔出）；`publish_next.py --execute`（USB 调试期禁止） | — |

## 3. 一处需要记住的教训

同一规则在 `/voice/turn`、`/companion/stream`、`/voice/turn/text-stream`、ESP 网关、MCP 五条入口各写一遍，
**改规则必须五条一起改**。`CHOICE-003` 就是"text-stream 改了、companion 忘了"导致的用户可见错误回答
（用户只说"详细"却听到"上一轮的问题已过期"）。
