# ESP 个人信息 / 今日首检「查不到」根因与修复（2026-12-12）

> 用户反馈：「ESP 端仍然说找不到个人信息，问他我今年年龄，这个问题之前都 OK 的」
> 「今日首检也查不到，具体还有多少类似个人信息、今日首检等一样查不到呢，我不知道，麻烦你全面核实」
> 「今日首检路径是：我的-常用工具-今日首检」
>
> 登记册：`ESP-028`

## 0. 结论先说

**三个独立原因叠加**，其中第一个是致命的、也是"之前 OK 后来说不知道"的真正解释：

| # | 原因 | 影响 |
|---|---|---|
| ① | **MCP 容器跑的是旧代码副本** | 容器内**根本没有 `identity_answer.py`**；此前所有身份/档案修复只进 backend/worker，ESP 链路从未更新 |
| ② | 身份问法覆盖不足 | 小智模型会改写加「年龄」+ 后缀「我的个人档案信息」，旧正则漏匹配，且被裸「档案」正则劫持 |
| ③ | 首检问法被动作句误排除 | 「今天做首检了**吗**」命中「做首检」被判动作句 → 直答空 |

## 1. 根因①：MCP 容器是旧代码副本（决定性）

`zhongyi-xiaozhi-mcp` **不在 `docker-compose.full.yml` 里**，是 2026-12-12 04:03 用
`docker run` 单独起的容器。容器内是**创建那一刻的代码副本**：

```bash
$ docker exec zhongyi-xiaozhi-mcp ls /app/app/src/service/identity_answer.py
ls: cannot access '.../identity_answer.py': No such file or directory   ← 文件根本不存在

$ docker exec zhongyi-backend ls /app/app/src/service/identity_answer.py
-rw-r--r-- 1 root root 8987 ... identity_answer.py                      ← backend 有
```

**这解释了为什么「之前都 OK，后来又不行」**：
我此前每一轮修复都用 `deploy_backend_fix.py --services backend worker`，
backend 和 worker 都更新了（所以手机端/Web 正常），
但 **ESP 的问答全部走 `zhongyi-xiaozhi-mcp` 这个容器**，它一直跑着 04:03 的旧代码。

### 修复

`_scratch/rebuild_mcp_container.py`：复用原容器的 image / cmd / env / network / binds / restart
重建容器（不能简单 `restart`，`restart` 不会换代码；也不能 `docker run` 少参数，会丢 MQTT/DB 配置）。

重建后校验：

```
zhongyi-xiaozhi-mcp Up 12 seconds
-rw-r--r-- 1 root root 8987 Dec 12 10:25 /app/app/src/service/identity_answer.py
```

### 已写入流程规则

> **`zhongyi-xiaozhi-mcp` 是独立容器，任何改动 `service/*.py` 的修复，
> 除 backend/worker 外必须同步重建该容器，否则 ESP 端等于没修。**

## 2. 根因②：身份问法覆盖不足

### 真机日志证据（`docker logs zhongyi-xiaozhi-mcp`）

```
q=我今年年龄多大呀？我的个人档案信息
→ preanswer type=health_archive len=55      ← 答的是"档案"，不是年龄
```

小智官方大模型会把用户原话**改写并追加上下文后缀**，实际到达后端的是长句。

### 两层缺陷

1. `IDENTITY_PATTERNS` 只有「我今年多大 / 我今年几岁」，
   中间插了「**年龄**」二字就漏匹配 → `identity=False`；
2. `_ARCHIVE_QUERY_PATTERNS = "(我的.{0,8}(体检|检查|报告|档案)|...)"` 含**裸「档案」**，
   任何带「我的个人档案信息」的长句都被判成档案查询，把身份问题吃掉。

### 修复

**身份模式**补全（并覆盖「我的 → 个人信息」每一项）：

| 项目 | 覆盖问法 |
|---|---|
| 年龄 | 我今年年龄多大 / 我年龄多大 / 年龄多大 / 我今年多大了 |
| 姓名 | 我叫什么名字 / 我叫啥 / 我是谁 / 我姓什么 |
| 性别 | 我是男的女的 / 我的性别 / 我是女的 |
| 生日 | 我的出生日期 / 我的生日 / 我哪年生的 |
| 住址 | 我家住在哪里 / 我的住址 / 我的城市 / 我住哪里 |
| 身高体重 | 我的身高体重 / 我多高 / 我多重 |
| 手机号 | 我的手机号 / 我的电话 / 我的联系方式 |

