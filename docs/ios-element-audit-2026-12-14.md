# iOS ≡ Android 逐页元素比对（2026-12-14 第七轮）

> 此前所有「一致性」验证都是**人眼看截图**。
> 本文记录第一次**机器可算**的逐页比对，以及它发现的真实功能差距。

---

## 一、方法：为什么用可访问性树而不是截图

| 手段 | 可机器比对 | 准确度 | 覆盖速度 |
|---|---|---|---|
| 读源码猜文案 | 部分 | 低（不知道运行时真渲染了什么） | 慢 |
| 人眼看截图 | ❌ | 中（会漏、会看错） | 极慢 |
| **可访问性树（XCUITest）** | ✅ | **高（就是真实渲染的元素）** | **快** |

新增 `ElementDumpTests.swift`：用 `-demoSession -demoRoute <route>` 启动每一页，
把整棵可访问性树里的非空 `label` 打成 `ELEM|route|type|label` 行，
CI 收集到 `ci-shots/elements.log` 回传。

本地脚本 `_scratch/audit_page_elements.py`：
1. 从 Android Java 源码抽用户可见文案（`setText("…")`、`NativeUi.*("…")`、中英文字面量）；
2. 噪音过滤（协议串、拼接模板 `+ var +`、代码标识符、`multipart` 等）；
3. 与 iOS 元素清单做**双向包含**比对（容忍 iOS 把两句合成一句）；
4. 输出每页「Android 文案数 / iOS 元素数 / 缺失数 / 覆盖率」。

---

## 二、第一次比对结果（真实数据）

```text
route                     iOS元素    And文案       缺失       覆盖
--------------------------------------------------------------
anomaly                      10        8        2    75.0%
background                   15       24       18    25.0%
capabilityprobe              12       21       20     4.8%
coachconsultations            9       26       13    50.0%
coachescalations              8       58       52    10.3%
coachprofile                  8       67       63     6.0%
coachworkbench               29       34       17    50.0%
elderlocationhome            12        9        1    88.9%
familycare                    8       19       13    31.6%
medication                   12       34       24    29.4%
otherservices                55       37        8    78.4%
userescalation               10       17        9    47.1%
wakephrase                   10       17       10    41.2%
wearable                     31      290      237    18.3%
--------------------------------------------------------------
合计                          229      661      487    26.3%
```

**这个 26.3% 必须谨慎解读**，原因有三：

1. **Android 文案统计含运行时提示**（「正在加载…」「网络请求失败」「重试」等），
   这些在 iOS 里存在但当前状态没触发，不渲染 → 被算成缺失；
2. **iOS 一句话合并了 Android 两句**时，双向包含能匹配上，但句式不同时会漏；
3. **`wearable` 的 290 条**明显偏高 —— 该文件 2946 行，含大量埋点/日志字符串被误抽。

因此本数字**不能当作「一致性 26.3%」**，只能当作**缺口线索的来源**。

---

## 三、抽样核实：找到了一个真实的功能缺失

抽 `coachprofile` 看详情（覆盖率 6.0%），发现 Android 有 67 条文案，其中包含：

```
擅长领域
资质证书
服务案例
认证材料
从业经历
荣誉
提交认证前请至少填写一条从业经历
提交认证前请至少填写一条荣誉
机构|职位|开始|结束|说明
标题|摘要|结果
```

**核实 Android 源码**（`CoachProfileActivity.java`）：

```java
private EditText etName, etPhone, etCity, etYears,
                 etSpecialties, etIntro,
                 etExperience, etAwards, etCases;   // ← 共 9 个字段
```

**iOS 原实现只有 5 个**：姓名、擅长方向、从业年限、手机号、简介。

**确实缺 4 个**：`city`（城市）、`experience`（从业经历）、
`awards`（荣誉）、`cases`（服务案例）。后三者是**结构化多行输入**，
Android 用 `joinExperience/joinAwards/joinCases` 序列化成
`机构|职位|开始|结束|说明` 这样的行格式，提交时再 `parse*` 回对象数组。

**这是真实的功能差距，不是误报。**

---

## 四、修复

1. **UI**：新增 4 个输入项（城市单行 + 三项多行结构化）；
2. **Model**：新增 `city/experience/awards/cases` 四个 `@Published`；
3. **读**：`load()` 字段名同步修正为后端真实字段
   （`specialties` 数组 / `years_experience` / `introduction` / `city`），
   并用 `joinRows` 把对象数组还原成多行文本；
4. **写**：`profileBody` 增加 `city/experience/awards/cases`，
   用 `parseRows` 把多行文本解析回对象数组；
5. **L10n**：新增 8 个 key（4 个字段名 + 4 个 hint），10 语言齐全。

---

## 五、另一个必须承认的问题

`load()` 里原本读的是 `profile.str("specialty")` / `profile.integer("years")` /
`profile.str("bio")` —— **这些字段后端根本不返回**。
也就是说：**康养师打开「我的资料」时，擅长方向、从业年限、简介一直是空的**，
即使数据库里有值。这与上一轮修掉的「保存静默失效」是同一类问题的另一半
（保存写错字段 + 读取读错字段）。

> 上一轮我只修了「写」，没修「读」。本轮逐页比对才把它暴露出来。

---

## 六、诚实声明

- ✅ **建立了可机器比对的逐页元素审计方法**（首次）
- ✅ **从中发现并修复了 1 个真实功能缺失**（4 个字段）+ 1 个读取字段名错误
- ⚠️ **26.3% 这个数字不能当作一致性指标** —— 它含大量「未触发状态」与「误抽噪音」
- ❌ 只覆盖 **14 个页面**（70 个页面里）；其余页面未采集
- ❌ 仍未做**布局层面**（区块顺序、间距、字号）的与 Android 对照

**下一步**：把 Android 文案抽取做精细（排除运行时提示与日志），
再来一轮才能得到有意义的覆盖率数字。
