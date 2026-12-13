# 家庭分享与下载分流规则（2026-12-13，四端强制）

> 用户原始要求：**被分享用户手机系统低于鸿蒙 5.0（不含 5.0）→ 下载安卓 APK；等于或大于鸿蒙 5.0 → 下载鸿蒙 HAP。**
> 同时：**保留二维码，并支持分享链接**，让不会「长按识别二维码」的老人也能用。
> 本条规则**三个端必须同时满足**（Android / HarmonyOS / iOS），Web 落地页为共同执行点。

## 1. 分流判据（单一事实来源）

实现：`zhongyi-agentic/updates/download-smart.js` → `detect()`

| 对方系统 | 判定 | 下发 |
|---|---|---|
| HarmonyOS 主版本 ≥ 5 | 解析 UA 中 `HarmonyOS X` / `OpenHarmony X` 的 X | `.hap`（`manifest.harmonyUrl`） |
| HarmonyOS 主版本 < 5（4.x / 3.x / 2.x） | 同上，X < 5 | `.apk`（`manifest.url`） |
| 鸿蒙 UA 但解析不出版本 | `harmonyMajor() === 0` | `.apk`（兼容面更广，宁可给能装的） |
| Android | UA 含 `android` | `.apk` |
| iOS | UA 含 iPhone/iPad/iPod | `iosUrl`（空则提示筹备中） |
| 显式 `?plat=android\|harmony` | 优先级最高 | 按参数 |

**关键**：不能用 `harmonyos` 关键字直接判鸿蒙——HarmonyOS 4.x 的 UA 同样含该词，这是原 bug 的根因（`SHARE-001`）。

## 2. 链接口径（统一）

- 家庭邀请分享链接**一律** `{base}/downloads/join.html?code={CODE}`
  - 后端 `invite_service.build_share_url()` 已改为该形态（coach 角色仍走 `/register/coach?invite=`）。
  - 客户端**不要**再自拼 `/register/user?invite=`。
- 推荐有礼仍为 `{base}/downloads/referral.html?code={CODE}`（`referral_service.py`）。

## 3. 三端分享形态

| 端 | 二维码 | 分享方式 | 状态 |
|---|---|---|---|
| Android | ZXing `QrShareCard.createQr(shareUrl, 480)` | 系统分享面板，PNG + 文本 | 文案已加「按系统自动匹配」+ 微信提示 |
| HarmonyOS | `generateBarcode.createBarcode(url)` → `inviteQr` | `systemShare` 纯文本，失败降级剪贴板 | 本轮补齐（原只有纯文本、无分享） |
| iOS | 服务端 `GET /api/v1/invites/{code}/qr.png` → `UIImage` | `ShareLink` 文本 + 复制 | 本轮补齐（原无二维码、createInvite 缺 family_id） |

## 4. 微信与鸿蒙 NEXT 的硬限制（不得承诺「一键直装」）

- **微信内置浏览器拦截 APK 下载**：`join.html` 在 `MicroMessenger` UA 下把主下载按钮替换为引导按钮，提示「点右上角 ··· → 在浏览器打开」。分享文案里也带这句。
- **HarmonyOS NEXT 不允许浏览器点击安装 HAP**：此类用户需①华为应用市场，②电脑 hdc 侧载（`harmony-install.html`）。
- 落地页对鸿蒙分支自动展开「装不上？」区块，给出这两条路径。
- 任何「扫码即自动安装」的承诺都是错的，不要写进文案。

## 5. 回归（改动必跑）

```powershell
python _scratch\share_split\test_ua_split.py    # UA 分流单测，16/16，UA_SPLIT_GATE PASS
python _scratch\share_split\test_e2e_join.py    # 真实浏览器端到端，5/5，E2E_SPLIT_GATE PASS
python _scratch\release_gate_known_issues.py    # ISSUE_REGISTRY_GATE PASS
```

`test_ua_split.py` 必含的回归用例：HarmonyOS **4.2 / 4.0 / 3.1 / 2.0 必须判为 android**（这是原 bug）。
`test_e2e_join.py` 需要 Edge 以 `--remote-debugging-port=9222` 启动（headless 即可）。

## 6. 已验证事实（2026-12-13）

```text
UA_SPLIT_GATE PASS   16/16
  鸿蒙 5.0 → harmony   鸿蒙 6.0 → harmony   鸿蒙 5.1.0 → harmony
  鸿蒙 4.2 → android   鸿蒙 4.0 → android   鸿蒙 3.1 → android   鸿蒙 2.0 → android
  ArkWeb 无版本号 → android   Android 14 → android   iPhone/iPad → ios
  ?plat=android / ?plat=harmony 覆盖生效

E2E_SPLIT_GATE PASS  5/5（真实 Edge 加载 join.html）
  鸿蒙 5.0  → lingdong-kangyang-harmonyos-1.2.62.hap
  鸿蒙 4.2  → lingdong-kangyang-1.5.475.apk
  鸿蒙 3.1  → lingdong-kangyang-1.5.475.apk
  Android 14 → lingdong-kangyang-1.5.475.apk
  微信 Android → lingdong-kangyang-1.5.475.apk
```

编译：鸿蒙 `assembleHap` BUILD SUCCESSFUL；Android `compileDebugJavaWithJavac` BUILD SUCCESSFUL。
iOS 仅代码级修改（Windows 无 Xcode），**未编译验证**。

## 7. 未验证 / 待办

- **iOS 未编译**：`FamilyView.swift` 改动（新增 `UIImage`/`ShareLink`/`inviteQrImage`、`createInvite` 补 family_id）
  只在代码级完成，需 Xcode 构建确认。
- **未上线**：`download-smart.js`、`join.html`、后端 `invite_service.py` 改动尚未部署到生产。
  后端改 `.py` 必须重建镜像。
- 三端真机未做扫码实测（Android/Harmony 真机本轮未连接 iOS 无环境）。
