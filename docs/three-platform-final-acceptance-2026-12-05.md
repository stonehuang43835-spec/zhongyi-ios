# 三端页面一致性最终验收（2026-12-05）

> 范围：档案页 / 我的入口 / 日报 / 设备等本轮目标。
> 说明：Windows 无 Xcode，iOS 只做代码同步与语法解析，**未编译、未真机**。

## 1. 档案页（Harmony 真机）

| 项 | 结果 | 证据 |
|---|---|---|
| summary 并入评分卡 | 已对齐 | `harmony_arc_r129.jpeg` |
| 本期综合分析与建议合并 focus/counts | 已对齐 | 同上 |
| 每日健康记录 | 已对齐；空态 23:50 提示 | 同上 |
| 区块顺序 | 评分→分析→每日记录 | 同上 |
| 空态 | 无睡眠/无报告/0 份计数/无每日汇总均验证 | 同上 |
| 返回路径 | 回来源页 | 同轮 HDC |
| 体检/文档筛选 | 解析状态 + 风险筛选 | `harmony_fam_r130.jpeg` |
| 家庭记录全列表 | 按成员拉取、返回家庭页 | Round 88/89 |
| 编辑档案 | 字段+保存入口 | Round 144 |

## 2. 我的入口

| 入口 | Harmony | iOS 代码 | 备注 |
|---|---|---|---|
| 会员 | 真机套餐卡/家庭卡/额度/开通 | 已有 | IAP 为平台差异 |
| 我的家庭 | 真机成员/角色/上传/筛选 | 已有 | 多成员未回归 |
| 历史健康档案 | 真机空态/返回 | 已有 | iOS 未编译 |
| 我的健康档案 | 真机四栏/概览/指标/编辑 | 已有 | |
| 推荐有礼 | 真机入口+规则 | 已有 | |
| 语言 | 真机中英切换 | 已有 | |
| 全部服务 | 真机分组/隐私路由 | 已有 | |
| 定义唤醒词 | 真机页面 | 平台差异（iOS 无后台唤醒） | |
| 每日问候语 | 真机页面 | 已有 | |
| 安全边界 | 真机弹窗 | 已有 | |
| 手机/设备 | BLE 扫描发现 4 台、账号设备、解绑 | 已有 | 连接具体设备未验 |
| 长辈模式 | 真机 1.2 字号+持久化 | 无对应 | |
| 关于/退出 | 真机隐私说明/确认弹窗 | 已有 | |

## 3. 语音机器人 / 唤醒词（2026-12-05 已补）

- Android：云端音色预设、试听、样本上传、离线语音包、唤醒服务开关。
- 鸿蒙：已接入 `/voice/robot` 8 个云端音色、试听、账号同步、常用语离线包；`Tts` 优先云端、失败回退系统 TTS。真机验证 8/8 离线包、音色切换与缓存试听。
- iOS：已写后台唤醒词 `WakeWordService`、云端音色/试听/离线包 `VoiceRobotView`、`CloudVoice`、权限声明；**Windows 无 Xcode，未编译/未真机**。
- 详见 `docs/voice-cross-platform-2026-12-05.md`。

## 4. 构建与静态检查

- 鸿蒙 HAP 1.2.48：
  - size 12,865,643
  - SHA256 `DE23F78E…F0B2`
- 语言标签 10/10。
- iOS Swift tree-sitter 67/67（语法，不是编译）。

## 5. 仍未完成

- iOS 无 Xcode/macOS，全部改动未编译、未真机。
- 测试账号仅一个成员，多成员切换/授权未回归。
- 部分页面只有构建/代码证据，无最新安装截图。
- 长辈模式点击区域 56dp 未单独核对。
- Android 真机本轮未参与回归。

## 结论

鸿蒙侧目标页面与语音能力已完成并有多页真机证据；iOS 代码同步完成（含后台唤醒、云端音色、离线包）但编译/真机验证单列且未执行。目标不能在所有三端“已编译/已真机”意义上宣称完成。


## Round 158：最终 HAP 冒烟

- 安装最终 HAP（含长辈模式字号、iOS 代码不参与 HAP）：
  - install bundle successfully
  - 首页显示「早上好, 鸿蒙测试」「我的康养」
  - 切「我的」：MY CARE SPACE / 我的 / 历史健康档案
- 结论：最终构建产物可启动、首页/我的可进入。
- 构建配置恢复 release；未发布。


## Round 159：最终交付审计

- Harmony `build-profile.json5` 产品 signingConfig 已恢复 `release`。
- 本轮代码变更范围（git diff --stat）：
  - Harmony Index.ets / Api.ets / resources
  - iOS APIClient、HomeTabView、MembershipView、ProfileTabView、DailyReportView 等
  - 新增 DailyReportFormView / FamilyRecordsView / CheckupDetailView / DocumentDetailView
  - 合计约 2110 insertions / 232 deletions（含既有未提交改动）
- 新增验收文档：
  - `docs/archive-domain-acceptance-2026-12-04.md`
  - `docs/my-domain-acceptance-2026-12-04.md`
  - `docs/three-platform-final-acceptance-2026-12-05.md`
- 未运行发布脚本，未修改线上 app-version.json。
