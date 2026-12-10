# 十八反 / 十九畏 确定性安全引擎（SafetyEngine）

> 状态：已落地并实测。后端新增 1 个纯标准库引擎文件 + 2 个最小接入点 + 1 个单测文件。
> 生效方式：**需重建 backend 容器**（镜像内代码不会热更新）；本文档同时给出回滚方式。

## 1. 结论速览

| 项 | 内容 |
| --- | --- |
| 新增引擎 | `zhongyi-agentic/backend/app/src/agent/tcm_safety_engine.py`（823 行，纯标准库，无第三方依赖） |
| 规则规模 | 十八反 **6 组**、十九畏 **12 组**、别名归一 **111 条**、过敏原规则 **51 类** |
| 接入点 | `app/src/agent/tcm_validators.py`（`check_herb_compatibility` / `validate_tcm_prescription`）+ `app/src/service/chat_servcie.py`（chat 非流式 `safety_warnings`、流式收尾提示） |
| 单测 | `backend/tests/test_safety_engine.py`，21 个测试全绿（容器内实测） |
| 兼容性 | 不改 DB schema、不改 docker-compose、不改 frontend、不新增 Python 依赖 |
| 许可 | 规则表与过敏原表移植自 **LingYi（Apache-2.0）**，文件头保留来源与许可声明 |

核心效果（容器内实测，甘草 + 甘遂被拦截）：

```json
{
  "ok": false,
  "violations": [{
    "rule": "十八反",
    "pair": ["甘草", "甘遂"],
    "pair_canonical": ["甘草", "甘遂"],
    "basis": "甘草反甘遂",
    "message": "【甘草】与【甘遂】存在配伍禁忌（十八反：甘草反甘遂）"
  }],
  "checked_herbs": ["甘草", "甘遂"],
  "rules_checked": {"十八反": 6, "十九畏": 12}
}
```

---

## 2. 规则来源与许可

- 上游项目：**LingYi** — <https://github.com/gstaryu/LingYi>
- 许可：**Apache License 2.0**
- 参考源文件：
  - `lingyi/safety/rules.py` —— 十八反、十九畏规则表、双向匹配、`get_rules_text()`
  - `lingyi/safety/allergens.py` —— 过敏原映射表、过敏史解析、食疗提示
- 本仓库文件头已注明：

  ```text
  规则来源与许可
  本文件中的「十八反」「十九畏」规则表、别名归一思路与过敏原规则表移植自
  LingYi 项目（Apache-2.0 License）：
      https://github.com/gstaryu/LingYi
  ```

- 与 LingYi 的**差异**（均为工程化补充，不改变传统规则本身）：
  1. 增加显式别名归一表（炮制名、异体字、俗称、代用品）；
  2. 输出结构化为 dict（`rule` / `pair` / `pair_canonical` / `basis` / `message`），便于 API 与前端消费；
  3. 增加自由文本药名抽取 `extract_herb_names()`，覆盖"LLM 只返回文本、无结构化 herbs"的兜底场景；
  4. 十八畏表中显式补入「朴硝」一项（歌诀原文为"硫黄原是火中精，朴硝一见便相争"；朴硝/皮硝同时经别名归一为芒硝）；
  5. 日志与异常策略：表外药名/过敏原放行并记录，不静默、不猜测。

---

## 3. 规则清单

### 3.1 十八反（6 组）

| 规则主体 | 相反药物 |
| --- | --- |
| 甘草 | 海藻、大戟、甘遂、芫花 |
| 乌头 / 川乌 / 草乌 / 附子（乌头类） | 半夏、瓜蒌、瓜蒌皮、瓜蒌仁、贝母、川贝、浙贝、白蔹、白及 |
| 藜芦 | 人参、党参、沙参、南沙参、北沙参、苦参、丹参、玄参、细辛、芍药、赤芍、白芍 |

> 歌诀：本草明言十八反，半蒌贝蔹及攻乌，藻戟遂芫俱战草，诸参辛芍叛藜芦。

### 3.2 十九畏（12 组）

| 畏 | 被畏 |
| --- | --- |
| 硫黄 | 芒硝、玄明粉、朴硝（朴硝/皮硝归一为芒硝） |
| 水银 | 砒霜 |
| 狼毒 | 密陀僧 |
| 巴豆 | 牵牛子、黑丑、白丑 |
| 丁香 | 郁金 |
| 芒硝 | 三棱 |
| 牙硝 | 三棱 |
| 川乌 | 犀角、水牛角 |
| 草乌 | 犀角、水牛角 |
| 官桂 | 石脂、赤石脂 |
| 肉桂 | 石脂、赤石脂 |
| 人参 | 五灵脂 |

