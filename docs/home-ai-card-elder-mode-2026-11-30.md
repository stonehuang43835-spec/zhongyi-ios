# 首页 AI 今日行动常消失 + 长辈模式（2026-11-30，1.5.280/314 debug）

> 用户反馈：首页经常不见「AI 爆款」栏目；现 UI 适合 50 岁以下，需要老年人模式，并问在哪里切换/能否自动推荐。
> APK SHA256 `2660632B…FD5E95`，仅 adb 安装，未发布。

## 1. AI 今日行动（用户说的“AI 爆款”）为什么消失

根因是 **Fragment View 重建后字段仍指向旧 View**，不是接口偶发：

- `HomeFragment.dailyReportCard` 在 `onStop`/View 重建时没有清空；
- `insertDailyReportCard` 看到字段非空就直接 return，导致新的首页根 View 里没有「今日情况上报」卡；
- `insertInterventionCard` 以 `dailyReportCard` 为锚点，于是把 AI 卡加到**已经脱离屏幕的旧 View** 上；
- 多次切 Tab/返回首页后，AI 卡自然“消失”；
- 另外 AI 卡没有固定 tag，无法按当前 root 精准清理/重插。

### 修复

- 新增 `onDestroyView()`：清空 `dailyReportCard/interventionCard/interventionBody` 等视图引用；
- `insertDailyReportCard`：
  - 先按 tag `daily_report_card` 清掉当前 root 的旧卡；
  - 不因旧字段非空提前 return；
  - 新卡设置 `daily_report_card` tag。
- `insertInterventionCard`：
  - 按 tag `ai_action_card` 清理当前 root 的旧卡；
  - 不再拿可能失效的 `dailyReportCard` 当锚点；
  - AI 卡固定在「场景快捷入口」之后、健康数据之前，确保首屏主栏目可见；
  - 每次 onResume 重新确保存在，但不重复（按 tag 去重）。
- `refreshDailyReportCard` 在字段失效时自动重插，不静默丢失。

### 真机验证

- 冷启动后滚动：可见「AI 今日行动」；
- 连续切换「问询 → 今日」2–3 轮后，`uiautomator` 中 `AI 今日行动` 数量仍为 **1**；
- 无 crash。

## 2. 长辈模式（2026-11-30 实测重做：功能不丢 + 健康数据第一屏 + 老人文字）

### 实测后的布局/文字

- **健康数据卡放在问候头之后、AI 介绍之前**，第一屏直接看到心率、血压、血氧、睡眠、步数等；不再隐藏 `cardHomeMetrics`。
- 首页问候改成短句（如“今天中午睡了 0.5 小时”），不再三行长篇。
- AI 卡标题/说明缩短为“AI 康养师”“看得懂报告，会给居家办法”“不开药、不下诊断；急症拨120”。
- 长辈模式首页隐藏长段 AI 时段建议卡，完整内容仍可从“今日方案”进入，避免首屏被长文占满。
- 卡片标题改成老人能直接懂的话：“今天要做的事”“记录今天的情况”“要办的事”“今天怎么吃、怎么动”。
- 健康数据标题行在长辈字号下改为竖排大标题，避免被电量/更新时间挤没。
- 保留全部功能：AI 今日行动、语音、健康档案、今日提醒、家庭、全部服务、今日上报、待办、活动三餐、健康分入口都在；只调整顺序和字号，不 GONE。
- 快捷入口改为 **2 列 × 3 行大宫格**：语音问询、健康档案、今日提醒、家庭、全部服务、求助；六个入口一屏可见，点击区域约 150×112dp。
- 健康数据卡标题行在长辈字号下改竖排大标题；动态加载的卡片每1.5秒重新套用长辈字号，避免后加载的小字漏掉。
- 长辈首页收起长段 AI 时段建议卡，完整内容仍可从“今日方案”进入，首屏不被长文占满。
- 继续做“去密度”：
  - 待办无内容只显示“要办的事 / 暂无待办”一行，不再解释。
  - “今天怎么吃、怎么动”只留一行依据 + 记录三餐/今日方案两个按钮，详细方案进“今日方案”。
  - “今天要做的事”只保留动作标题和完成/跳过；不再显示完成率、行为依据、异常分级、数据信任说明、免责声明长文。
  - “记录今天的情况”只留标题 + 去上报按钮，去掉说明小字。
  - 健康数据口径缩成“设备数据仅供参考，临床测量优先。”；首页底部免责声明缩成一句。
