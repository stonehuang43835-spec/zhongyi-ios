# 上游许可状态与合规基线（UPSTREAM LICENSE STATUS）

- 报告对象：`D:\DSH\zhongyi`（工作区）中的 `zhongyi-agentic\` 源码树，即本机部署的「灵动康养云」多智能体中医问诊系统。
- 上游来源：Gitee 公开镜像 `nanbowang/zhinengti-laile`；原始仓库为私有 GitCC `manzhiqi/china-medical-miracle`（匿名不可访问）。
- 撰写时间：2026-11-19（Asia/Shanghai）。核验方式：只读检查本地源码/README、只读查询 Gitee 页面信息（以任务背景提供的既有结论为准，未登录原始私有仓库）。
- 本文不是法律意见。涉及对外发布、商用或融资前，请让法务/知识产权律师复核一次。

## 0. 结论速览

| 结论 | 状态 |
|---|---|
| 上游是否声明许可证 | **是（仅文本声明）**：`zhongyi-agentic/backend/README.md:265` 写着 `License：MIT（医疗场景使用需遵守相关法规，建议结合专业医师审核）` |
| 上游是否附带 LICENSE 文件 | **否**：安装树中根目录没有任何 `LICENSE`；唯一 LICENSE 文件是 vendored 的 `backend/graphrag/LICENSE`（Microsoft GraphRAG，MIT，与本项目版权无关） |
| Gitee 镜像页许可证字段 | **未声明**（空） |
| 原始 GitCC 仓库 | **私有**，匿名访问 401/404，无法核验其 LICENSE 与版权人 |
| 本地是否已补 MIT LICENSE | **已补**：`LICENSE`（工作区根目录 + `zhongyi-agentic/LICENSE` 各一份） |
| 风险等级（对外发布/商用） | **中**。MIT 声明足以作为善意使用依据，但缺少版权人书面确认、缺少许可证文件、私有原仓库无法核验，仍存在权利瑕疵；商用前建议取得作者书面确认 |
| 医疗场景合规 | **单独风险**：医疗内容、用户数据、AI 辅助诊断属于受监管场景，见第 6 节 |

一句话：**代码本身可按 MIT 使用（上行有明确文字声明），但"证据链单薄"——建议向作者补一封书面授权确认，且医疗场景与第三方组件另有独立合规义务。**

## 1. 许可证据清单（Evidence）

| 编号 | 证据 | 位置/方式 | 结论 |
|---|---|---|---|
| E1 | `License：MIT（医疗场景使用需遵守相关法规，建议结合专业医师审核）` | `zhongyi-agentic/backend/README.md:265`（UTF-8 读取共 265 行，文件内唯一 license 相关行；本工作区未改动该行） | 明确声明 MIT；同时用括号附加了医疗场景的合规提醒（不构成额外许可限制，但提示用途边界） |
| E2 | 安装树无 `LICENSE`/`COPYING` 文件 | `zhongyi-agentic/` 根目录、`backend/` 根目录均无；全树仅 `backend/graphrag/LICENSE`（Microsoft，MIT） | 缺许可证正文；MIT 声明没有与版权声明绑定在同一文件 |
| E3 | Gitee 镜像页许可证字段为空 | Gitee 仓库页面 "许可证" 未声明（任务背景既有结论） | 平台层面未确认 MIT |
| E4 | 原始仓库 GitCC `manzhiqi/china-medical-miracle` 私有 | 匿名访问需登录，返回 404/401 | 无法核验原始版权人、LICENSE 与贡献者协议（CLA） |
| E5 | 微信公众号文章《智能体中医问诊平台开源！有源代码！完全开源！》 | `https://mp.weixin.qq.com/s/zzfuZ7in3ZzqvH_bsQH_FA` | 作者公开宣称"开源"，可佐证其许可意图，但不等于具体许可条款 |

### 1.1 为什么"一行 README 声明"不足以完全放心