> 歌诀：硫黄原是火中精，朴硝一见便相争；水银莫与砒霜见，狼毒最怕密陀僧；巴豆性烈最为上，偏与牵牛不顺情；丁香莫与郁金见，牙硝难合京三棱；川乌草乌不顺犀，人参最怕五灵脂；官桂善能调冷气，若逢石脂便相欺。

### 3.3 别名归一（节选）

| 原始写法 | 归一结果 |
| --- | --- |
| 生甘草、炙甘草、炒甘草、甘草片、国老 | 甘草 |
| 川乌头、生川乌、制川乌、炮川乌、乌头 | 川乌 |
| 草乌头、生草乌、制草乌 | 草乌 |
| 淡附片、黑顺片、白附片、附片、天雄 | 附子 |
| 清半夏、姜半夏、法半夏、生半夏、半夏曲 | 半夏 |
| 全瓜蒌、栝楼、栝蒌、瓜蒌子 | 瓜蒌 / 瓜蒌仁 |
| 川贝母、浙贝母、象贝 | 川贝 / 浙贝 |
| 白芨 | 白及 |
| 元参 | 玄参 |
| 朴硝、皮硝 | 芒硝 |
| 硫磺、石硫黄 | 硫黄 |
| 砒石、信石 | 砒霜 |
| 炒五灵脂、醋五灵脂、灵脂 | 五灵脂 |
| 红参、生晒参、高丽参、人参须 | 人参 |

- 另识别乌头类家族：`get_herb_family("制川乌") == "乌头类"`（成员：乌头、川乌、草乌、附子、天雄）。
- 归一策略：显式别名表优先 → 再尝试剥离炮制前后缀（仅当结果仍是已知药名时生效）→ 表外药名原样返回。**不会把"生地"误归为"地"或把"炙黄芪"误归为"黄芪"**（有单测覆盖）。

### 3.4 过敏原（移植自 LingYi `allergens.py`）

- 51 类映射：水产/海鲜/贝类/蜂产品/昆虫/坚果/小麦/麸质/酒精，以及"方剂中无对应成分"的青霉素、头孢、磺胺等；
- 支持别名（元参→玄参、国老→甘草…）、同类同源（海鲜→海藻/昆布/牡蛎…）、表外词整词比对（长度 ≥ 2 的中文）；
- `dietary_caution()` 额外扫描回答中的食疗建议，带否定语境识别（"避免虾蟹"不算推荐）。

> 本次接入只把「十八反/十九畏」接到 chat 输出链路；过敏原 API 已就绪，等待用户画像 `user_profile["allergies"]` 实际传入后即可接入（chat 非流式目前传的是 `user_profile={}`）。

---

## 4. 接口

所有接口位于 `app/src/agent/tcm_safety_engine.py`，纯函数、无全局副作用，可直接单测。

| 接口 | 说明 |
| --- | --- |
| `normalize_herb(name) -> str` | 药名归一（炮制品/别名/异体字/剂量/括号注释），未收录原样返回 |
| `get_herb_family(name) -> str \| None` | 所属家族（当前仅「乌头类」） |
| `validate_herb_combination(names) -> dict` | 两两交叉校验十八反/十九畏；`names` 支持 `list[str]`、`[{"herb": ...}]` |
| `extract_herb_names(text) -> list[str]` | 从自由文本确定性抽取规则表内药名（最长匹配优先，去重保序） |
| `validate_prescription(herbs, name=None) -> dict` | 处方级入口；`herbs` 可为列表或文本；返回 `ok/violations/summary/source/herbs` |
| `get_rules_text() -> str` | 返回格式化规则全文，可注入 LLM prompt |
| `check_allergies(herbs, allergy_text) -> (bool, str\|None)` | LingYi 兼容签名的过敏原校验 |
| `validate_allergies(herbs, allergy_text) -> dict` | 过敏原校验的结构化版本 |
| `dietary_caution(answer, allergy_text) -> str\|None` | 食疗建议 × 食物过敏原提示 |

`validate_herb_combination` 返回结构：

