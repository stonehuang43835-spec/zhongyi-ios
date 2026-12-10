# 鸿蒙 1.2.14 交付报告（harmony-1211，2026-11-28）

> 本文件只记录构建/签名/静态校验证据，不含密钥/口令/token。
> **运行时 UI 未验证**：本机无鸿蒙设备、DevEco 模拟器镜像不可下载（证据见 §5），不写"已验证"。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| 版本 | **1.2.14 / versionCode 1002014**（buildVersion 17，bundle `com.lingdong.kangyang.voice`） |
| HAP | `D:\DSH\zhongyi\hardware\harmonyos\lingdong-kangyang-harmonyos-1.2.14.hap` |
| HAP 大小 / SHA256 | 8,220,612 B / `1159A89E41632D6F42AB67F0EBAF74C09850AD370816B4A9C959854D58994B44` |
| APP | `D:\DSH\zhongyi\hardware\harmonyos\lingdong-kangyang-harmonyos-1.2.14.app` |
| APP 大小 / SHA256 | 2,707,920 B / `F76CAEA395394E9889886FEA8CD3214F7F468AB574F369935DF815284800F6D2` |
| 签名 HAP | `release-keys\entry-default-release.hap`（与分发包 HAP 同 SHA256） |
| APP 内嵌 HAP | `entry-default.hap` SHA256 = 签名 HAP（MATCH=True） |

## 2. 构建 / 签名 / verify（全部通过）

| 步骤 | 结果 |
|---|---|
| `hvigorw clean`（工程根） | BUILD SUCCESSFUL 3s 557ms；clean 后 `entry/build` 不存在 |
| assembleHap（clean 后） | BUILD SUCCESSFUL 24s 402ms，0 error |
| assembleApp（clean 后） | BUILD SUCCESSFUL 34s 255ms |
| 签 HAP / 替换 APP 内 HAP / 签 APP | sign-app success |
| verify APP（脚本第 5 步） | `verify: Verify success` / `verify-app success`（14:28:08） |
| verify HAP（附加） | `verify-app success`（`_verify/verify1214_hap.cer/.p7b`） |
| HAP module.json | versionCode=1002014 / versionName=1.2.14 / bundle 正确 |

日志：`_build_1214_release.log` + `_build_1214_release_summary.log`。

## 3. 本次改动（仅 hardware/harmonyos/**）

### 3.1 严禁"待同步/正在解析/正在分析"空态：统一 last-known 缓存 + 历史优先
- 新增通用持久化缓存 `last_known_cache`（preferences，JSON + 时间戳），覆盖 7 类数据：
  首页可穿戴 summary+metrics、健康状态 overview+AI、历史档案（按 period）、报告列表（checkups）、健康文档、设备面板、舌象历史。
- 行为：打开页面先读缓存**立即展示最近一次成功数据**并显示「最近记录 · 今天/昨天/MM-dd HH:mm」，随后后台请求原地更新；**刷新失败保留旧数据不清空**；仅从未有过记录才显示「暂无记录/暂无XX」；成员切换时清理成员作用域数据避免串档。
- 静态空态文案清理（Index.ets 内引用）：`待同步/等待同步/正在解析/正在分析/正在思考/正在读取/加载中/正在计算` **0 处**；`等待戒指同步`→`暂无记录`；`已连接，待同步`→`暂无记录`；`正在读取戒指周期设置…`/`正在读取…` 移除。
- 相关旧资源 key（arc_loading/fa_loading/tg_history_loading/h3_review_loading/h2_chart_loading/h2_reading_wearable/h2_ring_status_pending/an_chat_thinking/g_loading/h2_calculating）已无引用（保留资源向后兼容，不破坏旧包）。

### 3.2 所有"正在解析/正在分析/加载中"→ 爱马仕橙 + 动态百分比
- `AiProgressRow` 升级 V2：`running` 驱动，5%→92% ease-out（≈25s，300ms tick），**运行结束时先展示 100% 约 400ms 再隐藏**；组件卸载清理定时器；不传 running 时默认 true（兼容旧调用）。
- **全量替换 27 处 `LoadingProgress()` 为 0 处**，覆盖首页/健康状态/历史档案/报告/文档/设备/舌象/目标/任务/时间线/趋势/邀请/康养师/指标详情/心理量表/SOAP/健康工具/今日准则/ECG AI/康养画像/启动页/生理期/戒指同步等全部加载提示。
- 列表页在刷新时保留旧列表可见（进度条 + 旧数据同时展示），仅空数据且非加载中显示"暂无"。

### 3.3 聊天"正在思考"→ 3 点跳动
- 新增 `ThinkingDots` 组件：文案「正在思考」（10 语言）+ 3 个点按 320ms 循环依次点亮并上跳；组件卸载自动清理定时器；AI 对话加载态使用它，结束即消失。

### 3.4 i18n
- 新增 4 key × 10 语言：`an_loading`（正在加载… {0}%）、`an_archive`（正在汇总历史档案… {0}%）、`an_thinking_label`（正在思考）、`lk_empty`（暂无记录）。
- base+9 全部 **950 key**：missing/extra/dup/empty 全 0；后端返回中文数据原样展示。

## 4. 无设备静态验证