1. **MIT 要求"版权声明和许可声明"随软件分发**。当前上游只有许可声明（`License：MIT`），没有版权行 + 许可正文。本工作区自行补齐的 `LICENSE` 只能表达"我们按 MIT 理解并分发"，无法替版权人创设授权。
2. **作者身份未书面确认**。Gitee 镜像的维护者与 GitCC 原始作者是否为同一权利人、镜像是否获授权转公开，均无书面证据。
3. **"完全开源"是宣传语，不是 SPDX 许可标识**。若日后需要对外分发二进制/镜像或商用，最好拿到明确回复。
4. **医疗场景限制提示不等于许可限制，但可能构成使用边界**。`建议结合专业医师审核` 属于注意事项，违反它不直接导致许可终止，但会在医疗纠纷/监管审查中被引用。

## 2. 待作者确认事项（Open Questions）

按优先级排列，拿到回复后请归档到本文件附录或 issue。

1. 原始仓库 `manzhiqi/china-medical-miracle` 的**版权人**是谁？是否同意 Gitee 镜像 `nanbowang/zhinengti-laile` 公开？
2. 是否确认项目整体采用 **MIT**？请在仓库根目录补一份标准 `LICENSE`（版权行 + MIT 正文），这能一次性消除 90% 的歧义。
3. 是否允许**商业使用**（SaaS 收费、软硬件一体交付、企业内部部署）？MIT 本身允许，但作者在 README 写了医疗场景提醒，建议书面确认"商用不额外限制"。
4. 是否允许**再分发/改名/二次开源**？本工作区已将品牌改为「灵动康养云」，需确认不侵犯上游商标/名称权益（MIT 不授予商标权）。
5. vendored 的 `backend/graphrag/`（Microsoft GraphRAG）是否保持 MIT 声明完整？再分发时需保留 `backend/graphrag/LICENSE`。
6. 项目内**提示词、临床知识文本、方剂数据**的版权归属？若来自作者原创，是否同样 MIT？若来自公开药典/教材，请说明来源。
7. 是否愿意接受一个 PR：补 `LICENSE`、`NOTICE`、`CONTRIBUTING`（含 DCO/CLA）？
8. 医疗用途：是否要求下游部署方自行取得医疗机构资质/互联网诊疗资质？作者是否愿意在 README 增加免责声明？

## 3. 授权确认模板（可直接发送）

### 3.1 邮件模板（中文）

> 主题：关于 china-medical-miracle / zhinengti-laile 开源项目的许可确认
>
> 您好：
>
> 我们关注到微信公众号文章《智能体中医问诊平台开源！有源代码！完全开源！》及 Gitee 镜像 `nanbowang/zhinengti-laile`（原始仓库 GitCC `manzhiqi/china-medical-miracle`）。我们在本地部署了该项目，并计划基于它做二次开发与内部试点。
>
> 项目 `backend/README.md` 末尾写有"License：MIT（医疗场景使用需遵守相关法规，建议结合专业医师审核）"，但仓库中没有 LICENSE 文件。为避免理解偏差，想向您确认：
>
> 1. 项目是否整体以 MIT 许可证发布？版权人/版权行应如何署名？
> 2. 是否允许商业使用、再分发与改名（我们将使用新品牌「灵动康养云」，不保留原品牌名）？
> 3. 项目中的提示词、中医知识文本与方剂数据是否同样采用 MIT？
> 4. 是否允许我们向上游提交补 LICENSE 的 PR？
>
> 如方便，请回复本邮件确认；我们会在 NOTICE 中记录您的答复。谢谢！
>
> 顺祝医安
> [姓名/团队] [日期]

### 3.2 Email template (English)