```python
{
    "ok": bool,                 # True = 未发现禁忌
    "violations": [
        {
            "rule": "十八反" | "十九畏",
            "pair": ["生甘草", "甘遂"],          # 原始输入写法，便于人工核对
            "pair_canonical": ["甘草", "甘遂"],  # 归一后规范名
            "basis": "甘草反甘遂",               # 规则依据
            "message": "【生甘草】与【甘遂】存在配伍禁忌（十八反：甘草反甘遂）",
        }
    ],
    "checked_herbs": ["甘草", "甘遂"],     # 归一后药名（去重保序）
    "rules_checked": {"十八反": 6, "十九畏": 12},
}
```

行为约定：

- **双向匹配**：`["甘遂", "甘草"]` 与 `["甘草", "甘遂"]` 结果一致；
- **确定性输出**：violations 按 `(rule, pair)` 排序，便于测试与日志比对；
- **不重复报**：同一对药在同一张规则表内只记录一次；
- **同药重复不算禁忌**：`["甘草", "甘草"]` → `ok=True`；
- **命中即写 WARNING 日志**，不静默。

---

## 5. 接入点（2 个文件，最小侵入）

### 5.1 `app/src/agent/tcm_validators.py`

| 行号 | 改动 |
| --- | --- |
| 15 | `from .tcm_safety_engine import validate_herb_combination` |
| 189 | 新增 `check_herb_compatibility(herbs) -> HerbCompatibilityResult`，命中时返回 `is_compatible=False` 并附具体药对 |
| 232 | `validate_tcm_prescription()` 改为调用上面的确定性校验（**同时修复了原代码 `compat_result={}` 导致 `KeyError` 的坏路径**） |

调用方（如未来的处方接口、辨证链路）只要调用 `validate_tcm_prescription(herbs, syndrome)`，就能拿到：

```python
TCMValidationResult(
    is_safe=False,
    compatibility_result=HerbCompatibilityResult(
        is_compatible=False,
        warnings=["【甘草】与【甘遂】存在配伍禁忌（十八反：甘草反甘遂）"],
        incompatible_pairs=[("甘草", "甘遂")],
        suggestions=["请调整处方，避免配伍禁忌药物同用"],
    ),
    all_warnings=[...],
    all_suggestions=["请调整处方，避免配伍禁忌药物同用"],
)
```

### 5.2 `app/src/service/chat_servcie.py`

| 行号 | 改动 |
| --- | --- |
| 24 | 导入 `extract_herb_names, validate_herb_combination` |
| 499 | 流式分支收尾：`full_content, safety_notice = self._check_stream_safety(full_content)`，命中时在 `[DONE]` 前追加一条 `{"type":"content"}` SSE 提示并计入落库内容 |
| 595–655 | 新增 4 个辅助方法：`_collect_output_herb_names`（结构化药材 + 方剂 composition）、`_safety_report`（结构化 + 文本兜底校验）、`_format_safety_warnings`（用户可读提示块）、`_check_stream_safety`（流式收尾校验） |
| 657 | `_generate_tcm_agent()`（chat **非流式**）在返回前做安全校验 |
| 674–683 | 命中时追加 `steps` 步骤与 content 末尾提示，写 WARNING 日志 |
| 707–708 | **返回 dict 新增字段**：`"safety_ok": bool`、`"safety_warnings": list[str]` |

非流式返回的 Data 形如（经 `success_200(data=response)` 透出）：

```json
{
  "role": "assistant",
  "content": "……回答正文……\n\n> ⚠️ 安全校验提示（十八反/十九畏）：以下药材组合存在配伍禁忌，请勿照方抓药，请咨询执业中医师调整处方。\n> - 【生甘草】与【甘遂】存在配伍禁忌（十八反：甘草反甘遂）",
  "query_type": "tcm-prescription",
  "steps": ["...", "安全校验: 检测到 1 组十八反/十九畏配伍禁忌"],
  "herbs": [],
  "prescriptions": [],
  "safety_ok": false,
  "safety_warnings": ["【生甘草】与【甘遂】存在配伍禁忌（十八反：甘草反甘遂）"]
}
```

### 5.3 为什么没有改 `components/prescription/handlers.py`

该文件 `handle_prescription_query()` 目前是**空实现**（第 6–8 行直接 `return {}`，原逻辑整段被注释），把它接上不会影响任何运行结果；真正会被执行的处方/回答链路是 `chat_servcie` → `tcm_service`。因此把改动集中在真实链路上，避免无效侵入。

### 5.4 接入链路图

