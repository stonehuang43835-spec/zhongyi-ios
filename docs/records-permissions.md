# 健康档案权限模型（成员级访问控制）

> 对应 task-13 F。实现位置：`backend/app/src/service/records_service.py`
> （`assert_member_access` / `_load_member` / `_load_family` / `_load_family_for_owner`），
> 全部档案端点经由 service 层校验，越权统一返回 **403**（统一响应信封，Code=RecordsError）。

---

## 1. 身份定义

| 身份 | 判定条件 | 说明 |
|---|---|---|
| **家庭 owner** | `health_families.owner_account_id == 当前账号` | 建档人；家庭内全部成员读写、家庭结构管理 |
| **成员本人（绑定成员）** | `family_members.account_id == 当前账号` 且不是家庭 owner | 账号被绑定为某成员（如家属注册了自己的账号）；仅能读写自己这一份成员档案 |
| **无关账号** | 以上都不满足 | 一律 403 |

一个账号可以同时是多个家庭的 owner；一个成员最多绑定一个账号（`uq_family_member_account`）。
未绑定账号的成员（`account_id=NULL`）由家庭 owner 代管，任何其他账号访问均 403。

---

## 2. 权限矩阵

图例：✅ 允许 ｜ ❌ 403 ｜ — 不存在该操作

### 2.1 成员级资源（`/members/{member_id}/...`）

| 操作 / 端点 | 家庭 owner | 成员本人 | 无关账号 |
|---|---|---|---|
| 读取完整档案 `GET /members/{id}` | ✅ | ✅（仅自己） | ❌ |
| 编辑个人信息 `PATCH /members/{id}` | ✅ | ✅（仅自己） | ❌ |
| 变更档案 `PATCH /members/{id}/profile`（合并/remove/replace） | ✅ | ✅（仅自己） | ❌ |
| 时间线 `GET /members/{id}/timeline` | ✅ | ✅ | ❌ |
| 手工事件 `POST /members/{id}/events` | ✅ | ✅ | ❌ |
| 体检 `POST/GET /members/{id}/checkups` | ✅ | ✅ | ❌ |
| 文档 `POST/GET /members/{id}/documents`、`POST /documents/{id}/parse` | ✅ | ✅ | ❌ |
| 文档详情 `GET /documents/{id}` | ✅（文档所属成员可读） | ✅ | ❌ |
| 待确认更新 `GET /members/{id}/updates`、`POST /updates/{id}/apply|reject` | ✅ | ✅ | ❌ |
| 版本历史 `GET /members/{id}/versions`、`POST /members/{id}/versions/{v}/restore` | ✅ | ✅ | ❌ |
| 关联对话 `GET /members/{id}/conversations` | ✅ | ✅ | ❌ |
| 手动改绑对话 `POST /conversations/{id}/link` | ✅ | ✅（改到自己成员） | ❌ |
| **设为默认成员** `POST /members/{id}/set-default` | ✅ | ❌（家庭结构操作） | ❌ |

### 2.2 家庭级资源（家庭结构）

| 操作 / 端点 | 家庭 owner | 成员本人 | 无关账号 |
|---|---|---|---|
| 家庭列表 `GET /families`（只返回自己 owner 的家庭） | ✅ | ✅ 仅自己的家庭 | ✅ 自己的（自动建档） |
| 家庭详情 `GET /families/{id}` | ✅ | ❌ | ❌ |
| 修改家庭 `PATCH /families/{id}` | ✅ | ❌ | ❌ |
| 删除家庭 `DELETE /families/{id}` | ✅（仅单成员家庭） | ❌ | ❌ |
| 创建成员 `POST /families/{id}/members` | ✅ | ❌ | ❌ |
| 家庭成员列表 `GET /families/{id}/members` | ✅ | ❌ | ❌ |
| 创建家庭 `POST /families` | ✅（作为新家庭 owner） | ✅ | ✅ |

> 说明：成员本人不能查看/修改所属家庭的结构（家庭详情、成员列表、增删成员、改家庭名），
> 因为他不是 owner；但不会被拒绝访问自己的成员档案。前端在"家庭成员"视角下若只是被绑定账号，
> 应展示其个人档案入口而不是家庭管理入口。

---

## 3. 实现方式

```python
# 成员级断言（owner 或成员本人；否则 RecordsForbiddenError -> 403）
def assert_member_access(member, family, account_id, write=False) -> str:
    if family.owner_account_id == account_id: return "owner"
    if member.account_id == account_id: return "self"
    raise RecordsForbiddenError(...)

# 所有成员级 service 方法统一通过 _load_member(write=True/False) 取成员，
# 内部调用 assert_member_access；分别覆盖读/写场景。
async def _load_member(session, account_id, member_id, write=False): ...

# 家庭结构操作走 _load_family / _load_family_for_owner（仅 owner）
```

- 前端**不需要**自己判断权限：越权请求直接收到 `403 + Success:false`；
- controller 全部端点先 `_account_id()` 校验登录（未登录 401），再调用对应 service；
- **没有"公开档案"**：不带 token 一律 401，不存在按 member_id 匿名读取。

---

## 4. 示例场景

假设账号 A 创建了家庭 F（owner=A），并在 F 中：
- 成员 m1（本人，`account_id=A`，is_default=true）
- 成员 m2（家属，`account_id=NULL`，由 A 代管）

### 4.1 无关账号 B（自己也有"我的家庭"）
| 请求 | 结果 |
|---|---|
| `GET /members/{m1}` | **403**（B 不是 F 的 owner，也不是 m1 绑定账号） |
| `PATCH /members/{m2}/profile` | **403** |
| `GET /families/{F}` | **403** |
| `POST /families/{F}/members` | **403** |
| `GET /families`（B 自己） | 200，仅 B 自己的家庭 |

### 4.2 管理员把 B 绑定到 m2（`family_members.account_id=B`，模拟家属自己注册）
| 请求 | 结果 |
|---|---|
| `GET /members/{m2}` | ✅ 200（成员本人读自己） |
| `PATCH /members/{m2}/profile` | ✅ 200（成员本人编辑自己） |
| `POST /members/{m2}/set-default` | **403**（家庭结构仅 owner A） |
| `GET /families/{F}` | **403** |
| `GET /members/{m1}` | **403**（不是自己的成员） |
| A（owner）`GET /members/{m2}` | ✅ 200（owner 可读写家庭内全部成员） |

### 4.3 对话自动记录
- 对话自动关联的是账号自己的**默认成员**（`is_default`），因此普通用户只能把对话记到自己的家庭/成员上；
- 手动改绑 `POST /conversations/{id}/link` 只能改绑到**自己有权限**的成员（owner 全部 / 本人自己）。

---

## 5. 测试覆盖

`backend/tests/test_records.py` 中 `RecordsPermissionApiTest` 覆盖：

1. 无 token → 401；
2. 无关账号 B 读/写 A 的成员 → 403；
3. B 读家庭详情 / 改家庭 / 在 A 家庭建成员 → 403；
4. B 自己的默认家庭与成员 → 200；
5. 绑定后（DB 模拟）B 能读写自己的成员 → 200；
6. B 对自己成员 set-default → 403（家庭结构仅 owner）；
7. A（owner）可读写被绑定成员 → 200。

同时开发时验证：`assert_member_access` 对 `owner/self/other` 三分支返回值与异常。