> Subject: License confirmation for china-medical-miracle / zhinengti-laile
>
> Hello,
>
> We found your open-source TCM consultation project through the WeChat article "智能体中医问诊平台开源！有源代码！完全开源！" and the Gitee mirror `nanbowang/zhinengti-laile` (original repository: GitCC `manzhiqi/china-medical-miracle`). We deployed it locally and plan derivative work plus an internal pilot.
>
> `backend/README.md` ends with "License：MIT（医疗场景使用需遵守相关法规，建议结合专业医师审核）", but the repository contains no LICENSE file. To avoid ambiguity, could you please confirm:
>
> 1. Is the project licensed under MIT as a whole? What copyright line should be used?
> 2. May we use it commercially, redistribute it, and rebrand it (we use the new brand "lingdongyunyi" / 灵动康养云 and removed the legacy brand name)?
> 3. Are the prompts, TCM knowledge texts and formula data also MIT-licensed?
> 4. May we open a PR that adds a standard LICENSE file?
>
> A short written confirmation is enough; we will record it in our NOTICE. Thank you!
>
> Best regards,
> [Name/Team] [Date]

### 3.3 Gitee Issue 模板（中文）

> 标题：[License] 请补充 LICENSE 文件并确认 MIT 许可
>
> 内容：
>
> 感谢开源的「多智能体中医问诊平台」。我们注意到 `backend/README.md` 末尾写了 `License：MIT（医疗场景使用需遵守相关法规，建议结合专业医师审核）`，但仓库根目录没有 LICENSE 文件，Gitee 的"许可证"字段也是空的。
>
> 为了下游能合规使用与再分发，能否：
>
> - [ ] 在仓库根目录补一份标准 MIT LICENSE（版权行 + 正文）；
> - [ ] 确认是否允许商业使用、再分发与改名；
> - [ ] 说明提示词/中医知识数据/方剂数据的许可；
> - [ ] 确认 Gitee 镜像与 GitCC 原始仓库的授权关系。
>
> 我们可以直接提交补 LICENSE 的 PR。谢谢！

### 3.4 Gitee Issue template (English)

> Title: [License] Please add a LICENSE file and confirm MIT
>
> Body:
>
> Thanks for open-sourcing the multi-agent TCM platform. We noticed that `backend/README.md` ends with `License：MIT（医疗场景使用需遵守相关法规，建议结合专业医师审核）`, but the repository has no LICENSE file and the Gitee license field is empty.
>
> To let downstream users comply with the license, could you please:
>
> - [ ] add a standard MIT LICENSE (copyright line + text) at the repository root;
> - [ ] confirm whether commercial use, redistribution and rebranding are allowed;
> - [ ] clarify the license of prompts / TCM knowledge data / formula datasets;
> - [ ] confirm the authorization relationship between the Gitee mirror and the original GitCC repository.
>
> We are happy to send a PR that adds the LICENSE file. Thank you!

## 4. 第三方组件许可清单

> 版本以本工作区 `docker-compose.full.yml`、`backend/uv.lock`、`frontend/package-lock.json` 的当前锁定值为准。**任何版本升级都要重跑本清单**（Redis、Neo4j 的许可在跨大版本时会变化，见备注）。

### 4.1 运行服务 / 基础镜像（对分发影响最大）

| 组件 | 当前版本/镜像 | 许可证 | 商用注意 |
|---|---|---|---|
| Neo4j Community Edition | `neo4j:5.26.4` | **GPLv3** | 强 copyleft。以独立进程（容器）通过网络协议调用一般视为聚合而非衍生；**不要修改 Neo4j 源码/插件后闭源分发**，也不要把 Neo4j 代码链接进自有程序。商用/对外交付时建议法务确认。 |
| Redis | `redis:7.2-alpine` | **BSD-3-Clause**（≤7.2） | 7.2 及以前是 BSD；**Redis 7.4 起改为 RSALv2/SSPLv1**，升级到 7.4+ 会引入"不能向第三方提供托管服务"类限制。当前锁在 7.2 是安全的，但不要顺手 `redis:7` / `redis:latest`。 |
| Qdrant | `qdrant/qdrant:v1.7.4` | Apache-2.0 | 宽松；保留 NOTICE 即可。 |
| PostgreSQL | `postgres:16-alpine` | PostgreSQL License（宽松，类 MIT/BSD） | 宽松；Alpine 基础包为各自开源许可。 |
| nginx | `nginx:1.26-alpine`（前端运行时层） | BSD-2-Clause | 宽松。 |
| Python 运行时 | `python:3.11-slim`（后端基础镜像） | PSF-2.0 + Debian 各包许可 | 宽松；镜像内 Debian 包许可混杂，再分发容器镜像时需保留版权声明。 |
| Node 构建阶段 | `node:20-alpine` | MIT（Node.js）+ 各 npm 包许可 | 仅构建期使用，最终镜像不含；无分发义务，但构建产物中打包了前端依赖，见 4.3。 |