```text
POST /api/v1/chat/generate
  └─ ChatController.chat_generate
      └─ ChatService.generate_clg_agenthat
          ├─ stream=True  → _generate_tcm_agent_stream
          │                   └─ 流结束 → _check_stream_safety(full_content)
          │                                 └─ 命中 → 追加 SSE content 提示 → 落库
          └─ stream=False → _generate_tcm_agent
                              └─ _safety_report(TCMOutputState)
                                    ├─ herbs[].name
                                    ├─ prescriptions[].composition[].herb
                                    └─ extract_herb_names(answer)   ← 文本兜底
                              └─ Data 增加 safety_ok / safety_warnings + steps 步骤 + content 提示

其他调用方 / 未来的处方接口
  └─ tcm_validators.validate_tcm_prescription(herbs, syndrome)
        └─ check_herb_compatibility(herbs)
              └─ tcm_safety_engine.validate_herb_combination(herbs)
```

---

## 6. 与「靠提示词校验」的区别

| 维度 | 原来（提示词 / LLM 自检） | 现在（确定性引擎） |
| --- | --- | --- |
| 判定方式 | LLM 阅读"十八反十九畏"文本后自行判断 | 规则表 + 集合/子串匹配，可复现 |
| 结果稳定性 | 随模型、温度、上下文漂移，可能漏判 | 同样输入永远同样输出 |
| 可测试性 | 只能靠人工看回答 | 21 个 unittest，CI 可回归 |
| 别名/炮制名 | 依赖模型理解"生甘草=甘草" | 归一表显式覆盖 111 条写法 |
| 可审计 | 无法说明"为什么拦" | 返回 `rule / pair / basis` 规则依据 |
| 成本 | 占用 prompt token、增加延迟 | 微秒级、零 token |
| 可靠性定位 | 软提醒（模型可能忽略） | 硬约束（结构化字段 + 可见告警，可升级为阻断） |

> 两者是**互补**关系：提示词仍负责"劝导模型不要那样开方"，引擎负责"无论模型怎么答，结果层一定能查出违禁组合并显式告警"。

---

## 7. 如何扩展

1. **加规则**：在 `EIGHTEEN_ANTAGONISMS` / `NINETEEN_INHIBITIONS` 增加 `"规则主体": ["被反/被畏药", ...]`，无需改匹配代码；记得在 `tests/test_safety_engine.py` 增加命中用例。
2. **加别名**：在 `ALIAS_MAP` 增加 `"原始写法": "规范名"`；规范化顺序为「别名 → 剥离炮制前后缀 → 别名」，最多 4 轮。
3. **加过敏原**：在 `ALLERGEN_MAP` 增加 `AllergenRule(type, mode, targets=..., diet_words=..., note=...)`；`mode` 取 `exact/alias/class/none`。
4. **把规则注入提示词**：`get_rules_text()` 输出可直接拼到 system prompt（与 LingYi 一致），实现"提示词劝导 + 引擎兜底"双保险。
5. **从告警升级为阻断**：在 `_generate_tcm_agent` 命中处抛业务异常或返回 `refusal` 结构；`validate_tcm_prescription` 已给出 `is_safe=False`，处方接口可直接返回 400/422。
6. **前端消费**：非流式响应已带 `safety_warnings`；前端可在消息气泡下方渲染红色警示条（本次未改 frontend，按约定留给前端负责人）。
7. **接入用户过敏史**：chat 服务把 `user_profile["allergies"]` 传入后，调用 `validate_allergies(herb_names, allergies)`，把结果合并进 `safety_warnings`（接口已就绪，未在本次接入，因为当前链路传的是空画像）。

---

## 8. 测试与演示

### 8.1 单测（容器内实测通过）

```bash
# 首次运行需把新增/改动文件复制进运行中的容器（仅用于测试，不影响已加载进程）
docker cp backend/app/src/agent/tcm_safety_engine.py zhongyi-backend:/app/app/src/agent/tcm_safety_engine.py
docker cp backend/app/src/agent/tcm_validators.py zhongyi-backend:/app/app/src/agent/tcm_validators.py
docker cp backend/app/src/service/chat_servcie.py zhongyi-backend:/app/app/src/service/chat_servcie.py
docker cp backend/tests zhongyi-backend:/app/tests

docker exec zhongyi-backend /app/.venv/bin/python -m unittest tests.test_safety_engine -v
```

实测结果：

```text
Ran 21 tests in 0.022s
OK
```

覆盖矩阵：

