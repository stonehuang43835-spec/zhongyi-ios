# 鸿蒙后台定位 ACL 权限（LOCATION_IN_BACKGROUND）

> 2026-12-07 用户选择「保留后台定位」，按华为规则补 ACL 申请与代码声明。
> 触发文档：developer.huawei.com「若软件包要求使用受限 ACL 权限，请确保该权限在创建 Profile 时已经申请通过，如未申请会导致审核驳回」。

## 1. 结论

「老人外出定位」需要在后台按 30 分钟间隔取点，必须使用受限权限
`ohos.permission.LOCATION_IN_BACKGROUND`。该权限属于 **ACL（受限）权限**：

- `module.json5` 只负责声明与用途说明；
- **真正的授权在 AGC 创建/编辑 Profile 时勾选 ACL 权限**，未申请会审核驳回；
- Profile 重新下载后必须替换 DevEco 签名配置并重新打包，旧包里没有 ACL 授权。

## 2. 代码侧已完成的改动

| 文件 | 改动 |
|---|---|
| `entry/src/main/module.json5` | 新增 `ohos.permission.LOCATION_IN_BACKGROUND`，`reason=$string:location_background_reason`，`usedScene.when=always` |
| `entry/src/main/resources/*/element/string.json` | 10 个语言（base/en/th/vi/id/ms/fil/km/lo/my）新增 `location_background_reason`，说明后台取位置用于外出提醒 |
| `entry/src/main/ets/pages/Index.ets` | 保存老人定位设置时，先申请 `LOCATION` 再申请 `LOCATION_IN_BACKGROUND`；任一未授权则关闭开关并提示去系统设置/AGC 申请，不再静默失败 |

关键代码（Index.ets，保存老人定位时）：

```ts
const authResults = await atManager.requestPermissionsFromUser(this.context(), [
  'ohos.permission.LOCATION',
  'ohos.permission.LOCATION_IN_BACKGROUND'
]);
let granted = true;
for (let i = 0; i < authResults.authResults.length; i++) {
  if (authResults.authResults[i] !== 0) granted = false;
}
if (!granted) {
  this.elderLocEnabled = false;
  this.elderLocStatus = '未获得后台定位权限：请在系统设置中允许“始终允许”定位，或到 AGC 申请后台定位 ACL 后重新安装';
  return;
}
```

## 3. AGC 操作步骤（只有账号持有人能做）

1. 打开 [AppGallery Connect](https://developer.huawei.com/consumer/cn/service/josp/agc/index.html) → 我的项目 → 灵动康养云（HarmonyOS 应用）；
2. 左侧 **证书、APP ID 和 Profile** → **Profile** → 找到/创建发布 Profile；
3. 编辑 Profile：
   - 选择应用（bundleName 与 `AppScope/app.json5` 一致）；
   - 类型：**发布**（release）；
   - **ACL 权限** 勾选 `ohos.permission.LOCATION_IN_BACKGROUND`；
   - 提交并等待审核（通常 1–3 个工作日，结果会发邮件）；
4. 审核通过后下载新的 `.p7b` Profile；
5. DevEco Studio → **File → Project Structure → Signing Configs** → 替换 Profile 文件，重新 `Build → Build Hap(s)/APP(s)`；
6. 用新 HAP 上传 AGC 审核。

> debug 包同样需要带 ACL 的 debug Profile，否则真机上后台定位申请会被系统拒绝。

## 4. 验证（需要鸿蒙真机）

```bash
hdc list targets
hdc shell bm dump -n <bundleName> | grep LOCATION
# 期望看到 ohos.permission.LOCATION_IN_BACKGROUND
hdc shell aa start -a EntryAbility -b <bundleName>
# App 内：我的 → 老人外出定位 → 开启 → 系统弹窗选择「始终允许」
```

运行时应满足：

- 首次开启弹两次授权（前台定位 + 后台定位）；
- 拒绝后台权限时开关自动关闭并提示，不静默开启；
- 设置成功后按 30 分钟检查，移动超过半径才通知家人。

## 5. 当前状态与边界

- 代码与 10 语言文案已完成；
- **未编译**：本机没有 DevEco Studio / HarmonyOS SDK / hvigor，无法在 Windows 生成 HAP；
- **未运行时验证**：`hdc` 无设备；
- AGC ACL 申请需要账号持有人在网页勾选（无公开 API），我没有 AGC 凭证，不能代勾。

## 6. 回退

如果审核周期太长、想先上架：

1. 把 `module.json5` 里的 `LOCATION_IN_BACKGROUND` 删除；
2. `Index.ets` 的申请列表只留 `LOCATION`；
3. 页面文案改为「前台定位，仅打开 App 时检查」；
4. 重新打包即可不需要 ACL。
