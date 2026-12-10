# ESP32-S3-Touch-LCD-1.85B 圆形屏适配（2026-12-10）

## 问题现象

真机第一次点亮后（照片见 `_scratch/s3_binding/`）：

1. **绑定页没有输入界面**：屏幕上完全看不到配对码输入框和数字键盘，无法输入。
2. **主界面显示不全**：只看到一段被裁掉的橙色圆弧 + 底部一个箭头，标题挤在左上角。

## 根因：所有版面按 720×720 写死

`care_ring_screen.cc` 与 `device_binding_screen.cc` 都是从 P4（Metalio Claw4，
**720×720 方形屏**）继承来的，尺寸全是编译期常量。S3 1.85B 是
**360×360 圆形屏**，两者都不匹配：

| 控件 | 720 版尺寸 | 360 屏可用 | 结果 |
|---|---|---|---|
| 康环 | 400px 直径 | 360px 屏 | 环比整屏还大 → 只剩一段弧 |
| 6 个配对码框 | `6×72 + 5×12 = 492px` | 360px | 整排画到屏外 |
| 数字键盘 | `3×120 + 2×12 = 384px` | 360px | 整块画到屏外 |
| 确认绑定按钮 | `384px @ y=536` | 屏高 360 | 完全在屏外 |
| A/B/C 三键 | `3×150 + 2×14 = 478px` | 圆底可用 ~168px | 不可见 |

所以"没有输入界面"不是没画，而是**全部画在了 360 屏的边界之外**。

## 关键约束：圆形屏的可视区是内切圆

1.85B 的显示区是圆形，四角被边框遮住。圆心 (180,180)、半径 172 为安全区。
任意 y 处可用宽度为 `2·√(172² − (y−180)²)`：

| y | 距圆心 | 可用宽度 |
|---|---|---|
| 62（顶部图标行） | 118 | ~250px |
| 150（码框） | 30 | ~339px |
| 318（键盘底部） | 138 | ~205px |
| 340 | 160 | ~126px |
| 352（圆底） | 172 | 0 |

**这就是为什么底部不能放确认按钮**——圆底太窄。

## 修法：运行时按实际分辨率自适应

两屏都在 `Create()` 里读 `lv_display_get_horizontal_resolution()`，
`<=480` 判定为圆形小屏，走紧凑版面；否则保持原 720 版面（P4 不受影响）。

```cpp
lv_display_t* disp = lv_display_get_default();
int32_t w = lv_display_get_horizontal_resolution(disp);
g_compact = (w <= 480);
```

原来的 `constexpr int kPanelSize = 720;` 等改成了运行时函数
（`PanelPx() / RingSize() / ContentW() / HeaderH() / PadX() / BackBtnSize()`），
避免任何一处漏改又退回写死值。

### 康环主界面（`care_ring_screen.cc`）

| 元素 | 720 版 | 360 紧凑版 |
|---|---|---|
| 环比直径 | 400 | 170 |
| 环顶部 y | 146 | 96 |
| 环边宽 | 5 | 3 |
| 康图 | 220px 原尺寸 | 用 `lv_image_set_scale` 缩到内圈 |
| 顶部图标行 | Logo+标题+副标题，WiFi/battery 在 x=516/552 | 齿轮(x=56)/WiFi(x=168)/电量(x=278) 三个字体图标，y=62 |
| 状态行 | y = ring_y+ring+18，字号 30 | y=276，字号 20 |
| A/B/C 键 | 150×50，gap 14 | 50×30，gap 5，y=304 |

设置入口在小屏上变成左上角齿轮图标（`FONT_AWESOME_GEAR`），
WiFi 图标热区用 `lv_obj_set_ext_click_area(16)` 放大到手指能点。

### 绑定页（`device_binding_screen.cc`）

紧凑版面（绝对坐标，圆内）：

```
y=118   标题「设备未绑定」（字号 20，居中）
y=150   6 个码框：32×36，gap 5  -> 总宽 217
y=194   数字键盘 4 行×3 列：62×28，gap 6/4 -> 198×124
        底部 318，此时可用宽 205 > 198 ✓
```

**没有「确认绑定」按钮**：输满 6 位自动提交（`OnDigitKey` 里检测长度）。
`StartBind()` 内有 `s_query_busy` 的 CAS，重复提交安全。

其他状态同样做了紧凑版面：
- 查询中：单行提示 y=170
- 查询失败：标题 + 原因 + 「重试」按钮（132×44 @ y=226）
- 已绑定：三行文本（家庭/模式/成员）+ 「刷新」「开始使用」两个 88×44 按钮

底部 hint 标签在圆形屏上必然被裁（y=308 处仅 ~230px），
紧凑版面直接不显示，改由 `compact_title`（y=118 那行）做状态反馈，
比如输满 6 位后显示「正在绑定…」。

## 顺带修掉的阻塞问题

开机绑定状态查询原来只试 2 次，失败就**停在康环、永远进不了绑定页**。
真机上实测到过 `HTTP status=-1`（开机瞬间 OTA/语音 WS 同时在建 TLS，抢占超时）。

改成：
- 重试 4 次（2.5s / 2s 间隔）
- **即使查询失败也进绑定页**（页内自带「重试」和配对码输入）

否则网络抖一次，用户既看不到状态也没法输码。

## 真机验证

```
I (31885) CareRing: layout: panel=360 ring=170 compact=1
I (31945) CareRing: screen created mode=C
I (39575) DeviceBinding: boot binding check attempt=0 ok=1 bound=0
I (39575) DeviceBinding: layout: panel=360 compact=1
I (39625) DeviceBinding: boot: unbound(query_ok=1) -> device binding screen
I (45525) DeviceBinding: binding state: bound=0 family= mode= members=0
```

两屏都正确识别 360 圆形屏并进入紧凑版面。

## 复现

```powershell
# 只改 UI 时只写 app 分区
python -m esptool --chip esp32s3 -p COM9 -b 921600 write_flash --flash_size 16MB `
  0x60000 build\xiaozhi.bin
```

布局日志关键字：`layout: panel=360 ... compact=1`。
若看到 `compact=0`，说明读到的分辨率不是 360，检查 LVGL 显示注册宽度。
