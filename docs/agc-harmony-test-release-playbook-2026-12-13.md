# 华为 AppGallery（AGC）鸿蒙测试版发布手册（2026-12-13 实战固化）

> 本文来自一次完整的踩坑到成功：1.2.63 测试版最终状态「正在等待审核」。
> 核心教训：**993 错误与包结构无关，是签名证书用错了账号。**
> 下次发鸿蒙测试版，照本文做即可，不要重新试错。

## 1. 一次性记住的三件事

1. **签名必须用 `_scratch/harmony_release/release.p12`**（广州灵动云公司证书 `8752ED81`），
   **不是** `hardware/harmonyos/release-keys/lingdong-release.p12`（那是「黄磊」个人账号 `DF21A3C0`）。
2. **内层 HAP 必须未签名**，直接拿 `assembleApp` 的产物，不要用 `entry-default-release.hap`。
3. **上传时使用场景选「测试和正式上架」**，选「仅测试」的包在测试版本里会显示「不可选」。

## 2. 签名材料对照表（关键）

| 材料 | 路径 | 说明 |
|---|---|---|
| keystore | `_scratch/harmony_release/release.p12` | 别名 `release`，密码见 `store_password.txt` |
| 证书链 | `_scratch/harmony_release/release.cer` | 3 张，链首必须是 `8752ED81…` |
| Profile | `_scratch/agc_release_profile.p7b` | 从 AGC「Profile」页下载，按版本重新下载 |
| 待签产物 | `LingdongKangyang/build/outputs/default/LingdongKangyang-default-unsigned.app` | `assembleApp` 产物 |

**证书 Subject 对照（判断有没有用错）**

```
正确  广州灵动云科技有限公司(2096374024195028417)\Release   指纹 8752ED81…
错误  黄磊(2090695282474890689)\Release                    指纹 DF21A3C0…（且这是根 CA，易误判）
```

排查命令：

```powershell
$openssl = 'C:\Program Files\Git\usr\bin\openssl.exe'
# 从包里抽证书链后逐张看 Subject
```

或用 Java 一行验证 profile 要求哪张证书：

```powershell
# profile 内 distribution-certificate 的 SHA256 就是签名者证书的 SHA256
# 用 python 解析 p7b 里的 JSON，取 bundle-info.distribution-certificate
```

## 3. 构建与签名命令

```powershell
$env:JAVA_HOME='C:\Program Files\Huawei\DevEco Studio\jbr'
$env:DEVECO_SDK_HOME='C:\Program Files\Huawei\DevEco Studio\sdk'
$sign='C:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\toolchains\lib\hap-sign-tool.jar'
$keys='D:\DSH\zhongyi\_scratch\harmony_release'
$pw=(Get-Content "$keys\store_password.txt" -Raw).Trim()

# 1) 构建（release，会产出 unsigned.app 与 signed.hap）
Set-Location hardware\harmonyos\LingdongKangyang
& 'C:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.bat' `
  --mode module -p product=default -p buildMode=release assembleHap --no-daemon
& 'C:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.bat' `
  --mode project -p product=default assembleApp --no-daemon

# 2) 签 .app（直接签 unsigned.app，内层 HAP 保持未签名）
& "$env:JAVA_HOME\bin\java.exe" -jar $sign sign-app -mode localSign `
  -keyAlias release -keyPwd "$pw" `
  -appCertFile "$keys\release.cer" `
  -profileFile "D:\DSH\zhongyi\_scratch\agc_release_profile.p7b" `
  -inFile "build\outputs\default\LingdongKangyang-default-unsigned.app" `
  -signAlg SHA256withECDSA `
  -keystoreFile "$keys\release.p12" -keystorePwd "$pw" `
  -outFile "D:\DSH\zhongyi\hardware\harmonyos\LingdongKangyang-<ver>-release.app" `
  -inForm zip

# 3) 验证（必须见 verify-app success）
& "$env:JAVA_HOME\bin\java.exe" -jar $sign verify-app `
  -inFile "D:\DSH\zhongyi\hardware\harmonyos\LingdongKangyang-<ver>-release.app" `
  -outCertChain "C:\Windows\Temp\v.cer" -outProfile "C:\Windows\Temp\v.p7b" -inForm zip
```

校验链首是否为 AGC 要求的那张：

```python
# 解 v.cer，逐张算 DER SHA256
# 期望包含 8752ED816765A00B2DAEAB51F71CC67105DDE7560A808D22193349D0DA10D70B
```

## 4. AGC 上传操作

1. 进「应用管理 → 灵动康养云 → 软件包管理」
2. 点右上「上传」→ 选 **「测试和正式上架」**
   **顺序很重要：先选场景，再注入文件**（先注入会被场景切换打断）
3. 用 CDP 注入：

```python
# 关键：AGC 的 Element UI 不响应普通 click，必须用 DOM 原生 click
# 上传按钮：找 innerText=='上传' 的最内层节点，向上找 <button> 再 .click()
# 文件注入：input[type=file] 用 DataTransfer 构造 File 后派发 change
input_js = """
(function(){
  var bin = atob(window.__b64.join(''));
  var arr = new Uint8Array(bin.length);
  for (var i=0;i<bin.length;i++) arr[i]=bin.charCodeAt(i);
  var f = new File([arr], 'LingdongKangyang-<ver>-release.app', {type:'application/octet-stream'});
  var input = document.querySelector('input[type=file]');
  var dt = new DataTransfer(); dt.items.add(f);
  input.files = dt.files;
  input.dispatchEvent(new Event('change', {bubbles:true}));
  return 'OK ' + f.size;
})()
"""
# base64 分块推入，每块 300000 字符，避免单次表达式过长
```

