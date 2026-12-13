# 分析类问答全部失效：跨文件部署不完整（2026-12-13）

> 用户报障：「查查改了哪里，一致回答中，没声音了，又出现老毛病」
>
> 登记册：`ESP-035`

## 0. 结论：不是设备毛病，是我部署漏了一个文件

**`on_sentence` 这个改动涉及两个文件，当时只部署了调用方，被调方还是旧版。**

## 1. MCP 日志抓到的明确异常

```log
care_mode=C q=今天感觉眼睛有点疼，是什么原因，该怎么办？
analysis -> detailed dialog q=今天感觉眼睛有点疼，是什么原因，该怎么办？

WARNING analysis detect failed: answer_through_dialog()
        got an unexpected keyword argument 'on_sentence'      ← 就在这里炸

INFO preanswer q=... type=(空)                                ← preanswer 也空
INFO plain query, no model path q=...                         ← 掉回普通查询
tools/call key=2779051 ms=3359                                ← 3.4 秒空答
```

第二句同样：

```log
q=眼睛疼是什么原因，怎么缓解？
WARNING analysis detect failed: ... unexpected keyword argument 'on_sentence'
plain query, no model path
tools/call ms=78                                              ← 78 毫秒就打发了
```

**「一直回答中没声音」= 后端 3.4 秒返回了一个没有实质内容的答复。**

## 2. 根因：容器内四个位置代码不一致

```
宿主机 /opt/.../dialog_voice_bridge.py     on_sentence 出现 0 次   ← 旧版
backend 容器                               0 次                    ← 旧版
xiaozhi-mcp 容器                           0 次                    ← 旧版
worker 容器                                0 次                    ← 旧版
xiaozhi_mcp.py                             3 次                    ← 新版（会传 on_sentence=）
```

**调用方传了被调方不认识的参数。**

`on_sentence` 是 2026-12-13 为压 ESP 首帧延迟新加的**逐句流式回调**：
模型每吐满一句就回调，网关立刻合成音频下发，不用等整段生成完。

这个改动**同时涉及两个文件**：

| 文件 | 角色 | 改动 |
|---|---|---|
| `xiaozhi_mcp.py` | 调用方 | `_answer_dialog_choice(..., on_sentence=)` 并透传 |
| `dialog_voice_bridge.py` | 被调方 | `answer_through_dialog(..., on_sentence=None)` + `_stream_answer` |

当时只部署了前者。

## 3. 为什么影响这么大

```python
try:
    dialog = await answer_through_dialog(..., on_sentence=...)
except Exception as exc:          # noqa: BLE001
    logger.warning("[xiaozhi-mcp] analysis detect failed: %s", exc)
```

`TypeError` 被宽泛的 `except Exception` 吞掉，**没有任何 fallback**，
于是流程继续往下走到 `plain query, no model path` —— 即：

- 不查康养知识库
- 不查个人档案/化验
- 不进大模型

**所有分析类问题（含"眼睛疼是什么原因""帮我分析化验结果"）全部退化。**
这也是为什么你觉得"又出现老毛病"——表现上确实和以前的"查不到/没声音"一样，
但根因完全不同。

## 4. 修复

| # | 动作 |
|---|---|
| ① | 部署 `dialog_voice_bridge.py`（本地已是正确版，13 处 `on_sentence`）到 backend + worker |
| ② | 重建 `zhongyi-xiaozhi-mcp`（不在 compose，必须 `docker run`） |
| ③ | 校验四处计数一致 |

修复后：

```
宿主机 13 / backend 13 / xiaozhi-mcp 13 / worker 13   ← 全部一致
```

## 5. 验证（12/12 PASS）

```
传 on_sentence 不再 TypeError
逐句回调生效：19 句
「眼睛疼是什么原因」6948ms  630 字 深度回答（原 78ms 空答）
「眼睛疼怎么缓解」  8894ms  693 字
「分析我的化验结果」6868ms  679 字
全部无「没查到/查不到/看不到」
```

实际回答节选：

> 【结论】黄叔叔，您这个眼睛疼，最可能是用眼过度加上睡眠不足引起的眼表干涩疲劳，
> 不是急症，但今天得让眼睛歇…

## 6. 已固化的规则（这次教训最值钱）

### 6.1 跨文件改动必须整组部署

**新增/修改函数签名时，调用方与被调方必须在同一次部署里更新。**
`on_sentence` 这种"调用方传参 + 被调方接收"的改动，只部署一半必然 `TypeError`。

**部署后必须校验一致性**（不能只看"部署脚本成功"）：

```powershell
python _scratch\check_on_sentence_sync.py     # 四处计数必须一致
```

### 6.2 ESP 侧改动要查四处，不是两处

```
宿主机文件 / backend 容器 / worker 容器 / zhongyi-xiaozhi-mcp 容器
```

`zhongyi-xiaozhi-mcp` 不在 compose 里，**每次都要单独重建**（ESP-028 的教训）。

### 6.3 宽泛 except 必须有兜底

```python
except Exception as exc:
    logger.warning(...)     # ← 只记日志，然后继续往下走
```

这种写法会把"签名不匹配"这种**本该立刻暴露的编程错误**降级成"静默退化"。
新增此类 catch 时，应至少给出**确定性兜底回答**，而不是掉进下一层普通查询。

### 6.4 分析类失效的排查顺序

1. 先看 MCP 日志有没有 `analysis detect failed` / `TypeError`
2. 再看 `plain query, no model path` —— 出现它说明分析链路已被跳过
3. 最后才怀疑模型本身
