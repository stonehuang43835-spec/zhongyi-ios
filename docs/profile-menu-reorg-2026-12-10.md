# 「我的」菜单重排（2026-12-10）

## 目标

- 顶部头像/家庭卡保持不变。
- 图2「其他」里的三项：长辈模式、外出定位、今日首检 → 新「常用工具」卡，放到原「康养服务」位置。
- 「康养服务」移到「关于」前面。
- 「健康档案与计划」下移。
- 其余「其他」菜单收进「其他」二级菜单。
- 图3 的语言 / 关于 / 退出从原设置卡摘出，放进最后的「关于」卡。

## 实现

- `ProfileFragment.reorganizeProfileMenu()`：
  - 建 `常用工具` 卡，移动 `viral_elder_row`、`elder_location_row`、`first_check_row`；
  - 建 `康养服务` 卡，移动 `menuMembership`、`menuReferral`；
  - 建 `关于` 卡，移动 `menuLanguage`、`menuAbout`、`menuLogout`；
  - 建「其他」单行卡，打开新的 `OtherServicesActivity`；
  - 移除旧「康养服务/其他」标题和旧分组卡，按
    常用工具 → 健康档案 → 语音设备 → 其他 → 康养服务 → 关于 重排。
- 新增 `OtherServicesActivity`：照护与家人、健康与记录、语音与辅助、设置与授权；
  包含分享成果卡、照护话术、照护者状态、家人留言、紧急求助、隐私、
  本周小结、报平安、语音方言、儿童模式、安全边界、知情同意、后台监测。
- 新 Activity 已在 AndroidManifest 注册 `exported=false`。

## 验证

- `assembleDebug` 成功；
- APK `743CBF04BBAABCB0BCD9671E0D3ABAE6F34394B240CE37C9F70DD0CA28CB35B4` 已安装；
- 设备当前处于锁屏，`uiautomator dump` 只拿到锁屏，**未完成真实页面截图验证**；
- 未发布。

## 风险

- 旧卡片整体移除后，若某个入口未在 `OtherServicesActivity` 列出，会暂时找不到；
  本次已覆盖原「其他」中的分享/周小结/方言/儿童/隐私/知情/内置设置等；
- 长辈模式/外出定位/今日首检保持原有点击逻辑。


## 补充：恢复「全部服务」

重排时曾把旧 `btnAllServices` 一起移除，用户指出后已恢复：
- 「其他」卡下方保留原「全部服务」入口（`ServiceHubActivity`）；
- 当前 APK `06BD3B22…B1F4` 已本地安装；
- 仍未发布。
