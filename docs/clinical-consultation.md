# 结构化问诊 → SOAP 记录 + 随访闭环（P1-1）

> 任务：task-76｜范围：backend（clinical 规则 + controller + tests）+ 本文档。
> 安全口径：**不做疾病诊断**；A 段仅为健康咨询评估/风险分层；所有记录带免责声明。
> 数据表：`clinical_consultations`（Lead 已建，本模块只读写，不改表结构/Lead 文件）。

---

## 1. 输入：结构化问诊 Intake

`backend/app/src/clinical/consultation.py` 的 `ConsultationIntake`（pydantic）：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `chief_complaint` | str | 主诉（可为空，空时生成"未提供明确主诉"占位） |
| `present_history` | str | 现病史 |
| `past_history` | str | 既往史 |
| `allergies` | str（可传数组） | 过敏史；数组自动 `、` 拼接 |
| `medications` | str（可传数组） | 正在使用药物 |
| `family_history` | str | 家族史 |
| `lifestyle` | object | `sleep_hours/sleep_quality/diet/exercise/smoking/alcohol` |
| `vitals` | object | `systolic/diastolic/temperature/pulse/respiratory/weight`（也接受 `blood_pressure_*` 等别名） |
| `age` / `sex` / `pregnant` | int/str/bool | 人口学信息 |
| `red_flags` | list[str] | 用户/上游明确标记的红旗症状 |

空 intake 也能生成安全占位记录（信息不足提示，不编造症状）。

---

## 2. SOAP 规则生成（`build_soap`）

- **S（Subjective）**：主诉、现病史、既往史、过敏史、用药、家族史、年龄/性别/妊娠、生活方式；
- **O（Objective）**：自述生命体征（血压/体温/脉搏/呼吸/体重）+ "未经过医疗机构复核"说明；无数据时明确写"未提供"；
- **A（Assessment）**：仅健康咨询评估：
  - 风险分层：`emergency` / `urgent` / `self_care`；
  - 明确写"非疾病诊断、未做体格/检验/影像评估、不作出任何疾病诊断"；
  - 红旗提示；信息不足提示；不用于自我诊断/自行用药；
- **P（Plan）**：健康管理（非处方）——生活方式、监测项目、过敏/用药提示、何时就医、复诊；
- **红旗**：显式 `red_flags` + 主诉/现病史关键词（胸痛/呼吸困难/意识改变/大出血/抽搐/偏瘫/自杀念头等）；支持否定语境（"无呕血黑便""否认胸痛"不误报）；
- **风险与随访间隔**：
  - emergency → 随访 1 天，建议立即 120/急诊；
  - urgent（含红旗、高热/孕产/婴儿/高龄等）→ 2 天，建议 24h 内线下评估；
  - 其它 → 7 天居家观察（年龄 <3 或 ≥80 也会优先 urgent）。

### 随访结构 FollowUpPlan

```json
{
  "interval_days": 7,
  "items": ["复评症状变化…", "核对生命体征…", "回顾生活方式…", "确认就医/检查结果…"],
  "safety_net": ["若症状持续不缓解…", "如出现剧烈胸痛…立即拨打 120"],
  "due_at": "2026-11-28T10:00:00"
}
```

`due_followups(user_id)` 查询 `due_at <= now` 且状态非 archived 的记录，并返回 `overdue_days`。

---

## 3. API（统一信封）

controller：`backend/app/src/controller/consultation_controller.py`，暴露 `router`，由 `clinical_safety_router._DOMAIN_MODULES` 聚合注册（无需改 Lead 文件，重启后自动挂载）。

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| POST | `/api/v1/clinical/consultations` | 创建（规则生成 SOAP 并写库） |
| GET | `/api/v1/clinical/consultations?limit=&offset=` | 当前用户列表 |
| GET | `/api/v1/clinical/consultations/{id}` | 详情 |
| PATCH | `/api/v1/clinical/consultations/{id}` | 更新 plan/follow_up/status(draft/finalized/archived) |
| GET | `/api/v1/clinical/consultations/{id}/export?format=markdown` | 导出 markdown（`text/markdown`） |
| GET | `/api/v1/clinical/consultations/follow-ups/due` | 当前用户到期随访 |

- 鉴权：`get_current_user_id()`；所有接口未登录返回 **401** 统一信封；
- 权限：仅能访问本人记录，越权/不存在统一 **404**（不泄露存在性）；
- 参数校验：pydantic；非法 UUID/状态/format 分别 404/400；
- 创建请求示例：

```bash
curl -X POST http://localhost:7640/api/v1/clinical/consultations \
  -H "Authorization: Bearer <token>" -H "Content-Type: application/json" \
  -d '{"intake":{"chief_complaint":"胃胀两周","allergies":["青霉素"],"age":38,"sex":"female"}}'
```

响应 `Data` 含：`id/user_id/member_id/status/triage_level/chief_complaint/intake/soap{subjective,objective,assessment,plan}/follow_up/red_flags/created_at/updated_at/disclaimer`。

---

## 4. 完整 SOAP 示例（markdown 导出）

以下为 `render_markdown(build_soap(...))` 的真实输出（固定生成时间 2026-11-21 10:00）：

