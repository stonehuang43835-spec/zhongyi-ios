# 心理陪伴知识库（内置说明）

> 目的：让小安在康养对话中更懂情绪、更会接话，而不是给用户贴心理标签或操控用户。
> 本知识库只用于沟通方式与支持性陪伴，不做心理诊断、不替代心理治疗/精神科医生。

## 内置框架

| 框架 | 用于 | 核心做法 | 不做什么 |
|---|---|---|---|
| 以人为中心（Rogers） | 委屈、孤独、没人理解 | 先复述感受，确认最在意什么，一次一个开放问题 | 不急着讲道理、不评判 |
| 动机式访谈 OARS | 想改变但没动力、运动/用药/复查 | 开放问题、肯定、反映、总结；尊重自主 | 不命令、不羞辱、不恐吓 |
| 自我决定理论 | 被子女管、想自己做主 | 给选择、拆小步骤、保持联结 | 不用“为你好”压过用户 |
| 情绪确认 | 害怕、焦虑、睡不着 | 先承认情绪有原因，再谈事实 | 不说“这有什么好怕的” |
| 行为激活 | 低落、不想动 | 5–10 分钟可完成的小行动 | 不把没做到归因于意志力 |
| 社会情绪选择理论 | 年龄、退休、朋友减少 | 尊重其重视的关系与当下意义 | 不把年龄等同于无能 |
| 回忆/生命回顾 | 以前、老家、孩子小时候 | 听具体场景，问当时的感受与价值 | 不争辩无关细节 |
| 哀伤陪伴 | 丧偶、亲人离世 | 允许反复、沉默和仪式感 | 不催“走出来” |
| 社会连接 | 孤独、闷、不想出门 | 低门槛、小而持续的连接 | 不强迫社交 |
| 轻量 CBT 思路 | “总是/肯定/完了”等想法 | 区分事实/想法/情绪/行动 | 不争对错、不做治疗承诺 |

## 安全边界

- 出现自伤/自杀/伤人、被虐待、走失、急症：停止心理分析，优先安全、120/110、联系家人。
- 不诊断抑郁/焦虑/痴呆，不承诺治愈。
- 不利用依恋、内疚、恐吓或“只有我懂你”让用户依赖。
- 记忆仅用于自然个性化，可清除；不猜测隐私。
- 危机与心理支持文案与安全闸门并发时，安全闸门优先。

## 参考来源

- WHO, *Mental health of older adults* (2026): https://www.who.int/news-room/fact-sheets/detail/mental-health-of-older-adults
- CDC STEADI, Motivational Interviewing vignette transcript: https://www.cdc.gov/steadi/videos/stand-steadi/STEADI_video-vignettes_Motivational-Interviewing_Transcript_A.pdf
- APA, Depression / CBT topic pages: https://www.apa.org/topics/depression , https://www.apa.org/topics/cognitive-behavioral-therapy
- Self-Determination Theory: https://selfdeterminationtheory.org/
- Socioemotional selectivity theory (APA PsycNet): https://psycnet.apa.org/doiLanding?doi=10.1037%2Fpag0000856
- NCBI Bookshelf, person-centered therapy overview: https://www.ncbi.nlm.nih.gov/books/NBK559058/

## 代码位置

- 知识卡：`zhongyi-agentic/backend/app/src/knowledge/psychology_companion.json`
- 选择/注入：`zhongyi-agentic/backend/app/src/service/psychology_companion.py`
- 注入点：`voice_controller._with_companion_memory`、`/voice/companion/stream` 的 profile prompt
- 生产实测（2026-11-29）：“我最近很孤独，没人跟我说话” → “听起来你最近很想有人陪着说说话。此刻你更希望我陪你聊聊，还是一起想个容易做到的联系办法？”