### 4.2 后端 Python 依赖（`backend/uv.lock` 锁定）

| 依赖 | 许可证 | 备注 |
|---|---|---|
| fastapi / starlette | MIT | |
| uvicorn | BSD-3-Clause | |
| PyJWT | MIT | |
| bcrypt | Apache-2.0 | |
| python-multipart | Apache-2.0 | |
| redis (redis-py) | MIT | |
| langchain / langchain-community / langchain-deepseek / langgraph | MIT | |
| pymilvus | Apache-2.0 | |
| sqlalchemy / sqlmodel | MIT | |
| asyncpg / greenlet | Apache-2.0 / MIT | |
| neo4j (driver) | Apache-2.0 | 客户端驱动比数据库本体宽松 |
| qdrant-client | Apache-2.0 | |
| python-dotenv / uvicorn / httpx | BSD-3-Clause | |
| pydantic / pydantic-settings | MIT | |
| cryptography | Apache-2.0 OR BSD-3-Clause | |
| celery | BSD-3-Clause | |
| psycopg2 / psycopg（如安装） | LGPL-3.0-or-later（psycopg2）/ LGPL-3.0（psycopg3） | LGPL：动态链接可闭源使用；修改其源码需开源修改部分。不要静态编译进闭源程序。 |

> 完整逐包清单建议在发布前用工具生成并归档：`uv run --with pip-licenses pip-licenses --format=csv > docs/third-party-licenses.csv`（或 `pip-licenses --from=mixed`）。

### 4.3 前端依赖（`frontend/package-lock.json` 锁定）

| 依赖 | 许可证 | 备注 |
|---|---|---|
| react / react-dom / react-router-dom | MIT | |
| axios / uuid / react-markdown / remark-gfm | MIT | |
| rehype-highlight / react-toastify / @microsoft/fetch-event-source | MIT | |
| lucide-react | ISC | |
| @google/genai | Apache-2.0 | 仅 `services/geminiService.ts` 可能使用；不在主链路 |
| vite / @vitejs/plugin-react / typescript | MIT / MIT / Apache-2.0 | 构建期依赖 |
| Tailwind（CDN 运行时） | MIT | 当前通过 `cdn.tailwindcss.com` 加载，**不是本地依赖**；离线部署需本地化（见 docs/repo-audit.md） |
| Google Fonts（CDN） | 各字体 OFL/Apache | 不随包分发；商业部署建议本地托管字体并保留 OFL 声明 |

### 4.4 vendored 源码

| 组件 | 位置 | 许可证 | 义务 |
|---|---|---|---|
| Microsoft GraphRAG | `backend/graphrag/`（含 `LICENSE`） | MIT（Copyright (c) Microsoft Corporation） | 再分发时**保留 `backend/graphrag/LICENSE`** 与版权声明；本工作区的 LICENSE 不能覆盖它。 |

### 4.5 正在引入的外部资源（本工作区二次开发）

