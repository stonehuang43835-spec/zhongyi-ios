# Android「我的」闪退修复（2026-12-09）

## 现象

黄磊账户点击底部「我的」后闪退。真机 `R5CY92FPJMR` 复现，`logcat -b crash`：

```text
java.lang.IllegalStateException: ScrollView can host only one direct child
  at androidx.core.widget.NestedScrollView.addView
  at ProfileFragment.regroupHealthRows(ProfileFragment.java:190)
  at ProfileFragment.onViewCreated(ProfileFragment.java:132)
```

## 根因

`fragment_profile.xml` 根节点是 `NestedScrollView`，内部只有一个 `LinearLayout` 内容容器。
`regroupHealthRows` 把 `mainCard` 误当成“菜单卡”，实际取到的是内部内容 `LinearLayout`，
于是把新建的分组卡加到了 `NestedScrollView` 根节点，违反只能有一个直接子 View 的约束。

同类代码 `regroupVoiceDeviceRows/regroupSettingsRows/regroupSafetyRows` 也有相同风险。

## 修复

- 健康分组：`menuCard = membership.getParent()`，`contentRoot = (LinearLayout) menuCard.getParent()`；
  新卡插入 `contentRoot`，不再碰 `NestedScrollView`。
- 语音/设备分组、设置分组、安全分组同样改为插入内容容器。
- 保留原有插卡顺序：健康卡在菜单卡之后，语音卡在健康卡之后，安全/设置卡在“其他”卡之前。

## 验证

- `assembleDebug` 成功，APK `E8C2A947…E3F1`；
- 真机 `R5CY92FPJMR` 安装后以 `tab=3` 启动，并实际点击底部「我的」(922,2103)：
  - `topResumedActivity = MainActivity`；
  - UI dump 显示「MY CARE SPACE / 我的 / 搜索功能 / 黄磊 / 我的家庭 / 康养服务」；
  - `topResumedActivity = MainActivity`，未回桌面；
  - `logcat -b crash` 无新记录。
- 未补自动化 Profile UI 回归；未发布。
