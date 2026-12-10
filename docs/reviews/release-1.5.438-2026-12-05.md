# 发布时间记录：Android 1.5.438 / HAP 1.2.46（2026-12-05）

## 产物

| 产物 | 版本 | 大小 | SHA256 |
|---|---|---:|---|
| Android APK | 1.5.438 / 472 | 89,553,277 B | `24BB3F8D84AD304C742860F6782C5BD88AD9AAA79D1A953845EC7ED4004BCBC2` |
| HarmonyOS HAP | 1.2.46 / 1002046 | 12,325,147 B | `D926BA81969BC63D891CC412A4983F8C2AE54584939AD4DA61AB39B380832791` |

- APK：`/downloads/lingdong-kangyang-1.5.438.apk`（HTTP HEAD 200）
- HAP：`/downloads/lingdong-kangyang-harmonyos-1.2.46.hap`（HTTP HEAD 200）
- 在线清单：`https://tend.ldityun.com/downloads/app-version.json`（HTTP 200，已核对 versionCode 472 / 1.5.438）
- 发布脚本输出：`DEPLOY_DONE`，远端 SHA256 与本地一致。

## 门禁

- `release_gate_update_prompt.py`：**GATE PASS**（A 旧提示清理、B/C 只弹一次且可关闭）。
- `release_gate_voice.py`：**VOICE_GATE PASS**，设备 `emulator-5554`，版本 1.5.438，TTS/ASR/静音/唤醒/记录路由 3/3 PASS。
  - 真机 `R5CY92FPJMR` 未连接；这是模拟器门禁，不是真机声学验证。
- `gradle lintDebug`：BUILD SUCCESSFUL。
- `adb logcat -b crash -d`：无输出。
- 模拟器安装成功；「我的 → 我的知识库」页面 `PRIVATE_PAGE_OK`。
- OCR preview/rules：`zhongyi-agentic/docs/reviews/ocr-preview-20261205-062434.json`；
  审查记录见 `zhongyi-agentic/docs/reviews/kb-v2-opt-review-2026-12-05.md`。

## 内容

- Android：我的知识库（上传/写 Wiki/搜索/问答/引用）、L2 加密笔记与文件、解密/分享、9 语言页面文案；
- 后端：私库真实账号注入、Redis 缓存、启动预热、高置信实体 top 跳过 rerank；
- HAP：本次未改代码，原 1.2.46 包重发；未做 Harmony 运行时验证。

## 边界

- 真机 Android 未做声学/全页面复测；发布依据是模拟器安装 + 门禁 + 服务健康。
- 公共知识库 500 题真实问询只有运营指标，没有人工相关性标注。
- 公共 contextual chunk 离线 A/B 为负结果，未上线。
