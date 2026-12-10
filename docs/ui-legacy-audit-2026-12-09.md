# 仲景源程序残留页面排查（2026-12-09）

目标：找出仍带源程序「医疗问诊 / 患者 / 医生端 / SOAP / 康养师工作台」痕迹的页面，逐步改为「灵动康养云」用户端结构；用户端不再出现医生端、患者端、结构化病历入口。

## 一、全局扫描结论

扫描范围：Android、HarmonyOS、Web、后端、docs；排除 node_modules/build/dist/.git。

| 端 | 命中文件数 | 主要残留 |
|---|---:|---|
| Android | 53 | CoachList / UserConsultations / CoachConsultations / ConsultationChat / CoachMain / CoachEscalations / UserEscalation / ClinicalTools / UnifiedCoach / UnifiedUser / Register role=patient / Login role=coach |
| HarmonyOS | 17 | Index.ets 内 coach/clinical/soap 页面与状态；PageCatalog 康养师/临床工具入口 |
| Web | 47 | Clinical 三页、Coach 列表/咨询/资料、Professional 咨询与升级工单、Landing 康养师 CTA、Portal 侧栏 |
| 后端 | 218 | clinical/coach API、FHIR、专业咨询与升级工单；属于兼容/专业端能力，不直接等同于用户端页面 |
| docs | 138 | 历史设计与 review 文档；不作为产品 UI |

说明：大量「医疗 / 就诊 / 病历」命中是**安全免责声明、检查报告字段、就医沟通文案**，属于康养产品必要边界，不是源程序页面。真正需要重构的是「医生端 / 患者端 / 结构化问诊 / SOAP 病历 / 康养师工作台」入口和页面。

## 二、本轮已处理

### Android

1. 登录页隐藏「用户 / 康养师」角色切换行（`activity_login.xml`）。
2. 全部服务页移除：
   - 康养师咨询
   - 我的咨询
   - 康养工具（结构化问询 / 预防建议 / 心理自评）
3. 全部服务页移除「身份切换 / 康养师登录入口」。
4. 健康档案页删除与首页重复的指标、家庭、设备卡与横向 chips；健康综合概览默认只显示分数 + 3 行摘要。
5. 定位逆地理：系统 Geocoder 取 5 个候选，优先楼宇/小区 premises；缓存精度约 10 米。

### Web

1. 用户端侧栏移除 `/coaches`、`/coach-consultations`、`/clinical/*`。
2. Landing 移除「康养师」导航、故事卡、CTA、标签。
3. 用户登录页移除「康养师入口」按钮。
4. `/clinical/*`、`/coaches`、`/coach-consultations`、`/register/coach` 重定向到用户端 `/care` 或 `/register/public`；专业端 `/professional/*` 保留。

### HarmonyOS

1. `PageCatalog.ets` 移除康养师咨询、我的咨询、康养工具三个用户入口。
2. 移除默认输出中的「康养师工作台」分组。
3. 临床工具标题中的「临床问诊 / SOAP 病历」改为「健康问询 / 健康记录」，页面代码暂留但用户端不再可达。

## 三、仍需继续清理（不进入用户端，但代码/路由仍存在）

- Android：Coach*/ClinicalTools/UnifiedCoach/UnifiedUser/ConsultationChat 等 Activity 仍在 manifest；后续应删除或迁移到内部专业端构建。
- Harmony：Index.ets 仍有 coach/clinical/soap 页面实现；`PageCatalog` 入口已隐藏，后续应删除未引用页面与状态，减小包体。
- Web：Clinical/Coach 页面文件仍存在；用户路由已重定向，后续可删除组件与 i18n key。
- 后端：clinical/coach/FHIR API 保留用于兼容和专业端；不影响用户界面，但不能在用户端导航暴露。
- 注册接口仍发送 `role=patient`（兼容字段，不直接展示）；后续改为 `member` 需同步后端兼容。

## 四、验收口径

用户端完整走查：

1. 登录页没有康养师/医生入口；
2. 全部服务页没有康养师咨询、我的咨询、康养工具、身份切换；
3. 首页 / 档案 / 我的 三个 tab 无源程序医疗页面入口；
4. 设置、档案、问询、设备、家庭、隐私均为灵动康养云结构；
5. 仅保留必要的「不构成诊断/处方、急症拨打 120」安全边界文案。

## 五、构建

- Android 1.5.463 / code 496：已构建成功；本轮未发布云端。
- Web：`vite build` 通过。
- Harmony：未编译（本机无 DevEco 构建链），入口改动需真机/构建机复验。
