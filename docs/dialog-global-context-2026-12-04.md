# 对话框全局上下文同步、舌象直答、标题排版与睡眠时间修复（2026-12-04，1.5.426）

## 1. 今日舌象/档案/检查单必须进入所有问询

- 新增 `service/tongue_context_service.py`：按账号、成员、本地日期读取 `tongue_analysis`，
  返回舌色/舌形/苔色/苔质/证型/建议。
- `chat_preanswer_service` 增加舌象确定性直答：
  “今天的舌象咋样” → `local_tongue` 直接读库回答，不再让模型说“没记录”。
- `_live_daily_context` 统一补充：
  - 今日上报（吃、运动、睡眠感受、症状、心情、备注）；
  - 今日舌象；
  - 最近 3 条检查/体检（机构、类型、摘要）；
  - 最近 3 条档案文档；
  - 最新每日健康档案；
  - 穿戴最新指标；
  - 按本轮问题检索到的知识库条目。
- `/chat/generate`、`/voice/turn*`、`/companion/stream`、Qwen Live 都复用该上下文；
  文字与语音不再各拼一套。
- `/api/v1/voice/turn/text-stream` 实测“今天的舌象咋样”返回
  `query_type=local_tongue`，内容为“2026-12-04 今天的舌象记录：舌色淡红…”。

## 2. 首页“健康数据”竖排

- 根因：长辈模式把标题行改成 `VERTICAL`，`tvHomeMetricsTitle` 是 `0dp + weight=1`，
  在竖排里宽度变 0，只能一字一行。
- 修复：标题行强制 `HORIZONTAL`；标题单行省略、宽度占剩余空间；
  电量/更新时间移到下一行。
- 模拟器实测标题 bounds 为横向宽条（约 595×85px），不再竖排。

## 3. 0.4 小时午睡被说成“昨夜睡眠”

- 生产数据：`sleep.latest_at=2026-12-03T05:10:00` 是 UTC，换算本地为 **13:10**；
  0.4 小时应为午睡。
- 后端 `sleep_insight.describe`：
  - 先按本地小时判断 11–18 点为午睡；
  - 只有 05–11 点且 <3 小时才降级“短暂睡眠”，不再叫“昨夜睡眠”；
  - 23:00 晚间提醒的 `low_sleep` 只对 `kind=night` 生效，午睡不会触发
    “昨夜仅睡 0.4 小时”。
- Android `SleepInsight` 同步加短睡眠保护，避免首页/问候把午睡写成昨夜。

## 发布

- Android **1.5.426 / 460**
- 大小 90,507,553 字节
- SHA256 `77EA76E61C0F6D5DFCA1FA888D54767FDF8BFE32C212534D3E760AA6FA56BABB`
- 下载：https://tend.ldityun.com/downloads/lingdong-kangyang-1.5.426.apk
- 线上 HEAD 200；HarmonyOS 保持 1.2.46/1002046。
- 后端 backend/worker/beat 已重新部署 healthy。

## 验证边界

- 舌象直答：测试账号注入当天舌象后实测 `local_tongue`；
- 睡眠分类：生产 0.4h 数据 `describe` 返回 `kind=nap`（今日午睡）；
- 首页标题：模拟器 uiautomator 实测横向；
- 真机仍需升级 1.5.426 后复测聊天、首页和 22:00 提醒。
