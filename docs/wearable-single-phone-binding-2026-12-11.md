# 一台穿戴设备只能绑定一台手机（2026-12-11，P0 硬规则）

## 用户反馈

同一个穿戴设备先在安卓机绑定（未解绑），鸿蒙手机又连接成功了。
要求：**一台设备只能绑定一台手机，与系统无关；新手机要绑旧设备时，
提示「该设备已经绑定其他用户」**。

## 根因（不是"没校验"，而是校验维度不够）

`device_service.binding_status()` 只判断「设备属于哪个**账号/成员**」：

```python
mine = bool(member_id and str(device.member_id) == str(member_id))
# 同账号的家庭成员也算 mine
```

同一账号在两台手机上登录时，两边的 `mine` 都是 `True`，
所以安卓和鸿蒙都能通过 `bound_to_other` 检查。**缺的是"哪台手机"这个维度。**

数据库里 `uq_member_devices_external_active` 只保证
「一个 MAC 同时只有一条 active」，不限制多少台手机连它。

## 修复：引入 install_id（手机安装标识）

### 后端 `device_service.py`

| 方法 | 变更 |
|---|---|
| `binding_status(account, ext, member_id, install_id)` | 新增 `install_id` 参数；同账号内比对绑定时记录的 `install_id`，不一致 → 返回 **`bound_to_other_phone`**，附提示「该设备已经绑定其他用户（另一台手机），请先在原手机的设备页解绑后再连接」 |
| 历史绑定认领 | 升级前的设备 `device_meta` 没有 `install_id`；第一台来查询的手机会被**认领**写入（`install_claimed_at`），之后其它手机一律拒绝 |
| `pair_device(..., install_id)` | 配对时校验并写入 `install_id`；已有其它 `install_id` 直接抛 400 拒绝 |
| `unbind_by_external_id` | 修掉不传 `member_id` 时 `None` 被当 UUID 解析导致 400 的 bug（按账号下全部成员匹配 MAC）；解绑后设备 `revoked`，其它手机可重新绑定 |

### 后端 `device_controller.py`

- `GET /devices/binding-status` 新增 `install_id` 查询参数；
- `POST /devices/pair` 从 `X-Install-Id` 头或 body 取 `install_id` 传给服务层。

### Android

- 新增 `InstallId`：首次启动生成 `and-<uuid>` 并持久化到 `install_identity`；
  退出登录/换账号**不清除**（它代表"这台手机"，不是账号）；
- `RingOwnershipGuard` 查询 `binding-status` 时带 `install_id`，
  并把 `bound_to_other` 与 `bound_to_other_phone` 一并拦截。

### HarmonyOS

- `RingSync.installId(context)`：生成 `hm-<ts><rand>` 存 `install_identity`；
- `Api.deviceBindingStatus(mac, installId)`、`Api.pairRingDevice(..., installId)` 透传；
- `RingSync` 两条 `pairRingDevice` 调用都带 `installId`，
  拦截条件加入 `bound_to_other_phone`。

### iOS / Web

后端已强制：**任何端只要不带 `install_id` 都无法越过 `bound_to_other_phone`**
（认领逻辑保证已有归属的设备不会被新端抢走），因此 iOS/Web 不接入也不会造成串机；
后续接 iOS 时补同一个 header 即可。

## 生产验证（真实调用生产 API）

```text
1) 历史绑定无 install_id ： bound
2) 手机A（and-PHONE-A）认领： bound，owner_install_id=and-PHONE-A
3) 手机B（hm-PHONE-B）     ： bound_to_other_phone
   提示：该设备已经绑定其他用户（另一台手机），请先在原手机的设备页解绑后再连接
4) 原手机解绑              ： released=1
5) 解绑后手机B             ： unbound（可以绑定）
```

同一串测试也复现并修掉了 `unbind-external` 不传 `member_id` 报 400 的问题
（`参数 member_id 不是合法 UUID: None`），此前 App 解绑按钮实际是失效的。

## 当前设备状态

```text
member_devices 里 EA:53:FE:52:50:28（IZ18）4 条全部 revoked
→ 手机重新打开设备页会自动重新配对，并写入本机 install_id
```

## 部署

```text
服务端 device_service.py / device_controller.py 已部署，health 200
Android：InstallId + RingOwnershipGuard 已编译通过，APK DC3093E0… 构建成功
HarmonyOS：RingSync + Api 已改，未构建（DevEco 未在本轮运行）
```

**未安装/未发布**：构建后手机 USB 再次断开（`adb devices` 为空）。
真机复测建议：
1. 安卓机连接 IZ18（会写入 `and-*`）；
2. 鸿蒙机同账号连接同一设备 → 应提示「该设备已经绑定其他用户」；
3. 安卓机解绑 → 鸿蒙机可连接。

## 边界说明

- `install_id` 是**安装级**标识，卸载重装会生成新 ID，等同"换手机"，
  按规则需要原手机解绑——这符合"一台设备一台手机"的要求；
- 主动解绑会释放设备（`revoked`），另一台手机可立即绑定；
- 规则在后端强制，客户端只是带上标识与展示提示，无法被绕过。
