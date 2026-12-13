# 我的康养页：只保留 AI 今日行动（2026-12-11）

用户最新要求：图中红框内容保留，其他全部不要；并把文字缩短。

## 变更

- `HomeFragment` 的 `careOnly` 分支只调用 `insertInterventionCard()`；
- 不再插入待办卡、每日康养准则卡；
- `applyModeVisibility` 在 careOnly 下隐藏：
  - 顶部天气/健康数据；
  - AI 康养师 hero；
  - 场景 chips；
  - 快捷动作区；
- 广播/onResume 中的待办与个人护理刷新在 `careOnly` 下跳过；
- AI 今日行动副本缩短：
  - subtitle：`按你的档案和最近记录，今天先做这几件`
  - 数据信任提示：`行为记录优先，趋势其次，外部数据仅供参考。`
  - disclaimer：`仅作日常康养参考，不替代医生；急症请拨 120。`
- 英文资源同步缩短。

## 构建

```text
APK sha256: 55BC8A6A0B688BF8690B61439CABAEF1293FBDBC3E0D2825218B86EC53423AC9
```

- `assembleDebug` 成功；
- USB 恢复后已安装成功；未完成最终页面截图；
- 未发布。

## 说明

- 上一版“三版块每日康养准则”代码仍保留在后端和未调用的方法中，但页面不再展示；
- iOS/Harmony 未同步此页面精简。
