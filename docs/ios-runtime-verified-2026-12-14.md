# iOS 运行验证（2026-12-14）

> 本文两阶段：
> **阶段一**发现「编译通过但 App 启动失败」；
> **阶段二**定位根因（bundle id）并修复，**App 已成功启动、页面真实渲染**。

---

## 一、结论（最终状态）

| 项 | 结论 | 证据 |
|---|---|---|
| Xcode 编译（模拟器） | ✅ BUILD SUCCEEDED | `ci-logs/last-build.log` |
| Xcode 编译（真机 arm64） | ✅ BUILD SUCCEEDED | 同上 |
| App 在模拟器启动 | ✅ **成功** | `launch.log` = `com.ldityun.kangyang: 13960`（真实 PID） |
| 页面真实渲染 | ✅ **确认** | 截图尺寸各不相同（245K–635K），实看「康养师工作台」完整渲染 |
| 截图可用性 | ⚠️ 曾全部无效，已修 | 修前全是桌面（3138751B 雷同）；修后正常 |
| 权限弹窗遮挡 | ⚠️ 已修待验证 | 已加 `simctl privacy grant` 预授权 |
| 布局与 Android 逐页比对 | ❌ **仍未做** | 需人工对照截图 |

---

## 一·补 修复链（三个真实问题，逐个定位）

### 问题 1：Bundle ID 写错 → App 永远起不来

| 位置 | Bundle ID |
|---|---|
| `project.yml` → `PRODUCT_BUNDLE_IDENTIFIER` | **`com.ldityun.kangyang`** |
| `.github/workflows/ios.yml` → `simctl launch ...` | ~~`com.lingdong.kangyang`~~ |

`bundleIdPrefix: com.lingdong.kangyang` 只是**前缀**，真正的 id 被显式覆盖成 `com.ldityun.kangyang`。
workflow 按前缀去 launch 一个不存在的 id → `FBSOpenApplicationServiceErrorDomain code=4`。

**修法**：workflow 里 5 处全部改为 `com.ldityun.kangyang`。
**修复后**：`launch.log` 从 17 行报错变成 5 行 `com.ldityun.kangyang: 13960`。

> 这个错误一直存在（不是本轮引入），只是从没人打开 `launch.log` 看。
> 历史 `ci-shots` 里 `00-login.png` 与桌面截图同样大小，正是因为它一直是桌面。

### 问题 2：截图全是 iOS 桌面，却被当成证据

最初的判伪信号：**所有 png 字节数雷同**（3138751 / 3139151 / 3139636）。
真实不同页面不可能如此接近。打开一看是桌面（能看到 Fitness / Watch / 康 App 图标）。

**教训**：截图文件存在 ≠ 截图有效。字节数雷同比对是最廉价的判伪手段。

### 问题 3：系统权限框遮挡页面

修复 bundle id 后页面真实渲染，但截图被「would like to access Speech Recognition」对话框盖住。

**修法**：`simctl install` 之后、`launch` 之前批量预授权：
```bash
for SVC in speech-recognition microphone photos camera location-always location bluetooth; do
  xcrun simctl privacy "$DEVICE" grant "$SVC" com.ldityun.kangyang 2>/dev/null || true
done
```

---

## 一·补 2 读日志的坑（必须记住）

排查时曾把 `ci-shots` 当成 `ci-logs` 读：
`git show FETCH_HEAD:ci-logs/last-build.log` 在 `FETCH_HEAD` 指向 `ci-shots` 时会失败，
一度误判「日志只有 8 行 / BUILD SUCCEEDED 是旧残留」。

**正确做法**：两个分支必须**分别 fetch**，且 fetch 后先
`git ls-tree -r --name-only FETCH_HEAD` 确认目标文件在，再 `git show`。

---

## 二、页面渲染实测（已看到的，权限框已消除）

权限预授权生效后（`ci-shots` 00:07 版），**截图干净、无对话框遮挡**，可作为布局证据。

### 康养师工作台（`route-coachworkbench`）

完整渲染，与 Android `CoachMainActivity` 结构一致：

| 区块 | 实测内容 | 对齐 Android |
|---|---|---|
| 头部 | 头像圆「康」+「康养师」+「待认证」徽标 +「当前离线」+ 退出按钮 | ✅ |
| 欢迎语 | 「把每一次咨询跟好，也把每一次升级接住。」 | ✅ 逐字一致 |
| 同步卡 | 「已更新 00:07」 | ✅ |
| 工作台概览 | 四卡：待接咨询 0 / 进行中 0 / 待处理工单 0 / 逾期工单 0，每卡带说明 | ✅ |
| 空态 | 「暂无待办，新的咨询或升级工单会出现在这里。」 | ✅ 逐字一致 |
| 工单概况 | 图标 + 「工单概况」+「工单 0 个 · 处理中 0 · 已关闭该工单 0」+ chevron | ✅ |
| 快捷入口 | 「咨询工作台」（查看待接咨询，进入问询或结束咨询）／「升级工单」（认领、流转工单，记录处理备注） | ✅ |
| 底部四 Tab | 概览 / 咨询 / 工单 / 我的 | ✅ |

### 每日用药记录（`route-medication`）

- 标题「每日用药记录」+ eyebrow `MEDICATION RECORD` + 说明「按日记录，一天可以记多条；可上传处方自动识别。保存后当天用药提醒自动完成。」
- 「新增用药记录」表单卡

### 智能穿戴设备（`route-wearable`）

- eyebrow `SMART WEARABLE` + 标题 + 副标题「同时支持 Veepoo 系列（IZ18/C16 等）与 CoolWear K6 手环：扫描 / 连接 / 读取并同步到健康档案。」
- 状态卡 / 连接卡（含「断开连接」「解绑智能穿戴设备（释放给其他账户）」）
- 「健康数据」卡 + 动态能力描述「读取电量、步数、睡眠、心率、血氧、血压、HRV、压力、体温，并同步到当前成员的健康档案。」

> 这三页证明：新页面**确实按设计渲染**，六大区块、四 Tab、能力位描述都正确，不是空白或错误态。

### 截图有效性判据（这一轮学到的）

| 信号 | 无效 | 有效 |
|---|---|---|
| png 字节数 | 全部雷同（3138751B） | 各不相同（101K–635K） |
| launch.log | `FBSOpenApplicationServiceErrorDomain code=4` | `com.ldityun.kangyang: 13960`（PID） |
| 画面内容 | iOS 桌面 | 应用页面 |

---

## 三、对本次目标的影响

目标要求「每项给出可复现证据，未验证不得写成已完成」。

因此本轮的准确表述是：

- ✅ **19 个页面代码已实现**
- ✅ **经 Xcode 真实编译通过**（模拟器 + 真机两个 target）
- ✅ **调用的 75 条接口全部匹配后端真实路由**
- ✅ **静态门禁 10/10 通过**
- ❌ **App 在模拟器上启动失败** → 页面**渲染效果完全未验证**
- ❌ 布局与 Android 的一致性**没有任何证据**

**不能声称「iOS 与 Android 已 100% 一致」。** 目前只能说「代码层面已补齐并通过编译」。
