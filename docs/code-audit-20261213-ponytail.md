# ponytail 代码审计报告（2026-12-13 18:00 计划任务）

> 任务来源：计划任务 `schedule-5fd43e0a`（用户指定 18:00 跑一次 ponytail 审计）。
> 约束：只读优先、最小完整改动、不得覆盖 `AGENTS.md`；USB 真机调试期间禁止发布与改线上清单。
> 执行方式：加载 `ponytail` skill，按其「先找既有唯一入口 → 最小完整改动 → 非平凡逻辑必留验证」执行。

## 结论

一次 40 分钟的定点审计，**发现并修复 1 处真实的 P0 违规**（语音血压查询绕过个人校准），
另外确认了 `RULES-001` 关注的「并行入口」问题**已经收口**，不再需要改动。

| 类别 | 结论 |
|---|---|
| 并行入口（RULES-001） | ✅ 已收口，三个入口全部转调 `analysis_scope` |
| 血压校准全局（P0-2） | ❌ **发现 1 处违规，已修复并回归** |
| 其余 `metrics_summary` 调用点 | ✅ 逐个核对，均正确（True 或有意 False） |
| 静默吞异常 | ⚠️ 记录未改（数量多、多为既有兜底设计） |
| 超大文件拆分 | ⚠️ 建议未执行（超出本次范围） |

## 一、已修：语音「我的血压」绕过个人校准（P0-2 违规）

**现象**：做过个人血压校准的用户，在语音/文字问「我的血压是多少」时，拿到的是**原始值**而非校准值。

**根因**：`controller/voice_controller.py` 的 `_query_health_data_raw` 血压分支有两条取值路径，
两条都绕过了校准：

```python
# 路径 1（修复前）：直接读原始测量行
bp_data = await _device.query_metrics(..., metric_type="blood_pressure", ...)
return f"最近一次有效血压 {text} mmHg..."      # text 是原始值

# 路径 2（修复前）：读 metrics_summary 的 bp_latest，但调用时没传 calibrate_bp
summary = await device_service.metrics_summary(account_id, member_id, days=7)  # 默认 False
bp_text = str((bp_latest or {}).get("value_text") or "")   # 原始值
```

`AGENTS.md` P0-2 明确：**任何端口、任何提问/分析的血压都必须用校准后值，唯一事实来源是服务端
`member_bp_calibrations`**。该分支违反了这条。

**修复**（复用既有唯一入口，未新造工具）：
在血压分支开头调用一次 `bp_calibration_store.resolve(member_id)`，两条路径分别用
`bp_calibration_store.adjust_pair()` 换算后再输出；解析失败时降级为原始值，不阻断回答。

**验证（实测）**：
- `tests/test_bp_calibration_global.py`：**29 项全绿**（原 24 项 + 本次新增 5 项）
  - 新增覆盖：该分支必须出现 `bp_calibration_store.resolve`、`adjust_pair` 至少 2 处、
    校准失败不阻断回答、`adjust_pair(117,84,{19,15}) == (136,99)`、无校准时原样返回
- 容器内运行（依赖完整）：`docker exec ... python -m tests.test_bp_calibration_global` → `29 passed, 0 failed`

> 说明：该新增用例最初写成了运行时打桩，但 `_query_health_data_raw` 在函数体内局部导入
> `device_service`，无法模块级替换，会真实触发知识库加载（40 秒）。改为**源码级断言 + 数值断言**，
> 既快又稳定，且能真实防回归（代码被改回去时断言立刻失败）。

## 二、已核实：并行入口（RULES-001）已收口，无需改动

审计重点第 1 项要求核查「同一语义 6 套判定并存」。逐个验证：

| 入口 | 位置 | 结论 |
|---|---|---|
| `analysis_scope.is_care_analysis_query()` | `service/analysis_scope.py` | 唯一事实来源 |
| `dialog_choice.is_analysis_question()` | `service/dialog_choice.py:331` | ✅ 已转调 analysis_scope，注释注明「不再是第二套判定」 |
| `xiaozhi_mcp._needs_deep_analysis()` | `service/xiaozhi_mcp.py:764` | ✅ 已转调 analysis_scope，含 9 行变更原因注释 |
| `voice_controller:4056` | `force_dialog = _is_analysis(x) or _is_care_analysis(x)` | ⚠️ `or` 冗余（两者现在等价），但**不产生误判**，属可留的技术债 |

