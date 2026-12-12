# App Review 2.1 回复与录屏脚本（2026-12-12）

> 用途：App Store Connect → 版本 1.0 → Resolution Center 回复 + App Review Information → Notes。

## 英文回复（可直接粘贴到 Resolution Center）

```
Hello App Review Team,

Thank you for the guidance. Below is the requested information.

1) APP PURPOSE & TARGET AUDIENCE
Lingdong Kangyang Cloud (灵动康养云) is a personal and family health-care assistant for Chinese-speaking adults (45+) and their family caregivers. It helps users record daily health information (meals, sleep, symptoms, mood), store check-up reports and tongue images, view data from wearable devices (heart rate, blood pressure, SpO2, sleep, steps), and ask an AI care assistant questions based on their own records. It is a wellness/self-care tool, not a medical device: it does not diagnose, prescribe, or replace doctors, and emergency cases are directed to 120. No public social feed, no ads, no in-app purchases.

2) SETUP & ACCESS
- Demo account: phone 19900000001, password Ldky2026iOS (already in App Review Information).
- After login: Home (今日), Ask (问询), Archive (档案), Profile (我的).
- Typical flow: Home → "开始今日康养问询" → type a question → AI answer with today's context; Archive → health overview / metrics / reports; Profile → devices / privacy.
- Account deletion: Profile → 隐私与数据 → 申请注销账号 (request is queued and processed within 15 business days, as stated in-app; health data deletion is available on the same page).
- Wearable demo: Profile → 智能穿戴设备 → 扫描 (requires a physical Veepoo/CoolWear device and Bluetooth permission; without a device the app clearly shows "未发现设备").
- Apple Health demo: Profile → 设备与数据同步 → Apple 健康 → 授权 → 同步到档案 (requires HealthKit permission).

3) EXTERNAL SERVICES / PLATFORMS
- Our backend API: https://tend.ldityun.com (account, health records, devices, AI orchestration).
- Tencent Cloud ASR/TTS for speech-to-text and text-to-speech.
- DeepSeek and Alibaba Qwen LLM APIs for AI care responses (server-side only; API keys never in the app).
- Veepoo BLE SDK and CoolWear Bluetooth SDK for wearable connectivity.
- Apple HealthKit for reading/writing user-authorized health data.
- No advertising SDK, no third-party analytics, no cross-app tracking.

4) REGIONAL DIFFERENCES
The app behaves consistently in all regions. Content is Chinese-first (the service targets Chinese-speaking users); no feature is geo-locked. Emergency guidance uses the local emergency number shown in-app (120 in mainland China).

5) REGULATED INDUSTRY / PROTECTED MATERIAL
The app provides general wellness and TCM-inspired self-care information only. It is not a medical device, does not provide diagnosis or prescriptions, and displays "仅供参考，不替代医生诊疗；急症请拨打 120" throughout. Users may upload their own reports/photos; we do not include protected third-party content. No telemedicine or pharmacy service is provided.

6) IN-APP PURCHASE
None. The app is free; there is no paid content, subscription, or IAP product.

7) USER-GENERATED CONTENT
User content (daily reports, photos, questions) is private to the user's account; there is no public feed, sharing to other users, or social interaction. Therefore content reporting/blocking is not applicable. Account deletion and data deletion are available in-app.

A screen recording on a physical iPhone (iOS 26, latest build 1.0 (30)) is attached, starting from app launch and covering login, main tabs, AI question, archive, wearable page and the account-deletion request entry.

Please let us know if anything else is needed.

Best regards,
Guangzhou Lingdong Cloud Technology Co., Ltd
```

## 中文说明（发给自己/客服）

同上，核心点：免费无内购、非医疗器械、AI 仅参考、演示账号、外部服务清单、全球一致、账号注销入口。

## 录屏脚本（必须真机、最新系统、从启动开始）

1. 桌面点 App 图标启动；
2. 登录页 → 输入演示账号 `19900000001 / Ldky2026iOS` → 登录；
3. 首页：上下滑动、点「开始今日康养问询」→ 问一句「我今天血压怎么样」→ 等回答；
4. 档案：健康概览、指标、体检；
5. 我的 → 智能穿戴设备 → 扫描（无设备时显示未发现，也要录）；
6. 我的 → 隐私与数据 → 申请注销账号（**只点到确认弹窗，不要真的提交**，避免删掉演示数据）；
7. 结束。

录屏用 iPhone 控制中心「屏幕录制」，保存后到 App Store Connect Resolution Center 回复里附件上传。