```markdown
# 结构化健康咨询记录（SOAP）

- 对象：示例用户
- 生成时间：2026-11-21 10:00
- 状态：draft
- 风险分层：可先居家观察与健康管理
- 主诉：反复胃脘胀满两周，饭后明显

## S（主观）
主诉：反复胃脘胀满两周，饭后明显
现病史：近两周餐后上腹胀满，偶有嗳气，无呕血黑便，无剧烈腹痛；睡眠偏晚，工作压力较大。
既往史：慢性胃炎病史 3 年，规律复查。
过敏史：青霉素
用药情况：奥美拉唑 20mg 必要时
家族史：父亲高血压。
基本信息：年龄 38 岁；性别 女；妊娠状态：否
生活方式：睡眠约 6 小时；睡眠质量：一般，入睡偏晚；饮食：三餐不规律，偏辛辣；运动：每周 1 次快走；吸烟：无；饮酒：偶尔

## O（客观）
自述生命体征：血压 118/76 mmHg；体温 36.5 ℃；脉搏 78 次/分；呼吸 16 次/分；体重 62 kg。
说明：以上为自述/自测数据，未经过医疗机构复核。

## A（评估：健康咨询层面，非诊断）
健康咨询评估（非疾病诊断）：
- 风险分层：可先居家观察与健康管理。
- 本记录仅根据用户自述症状、病史与生活方式进行健康咨询层面的整理与风险提示，未进行体格检查、检验检查或影像学评估，不作出任何疾病诊断。
- 目前未从自述中识别到明确的红旗症状；如症状变化仍需及时复评。
- 以上内容不用于自我诊断或自行用药；用药请咨询医师或药师。

## P（计划）
健康管理计划（非处方）：
- 可先居家观察与健康管理；若症状持续或加重，及时线下就诊。
- 生活方式：睡眠约 6 小时；睡眠质量：一般，入睡偏晚；饮食：三餐不规律，偏辛辣；运动：每周 1 次快走；吸烟：无；饮酒：偶尔。
- 生活方式建议：规律作息、均衡饮食、适量运动、避免烟酒；具体方案需结合个人情况由医师指导。
- 监测：记录症状变化（部位/程度/持续时间/诱因）、体温、血压、心率等；如条件允许可使用可穿戴设备辅助记录。
- 过敏提示：已知过敏史（青霉素），就医时请主动告知医护人员。
- 用药提示：正在使用药物（奥美拉唑 20mg 必要时），请勿自行停药/加药，调整前咨询医师或药师。

## 随访计划
- 随访间隔：7 天
- 到期时间：2026-11-28 10:00
- 随访条目：
  - 复评症状变化（是否缓解/加重、有无新发症状）
  - 核对生命体征记录（血压/体温/脉搏/呼吸/体重）
  - 回顾生活方式执行情况（睡眠/饮食/运动/烟酒）
  - 确认是否已按建议线下就医及检查结果
- 安全网/就医提示：
  - 若症状持续不缓解、明显加重或影响日常生活，请及时到正规医疗机构就诊。
  - 如出现剧烈胸痛、呼吸困难、意识不清、大出血等急症表现，请立即拨打 120。

---
本记录由规则引擎根据用户自述生成，仅供健康咨询参考，不构成疾病诊断，也不能替代执业医师面诊、检查与治疗。
本记录不包含疾病诊断，A 段仅为健康咨询与风险分层。
```

---

## 5. 测试

文件：`backend/tests/test_consultation.py`（unittest；API 测试独立 FastAPI `include_router`；DB 测试用容器数据库）。

- 纯规则测试：空 intake、主诉/病史/过敏/用药、生命体征格式化、非诊断声明、红旗进入 safety_net、否定语境、急诊/urgent/self_care 分层、婴儿/妊娠、随访 due_at、生活方式、markdown 导出、无诊断措辞；
- API 测试：401（全部接口）、创建/空 intake/422、列表、详情/404/非法 UUID、PATCH 成功/非法状态/404、export markdown/格式 400/404、due 随访；
- DB 测试（`RUN_CONSULTATION_DB_TESTS=1`）：真实创建/列表/详情/更新到期随访/清理。

验证命令（容器内，不重启 backend）：

```bash
docker cp backend/app/src/clinical/consultation.py zhongyi-backend:/app/app/src/clinical/consultation.py
docker cp backend/app/src/controller/consultation_controller.py zhongyi-backend:/app/app/src/controller/consultation_controller.py
docker cp backend/tests/test_consultation.py zhongyi-backend:/app/tests/test_consultation.py
docker exec -e RUN_CONSULTATION_DB_TESTS=1 zhongyi-backend sh -c "cd /app && .venv/bin/python -m unittest tests.test_consultation -v"
```

实测：**Ran 41 tests — OK（41/41 通过，含 1 个容器 DB 测试）**。

---

## 6. 已知限制

1. **规则非诊断**：SOAP 为规则模板，不能替代医师；红旗关键词存在误报/漏报可能，否定语境支持有限；
2. **不做分诊替代**：风险分层仅用于健康咨询提示，急诊判断以线下医生为准；
3. **随访到期查询**：当前按用户维度取最近 500 条后在 Python 侧过滤 due_at，数据量大时需改为 SQL JSON/索引查询；
4. **无审计链**：本模块未写 `clinical_audit_events`，审计/同意由 P0 模块负责；
5. **markdown 导出**：只支持 markdown；PDF/打印前端后续可基于 markdown 转换；
6. **未重启 backend**：模块已复制进容器并通过独立测试；服务重启后由 clinical_safety_router 自动注册路由。
