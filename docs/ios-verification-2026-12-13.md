# iOS 验证方案（2026-12-13 补）

## 结论：Windows 上不能装 Xcode，但能做真实语法验证

### 为什么装不了 Xcode

- Xcode 只能在 macOS 运行，依赖 Darwin 内核、Mach-O 链接器、Apple 签名 iOS SDK
- Apple 许可证禁止在非 Apple 硬件运行 macOS

### 但本机有 Swift 6.4.3 工具链

```
swift  : C:\Users\surface\AppData\Local\Programs\Swift\Toolchains\6.4.3+Asserts\usr\bin\swift.exe
swiftc : 同目录 swiftc.exe
```

可用于 `swiftc -parse` —— 纯语法解析，不需要 UIKit/Xcode/签名。

## 已验证

```
contract/ios/SWIFT_PARSE_GATE.py

iOS Swift 文件: 139 个
通过: 139 / 139
→ CONTRACT_IOS_GATE PASS
```

覆盖范围：

- 本次生成的 `PageRoutes.swift`（80 个路由常量，253 行）✅
- 全部 139 个 iOS Swift 源文件 ✅

## 门禁能力边界（必须说清）

| 能力 | 本机 Swift 6.4.3 | Xcode (macOS) |
|---|---|---|
| 语法解析 | ✅ 已做 | ✅ |
| 类型检查 | ❌ 缺 UIKit/Foundation 平台框架 | ✅ |
| 链接 | ❌ | ✅ |
| 模拟器运行 | ❌ | ✅ |
| 打包 IPA | ❌ | ✅ |

**所以**：语法错误能在本机拦住，但类型/链接/运行仍是盲区，仍需 CI 或 Mac。

## 关于 `Localizable.xcstrings` 的特殊说明

这个文件（1976 键 × 10 语言，128KB）是 **String Catalog JSON 格式**，
不是 Swift 源码，`swiftc` 不覆盖。验证方式：

- 格式：JSON 合法（已用 Python `json.load` 校验）
- 结构：`sourceLanguage` / `version` / `strings[*].localizations` 符合 Apple String Catalog 规范
- 消费：Xcode 15+ 构建时自动编译为 `.strings`；CI 用 `macos-latest`（Xcode 26.x）满足

**风险点**：若某语言的 key 与 `sourceLanguage` 不一致，Xcode 可能只警告不报错。
建议 iOS CI 恢复后在 Xcode 里打开一次确认无红点。

## GitHub Actions 为何全挂（诊断结论）

不是"未启用"，而是**所有 job 都在 3 秒内失败**：

```
最后成功: 2026-12-01 06:27:20Z  （ci-logs 分支最后记录）
之后:     全部 3 秒失败
  - ios #186 (feat/contract-layer)  失败 3s
  - ci #55 (master)                 失败 3s
  - ci #54 (master)                 失败 3s
  - ci #53 (master)                 失败 3s
```

**关键**：`ci.yml` 用 `ubuntu-latest`，**不是 macOS**，它也 3 秒失败。
所以不是 macOS runner 的问题，而是**账户级 runner 分配被拒**。

常见原因（需用户在 GitHub 检查）：

1. **Actions 分钟数用尽**（私有仓库免费 2000 分钟/月）
   → Settings → Billing and plans → Actions
2. **付款方式失效**
   → 同上，检查 payment method
3. **组织级策略禁止**
   → Settings → Actions → General → 确认 Allow all actions
4. **仓库被标记为受限**
   → 联系 GitHub Support

3 秒失败且无日志输出，是 GitHub 在**分配 runner 之前**就拒绝的典型特征。

## 若 CI 恢复，怎么验证

```bash
# 方式 A：GitHub Actions
# 打开 https://github.com/stonehuang43835-spec/zhongyi/actions
# → ios → Run workflow → 选 feat/contract-layer

# 方式 B：有 Mac 时本地跑
cd hardware/ios/LingdongKangyang
brew install xcodegen
xcodegen generate
xcodebuild -project LingdongKangyang.xcodeproj \
  -scheme LingdongKangyang \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
```

CI 产物：
- `ci-logs` 分支：编译日志
- `ci-shots` 分支：模拟器截图（需 `[shots]` 提交信息或手动 dispatch）

## 当前状态

```
iOS 语法验证      ✅ PASS（139/139，本机 Swift 6.4.3）
iOS 类型/链接     ⏸ 需 Xcode，阻塞于 GitHub Actions 账户问题
Localizable.xcstrings  ⏸ JSON 合法，但需 Xcode 消费验证
```
