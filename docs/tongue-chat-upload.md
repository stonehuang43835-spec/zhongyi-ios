# 对话内舌象照片自动分析（2026-11-21 修复）

## 问题
用户在对话框直接上传舌象照片并发送「那你使用舌象数据分析一下」时，后端只收到文本，未收到舌象特征，
于是回答「我目前还没有看到你的舌象照片」。原因是聊天链路只读取 tongue.html 写入 localStorage 的
30 分钟内舌象结果，**没有对对话内上传的图片调用 `/api/v1/tongue/analyze`**。

## 修复
1) 新增 `frontend/src/api/modules/tongue.ts`：`analyzeTongueImage(base64DataUrl, additionalInfo)` → 后端舌象分析。
2) `PublicPortal` 发送流程：若本次消息带图片附件且尚无舌象结果，发送前自动调用舌象分析；
   - 成功：结果写入 `tongue_analysis` 字段随聊天请求提交，Composer 显示「已解析舌象：舌色/苔色」；
   - 失败：不阻塞聊天，并在查询中附加「已上传图片但自动舌象分析未成功，请提示重新拍摄」的说明，避免模型误称没看到图片；
   - 界面步骤显示「正在分析舌象… / 已完成舌象分析」。
3) `PortalComposer` 支持外部传入 `tongueAnalysis` 并优先展示。

## 端到端验证（真实后端）
- `POST /api/v1/tongue/analyze`（base64 舌象图）→ 200，示例返回 `tongue_color=淡白, coating_color=白, analysis=344 字`
- `POST /api/v1/chat/generate` 携带 `tongue_analysis` → 200，steps 出现
  `已加载舌象分析结果（舌色/苔色/区域/齿痕/裂纹）`，回答基于舌象与档案综合分析，不再说「没看到照片」。
- 前端构建成功、容器 healthy；`/public` 200。

## 说明
- 舌象分析用于**辅助参考**，回答仍会说明光线/饮食/拍摄影响，不单独据此诊断。
- 单次分析调用多模态模型，耗时数秒到数十秒；失败自动降级，不阻塞文本对话。