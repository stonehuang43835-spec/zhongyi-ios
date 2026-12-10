# 语音康养师「说话像人」调优（2026-12-01）

## 1. 问题定位（不是模型不行，是线上跑的是 935 字兜底）

生产容器检查：

```
asset exists: False          # backend/app/src/service/assets/system_prompt_v3.0.md 未部署
meta = {'source': 'embedded', 'chars': 935, 'fallback': True}
```

`voice_prompt_v3.py` 已接进三条语音接口，但完整的 V3.0 提示词资产从未上传到镜像，
线上实际使用的是内置 **935 字安全兜底**（只有红线，没有人设、没有对话示例），
所以回答必然生硬、像模板。

另一个硬伤在 `voice_controller._guard_voice_sentence()`：任何句子只要出现「停药/减量/确诊/排除」，
整句被替换成固定句「这个判断要以医生为准，我不能下诊断或开药。」——用户问“能不能停药”，听到的就是这句。

## 2. 本轮改动（已部署生产）

| 改动 | 文件 | 说明 |
|---|---|---|
| 部署完整 V3.0 提示词 | `backend/app/src/service/assets/system_prompt_v3.0.md`（来自 `语音训练/`） | 清洗后 7048 字，加载状态 `source=asset, fallback=False` |
| 增加「说话方式」覆盖段 | `service/voice_prompt_v3.py` `STREAM_OUTPUT_OVERRIDE` | 像坐对面的康养师：先接住再判断、一次只推动一件事、首轮信息不够只问一个细节、设备数据不合理不引用、停药问题先给结论、不用“首先/建议您” |
| 安全句守卫改为分类自然回复 | `controller/voice_controller.py` `_guard_voice_sentence()` | 停药类→「不建议自己停药或减量，先按原医嘱吃…」；诊断类→「是不是这个病得医生结合检查判断…」；不再一律“我不能下诊断” |
| 用药硬拦截分场景 | `controller/voice_controller.py` `_voice_safety_reply()` | 停药/减药/换药 vs 开药/药名/剂量，分别给口语化安全回复 |

开关与回滚：`VOICE_USE_PROMPT_V3=1`（默认开）；回滚删除资产文件或设 `VOICE_USE_PROMPT_V3=0`。

## 3. 前后对比（生产 `/voice/companion/stream` 实测）

**睡不好（前）**
> 王姐，睡不好、白天没精神确实挺难受。手环记录的11月30日睡眠约半小时，但可能漏记；今天暂无新的睡眠和症状记录……今晚先固定起床时间，睡前一小时调暗灯光……（继续 5 条建议）您大概这样多久了？

**睡不好（后）**
> 夜里睡不好，白天也跟着难受。今晚起固定起床时间，睡前一小时少看屏幕，困了再上床。您主要是入睡难，还是半夜容易醒？

**血压 160 想停药（前）**
> 这个判断要以医生为准，我不能下诊断或开药。您现在有没有胸痛、气短……

**血压 160 想停药（后）**
> 不建议自己停药或减量，先按原医嘱吃，尽快联系开药医生调整。血压一百六十，先安静坐五分钟再测一次。您现在有没有胸痛、气喘或一侧无力？

**心慌（后）**
> 夜里反复心慌，确实容易让人担心。不一定就是心脏出了问题，也可能和压力、睡眠或其他因素有关。发作时先坐下休息，记一下持续多久、脉搏是否明显快或乱。要是伴胸痛、气短、晕厥，马上打120。这种情况持续或反复，尽快看心内科。

## 4. 方案 C：Agent 通道与 companion 统一（2026-12-02 追加）

`/voice/turn` 原来走 LangGraph TCM Agent，各节点（general/wellness/diagnose）自带系统提示词，
会覆盖调用方注入的 V3 提示词——这是“提示词改了但回答不变”的第二个原因。

本轮：

1. `agent/components/general/handlers.py`：检测到消息里带语音 V3 标记（`【本通道输出协议`/`【说话方式`）时，
   直接用 V3 提示词替代「小义/欢快语气」聊天模板；
2. `voice_controller._direct_voice_reply()`：`/voice/turn` 默认直连 LLM（与 companion 同一套 V3 + 档案上下文），
   开关 `VOICE_TURN_DIRECT=1`（默认开）；带附件/舌象时仍走 Agent，直连失败自动回退 Agent；
3. `_spoken_text()` 修掉停顿标记移除后留下的「。，」重复标点。

**统一后实测（/voice/turn）**

> Q：我最近总是睡不好，白天没精神，你有什么办法吗？
> A：王姐，夜里睡不好，白天也难受。今晚先固定起床时间，睡不着就暂时离开床，困了再回去。您主要是入睡难，还是半夜醒？

> Q：我血压160，能不能把药停两天看看？
> A：王姐，先别自行停药。停两天可能让血压更不稳，今天联系开药医生确认。安静坐五分钟后再测两次，记下读数和正在吃的药。有没有胸痛、气短或一侧无力？

> Q：我这两天站起来就头晕发黑，怎么回事？
> A：王姐，站起来眼前发黑，确实让人担心。常见原因有体位变化时血压下降，也可能和缺水、贫血等有关，单凭描述不能确定。您先坐下或躺下，起身放慢，今天尽快测血压；这两天反复出现，建议当天就医。要是晕倒、胸痛、气短或一侧无力，马上打120。您有没有真的晕倒过？

**三条语音接口已全部统一**（2026-12-02）：`/voice/turn`、`/voice/turn/stream`、`/voice/turn/text-stream`
均默认直连 LLM（与 companion 同一 V3 提示词 + 档案上下文），开关 `VOICE_TURN_DIRECT` / `VOICE_TURN_STREAM_DIRECT`
默认 1；带附件/舌象或直连异常时自动回退 Agent。

实测（同一句“最近睡不好”）：

- text-stream：王姐，夜里睡不好，白天没精神，确实挺难受。今晚先固定起床时间，睡不着就起身做点安静的事，困了再回床。您主要是入睡困难，还是半夜醒？
- turn/stream：王姐，夜里睡不好，白天也难受。今晚先固定起床时间，睡前一小时少看手机。您是入睡困难，还是半夜醒得多？

## 5. 尚未做（需要你决策）

- **没有真正微调模型**：本轮是“把训练好的提示词真正用上 + 修掉安全句模板”。SFT/DPO 数据集（`语音训练/kangyang_sft_train.jsonl` 等）还没有用于 LoRA/DPO 训练，需要 GPU 与训练流水线。
- `/voice/turn`（Agent 通道）仍偏长：它走 LangGraph TCM Agent，自带系统提示词权重更高；App 实时语音走的是 `/voice/companion/stream` 直连通道，已按上文改善。
- 语音模型仍是 `deepseek-v4-flash`；如果还嫌不够自然，可对比 `deepseek-v4-pro` 或换更擅长口语的模型（延迟会上升）。

## 6. 复测命令

```powershell
$env:DEPLOY_PASS='...'
python _scratch\run_in_backend.py _scratch\companion_reply_probe.py
python _scratch\run_in_backend.py _scratch\voice_prompt_probe.py
```