`render_identity` 逐项渲染，缺数据时说清「哪一项没填 + 去哪补」，不编造。

**档案正则收紧**（裸「档案」不再命中）：

```python
_ARCHIVE_QUERY_PATTERNS = re.compile(
    r"((我的|查看|看看)(体检|检查)(记录|报告|结果)|最近一次体检|体检报告|检查报告|我的检查记录)"
)
```

## 3. 根因③：首检问法被动作句误排除

`_FIRST_CHECK_PATTERNS` 只认「首检」二字，而：

```python
_FIRST_CHECK_ACTION_PATTERNS = re.compile(r"(做首检|开始首检|...)")   # 旧
```

「今天做首检了**吗**」命中「做首检」→ 被当成"要去做首检"的动作句 → 直答空。

但用户实际路径是 **「我的 → 常用工具 → 今日首检」**（查看记录），不是要现在拍照片。

### 修复

```python
_FIRST_CHECK_PATTERNS = re.compile(
    r"(首检|晨检|首诊检查|今天首检|今日首检|今天做首检|今天有首检|做过首检)")
_FIRST_CHECK_ACTION_PATTERNS = re.compile(
    r"(做一次首检|做下首检|做个首检|开始首检|帮我做首检|帮我拍|来一次首检|"
    r"拍一张|重新做首检|要拍首检|现在做首检)")
```

动作模式从「做首检」收紧为**祈使句**，询问句不再被误伤。

## 4. 全面核实：150 问穷举

因为用户说「我不知道还有多少类似的」，探测必须覆盖**改写后的真实形态**。

方法：25 项能力 × 6 种后缀形态 = **150 问**，
后缀取小智模型常见改写（`""` / `？我的个人档案信息` / `？请结合我的数据` / `呀` / `呢` / `？`）。

覆盖项：今日首检（3 种）、身份（年龄/姓名/我是谁/性别/生日/住址）、
档案（既往史/过敏/用药/身高体重）、体质、舌象、体检、健康状态、健康评分、
血压、睡眠、步数、提醒、家庭成员、今日饮食、定位。

### 结果

| 阶段 | 结果 |
|---|---|
| 修复前（MCP 容器） | 150 问 → **15 失败**（首检 5 + 性别 5 + 生日 5） |
| MCP 容器还是旧代码时 | 失败仍存在（说明容器不更新，改 backend 无效） |
| **重建容器 + 全部修复后** | **150 问 → 150 通过，0 失败** |

## 5. 生产验证（MCP 容器内）

```
总计 150 问；通过 150；失败 0
```

样例：

```
「我今年年龄多大呀？我的个人档案信息」 → 您今年 51 岁。
「我是男的女的」                  → 您是男性。
「我的出生日期」                  → 您的出生日期是 1975-09-15。
「我的手机号」                    → 您登记的手机号是 18665115332。
「我多重」                      → 您登记的是身高 183 厘米，体重 82 公斤。
「今天做首检了吗」                 → local_first_check
```

## 6. 回归

| 测试 | 结果 |
|---|---|
| `tests/test_identity_full_profile.py`（个人信息全项 + 首检） | **48 passed, 0 failed** |
| `tests/test_identity_age.py`（年龄问法 + 档案不劫持） | **39 passed, 0 failed** |
| `tests/test_esp_app_parity.py`（24 项能力矩阵） | 51 passed, 0 failed |
| 生产 `probe_esp_real.py`（150 问） | **150 passed, 0 failed** |

## 7. 流程修正（最重要的一条）

**此前多轮修复对 ESP 完全无效，根因是部署漏了容器。** 已固化为规则：

1. 改 `service/*.py` → 必须同时更新 **backend / worker / zhongyi-xiaozhi-mcp** 三处；
2. `zhongyi-xiaozhi-mcp` 用 `_scratch/rebuild_mcp_container.py` 重建（保留全部原参数）；
3. 验证 ESP 侧修复，**必须在 mcp 容器内跑探测**（`prod_py.py <script> zhongyi-xiaozhi-mcp`），
   只在 backend 容器验证会得出错误结论；
4. 新增身份/个人信息项时，`tests/test_identity_full_profile.py` 必须同步加一条问法。
