# 安卓问询历史丢失排查与 PC 同步修复（2026-11-25）

## 根因

安卓旧版 `VoiceRobotClient.streamTurn()` 只发送：

```json
{"text": "..."}
```

没有发送：

- `conversation_id`
- `member_id`

后端 `/api/v1/voice/turn/text-stream` 的逻辑是：

```python
conversation_id = payload.conversation_id or str(uuid.uuid4())
```

因此安卓每次问询都会生成一个新的 `conversation_id`，历史消息分散在多个会话里；同时安卓本地从未调用 PC 使用的会话接口：

- `GET /api/v1/conversations/me`
- `POST /api/v1/conversations/messages`

重启 App 后本地消息列表清空，看起来就是“之前会话丢失”。

**旧版安卓本地没有持久化消息，已丢失的本地内容无法从手机恢复；能恢复的是后端真实保存的会话。**

## 修复内容

### 1. 安卓发送持久会话 ID
`VoiceRobotClient` 新增重载：

```java
streamTurn(text, conversationId, memberId, callback)
```

请求体包含：

```json
{
  "text": "...",
  "conversation_id": "已保存的 UUID",
  "member_id": "当前档案成员 UUID"
}
```

### 2. 安卓保存会话 ID
`SessionStore` 增加：

- `conversationId()`
- `saveConversationId()`

`ChatFragment` / `VoiceActivity` 在收到后端 `done` 事件的 `conversation_id` 后立即保存。

### 3. 启动自动恢复历史
`ChatFragment` 启动时：

1. 优先读取本地保存的 `conversationId`
2. 调用 `POST /api/v1/conversations/messages` 拉取真实消息
3. 渲染用户/助手消息（自动去掉语音模式内部提示后缀）
4. 本地没有 ID 时，从 `GET /api/v1/conversations/me` 找最新的、`total_messages > 0` 的会话
5. 没有历史时显示问候语

### 4. 新增历史入口
问询页右上角新增「历史问询」按钮：

- 调用 PC 同一接口 `/api/v1/conversations/me`
- 列出有消息的会话及时间
- 点击后加载该会话完整消息
- 后续发送继续使用该 `conversation_id`

### 5. 语音问询同样持久化
`VoiceActivity` 发送时也携带 `conversation_id` / `member_id`，并在 `done` 后保存会话 ID，保证文字问询和语音问询进入同一会话。

## 接口验证

已用测试账号验证：

1. 固定 `conversation_id` 调 `/api/v1/voice/turn/text-stream`
2. 调 `/api/v1/conversations/messages`
3. 返回用户 + 助手两条真实消息：

```json
{
  "role": "user",
  "content": "我最近睡眠不好，怎么调理？..."
},
{
  "role": "assistant",
  "content": "睡眠不好先别着急..."
}
```

说明后端持久化正常，问题在安卓未传/未拉取会话。

## 1.3.4 追加：HTTP 401 修复

用户实测历史入口报：

```text
HTTP 401: {"detail":"请先登录"}
```

排查确认：

- 后端 `/api/v1/conversations/me` 带 Bearer 可正常返回 200
- 旧版默认服务器为 `http://tend.ldityun.com`
- 旧 token 过期后没有 refresh_token，安卓也不会自动续期
- 历史请求因此 401

修复：

- 默认服务器改为 `https://tend.ldityun.com`
- 启动时把旧 `http://tend.ldityun.com` 自动升级为 HTTPS
- 登录保存 `refresh_token`
- 会话/消息请求遇 401 自动用 refresh_token 换新 access_token 并重试
- refresh 失败时引导重新登录，不再只弹一句 toast

## 版本

```text
versionCode 19
versionName 1.3.4
SHA256 20E991589C5244AAE0A2560345DD5583448F4453D8D38E2147BDE5A1039E51AB
```

在线更新：

- https://tend.ldityun.com/downloads/app-version.json
- https://tend.ldityun.com/downloads/lingdong-kangyang-native.apk

## 说明

- 旧版安卓未落盘的本地消息不可恢复
- 后端已有的 PC 会话现在会在安卓历史中显示
- 新版本之后的安卓与 PC 使用同一 `conversation_id`，消息双向同步


## 1.3.5：点问询闪退修复

emulator 复现日志：

```text
FATAL EXCEPTION: pool-2-thread-1
java.lang.NullPointerException:
Can't toast on a thread that has not called Looper.prepare()
at android.widget.Toast.makeText
at ChatFragment.handleAuthError(ChatFragment.java:312)
at ChatFragment$1.onError(ChatFragment.java:143)
at VoiceRobotClient.lambda$listConversations$6
```

原因：

- `listConversations` 的失败回调运行在后台线程
- 401 时 `handleAuthError()` 后台线程直接 `Toast.makeText`
- Toast 需要主线程 Looper，直接 NPE → App 闪退

修复：

- `restoreHistory()` / `loadConversation()` 的 onError 全部 `runUiThread(...)`
- 401 时在主线程提示并跳转登录页
- 已用坏 token 在模拟器复现：修复前闪退，修复后正常进入登录页，无 FATAL

版本：

```text
versionCode 20
versionName 1.3.5
SHA256 1757D8CD598E1E5B122CE19BFEB88769F97A2153ECFE7C891E51ED2408BCA385
```


## 1.3.8：PC/移动端不同步的最终根因

后端 `/api/v1/conversations/me` 返回的 `total_messages` 长期为 `0`，但消息实际存在：

```text
NONEMPTY <cid> total_field 0 msgs 2
```

PC 端不按该字段过滤，所以 PC 能看到；安卓旧版按：

```java
if (item.optInt("total_messages", 0) <= 0) continue;
```

把所有会话过滤掉，于是提示“还没有可恢复的历史问询”。

修复：

- `restoreHistory` 不再信任 `total_messages`
- 按会话列表顺序逐个调用 `/api/v1/conversations/messages`
- 找到第一条真正有消息的会话并渲染
- 历史列表移除 `total_messages` 过滤
- 空会话点击提示“这个会话还没有消息”

模拟器 1.3.8 实测：

- 自动加载出 PC 已有会话
- 用户问题与助手回答完整显示
- 不再提示“没有可恢复历史”

版本：

```text
versionCode 23
versionName 1.3.8
SHA256 8505A45C0389BEA8FDBEB9E2B9951BED9A4BDAC550A69F6A6CCB99D6E61F60BA
```
