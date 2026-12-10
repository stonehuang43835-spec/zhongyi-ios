# 个人私有知识库（L1）与端到端加密仓（L2）

日期：2026-12-04  
范围：`zhongyi-agentic/backend` + `hardware/android`

## 1. 目标与边界

| 层级 | 数据 | 其他用户 | 灵动云公司 | 云端 AI |
|---|---|---|---|---|
| 公共知识库 | 经典/病证/药品/检验/医案 | 可见 | 可见 | 可用 |
| **L1 私有知识库** | 用户自己上传/撰写的康养资料、Wiki 笔记 | 不可见 | 运维技术上可接触（权限/审计/合同约束） | 可用 |
| **L2 端到端加密仓** | 病例、检查资料、个人敏感文件 | 不可见 | **不可解密** | 仅客户端解密后使用 |

- L1 是“按账号隔离的私有空间”，**不是**零知识；页面明确写“L1 服务端隔离”。
- L2 用客户端 AES-256-GCM 加密，服务端只存 base64 密文 + nonce；密钥在 Android Keystore，卸载/清数据后灵动云也无法恢复。
- 公共知识库和 L1 不混索引：L1 数据在 PostgreSQL 的 `private_knowledge_docs/chunks`，只按 `account_id` 查询。

## 2. L1 功能

### 2.1 用户入口

Android：`我的 → 我的知识库`（`PrivateKbActivity`）。

- 上传资料：txt/md/csv/json/html/pdf/docx，≤20MB；
- 写 Wiki：标题 + 内容 + 标签；
- RAG-Wiki：标签概览、资料列表、详情、删除；
- 问我的私库：`POST /api/v1/private-kb/ask`，返回带 `[P#]` 的检索摘要（确定性，不调用 LLM）；
- 正常问询：通用对话 handler 会自动检索当前账号 L1，把结果以 `[P#]` 注入 system prompt；公共知识仍用 `[K#]`。

### 2.2 数据模型

`private_knowledge_docs`

- `id/account_id/title/doc_type/source_kind/tags/summary/content_text`
- `file_name/mime_type/size_bytes/content_hash/status/error/chunk_count`
- `encryption_mode`（L1=`server`）
- `created_at/updated_at`

`private_knowledge_chunks`

- `doc_id/account_id/seq/heading/text/parent_text`
- **parent-child**：子块约 320 字做召回，`parent_text` 保存约 900 字父块，返回引用时给父块；
- 查询结果本进程 LRU 缓存 120s（保存/删除自动失效）；
- 仅本账号检索；不写公共 FTS/Qdrant/Neo4j。

### 2.3 API

