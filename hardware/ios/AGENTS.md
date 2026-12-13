# iOS 端 · 域规则

> 从根 `AGENTS.md` 外移（2026-12-13）。**子目录 AGENTS.md 不占首次注入**。
> 跨域规则在根 `../../AGENTS.md`；UI 细则与 Android 同源，见 `../android/AGENTS.md`。

## 构建走独立公开仓库 CI

- 远端 `ios-public`，仓库 `git@github-ios:stonehuang43835-spec/zhongyi-ios.git`。
- `.github/workflows/ios.yml`，**必须 `macos-latest`**（`macos-14` 已退役，2 秒被取消）。
- 日志回推 `ci-logs` 分支：`git fetch github ci-logs; git show FETCH_HEAD:ci-logs/last-build.log`。

## ⚠️ Windows 无 Xcode

- 本地**只能语法级校验**，**不得写成「已编译」或「已验证」**。
- 编译结论只能来自 CI 结果；没拿到 CI 日志就不要下结论。

## 覆盖范围

- iOS 健康数据能力**未补齐**（相比 Android 差距最大）。
- 建档流程必须与 Android 逐字一致（REC-011）：4 步 = 基本信息与家庭 / 健康情况 / 病例记录 / 体检记录（含文件上传 ≤20MB，`doc_type=exam`）。
- **禁止**硬编码 `creation_mode`/`checkups`/`cases` 为空（历史事故：用户填的体检病例被丢弃）。