| 资源 | 许可证 | 风险 |
|---|---|---|
| LingYi（`gstaryu/LingYi`）规则/代码 | Apache-2.0 | 需在移植文件头保留版权与许可声明；不得暗示原作者背书。 |
| LingYi `patient_profiles.db` 结构化数据 | 上游仓库 Apache-2.0 覆盖代码；**数据来源不明** | 若数据源自 `jobkoko/tcm-database`（无许可）或商业药典，则不能默认可商用；导入前需溯源，详见 `docs/knowledge-import.md`（由知识库任务产出）。 |
| 中医古籍（伤寒论/金匮要略/温病条辨/神农本草经/脉经/素问） | 公版（作者逝世逾千年） | 原文无版权；但**现代点校/注释/翻译**可能受版权保护，导入时只取公版原文，或取得点校本授权。 |
| LLM 网关（APIYI / OpenAI 兼容） | 商业服务条款 | 不是开源许可；商用需遵守模型提供方 ToS（内容政策、数据使用、配额），不得把用户数据用于训练。 |

## 5. 商用前 Checklist

- [ ] 取得上游作者对 **MIT / 商用 / 再分发 / 改名** 的书面确认（第 3 节模板），归档邮件或 issue 链接。
- [ ] 在发布物中保留：本项目 `LICENSE`、`NOTICE`、`backend/graphrag/LICENSE`、所有移植文件的 Apache-2.0 头。
- [ ] 生成并归档完整第三方许可清单（Python `pip-licenses`、npm `license-checker`、容器镜像 SBOM）。
- [ ] 确认 Redis 未升级到 7.4+（RSALv2/SSPLv1）；确认 Neo4j 保持独立进程、未修改源码。
- [ ] LGPL 依赖（psycopg2/psycopg）保持动态链接，不做静态链接或源码修改。
- [ ] 品牌与商标：确认「灵动康养云」未侵犯他人在先商标；确认上游名称/Logo 已从 UI、元数据、镜像名中移除（`tests/test_branding.py` 已做源码级校验，商标检索需人工）。
- [ ] 医疗合规：确认业务性质（健康科普 / 辅助参考 / 互联网诊疗），需要时取得《医疗机构执业许可证》《互联网诊疗监管细则》要求的资质；页面保留"不能替代执业医师"免责声明。
- [ ] 数据合规：用户数据按《个人信息保护法》《数据安全法》《医疗卫生机构网络安全管理办法》做最小化收集、加密存储、访问审计；不上传用户数据到第三方 LLM 时应做脱敏或改用私有模型。
- [ ] AI 合规：如面向境内公众提供生成式 AI 服务，评估《生成式人工智能服务管理暂行办法》的备案/标识义务（生成内容标识、训练数据合法性）。
- [ ] 安全：修复 `docs/repo-audit.md` 中 P2 级问题（SSRF、硬编码密钥、/health 不校验依赖）后再对外。
- [ ] 发布前跑 `scripts/smoke-test.ps1` 与后端 unittest 全绿，并留存输出作为发布证据。

## 6. 医疗与数据场景的独立风险

1. **医疗建议边界**：本系统输出辨证、方剂、养生建议。用于真实用户时属于医疗行为，需要执业资质与责任保险；纯演示必须显著标注免责声明。
2. **用户数据**：对话与舌象图片若含姓名、人脸、病情，属于敏感个人信息。默认管理员口令 `admin@qq.com / admin@qq.com` 必须在上线前修改，`.env` 中的 JWT/加密密钥必须替换（见 `docs/repo-audit.md` C 节）。
3. **AI 输出不确定性**：十八反/十九畏硬校验只是安全网之一，不能替代医师审方；LLM 幻觉可能导致错误方剂，必须有"请执业医师复核"的产品设计。
4. **资质与备案**：互联网诊疗、AI 辅助诊断、医疗器械（如按 SaMD 认定）各有监管路径，请在上线前咨询专业机构。

## 7. 本工作区已完成的合规基线动作