| 验证项 | 结果 |
|---|---|
| 资源引用 | Index/Api/Notify/EntryAbility 共 898 个不同 string 引用，base 缺失 **0** |
| 编译资源 | HAP 内 `resources.index`（627,408 B）含 4/4 新 key；en/th/km/my/lo 译文抽查全部命中 |
| ArkTS 产物 | `ets/modules.abc`（3,082,864 B）检出 `ThinkingDots`/`AiProgressRow`/`saveLastKnown`/`readLastKnown`/`lastKnownLabel`/`loadCheckupsCache`/`loadDevicesCache`/`womenLoading` |
| 加载态审计 | `LoadingProgress()` 剩余 **0**；静态加载/待同步文案剩余 **0**（仅代码注释） |
| HAP 结构 | 19 条目、无 sourceMaps；APP 内嵌 HAP SHA256 与签名 HAP 一致 |

## 5. 运行时验证：当前受签名信任阻塞（设备已出现，非"无设备"）

- 现状：`hdc list targets` = `63Q0225C25022158`，真机 **HUAWEI Mate 80 Pro（SGT-AL50，HarmonyOS 7.0.0.111(SP12C00E111R3P3)，API 26）**，UDID `735D1C817A1AA35FBCA0CD5D1BB57661BF8BBE303CEAC7DFD15636B54951B8B2`（证据：`_scratch/harmony_device_verify/device_install_attempt.txt`）。
- **安装失败**：`hdc install -r lingdong-kangyang-harmonyos-1.2.14.hap` → `error: failed to install bundle. code:9568322 error: signature verification failed due to not trusted app source`。原因：本项目 HAP 用**发布证书（AppGallery release profile）**签名，只能走应用市场分发，不允许侧载。
- 可用调试签名材料：`C:\Users\surface\.ohos\config\default_LingdongKangyang_*.{p12,p7b,cer,csr}`（DevEco 自动调试签名，type=debug、developer-id=14274553、有效期 2026-11-24~2027-11-24），但其 profile 的 `debug-info.device-ids` 仅绑定旧设备 UDID `08C04E3D7E93AF76CD584A9E24135C8525B9B7888FD21D6E796B9D804A11BD76`（Round 47 Mate 70），**不包含当前 Mate 80 UDID**；且 p12 口令为 DevEco 账号安全存储，未在工程/配置中以明文存在。
- 因此本机无法自行完成 1.2.14 侧载：需要 **DevEco Studio 在已登录华为开发者账号（14274553）且当前设备在线时重新“自动生成签名”**（会生成包含当前 UDID 的 debug profile），或提供含当前 UDID 的 debug profile + keystore 口令。
- 环境侧旧阻塞证据（保留）：`_scratch/cross_client_verify/harmony_emulator_blocked.md`（模拟器镜像 CDN 下载 0 字节）。
- **结论：1.2.14 运行时 UI 仍未验证**；安装/启动/各页交互需在上述签名就绪后执行，复测清单见 §6。

## 6. 复测命令与清单

```powershell
hdc list targets
hdc install -r D:\DSH\zhongyi\hardware\harmonyos\lingdong-kangyang-harmonyos-1.2.14.hap
hdc shell aa start -a EntryAbility -b com.lingdong.kangyang.voice
hdc shell uitest dumpLayout
hdc shell uitest uiInput click <x> <y>
hdc shell snapshot_display -f /data/local/tmp/shot.jpeg
hdc file recv /data/local/tmp/shot.jpeg D:\DSH\zhongyi\hardware\harmonyos\_verify\shots_1214\shot.jpeg
hdc shell hilog
```
1. 冷启动/断网/弱网打开首页：先显示上次数据 + 「最近记录 · 时间」，无"待同步"；刷新中列表不清空。
2. 健康状态页：先显示 last-known 分数与解读；加载为橙色动态百分比，结束短暂 100%；刷新失败保留旧数据。
3. 历史健康档案：日/周/月/年切换先显示该周期缓存；加载橙色百分比。
4. 报告列表/文档列表/设备面板/舌象历史：打开先显示缓存 + 时间戳；空数据且非加载中才"暂无记录"。
5. 报告解析（上传/解析）：橙色动态百分比；网络失败保留旧列表。
6. AI 各加载处（健康状态/AI 解读/今日准则/ECG/康养画像/健康工具/量表/SOAP）：橙色动态百分比。
7. 聊天发送：显示「正在思考」+3 点跳动，回复结束/出错后立即消失（无残留定时器）。
8. 抓 hilog 无 JS error/crash；截图存档。

## 7. 发布后在线校验（已完成，PASS）

- 脚本：`_scratch/verify_online_harmony_1214.ps1`（只读），2026-11-28 14:33 实测：
  - manifest：harmonyVersion=**1.2.14**、harmonyVersionCode=**1002014**、harmonyUrl=`/downloads/lingdong-kangyang-harmonyos-1.2.14.hap`、harmonySize=**8,220,612**、harmonySha256=`1159A89E…8994B44` → 全部 PASS；
  - 在线 HAP 实下载 8,220,612 B，SHA256=`1159A89E41632D6F42AB67F0EBAF74C09850AD370816B4A9C959854D58994B44` → PASS（与本地构建一致）。
  - 证据：`_verify/online_verify_1214.txt`。
- 安装说明页 `https://tend.ldityun.com/downloads/harmony-install.html`：HEAD **200**，`text/html` 4,436 B；UTF-8 解码后标题「灵动康养云 · 鸿蒙安装说明」，内容含「开发者模式 / hdc / 自动签名 / 应用市场 / APK / HarmonyOS 4.x」等，且明确说明"HAP 不能像 APK 直接安装、发布签名零售设备需用 DevEco 自动签名"——与本机实测（release HAP `hdc install` 报 9568322）一致，页面无需修改。
- 运行时：仍**未验证**（真机已连接但签名信任阻塞，见 §5；待 DevEco 自动签名安装后补测）。