4. 等「上传成功」，然后到「应用测试 → 测试版本列表」
5. 点「创建测试版本」→ 选测试阶段（公开/邀请）→ 填版本描述 → 确定
6. 进新版本 → 「去选择」→ **点 `.el-radio` label 选中包**（不要用坐标点，会点空）
   → 「确认选取」
7. 补必填项（见 §5），点「保存」→「提交」

## 5. 提交时必定要补的 4 项（否则报「以下信息输入发生错误」）

| 字段 | 要求 | 值 |
|---|---|---|
| 测试时间 | **不能超过 30 天** | 明天 00:00:00 至 +29 天 23:59:59 |
| 软件包加密 | 必选 | 选「不加密」（选加密会报 so 文件不支持） |
| 测试说明 | ≤1000 字 | 写本次改动要点 |
| 下载安装人数 | 必填 | 1000 |

填法：`input.el-input__inner` 前两个空文本框是起止时间，用 `HTMLInputElement.prototype.value` setter + `input/change` 事件。

## 6. 会遇到的三个拦截及对策

**① 备案信息校验不通过**

提示：「"备案信息-证件号"校验不通过」「包名未履行备案手续（鸿蒙版、安卓版包名需要分别完成备案）」

对策：点 **「继续提交」** 可以跳过，进入预审。预审 30–40 分钟后转人工审核。
根治需在 AGC「应用信息 → 备案信息」填对主体社会信用代码，且鸿蒙/安卓包名分别备案。

**② APK 装不上（鸿蒙 4.2 / 纯净模式增强防护）**

提示：「应用备案状态未知」「仅支持安装经过华为应用市场安全检测的应用」

这不是 APK 问题。华为查的是**云端备案数据库**，读 APK 里的 `miit.icp.number` 无效。
- 临时办法：手机「设置 → 系统和更新 → 纯净模式 → 退出」（鸿蒙 4.x 可关）
- 根治：应用上架华为应用市场

**③ 分流规则改了不生效**

nginx 对 `/downloads/*.js` 命中了静态资源规则 `expires 1y; immutable`，手机缓存一年。

已修复：`zhongyi-frontend` 容器 nginx 加了更高优先级的

```nginx
location ^~ /downloads/ {
    add_header Cache-Control "no-store, no-cache, must-revalidate, max-age=0" always;
    add_header Pragma "no-cache" always;
    expires off;
}
```

**以后再改分流脚本必须确认这条规则还在**，检验：

```powershell
curl -sI https://tend.ldityun.com/downloads/download-smart.js | Select-String cache-control
# 期望 no-store, no-cache, must-revalidate, max-age=0
```

同时 `join.html` 里脚本引用带版本号 `download-smart.js?v=20261213a`，改脚本时更新这个 query。

## 7. AGC 页面自动化的六个坑（都踩过）

1. **内容在 iframe**：`/service/josp/agc/amp/` 或 `/service/josp/contentmp/`。
   `document.querySelector` 在主文档查不到任何表单元素。必须用
   `Page.createIsolatedWorld` 在每个 frame 里执行。
2. **iframe 有偏移**：实测 `(259, 60)`。`Input.dispatchMouseEvent` 用全局坐标，
   而 `getBoundingClientRect()` 是 iframe 内局部坐标，**必须加偏移**。
3. **Element UI 不响应合成点击**：给 `<button>` / `.el-radio` 直接 `.click()` 最可靠，
   坐标点击经常落空或点到遮罩。
4. **残留遮罩拦截点击**：`el-overlay-message-box` 会挡住一切。先遍历
   `.el-message-box button` 点「取消/确认」，必要时 `el.style.display='none'`。
5. **SPA 路由卡死**：在测试版本编辑页反复操作后，`Page.navigate` 到别的路由不生效。
   解法：`about:blank` → 清 `Network.clearBrowserCache` → `Page.navigate` → **再 `Page.reload(ignoreCache=True)`**。
6. **WebSocket 每十几分钟超时**：CDP 连接被 AGC 的日志事件塞满。
   解法：定期重启 Edge 调试实例（`--remote-debugging-port=9222`），重新连。

> **⚠️ Edge/Chrome 136+ 用默认用户目录禁止开远程调试。**
> 必须 `--user-data-dir=<独立目录>`。但独立目录**不共享登录 Cookie**，
> 需要在该窗口重新登录一次华为账号。

## 8. 一键回归脚本

```powershell
# UA 分流单测（16 项，含鸿蒙 4.2/4.0/3.1 → apk 的回归）
python _scratch\share_split\test_ua_split.py      # UA_SPLIT_GATE PASS

# 线上真浏览器端到端（5–8 项）
python _scratch\share_split\verify_final_live.py  # LIVE_FINAL PASS

# 线上产物校验（SHA + 大小 + 魔数 + 正式签名 + ICP）
python _scratch\verify_1478.py                    # PUBLISH_VERIFY PASS

# 问题登记册
python _scratch\release_gate_known_issues.py      # ISSUE_REGISTRY_GATE PASS
```

## 9. 本次已登记的问题

| ID | 问题 |
|---|---|
| `SHARE-001` | 家庭分享按系统版本分流 + 适老化 + 三端补齐 |
| `CACHE-001` | nginx 缓存一年导致分流规则不生效 |
| `SIG-001` | APK 用 Android Debug 证书，无法授权安装 |
| `UPD-001` | 设备密码页抢前台盖住更新提示 + `optString` 把 null 读成 "null" |

## 10. 当前线上状态（2026-12-13）

```
Android  1.5.478 / 511   91,838,142 B   正式证书 CN=Lingdong Kangyang
Harmony  1.2.63  / 1002063                AGC 测试版：正在等待审核
```

AGC 测试版：VersionCode `1002063`，公开测试，邀请量 1000，
测试时间 2026-12-14 ~ 2027-01-11。