| 动作 | 产物 | 验证 |
|---|---|---|
| 补标准 MIT 许可 | `D:\DSH\zhongyi\LICENSE`、`D:\DSH\zhongyi\zhongyi-agentic\LICENSE` | 标准 MIT 正文 + 任务指定版权行；UTF-8 无 BOM |
| 记录来源与第三方 | `D:\DSH\zhongyi\NOTICE`、`D:\DSH\zhongyi\zhongyi-agentic\NOTICE` | 含上游 README 原文引用、本地修改说明、第三方组件表 |
| 许可状态报告 | 本文件 `docs/UPSTREAM-LICENSE-STATUS.md` | 证据清单 + 待确认项 + 中英模板 + 商用 Checklist |
| 品牌回归测试 | `zhongyi-agentic/backend/tests/test_branding.py` | 遍历工作区文本源码，断言除医史引用「张仲景」外无旧品牌词 |
| 接口冒烟测试 | `zhongyi-agentic/backend/tests/test_smoke.py` | 标准库 unittest + urllib，只读接口；宿主/容器双环境可跑 |
| 运维冒烟 | `scripts/smoke-test.ps1` | 6 容器 healthy + 关键接口/页面；全过打印 `Overall: PASS`，任一失败 exit 1 |
| git 基线 | `zhongyi-agentic` 仓库已初始化（MinGit 2.56.1，本机原本无 git） | 提交 `ae159b1 baseline: upstream mirror + local fixes (...)` 1327 文件、工作树干净；`86130da chore: license, provenance, smoke tests` 补 tests README。`.gitignore` 已排除 `.env`/`.venv`/`node_modules`/`__pycache__`，敏感配置未入库 |

> 注意：`docs/`、`scripts/`、根 `README.md`、根 `LICENSE`/`NOTICE` 位于**工作区**（`D:\DSH\zhongyi`），而 git 仓库根是 `zhongyi-agentic\`。因此 `zhongyi-agentic\LICENSE`/`NOTICE` 也各放了一份，确保纳入版本基线；工作区根的同名文件供阅读与分发。**`docs/` 与 `scripts/`（含 smoke-test.ps1）不在 git 仓库内**，如需要版本化，应由 Lead 决定是否在工作区根再建一层仓库或把这部分纳入发布包。

## 8. 核验命令（复现用）

```powershell
# 1) 上游声明（应为第 265 行）
$lines = [IO.File]::ReadAllLines('D:\DSH\zhongyi\zhongyi-agentic\backend\README.md', [Text.Encoding]::UTF8)
$lines.Count
$lines[264]

# 2) 本地 LICENSE/NOTICE 是否存在且为 UTF-8 无 BOM
Get-ChildItem D:\DSH\zhongyi\LICENSE, D:\DSH\zhongyi\NOTICE | Select-Object Name, Length
$bytes = [IO.File]::ReadAllBytes('D:\DSH\zhongyi\LICENSE'); '{0:X2} {1:X2} {2:X2}' -f $bytes[0],$bytes[1],$bytes[2]   # 应为 4D 49 54 (MIT)

# 3) 品牌词回归（应与 console 输出一致）
docker cp D:\DSH\zhongyi\zhongyi-agentic\backend\tests zhongyi-backend:/app/tests
docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_branding -v
```

## 9. 风险与限制（务必阅读）

- 本报告基于**任务背景提供的既有事实**与本地只读检查；未登录 GitCC 私有仓库、未验证 Gitee 页面实时状态（网络受限时以本地证据 E1/E2 为准）。
- MIT 声明真实性无法独立证明；若作者否认，则当前代码在**无授权**状态下使用，需立即停止对外分发并联系作者。
- 第三方组件许可为**人工整理**，版本升级后可能失效；发布前必须以 SBOM/工具扫描结果为准。
- 本文件不是法律意见；医疗、数据、AI 监管部分尤其需要专业机构评估。
- 若后续有人把旧品牌词写回源码/文档，`test_branding.py` 会失败——这是有意设计的回归护栏。

---

附录：相关文件

- 上游许可声明：`zhongyi-agentic/backend/README.md:265`
- 本地许可：`LICENSE`、`zhongyi-agentic/LICENSE`
- 本地来源声明：`NOTICE`、`zhongyi-agentic/NOTICE`
- 安全与部署审计：`docs/repo-audit.md`
- 知识导入许可风险：`docs/knowledge-import.md`（由知识库任务产出）
- 安全引擎来源：`docs/safety-engine.md`（由安全引擎任务产出）