- 底部导航跳过字号放大，四个 Tab 名称不被裁切。
- AI 介绍区在长辈模式下缩小标题/正文，减少首屏占用。

### 切换位置

**我的 → 长辈模式**（“其他”区域，分享健康成果卡下方）：

> 长辈模式 · 已关闭长辈模式  
> 更大字号、更少干扰，适合长辈使用

点整行开启/关闭，开启后全局字号放大、首页精简，可随时切回。

### 自动推荐

- 年龄 **≥ 50 岁**、尚未开启、且未点过“暂不”的用户，首页自动出现推荐卡：
  > 更适合长辈的显示方式  
  > 检测到您 51 岁，可开启长辈模式：字号更大、按钮更大、首页更简洁。  
  > [开启长辈模式] [暂不开启]
- 「开启长辈模式」立即生效并重建页面；「暂不开启」本次不再推荐。
- 推荐只做一次，不强制开启；没有年龄数据时不推荐。

### 长辈模式体验修正

- 全局字号缩放从 1.4 调整为 **1.2**，避免布局被撑爆；
- 底部导航栏不跟随字号放大，避免「今日/问询/档案/我的」被裁切；
- 首页标题/正文字号适当收敛；
- 保留 AI 今日行动、语音/紧急入口，隐藏健康数据、每日上报等次要卡片，减少干扰。

证据：
- `_scratch/real_device/evidence_20261130_elder_final/final_elder_top2.png`（最终长辈模式：第一屏健康数据 + 短句睡眠）
- `_scratch/real_device/evidence_20261130_elder_final/quicklist_final.png`（五个竖排功能入口全部可见）
- `_scratch/real_device/evidence_20261130_elder_final/elder_compact.png`（AI 卡缩短）
- `_scratch/real_device/evidence_20261130_elder_final/final_elder_288.png`（1.5.288 长辈首页）
- `_scratch/real_device/evidence_20261130_elder_final/final_concise_top.png`（1.5.290 去密度长辈首页）
- `_scratch/real_device/evidence_20261130_elder_final/final_concise_cards2.png`（待办/三餐/说明都收成短句）
- `_scratch/real_device/evidence_20261130_elder_final/elder_grid.png`（2×3 宫格 + 求助）
- `_scratch/real_device/evidence_20261130_elder_final/help_dialog.png`（一键求助弹窗）
- `_scratch/real_device/evidence_20261130_elder_final/quicklist_final.png`（五个竖排功能入口）
- `_scratch/real_device/elder_title.png`（早期健康数据第一屏）
- `_scratch/real_device/elder_check.png`（健康数据/睡眠卡）
- `_scratch/real_device/final_ai.png`（AI 今日行动 + 长辈推荐卡）
- `_scratch/real_device/elder_final.png`（长辈模式大字号）
- `_scratch/real_device/final_ai_cycle.xml`（Tab 往返后 AI 卡仍唯一）
- `_scratch/real_device/profile_elder.png`（我的 → 长辈模式入口）

## 3. 边界

- 自动推荐阈值目前 50 岁；如果希望 55/60 岁才推荐，改 `ElderMode.shouldRecommend` 一处即可。
- 推荐卡是首页内提示，不弹系统窗；用户点“暂不”后不会再来。
- 长辈模式是全局字号+首页精简的基础版；复杂表格/图表页仍可能偏挤，后续可按页面继续适配。
- 本版本同时包含 YC SDK 4.0.5 接入；YC 戒指硬件未到，未做真机连接验证。
- 版本 1.5.295/329 debug，仅 adb 安装，未发布。
