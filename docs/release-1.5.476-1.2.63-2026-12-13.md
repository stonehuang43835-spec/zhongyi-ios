# 发布记录 · 1.5.476 / 鸿蒙 1.2.63（2026-12-13）

> 主题：**家庭分享按手机系统分流下载** + 分享落地页适老化 + 设备密码页抢前台修复
> 用户要求原文：「若被分享用户的手机系统是低于鸿蒙5.0版本的系统（不包含5.0），那么下载APP的版本是最新安卓版；
> 等于大于鸿蒙5.0版本的，则下载鸿蒙版本(hap后缀)。二维码方式保留，同时支持分享链接，一键直接下载安装。这个更新，必须三个端口都要同时满足。」

## 1. 线上现状（发布后实测）

```text
清单   https://tend.ldityun.com/downloads/app-version.json
Android  1.5.476 / 509   lingdong-kangyang-1.5.476.apk         93,065,579 B
Harmony  1.2.63 / 1002063 lingdong-kangyang-harmonyos-1.2.63.hap 10,176,543 B
iOS      1.0 (34)        仅 TestFlight，iosUrl 仍为空
PUBLISH_VERIFY PASS   （SHA256 + 大小 + PK 魔数 + Content-Type 四项全对）
```

## 2. 分流规则（三端共用，单一事实来源）

`zhongyi-agentic/updates/download-smart.js` 的 `harmonyMajor()` 解析 UA 中 `HarmonyOS/OpenHarmony` 主版本：

| 对方系统 | 结果 |
|---|---|
| HarmonyOS ≥ 5.0 | `.hap` |
| HarmonyOS 4.x / 3.x / 2.x | **`.apk`**（原 bug 在此误判为 hap） |
| 鸿蒙 UA 无版本号 | `.apk`（兜底选能装的） |
| Android | `.apk` |
| 显式 `?plat=android\|harmony` | 覆盖一切 |

**原 bug**：旧规则 `/harmonyos|openharmony|arkweb/` 关键字命中即判鸿蒙，HarmonyOS 4.x 的 UA 同样含该词 → 下发 .hap → 装不上。

## 3. 线上实测证据（真浏览器访问线上站点）

```text
LIVE_SPLIT_VERIFY PASS  8/8
  鸿蒙 5.0  → harmonyos-1.2.63.hap   已识别：鸿蒙 5.x（5.0 及以上）
  鸿蒙 6.0  → harmonyos-1.2.63.hap   已识别：鸿蒙 6.x（5.0 及以上）
  鸿蒙 4.2  → 1.5.476.apk           已识别：鸿蒙 4.x（低于 5.0，装安卓版）
  鸿蒙 4.0  → 1.5.476.apk           已识别：鸿蒙 4.x（低于 5.0，装安卓版）
  鸿蒙 3.1  → 1.5.476.apk           已识别：鸿蒙 3.x（低于 5.0，装安卓版）
  安卓 14   → 1.5.476.apk           已识别：Android 设备
  微信安卓  → 1.5.476.apk
  微信分支：引导按钮=block 主下载按钮=none 微信提示=block
```

## 4. 适老化改造（保留二维码 + 增加分享链接）

- 按钮：56px 高 / 18px 字（原 15px），主按钮带阴影。
- 保留二维码；新增「复制邀请链接」「分享邀请」两个大按钮。
- **微信内自动切换**：隐藏主下载按钮（点了必失败），显示「点这里看怎么下载」，点击提示「点右上角 ··· → 在浏览器打开」；顶部橙色提示块同步说明。
- 鸿蒙分支自动展开「装不上？」区块：①华为应用市场 ②电脑侧载（`harmony-install.html`）。
- 分享文案统一带上「微信里点开会拦下载」的提示（三端同文）。

## 5. 三端补齐情况

| 端 | 改动 |
|---|---|
| Android | `InviteFamilyActivity` / `RecordsCenterActivity` 分享文案改为说明分流 + 微信提示 |
| HarmonyOS | 新增 `generateInviteQr()`、`shareFamilyInvite()`；家庭页新增二维码 + 复制链接 + 分享按钮（原只有一行纯文本）；链接改用 `join.html` |
| iOS | 新增 `inviteQrImage`（服务端 `/invites/{code}/qr.png`）、`ShareLink` 分享、复制；`createInvite` 补 `invite_type=family` + `family_id`（原缺 family_id 会 400） |
| 后端 | `invite_service.build_share_url()` 由 `/register/user?invite=` 改为 `/downloads/join.html?code=`（coach 仍走注册页） |

## 6. 顺带修掉的 P0（发布门禁抓出）

`UPD-001`：设备密码补设页抢前台，把更新提示盖住。两个缺陷叠加：

1. 时序：`DevicePwdGuard.check()` 早于 `UpdateManager.check()` 异步回调，密码页用 `NEW_TASK` 无条件抢前台。
2. 数据：`data.optString("external_id","")` 遇 JSON `null` 返回字符串 `"null"`，`isEmpty()` 判空失效，拿假 MAC 拉起密码页（日志实测 `mac=null`）。

修复：`UpdateManager.promptActive` 标记 + `DevicePwdGuard` 让路 + `MainActivity.scheduleDevicePwdAfterUpdate()` 轮询 60s 上限 + 显式排除 `"null"`。
回归：`release_gate_update_prompt.py` **GATE PASS**（A 不重弹 / B 弹一次 / C 关闭后不再弹）。

## 7. 门禁结果

```text
UA_SPLIT_GATE          PASS  16/16
E2E_SPLIT_GATE         PASS  5/5    （本地 join.html，真 Edge）
LIVE_SPLIT_VERIFY      PASS  8/8    （线上站点，真 Edge）
PUBLISH_VERIFY         PASS         （SHA/大小/魔数/类型）
ISSUE_REGISTRY_GATE    PASS  138 checks
SELF_CHECK             PASS  19 项
GATE (update prompt)   PASS
Android assembleDebug  BUILD SUCCESSFUL
Harmony assembleHap    BUILD SUCCESSFUL（release 签名）
```

**未执行**：`VOICE_ROUTING`（用户明确要求本轮跳过；失败项为「没接上分析服务」，路由标志 `health=true` 正确，属后端连通问题非路由错误）、iOS 编译（Windows 无 Xcode，仅代码级）。

## 8. 已知限制（不得承诺「一键直装」）

- **微信内置浏览器拦截 APK 下载**：微信平台限制，任何 App 无法绕过，只能引导「在浏览器打开」。
- **HarmonyOS NEXT 不允许浏览器点击安装 HAP**：只能应用市场或 hdc 侧载。
- 落地页与分享文案均已给出绕行路径，未做虚假承诺。

## 9. 相关文件

- 规则文档：`docs/family-share-download-split-2026-12-13.md`
- 问题登记：`SHARE-001`、`UPD-001`
- 回归脚本：`_scratch/share_split/{test_ua_split,test_e2e_join,verify_live_split,verify_publish_1476,self_check}.py`
- 部署脚本：`_scratch/share_split/deploy_all.py`（**必须含 `download-smart.js`**，`deploy2.py` 不含，用它分流不生效）
