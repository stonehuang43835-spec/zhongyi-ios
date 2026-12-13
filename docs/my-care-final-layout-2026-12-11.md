# 我的康养最终布局（2026-12-11）

按用户最新要求：

- 首页「我的康养」卡保持图 1；
- 进入后不再显示 AI 康养师 hero、场景 chips、快捷动作、健康数据；
- 页面从上到下：
  1. **待办**（置顶）
  2. **每日康养准则**（今日三餐/今日运动/其他康养）
  3. **AI 今日行动**（保留红框内容）

其他康养只基于档案 + 最近 7 天记录/睡眠/血压，不引用几百天前检查。

## 实现

- `HomeFragment.careOnly` 分支：
  - `insertHomeTodoCard` → `moveCareCardToTop("home_todo_card")`
  - `insertInterventionCard`
  - `insertCareGuidelinesCard`
- `applyModeVisibility` 在 careOnly 下隐藏 hero / scenarioChips / quickActions / 健康数据；
- 三版块卡片读取 `/api/v1/daily-guidance` 的 `care_blocks` + `health_forecast`；
- 首页健康数据重复状态胶囊修复：`home_metrics_chips` tag 从内部 chips 移到
  HorizontalScrollView，旧行能被正确删除，不再叠加 15 排。

## 后端

- 最近 5 天 DailyReport 进入日准则上下文；
- `health_forecast` 新增未来 3 天趋势/观察/内在风险；
- 风险封顶 OCR 长句清洗后再展示。

## 状态

- 后端 health 200；
- Android `assembleDebug` 成功：
  `77F70911B7C7F77BDC8DDA8BDE3CDEF9752CA17813D57C1A4B13C5645C883726`
- 已通过 USB 安装；
- 已在真机 dump 确认顺序：待办 → AI 今日行动 → 每日康养准则（三餐/运动/其他）；
- 未发布；iOS/Harmony 未同步此页面。

## 2026-12-11 09:40 内容优化
- 三餐：按近 5 天饮食记录/档案调整；近期回锅肉、麻辣烫等偏油记录会转为清蒸/清淡建议。
- 运动：按近 7 天步数、睡眠、血压和慢病档案生成。
- 其他康养：只用最近 7 天身体信号和现有慢病，不再列 730 天前旧检查；附康养知识库依据。

## 2026-12-11 09:55 专业度与跟练视频

- 删除「参考你近 5 天记录（[]…）」这类机器拼接文本；三餐改为按星期轮换的家常菜（蒸红薯+水煮蛋、杂粮饭+虾仁豆腐、红薯+香煎鸡胸等），保留葱姜蒜/醋/香料提味，明确「不必全素」。
- 依据行改为「近 5 天饮食/运动记录 + 健康档案与体质 + 最近睡眠与血压记录」。
- 未来 3 天预测只用最近 7 天身体信号（如「今天5点就醒来」）+ 现有慢病 + 康养知识库，不再出现 730 天旧报告与 `[]`。
- 新增 `exercise_videos`：八段锦 6 分钟、24 式太极拳慢速全套、中老年低冲击跟练（Bilibili 免费链接）。
- Android 新增 `ExerciseVideoStore`：点开即记录历史，「历史跟练视频（N）」可回看；直接 .mp4 链接走 DownloadManager 自动缓存到手机。
- 全局隐藏滚动条：`fragment_home/fragment_care/fragment_profile/activity_login/activity_register/activity_voice` 的 ScrollView 加 `android:scrollbars="none"`。
- 客户端 `DailyGuidanceCache` 加版本门禁：`health_forecast.version < 4` 的旧缓存不再直接渲染，避免继续显示旧文案。

APK：

```text
B2C961F3A7AF344AE5A7348F7070DDBD5736713932A885989920020FD2A40E00
```

后端 v4 生产验证：三餐已轮换、basis 已清洗、exercise_videos 3 条、forecast 无旧报告。仅本地安装，未发布。

## 2026-12-11 10:05 右侧竖条真相 + 依据行

- 右侧那个「小方框竖长方形」**不是 App 的滚动条**：是三星系统「侧屏幕面板（Edge Panel）」的把手，
  在桌面和任何 App 上都会出现。已 `settings put secure edge_enable 0` 关闭；
  恢复：设置 → 显示 → 侧屏幕面板。
- 顺带把 6 个布局的 ScrollView 都加 `android:scrollbars="none"`，App 自己也不画滚动条。
- 「依据：」空行的根因：后端 `basis` 是数组，客户端先用 `optString` 拿到 `"[]"` 导致判空失败。
  已改为先读 `JSONArray`、过滤 `[]`，无值时回退「近 5 天饮食/运动记录、健康档案与体质、最近睡眠与血压」。

APK：

```text
60667B3F9C06A76F6934463832F9F577A5B8F01D84FA89711F0A60E303392C8A
```

仅本地安装，未发布；最终截图因手机数字密码锁屏未取到。
