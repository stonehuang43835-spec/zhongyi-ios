# HarmonyOS 原生版最终开发审计（2026-11-24）

## 构建结果

### HarmonyOS
- 工程：`hardware/harmonyos/LingdongKangyang`
- 包名：`com.lingdong.kangyang.voice`
- 编译任务：`assembleHap`
- 结果：**BUILD SUCCESSFUL**
- 原生审计：**PASS**（无 WebView/ArkWeb）
- Release `.app` 构建脚本：`hardware/harmonyos/scripts/build-release-app.ps1`
- Release 包：`hardware/harmonyos/lingdong-kangyang-harmonyos-release.app`
- SHA256：`D5DD42CCA73AAF7FAA73F7E4ADB9663BCB0DA24306984BDF746C8B31614F9484`

### Android
- 工程：`hardware/android`
- 版本：1.3.1 / versionCode 16
- 编译任务：`assembleDebug`
- 结果：**BUILD SUCCESSFUL**
- 未修改 Android 业务逻辑，保留原版本

## 服务端
- API：`https://tend.ldityun.com`
- 接口前缀：`/api/v1`
- HTTPS：已配置（80/443 可访问）
- 反代：Nginx → zhongyi-frontend(80)

## 已对齐的 PC 用户端模块
- 账号：登录、注册、邀请码注册、引导、知情同意
- 问询：流式、图片/文件附件、语音输入、思考开关、舌象、会话历史/搜索/删除、成员切换、人工升级、健康摘要、模型入口
- 档案：概览、基本信息、康养档案、人物画像、体检、文档、目标/任务、周报、趋势、设备、时间线、更新、历史
- 家庭：列表/切换/新建/编辑/删除/成员新增/成员切换/邀请码/座位
- 临床：结构化问询/SOAP、症状分级、预防保健、PHQ-9/GAD-7、用药安全、舌象、咨询详情/导出
- 会员：套餐、状态、家庭人数、下单、模拟支付
- 康养师：列表/详情/提问/我的咨询/对话
- 模型：供应商/模型列表、API Key 保存/验证、自定义模型新增/编辑/删除、参数
- 关于/隐私/设置
- 舌象公开数据集

## 本轮修复的接口字段问题
- 家庭/体检/文档列表：`Data.items`
- 咨询详情：`soap` 嵌套
- 预防保健：`recommendations`
- PHQ-9/GAD-7：`severity`/`advice`
- 症状分级：`emergency_advice`
- 周报：`task_*`
- 康养师：`account_id`/`real_name`/`years_experience`/`consultation_count`/`is_online` 归一化

## 仍未完成（客观阻塞）
1. **PC 问询中断/追问**：PC `/api/v1/chat/generate` 在测试服报 `DEEPSEEK_API_KEY must be set`，无法验证 `/chat/resume`；鸿蒙保留稳定语音网关。
2. **家庭成员删除 / 文档删除**：后端没有对应 API，PC 前端也没有该操作。
3. **模型供应商高级字段/排序**：PC 后台高级管理能力，用户端非必需。
4. **targetSdk 26.0.0**：本机 SDK 只有 API 24，升级需安装 HarmonyOS 6 SDK，未做。
5. **真机逐项回归**：按用户要求后置。

## 结论
代码开发与构建已完成到 PC 用户端可迁移范围；上述 1-4 属于后端契约/SDK 环境阻塞，5 属于用户明确后置。目标不宣称“无遗漏完成”。