| 类别 | 数量 | 说明 |
| --- | --- | --- |
| 十八反命中 | 18 条边界用例（含 6 个规则主体） | 甘草+甘遂/大戟/海藻/芫花；川乌/附子/草乌/乌头 + 半夏/瓜蒌/贝母/白蔹/白及；藜芦 + 诸参辛芍 |
| 十九畏命中 | 18 条边界用例（覆盖 12 组） | 硫黄+朴硝、水银+砒霜、狼毒+密陀僧、巴豆+牵牛、丁香+郁金、川乌/草乌+犀角、牙硝/芒硝+三棱、官桂/肉桂+石脂、人参+五灵脂 |
| 合法方不误报 | 8 组 | 桂枝汤、麻杏石甘汤、四君子汤、四物汤、二陈汤、四逆汤、瓜蒌薤白半夏汤、黄连解毒汤 |
| 别名归一 | 22 组 + 幂等性 + 剂量/注释 | 生甘草、制川乌、淡附片、白芨、朴硝、硫磺… |
| 处方入口/文本抽取 | 5 项 | `validate_prescription(list/text)`、`extract_herb_names`、violation schema |
| 过敏原 | 5 项 | 同类同源命中、别名命中、无关注放行、结构化输出、食疗提示 |

### 8.2 拦截演示（容器内实测输出）

```text
=== tcm_validators.validate_tcm_prescription(['甘草','甘遂']) ===
is_safe = False
is_compatible = False
incompatible_pairs = [('甘草', '甘遂')]
warnings = ['【甘草】与【甘遂】存在配伍禁忌（十八反：甘草反甘遂）']
all_suggestions = ['请调整处方，避免配伍禁忌药物同用']

=== 合法方（桂枝汤）对照 ===
is_safe = True | warnings = []

=== chat 非流式 safety_warnings ===
safety_ok = False
safety_warnings = ["【生甘草】与【甘遂】存在配伍禁忌（十八反：甘草反甘遂）"]
content 末尾追加提示：
> ⚠️ 安全校验提示（十八反/十九畏）：以下药材组合存在配伍禁忌，请勿照方抓药，请咨询执业中医师调整处方。
> - 【生甘草】与【甘遂】存在配伍禁忌（十八反：甘草反甘遂）

=== 流式收尾校验（模拟 full_content）===
命中: True
追加后全文: 建议：生甘草6g，甘遂1.5g 同煎。
> ⚠️ 安全校验提示（十八反/十九畏）：……
```

---

## 9. 部署与回滚

**生效前提**：本次改动是镜像内源码，运行中的 `zhongyi-backend` 不会热加载。需由负责人统一重建：

```bash
docker compose -f docker-compose.full.yml up -d --build backend
# 或
docker restart zhongyi-backend
```

> `docker cp` 只用于验证/演示，容器重建后会被镜像内容覆盖，不能作为交付方式。

**回滚**（3 个文件，互不依赖 DB）：

1. 删除 `backend/app/src/agent/tcm_safety_engine.py`；
2. 还原 `backend/app/src/agent/tcm_validators.py`（去掉 import 与 `check_herb_compatibility`，恢复原 `validate_tcm_prescription` 实现）；
3. 还原 `backend/app/src/service/chat_servcie.py`（去掉 import、4 个辅助方法、流式一段、非流式 `safety_*` 字段与提示）；
4. 删除 `backend/tests/test_safety_engine.py`（可选）；
5. 重建 backend 容器。

无数据库迁移、无 Docker/Compose 变更、无前端变更，回滚风险低。

---

## 10. 已知限制

1. **文本兜底扫描可能对"讲解性文本"误报**：如回答本身在解释"甘草反甘遂"，`extract_herb_names` 会抽到这对药名并告警。因此该路径**只告警不阻断**（结构化药材校验才是强信号）。
2. **只覆盖配伍禁忌**：不含妊娠禁忌（`tcm_validators.validate_pregnancy_safety` 已有）、毒性/超剂量、十八反十九畏之外的流派禁忌。
3. **过敏原文未接入 chat**：当前非流式链路 `user_profile={}`，过敏原 API 就绪但需上游把过敏史传进来。
4. **resume 流式链路未接入**：`_resume_tcm_agent_stream` 暂未加收尾校验（同文件内可低成本补齐）。
5. 规则表遵循传统歌诀的通行版本，个别流派/教材条目略有出入（如"附子是否属十九畏犀角条"未扩张，保持与 LingYi 表一致）。
6. 单测通过 `importlib` 直接加载引擎文件，因此**不依赖**项目重型依赖；容器内联调则走 `app.src.*` 正常导入路径。
