# 穿戴设备绑定规则核查（2026-12-11，P0）

用户反馈：账号 `13222222222` 进入「智能穿戴设备」页，「我的设备」里出现
**IZ18 · 当前设备 · C4:F7:DD:1A:71:F2**，而 IZ18 实际只属于黄磊账号。

## 结论

后端绑定是对的，**是 Android 客户端本地缓存串了账号**。

### 后端事实（生产只读 SQL）

`member_devices` 里 IZ18（`EA:53:FE:52:50:28`）只有 **1 条 active**：

| external_id | status | 归属 |
|---|---|---|
| EA:53:FE:52:50:28 | active | 黄磊之家 / 362767338@qq.com |
| EA:53:FE:52:50:28 | revoked ×3 | 黄磊之家（历史解绑） |
| EA:53:FE:52:50:28 | revoked | 52363060… / 408506421@qq.com（历史） |

账号 `13222222222@phone.local`（family `789347c0…`，member `b2919fb1…`）名下设备只有：

| external_id | status | name |
|---|---|---|
| C4:F7:DD:1A:71:F2 | revoked | YC121 71F2 |

也就是说：**后端从来没有把 IZ18 绑给 13222222222**，`binding-status` 查询该 MAC
对 13222222222 会返回 `bound_to_other`，连接会被拦。

### 客户端串号根因

1. `SessionStore.clear()`（换账号/登出）只清了 `ring_device`、`ring_connection`，
   **没清 `wearable_device_list`**。
2. `wearable_device_list` 里保存着 `devices`（按 MAC 的快照，含 `member_id`）和
   `active_mac`。
3. `RingDeviceRestore.maybeRestore()` 第一行就是 `WearableDeviceList.ensureActive(app)`；
   当扁平 store 没有 mac 时，它会用残留的 `active_mac` 调 `activate()`，
   **把上一账号的 IZ18 快照写回 `RingDeviceStore`**。
4. `YuchengRingActivity.renderSavedDevices()` 直接渲染这个列表，
   于是新账号看到「IZ18 · 当前设备」。

注意：`RingSessionGuard.onLogin()` 原本只在 `store.isBound()`（有 device_id）时才校验，
而第 3 步刚把别人的快照写回、device_id 也存在，所以这条路径反而"合法化"了串号。

## 修复

1. `SessionStore.clear()` 追加清除 `wearable_device_list`。
2. `WearableDeviceList.pruneByMember(context)`：按当前登录 `member_id` 裁剪列表，
   不属于当前成员的记录直接丢弃；若 `active_mac` 被丢弃则移除 active 并
   `RingConnectionState.clear()`。
3. `WearableDeviceList.ensureActive()` 开头先 `pruneByMember()`。
4. `RingSessionGuard.onLogin()` 第一行无条件 `pruneByMember()`（不再只看 isBound）。
5. `YuchengRingActivity.renderSavedDevices()` 渲染前再 `pruneByMember()` 兜底。

## 绑定规则（确认有效，未改动）

- 设备按 MAC 绑定到 **成员**，成员属于 **家庭**，家庭归属 **账号**。
- `GET /api/v1/devices/binding-status?external_id=<MAC>&member_id=<id>`：
  `unbound` / `bound`（本人或本账号家庭）/ `bound_to_other`。
- 连接前必须过 `RingOwnershipGuard`；`bound_to_other` 或网络异常都拒绝连接。
- 后台静默同步前必须过 `RingSessionGuard.canSilentConnect()`（无绑定/成员不一致/
  lastMac≠绑定 MAC 都拒绝）。
- 解绑只能由原账号 `POST /devices/unbind-external`（按 MAC）释放。

## 验证

- 生产 SQL：IZ18 仅 1 条 active，归属黄磊之家。
- 13222222222 名下仅 C4:F7:DD:1A:71:F2（revoked）。
- `assembleDebug` 成功；APK：

```text
2FAA99188352B8E15690C375DB1D6F6F8E34B8CFCECD8285A201779A8429AD54
```

已 adb install。**仅本地安装，未发布。**

## 遗留

- 该账号手机上若仍显示 IZ18，需要**卸载重装或清除应用数据**一次，
  因为修复只对"下一次登录/回前台"生效；也可在「我的设备」里等
  `pruneByMember` 在下次进入页面时自动丢弃。
- 真机复测（用 13222222222 登录看列表）尚未做，需用户配合切换账号。
