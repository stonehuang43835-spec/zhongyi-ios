# iOS 运行验证：App 在模拟器上启动失败（2026-12-14）

> **这是对 `docs/ios-build-verified-2026-12-14.md` 的重要更正与补充。**
> 编译确实通过了，但**App 在 CI 模拟器上从未成功启动**，
> 因此所有 `ci-shots` 截图都是 iOS 桌面，**不能作为布局证据**。

---

## 一、结论

| 项 | 结论 | 证据 |
|---|---|---|
| Xcode 编译（模拟器） | ✅ **BUILD SUCCEEDED** | `ci-logs/last-build.log` 第 1 个 SUCCEEDED |
| Xcode 编译（真机 arm64） | ✅ **BUILD SUCCEEDED** | `ci-logs/last-build.log` 第 2 个 SUCCEEDED |
| App 在模拟器**启动** | ❌ **失败** | `ci-shots/launch.log` 全部是 `FBSOpenApplicationServiceErrorDomain code=4` |
| 截图可用性 | ❌ **无用**（全是 iOS 桌面） | 各 png 尺寸近乎相同（3138751/3139151/3139636），实为同一张桌面 |

**报错原文**：
```
An error was encountered processing the command (domain=FBSOpenApplicationServiceErrorDomain, code=4):
Simulator device failed to launch com.lingdong.kangyang.
The request to open "com.lingdong.kangyang" failed.
```

---

## 二、我怎么发现的（避免被假证据误导）

1. 先看到 `ci-shots` 有 60 张图、17 个新页面全在 → 看似成功。
2. 但注意到**所有 png 大小几乎完全一致**（3138751 / 3139151 / 3139636 字节）。
   真实不同页面不可能字节数如此接近 → 起疑。
3. 打开 `route-coachworkbench.png` 实看：**是 iOS 桌面**（能看到 Fitness / Watch / 康 App 图标）。
4. 读 `launch.log` → 全部是启动失败。
5. 读 `app.log` → 空（因为进程从未存在）。

> 教训：**截图文件存在 ≠ 截图有效**。字节数雷同是最廉价的判伪信号。

---

## 三、另一个必须记录的踩坑：读错了分支

排查过程中我曾把 `ci-shots` 当成 `ci-logs` 读：
`git show FETCH_HEAD:ci-logs/last-build.log` 在 `FETCH_HEAD` 指向 `ci-shots` 时
会失败或读到 8 行空内容，一度让我误判「编译日志只有 8 行 / BUILD SUCCEEDED 是旧残留」。

**正确做法**：每次读日志前先单独 `git fetch <remote> ci-logs --depth=1`，
并确认 `git ls-tree -r --name-only FETCH_HEAD` 里有 `ci-logs/last-build.log`。
两个分支必须分别 fetch，不能用同一个 FETCH_HEAD。

---

## 四、启动失败的可能原因（**已定位到第 2 条**）

按可能性排序：

| # | 可能原因 | 排查方式 | 结果 |
|---|---|---|---|
| 1 | 安装的是真机包而非模拟器包 | 检查 `simctl install` 路径 | 编译日志显示模拟器 target **BUILD SUCCEEDED**，产物存在 |
| 2 | **Bundle ID 不一致** | 对比 `project.yml` 与 workflow 的 launch 参数 | ✅ **确认是根因** |
| 3 | 模拟器未就绪 | 看 `simctl install` 输出 | 未见异常 |
| 4 | entitlement / 签名 | — | 未及排查（已找到 #2） |

### 根因：Bundle ID 写错

| 位置 | Bundle ID |
|---|---|
| `hardware/ios/LingdongKangyang/project.yml` → `PRODUCT_BUNDLE_IDENTIFIER` | **`com.ldityun.kangyang`** |
| `.github/workflows/ios.yml` → `xcrun simctl launch ...` | ~~`com.lingdong.kangyang`~~ |

`bundleIdPrefix: com.lingdong.kangyang` 只是**前缀**，真正的 `PRODUCT_BUNDLE_IDENTIFIER`
被显式覆盖成了 `com.ldityun.kangyang`。workflow 却按前缀去 launch，
启动一个不存在的 bundle id，必然报 `FBSOpenApplicationServiceErrorDomain code=4`。

**修法**：把 workflow 里 5 处 `com.lingdong.kangyang` 全部改为 `com.ldityun.kangyang`。

> 这个错误此前一直存在（不是本轮引入），只是**之前的截图也没成功过**——
> 只是从没人打开 `launch.log` 看。这解释了为什么历史 `ci-shots` 里
> `00-login.png` 一直和桌面截图同样大小。

---

## 五、对本次目标的影响

目标要求「每项给出可复现证据，未验证不得写成已完成」。

因此本轮的准确表述是：

- ✅ **19 个页面代码已实现**
- ✅ **经 Xcode 真实编译通过**（模拟器 + 真机两个 target）
- ✅ **调用的 75 条接口全部匹配后端真实路由**
- ✅ **静态门禁 10/10 通过**
- ❌ **App 在模拟器上启动失败** → 页面**渲染效果完全未验证**
- ❌ 布局与 Android 的一致性**没有任何证据**

**不能声称「iOS 与 Android 已 100% 一致」。** 目前只能说「代码层面已补齐并通过编译」。
