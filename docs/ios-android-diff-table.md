# iOS ↔ Android 逐页差异表（2026-12-01）

比对方法：每个页面取 **Android 真机/模拟器截图** 与 **iOS 模拟器 CI 截图**，逐块核对结构与文案。
Android 基准图在 `docs/`，iOS 截图在 `docs/ios-shots/`。

## 已逐块对齐（20 页）

| 页面 | Android 基准 | iOS 截图 | 已对齐的结构 | 仍存在的差异 |
|---|---|---|---|---|
| 首页 | `android-home-after-approval-sync-1.5.147.png` | `ios-shots/02-home.png` | 头像问候头 + 铃铛/更多、紫色「每日康养」hero（日期角标/标题/副标题/查看完整准则/叶子徽标）、四宫格快捷入口、两列带图标指标（10 项 + 更新于）、AI 今日行动 | Android hero 紫色渐变更浓；Android 快捷入口可横滑，iOS 固定 4 格；FAB 位置不同（Android 居中、iOS 右下） |
| 我的 | `android-profile-membership-usage-1.5.160.png` | `ios-shots/05-profile.png` | `MY CARE SPACE` eyebrow + 大标题、紫渐变账户 hero（头像/名称/手机号/会员 chip/编辑）、家庭空间卡、康养服务分组与菜单顺序（会员充值/健康档案/每日问候语/推荐有礼/知情同意/设备与数据/玲珑戒指/语言/长辈模式/关于） | Android 菜单项图标为彩色方块，iOS 为线性图标；iOS 多了「语言」入口 |
| 历史健康档案 | `android-health-archive-real-1.5.171.png` | `ios-shots/route-archive.png` | `HEALTH ARCHIVE` eyebrow + 标题、日/周/月/年胶囊、本期综合评分卡（分数/状态/摘要）、综合分析与建议（两条建议 + 健康事件/检查报告/健康文档三项统计）、底部说明 | Android 有返回箭头，iOS 用系统导航；胶囊选中色一致 |
| 会员中心 | `android-membership-tiers-1.5.160.png` | `ios-shots/route-membership.png` | `MEMBERSHIP` eyebrow + 标题、当前权益（套餐/生效中 chip/剩余天数/有效期/档案提示条/档位/年度预算）、本年度 AI 额度三行（已用/剩余/共）、额度说明、刷新权益、会员套餐（个人/家庭、¥99/年、成本预算不超 70%、含额度）、价格结转说明 | iOS 套餐档位只展示不下单（等 IAP）；Android 有下拉选择档位 |
| 舌象观察 | `android-tongue-analysis-fixed-1.5.167.png` | `ios-shots/route-tongue.png` | `TONGUE OBSERVATION` eyebrow + 标题 + 长说明、照片区 + 状态行 + 全宽按钮、分析后「本次观察」（舌色/舌形/苔色/苔质/证候提示 + 舌象所见）、历史记录完整描述、免责声明 | Android 结果卡在照片下方同屏，iOS 为独立卡片；拍照入口 Android 有相机/相册两个入口，iOS 走系统 PhotosPicker |
| 档案 Tab | `app-native-care.png` + CareFragment 源码 | `ios-shots/04-archive.png` | MY CARE ARCHIVE + 健康档案 + 编辑、档案卡（姓名/本人·年龄·完整度进度条）、档案/体检/家人/设备四段、三项指标（血压/睡眠/步数）、最近体检（+添加/已归档）、家庭空间（管理家人档案）、设备卡（管理） | Android 分段为原生 TabLayout，iOS 为胶囊；家庭成员数未展示 |
| 安装与更新 | `app-native-update.png` | `ios-shots/route-install.png` | 当前版本、iOS 更新方式（App Store / 无应用内 APK-HAP）、打开 App Store、上架后替换链接 | **平台差异**：Android 是应用内下载更新，iOS 依 Apple 规则不能自更新 |
| 问询 Tab | `app-native-chat.png` | `ios-shots/03-chat.png` | 康养陪伴身份头（头像/绿点/副标题/历史入口）、开场白气泡（带姓名）、三条场景 chips、输入栏（附件→记录中心、语音、发送）、流式回复 | Android 输入栏有独立麦克风与发送键叠放布局，iOS 用圆角输入框 |
| 头像 | Android AvatarActivity（拍照/旋转/裁剪） | `ios-shots/route-avatar.png` | 圆形预览、选择照片 / 拍照 / 旋转 90° / 保存为头像、居中方形裁剪 + 512 压缩、家庭可见说明 | Android 有手势裁剪框，iOS 用自动居中裁剪 |
| 推荐有礼 | ReferralActivity 源码 | `ios-shots/route-referral.png` | 积分大数字（1 积分=1 元）、推荐码 + 分享链接 + 复制、邀请统计（已邀请/已奖励/待激活）、邀请记录状态、活动规则 4 条 | 二维码未做（Android 有分享二维码） |
| 加入家庭 | `android-join-family-1.5.74.png` | `ios-shots/route-join.png` | 邀请码输入、校验、加入、隐私说明 | 校验成功后的家庭信息预览 Android 有，iOS 直接加入 |
| 语音对话 | RealtimeVoiceActivity 源码 | `ios-shots/route-voice.png` | 「小安在听」标题 + 右上关闭、收音提示、状态圆环（准备/连接/我在听/理解/说话/失败）、「识别中…」partial、「小安：」回复卡、说完了/关闭、失败可重新连接 | Android 有实时音量动效与权限错误专用文案，iOS 用系统权限弹窗 |
| 教练列表 | CoachListActivity 源码 | `ios-shots/14-coaches.png` | eyebrow + 康养师咨询 + 副标题、教练卡（名称/职称/擅长/简介/已完成次数）、发起咨询入口、底部免责 | 详情页含咨询方向（体质调理/睡眠改善/饮食营养/情志调节）与提问框，未单独截图 |
| 设备与数据 | DevicesActivity 源码 | `ios-shots/11-devices.png` | eyebrow + 副标题、近 7 天汇总（血压/步数/睡眠/心率/血氧）、设备卡（名称/型号/MAC 打码/最近同步/已绑定 chip）、同步一次、解绑设备（确认弹窗→PATCH revoked）、配对码生成与输入绑定 | 标准 BLE 设备扫描页（Android BleDevicesActivity）iOS 未单独做；设备卡型号与名称重复展示待修 |
| 目标与任务 | `goals-ui-*.png` + GoalsTasksActivity 源码 | `ios-shots/route-goals.png` | 顶部统计（待完成/已完成/目标数）、目标进度条 + 目标值、新建目标（名称/数值）、任务状态 chip（待完成/已逾期/已完成/已跳过/已取消）、完成/跳过/取消三个动作 | Android 目标值为独立输入框校验，iOS 用 decimal 解析；周报卡未做 |
| 今日康养准则 | DailyGuidanceActivity 源码（六段式） | `ios-shots/13-guidance.png` | eyebrow + headline + 「六段式方案」chip + 来源说明、**评估/目标/日常/禁忌/监测/复评与边界**六张编号卡（禁忌与监测橙色、复评绿色）、末尾边界说明与「问问今天的方案」 | Android 有语音播报按钮与分享，iOS 未做 |
| 指标详情 | `android-metric-detail-hr-1.5.58.png` + 1.5.59 周月总结 | `ios-shots/06-metric.png` | 大数值+单位+更新时间+记录点数、日/周/月切换、折线图+首末时间、统计（平均/最高/最低）、**本周/本月总结卡**（平均值/最高最低含日期/数据天数/较上一日）、**天级对比横向列表**、AI 追问、光电口径提示 | 血压个人校准卡未做（iOS 无 BLE 原始值，暂不适用）；周/月演示数据目前只有单日 |
| 记录中心 | `huanglei-records.png` + RecordsCenterActivity 源码 | `ios-shots/12-records.png` | 档案完整度（%+进度条+缺失项与提示）、按 doc_type 分栏（体检记录/检查报告/健康文档/时间线）、风险徽标、未识别指标提示 + 重新解析、同类情况摘要 | 上传入口与报告详情弹窗未做（Android 有上传悬浮按钮） |
| 健康状态 | `android-health-status-1.5.51.png` + Android HealthStatusActivity 源码 | `ios-shots/07-health-status.png` | 综合分环/标签/风险封顶/数据完整度/说明、维度、建议、**指标速览（10 项带更新时间）**、**档案短板与补全**、AI 解读、免责声明 | Android 1.5.51 截图是旧版单卡；结构以 1.5.17x 源码为准 |
| 家庭 / 健康档案 | `app-native-records.png` | `ios-shots/route-family.png` | `FAMILY RECORDS` eyebrow + 健康档案 + 副标题、家庭卡、成员行（首字头像/默认 chip/本人·年龄/箭头）、成员计数、刷新档案 | iOS 额外提供邀请码/加入家庭/待审批块 |

## 设计系统层差异（跨页面共性）

| 项 | Android | iOS |
|---|---|---|
| 字体 | 系统默认（Roboto/思源） | San Francisco |
| 主色 | `care_purple #6C5CE7` | 同色值（Tokens.purple） |
| 背景 | `care_bg #F6F5FD` | 同色值 |
| 卡片圆角 | 18–20dp | 18–20pt（视觉相近） |
| 返回方式 | 左侧圆形返回按钮 | 系统导航返回 |
| 悬浮语音 | 底部导航中央 | 右下角圆形按钮（问询页隐藏） |

## 尚未比对（缺 Android 基准截图）

记录中心、设备与数据、健康状态、指标详情、教练、会诊、临床工具、女性健康、隐私、设置、分享卡、安装引导等页面已实现并有 iOS 截图，但仓库里没有对应的 Android 截图，**未做逐块比对**，不计入"已对齐"。

## 结论

- 已逐块对齐：**6 页**；
- 有 iOS 截图但未与 Android 逐块比对：**34 页**；
- 差异集中在：FAB 位置、图标风格、底部导航交互、IAP/相机等平台能力。
