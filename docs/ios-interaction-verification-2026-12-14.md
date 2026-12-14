# iOS 交互与状态验证（2026-12-14 第四轮）

> 前三轮解决了「能编译、能启动、能渲染」。
> 本轮解决**「能渲染有数据的状态」**，并修掉两处会导致功能静默失效的问题。

---

## 一、本轮解决的 3 个关键问题

### 问题 1：截图一直被系统权限弹窗遮挡（困扰 3 轮）

**现象**：`coachescalations` 等页面截图总被
「would like to access Speech Recognition」对话框盖住整页。

**试过但无效的两个方案**：
| 方案 | 结果 |
|---|---|
| `simctl privacy grant speech-recognition` | ❌ 无效。该弹窗是 Apple 的**数据共享确认框**，不属于可 grant 的 TCC 类别 |
| `osascript` 点 Simulator 的 Allow 按钮 | ❌ 无效。CI runner 上 Simulator 进程无法被 System Events 脚本化 |

**真正有效的方法**：**演示模式下根本不发起权限申请**。
截图只需要布局证据，不需要真的监听唤醒词。

改动 4 处（全部加 `DemoMode.isEnabled` 守卫）：
- `WakeWordService.requestPermissions()` —— 直接回调 false，不弹框
- `WakeWordService` 的 `didBecomeActive` 分支 —— 不尝试启动
- `VoiceFullView.start()` / `requestPermission()` —— 语音识别不启动
- `PermissionSetupView.requestAll()` —— 不批量申请

**效果**：`coachescalations` 截图从 331KB（被弹窗覆盖）→ 36KB（干净页面），
「待处理」徽标、时间、「认领工单 / 关闭工单」按钮全部清晰可见。

新增检查器：`_scratch/check_demo_perm_guard.py`（4 处敏感 API 全部有守卫）

### 问题 2：康养师资料字段名全错，保存静默失效

**这是一个会让功能完全不可用、但界面上看不出任何错误的 bug。**

| iOS 原发送 | 后端真实字段 | 后果 |
|---|---|---|
| `years` | `years_experience` | 从业年限永远存不进去 |
| `specialty`（字符串） | `specialties`（**数组**） | 擅长方向永远为空 |
| `bio` | `introduction` | 个人简介永远为空 |

**为什么极难发现**：后端 `CoachProfilePayload` 是
```python
model_config = ConfigDict(extra="ignore")   # 未知字段静默丢弃
```
多余字段**不报错**，接口返回 200「资料已保存」，但数据库里什么都没变。

**另一处语义错误**：提交审核时我在 PUT 里带了 `status=pending`，
但后端类注释明确写着「**status 由 submit 控制，前端不可直接改**」。
正确接口是 `POST /api/v1/professional/profile/submit`。

**修法**：新增 `profileBody(...)` 统一组装 body；提交审核改两步。

新增检查器：`_scratch/check_coach_profile_fields.py`
→ 从后端 pydantic 模型解析合法字段，与 iOS 发送字段求差集。

### 问题 3：demo 模式下专业端 role 一直是 user

`SessionStore` 在 DemoMode 下注入了 token/memberId/familyId，
但 **`role` 没设成 coach**，导致任何依赖 `isCoach` 的分支都走用户态。

**修法**：demo 路由以 `coach` 开头时把 `role` 置为 `"coach"`。

---

## 二、专业端「有数据状态」首次验证成功

此前专业端 6 页在截图里全是空态（0 / 待认证 / 无记录），
**无法验证「有数据时」的布局是否正确**。本轮补齐 demo 数据后：

| 元素 | 修复前 | 修复后 |
|---|---|---|
| 姓名 | 「康养师」 | **「李静」** |
| 认证徽标 | 灰色「待认证」 | **绿色「已认证」** |
| 在线状态 | 灰点「当前离线」 | **绿点「在线接单」** |
| 待接咨询 | 0 | 0（demo 里有 1 条 pending） |
| 进行中 | 0 | **1** |
| 我的资料入口 | 被 Tab 遮挡 | 正常显示 |

**这证明四统计卡的数字计算、徽标配色、在线状态渲染都是对的** ——
之前只看到 0，无法区分「逻辑正确但没数据」和「逻辑写错了」。

---

## 三、门禁从 15 项扩到 17 项

| 新增检查器 | 抓什么 |
|---|---|
| `check_demo_perm_guard.py` | 敏感权限 API 缺 DemoMode 守卫 |
| `check_coach_profile_fields.py` | 请求体字段与后端 pydantic 模型不符 |

---

## 四、仍未做（诚实清单）

| 项 | 状态 | 说明 |
|---|---|---|
| **交互流程实测** | ❌ 完全未做 | 点击/提交/返回一次都没验证；当前只有静态首屏截图 |
| 后端端到端调用 | ❌ 未做 | 字段修正未经真实后端验证，需要测试账号 |
| 真机验证 | ❌ 未做 | 只在模拟器 |
| i18n 归一 | ❌ 未做 | `L10n` 659 vs `xcstrings` 1976 |

**「点击后跳转是否正确」「表单提交后状态是否刷新」这两类问题，目前零证据。**

---

## 五、下一步建议

1. **交互验证**是当前最大空白。可行路径：
   - 给 `project.yml` 加 XCUITest target（成本较高，需处理签名/编译配置）
   - 或退一步：用 `simctl` + `xcrun simctl ui` 做有限点击，验证关键路径 3–5 条
2. 端到端后端调用（需测试账号凭据）
3. i18n 归一
