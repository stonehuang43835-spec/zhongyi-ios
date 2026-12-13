# 血压个人校准全局生效（2026-12-12）

> 用户强制规则：“任何端口，任何提问或者分析，如果血压是经过了校准，那么必须按照校准后的值进行回复与分析，不要直接读取穿戴设备的值。”

## 1. 问题

校准偏移原先只存在手机 `SharedPreferences`（`BpCalibrationStore`），且只有手机语音请求会带
`bp_calibration` 参数。结果同一个人在不同端口拿到完全不同的数字：

| 端口 | 修复前 | 说明 |
|---|---|---|
| Android App | 138/90 | 本地校准叠加 |
| ESP 小智官方 MCP | **103/72** | `drill_down` 直出原始 `value_text` |
| 分析上下文（喂大模型） | **原始值** | `metric_analysis_context` 用原始单值算平均/最高/最低 |
| 康养准则/综合评估/健康概览/首检/周报 | **原始值** | 15 处 `metrics_summary` 未套校准 |
| 服务端 `member_bp_calibrations` | 有记录（+35/+18） | 但手机端从不 PUT，靠早期手工写入 |

## 2. 修复

### 2.1 统一工具（`service/bp_calibration_store.py`）

```
offsets / has_calibration / adjust_pair
calibrate_labeled_text   # 只改「血压 115/83」，不动日期/化验值
calibrate_bare_bp_text   # 调用方确认该段只含穿戴血压时用
calibration_note         # 给大模型的「已校准」说明
apply_to_types / apply_to_bp_latest
resolve(member_id, client_value)   # 客户端传了用客户端的，否则读服务端
load_calibration_cached(60s) / invalidate_cache
```

### 2.2 数据链

- `metric_drilldown.drill_down`：血压最新/最高/最低/平均/趋势统一套校准（**所有端口**的取数入口）。
- `device_service.metrics_summary(..., calibrate_bp=True)`：分析链路统一叠加；
  **默认 False**，原始数据接口（`/devices/.../wearables`、客户端自校准展示）保持原值，避免二次叠加。
- 15 处分析/播报调用点全部改传 `calibrate_bp=True`：康养准则、AI 今日行动、综合评估、健康概览、
  首检、周报、分享卡、转诊包、用药咨询、家庭好消息、干预引擎、提醒、每日关怀、每日汇总、状态上下文。
- `metric_analysis_context`：血压分支改为按**校准后的收缩/舒张对**渲染最新/平均/最高/最低，
  并追加校准说明；只补说明、不二次偏移。
- `voice_controller._live_daily_context`：未传 `bp_calibration` 时自动读服务端校准。

### 2.3 客户端同步

`BpCalibrationStore.syncToServer()`：保存/清除校准立即 PUT
`/api/v1/records/members/{id}/bp-calibration`；`MainActivity.onResume` 在**已校准**时补同步
（没校准时不上传 0/0，避免覆盖服务端已有偏移）。换机/重装/多端登录后 ESP 也能用同一偏移。

## 3. 生产验证（黄磊 member `8830ddb9-…`，服务端校准 +35/+18，原始最新 103/72）

```
[mcp] 我的血压是多少        -> 最近一次血压 138/90 mmHg（12-11 11:06）
[mcp] 今天最高血压是多少    -> 血压最高 161/108 mmHg（12-10 08:25），共 200 条记录
[mcp] 我这几天血压趋势      -> 12-11 均150/101；12-10 均152/102；12-09 均148/100
[voice] 我的血压是多少      -> 最近一次有效血压 138/90（校准后）
[analysis-ctx] 最新 138/90；近7天平均 151/101；最高 161/108；最低 131/84
              +（以上血压为个人校准后数值：叠加 收缩压 +35、舒张压 +18）
[summary raw] 103/72   （原始接口保持原值）
[summary cal] 138/90 calibrated=True
```

单测：`zhongyi-agentic/backend/tests/test_bp_calibration_global.py` → **24/24 PASS**
（含“日期 12/11 与分数 5/6 不得被当血压改写”“无校准必须回落原始值”等负向用例）。

## 4. 部署记录

- 后端重建：`_scratch/deploy_backend_fix.py --files …`（20 个文件，含上述 16 个调用点）
- **`zhongyi-xiaozhi-mcp` 必须 `--force-recreate`**：它的代码烘在镜像里（只挂 `uploads`/`data`），
  仅 `docker restart` 不会加载新代码。这是本次一开始 MCP 仍返回 103/72 的原因。
- 生产 `health=200`、`plans=200`、`xiaozhi_mcp_healthcheck: ok endpoints=2779051,2813568`。

## 5. 关联

- 登记册：`docs/ISSUE_REGISTER.json` → `BP-001`
- 规则来源：`AGENTS.md`（本项目）“血压个人校准必须全局生效”