前缀：`/api/v1/private-kb`（Bearer JWT）

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/health` | 无敏感计数 |
| GET | `/docs` | 我的资料列表 |
| POST | `/docs` | multipart 上传（file/title/tags/doc_type） |
| POST | `/notes` | JSON 新建 Wiki/笔记 |
| GET | `/docs/{id}` | 详情 + chunks |
| DELETE | `/docs/{id}` | 物理删除 doc + chunks |
| GET | `/wiki` | 标签概览 + 最近页面 |
| POST | `/search` | 只查我的私库 |
| POST | `/ask` | RAG-Wiki 摘要 + `[P#]` 引用 |

### 2.4 隔离与引用

- 服务层每次查询强制 `account_id = 当前登录账号`；详情/删除校验 owner，不存在返回 404。
- `private_knowledge_service.search` 只加载该账号 chunks；不会回退到公共库。
- 对话注入使用独立 `[P#]`；`validate_answer` 已支持 K/P 两套编号，越界 P 标记会被移除。
- 查询缓存/检索调试不包含其他账号内容。

## 3. L2 端到端加密仓

### 3.1 数据模型

`encrypted_vault_items`

- `id/account_id/member_id/title/file_name/mime_type/size_bytes`
- `ciphertext`（base64）、`nonce`、`alg=AES-256-GCM`、`key_hint`
- 服务端不解密、不解析、不索引、不做 OCR。
- **元数据（标题/文件名/大小/时间）仍是明文**，用于列表展示；只有正文密文不可解。若标题本身敏感，应使用不敏感标题。

### 3.2 Android 加密

`PrivateVaultCrypto`：

- Android Keystore 生成/保存 `AES-256` 密钥，别名 `lingdong_private_vault_v1`；
- `AES/GCM/NoPadding`，12 字节随机 nonce，128-bit tag；
- 加密在手机内存中完成，上传只发 `ciphertext + nonce`；
- 解密只在本机，写入 `cache/vault/`，通过 `FileProvider` 打开/分享。

### 3.3 API

| 方法 | 路径 | 说明 |
|---|---|---|
| POST | `/vault/items` | 保存密文（服务端无法解密） |
| GET | `/vault/items` | 只返回元数据 |
| GET | `/vault/items/{id}` | 返回密文 + nonce（客户端解密） |
| DELETE | `/vault/items/{id}` | 删除加密资料 |

### 3.4 代价（必须告知用户）

- 忘记/丢失手机、卸载 App、清除数据 → **永久无法解密**，灵动云不能恢复；
- 服务端无法做 OCR/全文检索/向量化/AI 解读；AI 只能在客户端解密后或用户明确授权发送片段时使用；
- 当前未做家庭共享密钥、密钥恢复、跨设备同步；
- 第三方大模型如果收到明文片段，仍可能看到该片段；L2 的承诺是“灵动云服务端不可解密”，不是“任何模型服务商都看不到”。

## 4. 部署与验证

### 4.1 后端

新增/修改：

- `app/src/model/private_knowledge_models.py`
- `app/src/service/private_knowledge_service.py`
- `app/src/controller/private_knowledge_controller.py`
- `app/src/controller/__init__.py`
- `app/src/common/config/app_config.py`
- `app/src/model/__init__.py`
- `app/src/knowledge_v2/citations.py`（K/P 双编号）
- `app/src/agent/components/general/handlers.py`（私库注入）

生产环境已创建表：`private_knowledge_docs`、`private_knowledge_chunks`、`encrypted_vault_items`。

### 4.2 生产验证（2026-12-04）

- `GET https://tend.ldityun.com/api/v1/private-kb/health` → 200；
- demo 账号 E2E：新建笔记/上传 txt/列表/搜索/ask/加密仓保存/取回/清理全部 200；
- 账号隔离：demo 私库命中 `P1`，另一账号同查询返回空；
- 通用对话 handler 导入私库检索正常，`[P1]` 上下文格式正确；
- **私库注入 LLM prompt 已验证**：用假 LLM 捕获 system prompt，包含「用户个人私库」、`[P1]` 和私库独特内容 `雪花盐`；
- 纯函数测试 6 条通过（txt/html 解析、清洗、分段、子块、标签、非法扩展名）；
- parent-child 实测：2000+ 字笔记切成 9 个子块，检索返回 900 字父块；
- 测试数据已清理：三张表 count=0。

### 4.3 Android

- `assembleDebug` BUILD SUCCESSFUL；
- 模拟器安装成功，「我的」出现「我的知识库」入口；
- 私库页全部中文字面量已补 9 语言（en/th/vi/id/ms/fil/km/lo/my），脚本校验 0 missing；
  动态失败提示统一走翻译后的“操作失败，请稍后重试”，不再直接显示中文错误；APK 重新构建成功；
- L1 页面截图：`_scratch/private_kb.png`；
- **L2 文件闭环已在模拟器验证**：系统文件选择器上传 `case.txt`（17 字节）→ 列表显示 `AES-256-GCM · 17 字节` → 点击「解密」显示 `CASE_SECRET_FILE`；
- 服务端库核验：`position('CASE_SECRET' in ciphertext)=0`，只有密文；测试后已删除；
- **L2 笔记闭环已验证**：加密 `TestL2` → 上传 → 列表 → 解密显示 `SecretL2`；
- **L2 文件分享已验证**：解密后点「分享文件」拉起系统 `ChooserActivity`（Chrome / HTML Viewer 可选）；
- **真实账号 `/chat/generate` 已验证**：demo 账号先写入唯一词 `雪花盐` 的私库笔记，问“我在私库里写的独特词是什么？”，
  回答为“你在私库里写的独特词是‘雪花盐’。[P1]”，证明聊天链路注入了私库并保留 P 引用；
- 服务端库核验：密文不含明文；测试后已删除；
- 说明：这是模拟器 + 测试账号验证，不是真机发布版验证。

## 5. 当前未完成 / 下一步

1. L1 上传图片 OCR（目前仅 txt/md/pdf/docx 等文本类）；
2. L1 `/ask` 生成式回答（当前是确定性检索摘要；普通问询已注入私库给 LLM）；
3. L2 家庭共享密钥、密钥恢复、多设备同步；
4. Web/Harmony 私库入口；
5. 私库配额/审计/删除恢复策略；
6. Android 真机回归（当前仅模拟器）。
