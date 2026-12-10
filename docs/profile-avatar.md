# 个人资料与头像

## 数据没有丢
PC「个人资料设置」之前读取的是会话 persona，且保存只改前端状态，没有写回成员档案；但成员档案接口一直有数据：

```json
{
  "member": {"name": "鸿蒙测试", "gender": "unknown", "birth_date": null},
  "profile": {
    "basic_info": {
      "name": "测试用户",
      "gender": "女",
      "birth_date": "1980-01-01",
      "phone": "13900000001",
      "height_cm": 165.0,
      "weight_kg": 60.0
    }
  }
}
```

真正的资料在 `profile.basic_info`，不在 member 顶层。

## 修复
- 打开资料弹窗时调用 `GET /api/v1/records/members/{id}` 读取完整档案
- 年龄从 `basic_info.age` 或 `birth_date` 计算
- 性别优先 member.gender，其次 `basic_info.gender`
- 既往病史从 `profile.past_history` 或 `basic_info.medical_history`
- 保存时：
  - `PATCH /members/{id}` 更新 gender
  - `PATCH /members/{id}/profile` 写入 basic_info

## 头像上传
新增：

```text
POST /api/v1/records/members/{id}/avatar
multipart/form-data: file
```

- 支持 png/jpg/jpeg/webp，≤5MB
- 保存到 `uploads/avatars/`
- 写回 `member.avatar_url`
- 通过 `/uploads/avatars/...` 访问

PC 资料弹窗已增加头像预览和「上传照片」。

实测：

```text
HTTP 200 头像已更新
GET /uploads/avatars/... 200 image/png
```


## 实测（Playwright，2026-11-25）

打开 `/public` → 用户菜单 → 个人资料设置，读取到：

```text
年龄 46
性别 女
```

截图：

```text
docs/pc-profile-fixed.png
```

头像区域显示「个人照片 / 上传照片 / 支持 JPG/PNG/WebP，≤5MB」。


## 头像上传实测（Playwright）

- 打开 PC 资料弹窗
- 选择 `avatar.png`
- 请求：
  ```text
  POST /api/v1/records/members/{id}/avatar 200
  ```
- 返回图片：
  ```text
  GET /uploads/avatars/... 200
  ```
- 弹窗立即显示新头像
- 截图：
  ```text
  docs/pc-avatar-upload.png
  ```
- 测试头像已清空，避免留下假照片。
