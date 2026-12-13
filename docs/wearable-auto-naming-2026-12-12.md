# 穿戴设备自动命名「用户名+的智能戒指/手环/手表」（2026-12-12）

## 一、结论：已实现并部署生产

用户要求：首次绑定后自动把出厂名改成「用户名+的智能戒指/手环/手表」，之后每 5 分钟刷新，
方便绑定、锁定和查询。

实现方式（不改 `device.name`，避免破坏型号匹配与冲突判定）：

- 新增 `device_meta.friendly_name` 字段，`display_name` 优先返回它；
- 三端（Android/Harmony/iOS）**无需改代码**，只要读 `display_name` 就自动显示新名字；
- 同时保留 `model_display_name`（型号名）与 `friendly_name`，UI 可选择两行显示。

## 二、命名规则

按 `device_profiles` 的 `type` 决定类型词，10 种语言：

| type | zh-CN | en |
|---|---|---|
| ring | 黄磊的智能戒指 | 黄磊's smart ring |
| band | 李芳的智能手环 | 李芳's smart band |
| watch | 王小明的智能手表 | 王小明's smart watch |
| generic | 张三的智能穿戴设备 | 张三's smart wearable |

其他语言（实测输出，均已带正确分隔符）：

| 语言 | ring |
|---|---|
| th-TH | 黄磊 ของแหวนอัจฉริยะ |
| vi-VN | 黄磊 của nhẫn thông minh |
| id-ID / ms-MY | 黄磊 milik cincin pintar |
| fil-PH | 黄磊 ng smart ring |
| km-KH | 黄磊 របស់ចិញ្ចៀនឆ្លាតវៃ |
| lo-LA | 黄磊 ຂອງແຫວນອັດສະລິຍະ |
| my-MM | 黄磊 ၏ စမတ်လက်စွပ် |

特殊处理：
- **中文界面 + 英文成员名** → 用英文所有格（`Huang Lei's smart ring`），避免中英混排；
- 历史设备 `device_meta` 没有 `type` 时，按设备名兜底（`IZ18`→戒指、`C16`/`Smart band`→手环）。

## 三、5 分钟刷新机制

- 常量 `DeviceService.FRIENDLY_REFRESH_SECONDS = 300`；
- **读取设备列表时**（`GET /api/v1/devices`）：`refresh_friendly_names()` 检查
  `friendly_name_at` 是否超过 300s，过期或缺失就重算；
- **设备上报时**（`POST /devices/ingest`、`/devices/{id}/sync`）：顺带按同一窗口刷新，
  所以客户端每 5 分钟同步一次数据时，名字也会同步是最新的；
- **绑定成功时**：立即生成（`_pair` 路径），首屏就是新名字；
- 新增接口 `POST /api/v1/devices/{id}/refresh-name` 供 App 主动刷新。

幂等保护：用户名与类型都没变时不重写 `friendly_name_at`，避免每 5 分钟脏写数据库。

## 四、防污染规则（真实踩到的坑）

库里有 1800+ 自动化测试设备/成员。第一版实现生成了
`devtest38d996b4的智能戒指`、`records_demo的智能手环` 这类明显是测试数据的名，
比显示型号名更糟。因此新增 `looks_like_real_name()`：

拒绝（回退型号名）：
- 含 `devtest` / `records_demo` / `task33` / `e2e-` / `空历史` / `测试` / `sample` /
  `mock` / `dummy` / `invite-test` 等；
- 纯英文且含下划线（`band_test`）；
- 「单词+长数字后缀」（`band270efb050`）。

**同一轮修掉的误判**：初版"含数字就拒绝"把真实 IZ18 用户的手机号昵称
`13222222222` 判成测试账号，导致这台真实设备不回显用户名。现已放宽——
手机号昵称是用户自己愿意看到的称呼，应当保留。

实测结果（生产库）：

| 设备 | 成员名 | 结果 |
|---|---|---|
| IZ18 | `13222222222` | ✅ `13222222222的智能戒指` |
| Smart band (C16) | `鸿蒙测试` | ⏭ 跳过（测试账号）→ 显示「C16 智能手环」 |
| — | `devtest38d996b4` | ⏭ 跳过 |

## 五、测试与验证

**容器内单元测试 22/22 通过**：

```
Ran 22 tests in 1.102s
OK
```

覆盖：三种类型词、10 语言分隔符、英文所有格、中文界面+英文名、测试名过滤、
手机号昵称回归、幂等性、5 分钟窗口判定、常量校验。

生产验证：
- `zhongyi-backend running healthy`，`/health` 200，`/membership/plans` 200；
- 真实 IZ18 设备正确生成「13222222222的智能戒指」。

## 六、改动文件

| 文件 | 说明 |
|---|---|
| `backend/app/src/service/device_friendly_name.py` | 新增：命名规则 + 真名判定 |
| `backend/app/src/service/device_service.py` | `display_name` 优先 friendly_name；绑定/上报/列表三处刷新 |
| `backend/app/src/controller/device_controller.py` | 新增 `POST /devices/{id}/refresh-name` |
| `backend/tests/test_device_friendly_name.py` | 新增 22 项单测 |

## 七、边界

- 只对**新读到的列表/新绑定/新上报**生效；历史设备的 `friendly_name` 会在下次被读取时
  按 5 分钟窗口自动补齐，无需手工迁移。
- 用户若想要别的叫法（如"爸爸的手表"），当前规则只按成员名生成；需要自定义改名的话，
  可后续在 App 增加"重命名设备"入口写 `friendly_name`（字段已留好）。
- 三端 UI 若某处直接显示了 `device.name`（型号名）而非 `display_name`，那一处不会变；
  已核对主要页面均用 `display_name`。
