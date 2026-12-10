# 移动端系统返回键与退出确认（2026-11-25）

## Android 1.3.6

### 统一 BaseActivity
所有 Activity 改为继承 `BaseActivity`，通过 `OnBackPressedDispatcher` 绑定系统返回键/手势。

### 行为
- 子页面：返回上一页（finish）
- 主页面非首页：先回首页
- 主页面首页：弹退出确认
- 登录/引导/任务根页面：弹退出确认
- 弹窗：
  - 标题：退出灵动康养云
  - 内容：确定要退出吗？
  - 取消：留在当前页
  - 确定退出：`finishAffinity()` 退出

### 已验证
模拟器：
- 首页按返回 → 弹出退出确认
- 点“确定退出” → 回到桌面
- 坏 token 401 → 不再闪退，进入登录页
- 子页面按返回 → 正常返回

## HarmonyOS

- `UIAbility.onBackPressed()` 接管系统返回
- `BackBridge` 由 Index 页面注册
- 子页面返回首页
- 首页/登录/引导再按返回 → `promptAction` 弹“退出灵动康养云”，点确定后 `terminateSelf()`

构建：`BUILD SUCCESSFUL`

Release `.app`：
`hardware/harmonyos/lingdong-kangyang-harmonyos-release.app`
SHA256 `6ADFB44FAF7AAD381229008881BE6E1E8CF9577146A5945FD4FD0C910178D1D5`

## iOS
当前仓库没有 iOS 客户端；iOS 需用 `UINavigationController` 返回栈 + 退出确认实现同等行为。


## 1.3.7：关于页版本号动态化

- 原 `fragment_profile.xml` 固定写死 `v1.0`
- 关于弹窗固定写死 `版本 1.2.1`
- 修复：读取 `PackageManager` 的真实 `versionName`
- 模拟器 1.3.7 实测显示 `v1.3.7`

```text
versionCode 22
versionName 1.3.7
SHA256 11317CB01A8F3407FCB7774733C05ED49A65A83B409434F2EB0E2F10667566DA
```


## 关于页版本号

Android：
- `fragment_profile.xml` 原硬编码 `v1.0`
- 关于弹窗原硬编码 `版本 1.2.1`
- 1.3.7 改为读取安装包真实 `versionName`
- 模拟器实测显示 `v1.3.7`

HarmonyOS：
- 关于页原硬编码 `版本：1.0.0`
- 改为 `bundleManager.getBundleInfoForSelfSync(...).versionName`
- 构建通过，Release 包更新

```text
Android 1.3.7 / versionCode 22
SHA256 11317CB01A8F3407FCB7774733C05ED49A65A83B409434F2EB0E2F10667566DA

HarmonyOS release .app
SHA256 6ADFB44FAF7AAD381229008881BE6E1E8CF9577146A5945FD4FD0C910178D1D5
```