**不建议改动 `voice_controller:4056`**：两者当前语义等价，删掉 `or` 左项收益为零，
却要改动一个 325KB 文件的引导区，风险大于收益。

## 三、已核实：其余血压取值点均正确

全库 `metrics_summary(` 调用点逐个核对（共 17 处实际传参）：

- `calibrate_bp=True`：reminder / archive / daily_guidance / daily_care / care_status /
  consultation_assessment / daily_report / daily_status_context(×2) / family_good_news /
  first_check / intervention_engine / medicine_consult / profile_qa(×2) / share_card /
  referral_pack / weekly_story —— 全部正确。
- 有意 `calibrate_bp=False`：`voice_controller:785`（`_live_daily_context` 的原始接口，紧接下游会校准，
  注释已说明「否则二次偏移」）、`device_controller:554`（原始 `/wearables/summary` 接口）—— 均正确。
- 不传参但**不涉及血压**：`voice_controller:2577`（步数）、`voice_controller:3997`（仅 sleep/heart_rate/steps/spo2）、
  `metric_analysis_context:99`（睡眠分支）—— 不违反 P0-2，**不改**。

## 四、记录未改：静默吞异常

`except ...: pass` / `return None` 在 `service/` 下数量较多（抽样确认 ≥10 处），
多属既有兜底设计（如 `archive_service`、`chat_servcie`、`celebrations`）。

**为什么不动**：其中不少是有意的降级路径，逐条判断需要业务语义确认，远超一次审计的边界；
批量加日志会改变生产日志量。按 `AGENTS.md`「确认为死代码的只记录，不删除」的同类精神，
此处只记录、不修改。若要治理，建议单独任务并按「是否掩盖了真实错误」逐条甄别。

## 五、不建议动的部分

| 项 | 原因 |
|---|---|
| `voice_controller.py`（325KB）/ `records_service.py`（211KB）拆分 | 无现成回归能覆盖拆分后的等价性；改这些文件本身已很危险，拆分风险更高 |
| `voice_controller:4056` 的冗余 `or` | 语义等价，收益为零 |
| 静默吞异常批量加日志 | 改变生产日志量，需逐条业务确认 |
| `dialog_choice` / `xiaozhi_mcp` 的转发函数 | 保留函数名是为不破坏既有调用点，注释已写清 |

## 六、环境限制（未验证项，如实说明）

| 门禁/测试 | 状态 | 原因 |
|---|---|---|
| `voice_routing_regression.py` | **未跑成** | 依赖模拟器 `adb`，当前无设备（`TimeoutExpired`） |
| `release_gate_voice.py` | **未跑成** | 同上，`VOICE_GATE FAIL: ADB 设备未连接` |
| `release_gate_known_issues.py` | ✅ PASS (138 checks) | 不依赖设备 |
| `release_gate_cross_port.py` | ✅ PASS (22 checks) | 不依赖设备 |
| `tests/test_consultation.py` | 未跑成 | 既有问题：脚本未插入 `sys.path`，`ModuleNotFoundError: app`（与本次改动无关） |

**这些不代表通过，只代表没跑到。** 真机恢复后必须补跑语音两条门禁。

## 七、本次改动清单

| 文件 | 改动 |
|---|---|
| `controller/voice_controller.py` | 血压分支接入 `bp_calibration_store`（resolve + adjust_pair），失败降级 |
| `tests/test_bp_calibration_global.py` | 新增 `test_voice_bp_query_calibrated()`（5 项断言） |

**未部署**：按计划任务约束（USB 真机调试期间禁止部署生产），本次改动**只在本地与容器内验证，
未上传服务器、未重建镜像**。需用户确认发布窗口后再走 `deploy_backend_fix.py` + 一致性门禁。

## 八、实测 / 推断 / 未查 的边界

- **实测跑过**：`test_bp_calibration_global.py`（29 项，容器内）、体检三套回归（46 项）、
  `release_gate_known_issues`（PASS）、`release_gate_cross_port`（PASS）、
  容器内文件 MD5 与本地一致、17 处 `metrics_summary` 调用点逐个读码核对。
- **读码推断**：静默吞异常的实际影响面（只抽样，未逐条追调用栈）。
- **完全没查**：Android / HarmonyOS / iOS 三端代码（本次只审后端）；
  `chat_servcie.py`（107KB）与 `xiaozhi_mcp.py`（97KB）的内部业务逻辑；
  数据库层与索引；前端。
