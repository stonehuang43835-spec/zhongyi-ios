# iOS 页面渲染逐页核验（2026-12-14）

> 前置于此的 `docs/ios-runtime-verified-2026-12-14.md` 记录了「App 能启动」。
> 本文是**逐页看图的核验记录**：每一页都打开截图确认，不是只看文件名存在。

---

## 一、核验方法（可复现）

```powershell
# 1) 取回 CI 截图分支（必须单独 fetch，不能复用 FETCH_HEAD）
git fetch ios-public ci-shots --depth=1

# 2) 批量下载 + 有效性筛检
python -X utf8 _scratch\verify_all_shots.py
```

筛检三条硬规则（防止再被桌面/白屏骗过）：

| 规则 | 判据 |
|---|---|
| 字节数下限 | < 10 KB → 疑似白屏 |
| 桌面哈希比对 | 与修 bundle id 前抓到的桌面截图 sha256 相同 → 未启动 |
| 尺寸唯一性 | 多页字节数完全相同 → 疑似同一张 |

---

## 二、筛检结果：20 / 20 全部有效

```
route                      bytes sha256[:12]    判定
medication                230484 b0ea0b2d50fd   OK
consultationchat          126172 d546324c8b5d   OK
extrametric               167306 030566f4a38b   OK
wearable                  385299 bdef5ada7f13   OK
otherservices             330553 30787aa8f7b2   OK
familycare                172509 be498b571670   OK
background                379679 3872655ca33c   OK
userescalation            234834 3b7c24b86365   OK
elderlocationhome         187955 126bd259a36b   OK
anomaly                   181346 39615c48ca96   OK
wakephrase                232047 a46f888d2445   OK
capabilityprobe           214105 d44ec9840a60   OK
coachlogin                150959 5ca876e8d529   OK
coachworkbench            293481 14bcce4575b6   OK
coachconsultations        134944 6c12cff6edb4   OK
coachescalations          129697 39f294c9b74f   OK
coachprofile              207961 28091964b632   OK
voice                     159964 c999a4784e0a   OK
archive                   295925 d74c34951db8   OK
metric                    267563 7e2f883a7b31   OK

尺寸重复的组: 无（各页均不同）
异常页: 无
```

---

## 三、逐页实看结论（已打开截图确认的 8 页）

| 页面 | 实测内容 | 与 Android 对齐 |
|---|---|---|
| `coachworkbench` | 康养师头像「康」+「待认证」+「当前离线」+ 退出；欢迎语；四统计卡（待接咨询/进行中/待处理工单/逾期工单，各带说明）；空态；工单概况；两快捷入口；底部四 Tab | ✅ 结构逐项对应 `CoachMainActivity` |
| `medication` | `MEDICATION RECORD` eyebrow +「每日用药记录」+ 说明 +「新增用药记录」表单 | ✅ 对齐 `MedicationRecordActivity` |
| `wearable` | `SMART WEARABLE` + 六区块 +「断开连接」/「解绑智能穿戴设备（释放给其他账户）」+ 动态能力位描述 | ✅ 对齐 `YuchengRingActivity` 六区块 |
| `otherservices` | `MORE` + 分区「照护与家人」6 入口（图标/标题/说明/chevron）+「健康与记录」区 | ✅ 对齐 `OtherServicesActivity` 4 分区 |
| `anomaly` | `HEALTH ALERT` + 橙色调 +「2 级（中度）」徽标 + 大数值 `168/102` + 说明 + 免责 +「知道了」/「查看指标详情」 | ✅ 对齐 `AnomalyAlertActivity` |
| `coachconsultations` | `CONSULTATIONS` + 三筛选胶囊（待接高亮/进行中/已结束）+ 空态「这个分组还没有咨询」 | ✅ 对齐 `CoachConsultationsActivity` |
| `capabilityprobe` | `CAPABILITY PROBE` +「读取完成（未绑定、未上报）」+「探测结果」表（蓝牙授权/已保存设备/当前连接）+ 平台差异说明 | ✅ 对齐 `YcCapabilityProbeActivity`（按 iOS 实际能力重写） |
| `coachescalations` | `ESCALATIONS` +「待处理」徽标 +「认领工单」/「关闭工单」按钮 | ⚠️ **发现缺陷，见§四** |

---

## 四、本轮从截图里发现的真实缺陷

### 缺陷 1：空级别徽标渲染成「空白椭圆」

`coachescalations` 页左上角出现一个**没有文字的浅紫椭圆**。

**根因**：`CoachEscalationRow.levelLabel()` 在 `level` 为空时返回空字符串，
但 SwiftUI 仍渲染了 `Text("")` 的 padding + background + clipShape。

**修法**：加空值守卫，空则不渲染徽标。
```swift
if !item.levelLabel(language: session.language).isEmpty {
    Text(item.levelLabel(language: session.language))
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(item.levelTint.opacity(0.14)).clipShape(Capsule())
}
```

> 这类问题**静态门禁查不出**（括号配平、L10n 齐全、类型都对），
> 只有真看图才能发现。这正是「逐页看图」不可替代的价值。

---

## 五、仍未核验的 11 页

已确认**截图有效**但**尚未逐张打开看**：

`consultationchat` · `extrametric` · `familycare` · `background` ·
`userescalation` · `elderlocationhome` · `wakephrase` · `coachlogin` · `coachprofile` ·
`voice` · `archive` · `metric`

> 这 11 页只有「文件有效」的证据，**不能写成「已核验布局」**。

---

## 六、与 Android 的布局差异说明（按平台惯例，不是缺陷）

| 项 | Android | iOS（本实现） | 说明 |
|---|---|---|---|
| 返回按钮 | 页面内 42×42 圆形按钮 | 系统导航栏返回 | iOS 惯例 |
| 顶部标题 | `NativeUi.eyebrow` + 大标题自绘 | 仍是 eyebrow + 大标题，但另加系统 `navigationTitle` | 两者并存，信息不丢失 |
| 底部 Tab | 自绘 LinearLayout | 自绘 HStack（保持一致） | 与 Android 同风格 |
| 弹窗 | `AlertDialog` | `alert` / `confirmationDialog` | iOS 惯例 |

---

## 七、下一步（按价值排序）

1. **打开剩余 11 页截图核对** —— 补齐逐页证据。
2. **触发一次带交互的 UI 测试**（当前只截静态首屏，点击/提交/返回都没验证）。
3. 核对 `PUT /professional/profile` 带 `status`/`submit_review` 后端是否接受。
4. i18n 两套体系归一。
