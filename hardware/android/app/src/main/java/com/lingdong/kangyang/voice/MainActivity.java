package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.graphics.Color;
import android.os.Bundle;
import android.view.View;
import android.view.Window;
import android.view.WindowManager;
import android.widget.ImageView;
import android.widget.TextView;

import androidx.appcompat.app.AppCompatDelegate;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.os.LocaleListCompat;
import androidx.fragment.app.Fragment;

import com.google.android.material.floatingactionbutton.FloatingActionButton;

/** 原生主壳：Fragment + BottomBar + 中央语音 FAB。 */
public class MainActivity extends BaseActivity {
    private final Fragment[] fragments = new Fragment[]{
            new HomeFragment(), new ChatFragment(), new CareFragment(), new ProfileFragment()
    };
    private final int[] navIds = {R.id.navHome, R.id.navChat, R.id.navCare, R.id.navProfile};
    private final int[] iconIds = {R.id.iconHome, R.id.iconChat, R.id.iconCare, R.id.iconProfile};
    private final int[] labelIds = {R.id.labelHome, R.id.labelChat, R.id.labelCare, R.id.labelProfile};
    private int currentTab = 0;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        // 2026-12-11 全局强制：新安装/首次启动先引导配齐权限
        if (PermissionSetupActivity.needsSetup(this)) {
            startActivity(PermissionSetupActivity.intent(this, true));
            finish();
            return;
        }
        String referralCode = referralCodeFrom(getIntent());
        if (!referralCode.isEmpty()) {
            if (new SessionStore(this).token().trim().isEmpty()) {
                startActivity(new Intent(this, RegisterActivity.class)
                        .putExtra(RegisterActivity.EXTRA_REFERRAL_CODE, referralCode));
            } else {
                startActivity(new Intent(this, ReferralActivity.class));
            }
            finish();
            return;
        }
        String inviteCode = inviteCodeFrom(getIntent());
        if (!inviteCode.isEmpty()) {
            if (new SessionStore(this).token().trim().isEmpty()) {
                startActivity(new Intent(this, RegisterActivity.class)
                        .putExtra(RegisterActivity.EXTRA_INVITE_CODE, inviteCode));
                finish();
                return;
            } else {
                startActivity(new Intent(this, JoinFamilyActivity.class)
                        .putExtra(JoinFamilyActivity.EXTRA_CODE, inviteCode));
                finish();
                return;
            }
        }
        SessionStore sessionStore = new SessionStore(this);
        if (sessionStore.token().trim().isEmpty()) {
            startActivity(new Intent(this, LoginActivity.class));
            finish();
            return;
        }
        if (sessionStore.isCoach()) {
            startActivity(new Intent(this, CoachMainActivity.class));
            finish();
            return;
        }
        String openMetric = getIntent() == null ? "" : getIntent().getStringExtra("open_metric");
        if (openMetric != null && !openMetric.isEmpty()) {
            Intent detail = new Intent(this, MetricDetailActivity.class);
            detail.putExtra(MetricDetailActivity.EXTRA_METRIC, openMetric);
            startActivity(detail);
            finish();
            return;
        }
        setContentView(R.layout.activity_main);
        applyStatusBar();
        int startTab = 0;
        if (getIntent() != null && getIntent().hasExtra("tab")) {
            startTab = getIntent().getIntExtra("tab", 0);
        } else if (savedInstanceState != null) {
            startTab = getSharedPreferences("main_state", MODE_PRIVATE).getInt("last_tab", 0);
        }
        selectTab(startTab);
        if (handleNotificationTarget(getIntent())) return;
        VoicePlaybackStore.ensureDefaultFromProfile(this, null);
        maybeShowDebugTokenDialog(getIntent());
        maybeOpenDebugShare(getIntent());
        maybeOpenDebugEcg(getIntent());
        maybeOpenDebugYcCaps(getIntent());
        maybeOpenDebugVoice(getIntent());
        maybeOpenDebugRealtime(getIntent());
        maybeOpenDebugLiveKit(getIntent());
        maybeDebugSpeak(getIntent());
        maybeDebugSedentary(getIntent());
        maybeOpenDebugDailyReport(getIntent());
        maybeDebugWakeTest(getIntent());
        maybeDebugWakeText(getIntent());
        maybeDebugDialogue(getIntent());
        maybeOpenDebugQwen(getIntent());
        maybeTestLocalTts(getIntent());
        maybeTestVoiceProgress(getIntent());
        maybeFocusChatInput(getIntent());
        HealthMonitorService.start(this);
        for (int i = 0; i < navIds.length; i++) {
            final int index = i;
            findViewById(navIds[i]).setOnClickListener(v -> selectTab(index));
        }
        FloatingActionButton fab = findViewById(R.id.fabVoice);
        fab.setOnClickListener(v -> startActivity(new Intent(this, VoiceActivity.class)));
        UpdateManager.check(this, false);
        syncAccountLanguage(sessionStore);
    }

    /** 通知点击兜底路由：未知 target 也落到家庭关怀/提醒 tab，不留在空白首页。 */
    private boolean handleNotificationTarget(Intent intent) {
        if (intent == null) return false;
        String target = intent.getStringExtra(NotificationRouter.EXTRA_TARGET);
        if (target == null || target.trim().isEmpty()) return false;
        String value = target.trim();
        if (NotificationRouter.TARGET_REMINDERS.equals(value)) {
            selectTab(2);
            return false;
        }
        Intent next = NotificationRouter.forTarget(this, value);
        android.content.ComponentName component = next.getComponent();
        if (component != null && !getClass().getName().equals(component.getClassName())) {
            startActivity(next);
            finish();
            return true;
        }
        selectTab(next.getIntExtra("tab", 2));
        return false;
    }

    /** task-58：从语音兜底「改用文字提问」跳来时，切到聊天 tab 并聚焦输入框。 */
    private void maybeFocusChatInput(android.content.Intent intent) {
        if (intent == null || !intent.getBooleanExtra("focus_chat_input", false)) return;
        getWindow().getDecorView().postDelayed(() -> ChatFragment.focusActiveInput(this), 700);
    }

    /** debug-only：带三餐中文预填打开今日上报，验证档案饮食匹配预警。 */
    private void maybeOpenDebugDailyReport(android.content.Intent intent) {
        if (intent == null) return;
        if ((getApplicationInfo().flags & android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) == 0) return;
        if (!intent.getBooleanExtra("debug_open_daily_report", false)) return;
        android.content.Intent report = new android.content.Intent(this, DailyReportActivity.class);
        for (String key : new String[]{"debug_breakfast", "debug_lunch", "debug_dinner", "debug_snacks"}) {
            String value = intent.getStringExtra(key);
            if (value != null) report.putExtra(key, value);
        }
        startActivity(report);
    }

    /** debug-only：模拟"已连续久坐 N 分钟"验证通知+语音；生产包不会执行。 */
    private void maybeDebugSedentary(android.content.Intent intent) {
        if (intent == null) return;
        if ((getApplicationInfo().flags & android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) == 0) return;
        int minutes = intent.getIntExtra("debug_sedentary_minutes", 0);
        if (minutes <= 0) return;
        getWindow().getDecorView().postDelayed(() -> {
            SedentaryReminder.debugSetLastMovement(this,
                    System.currentTimeMillis() - minutes * 60_000L);
            SedentaryReminder.invalidateRemindersCache(this);
            SedentaryReminder.check(this);
        }, 2500);
    }

    /** debug-only: show a mock TokenRequired dialog for task-85 verification. */
    private void maybeShowDebugTokenDialog(android.content.Intent intent) {
        if (intent == null || !intent.getBooleanExtra("debug_token_required", false)) return;
        getWindow().getDecorView().postDelayed(() -> TokenGate.show(this,
                "{\"code\":\"TokenRequired\",\"feature\":\"report_parse\","
                        + "\"required_tokens\":10,\"balance\":0}",
                () -> NativeUi.toast(this, "TokenRequired retry")), 900);
    }

    /** debug-only: 验证语音解析/播放进度 HUD（截图用）。 */
    private void maybeTestVoiceProgress(android.content.Intent intent) {
        if (intent == null || !intent.getBooleanExtra("hud_test", false)) return;
        VoiceProgressHud.showParsing(this, "正在识别语音…");
        VoiceProgressHud.notifyPlayback(1200, 6000, true);
        getWindow().getDecorView().postDelayed(() -> {
            VoiceProgressHud.hideParsing(this);
            VoiceProgressHud.notifyPlayback(3600, 6000, true);
        }, 2500);
        getWindow().getDecorView().postDelayed(() -> VoiceProgressHud.notifyPlayback(0, 0, false), 6000);
    }

    /** debug-only: open CloudVoiceActivity for task-97 evidence. */
    /** 调试：am start ... --es tts_test "文本" 验证本地 sherpa-onnx VITS 播报（不进入正式 UI）。 */
    private void maybeTestLocalTts(android.content.Intent intent) {
        if (intent == null) return;
        if ((getApplicationInfo().flags & android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) == 0) return;
        final String text = intent.getStringExtra("tts_test");
        if (text == null || text.trim().isEmpty()) return;
        if (intent.getBooleanExtra("server_tts_test", false)) {
            // 验证 ServerTts 的本地优先路径（本地失败会回退云端；此处无 baseUrl 仅验证本地）。
            ServerTts tts = new ServerTts(this, "", "", new LocalTts());
            tts.speak(text.trim());
            return;
        }
        if (intent.getBooleanExtra("local_tts_test", false)) {
            LocalTts local = new LocalTts();
            local.init(this, () -> local.speak(text.trim()), null);
            return;
        }
        new Thread(() -> SherpaTts.get(this).speakBlocking(text.trim()), "sherpa-tts-test").start();
    }


    private void maybeOpenDebugVoice(android.content.Intent intent) {
        if (intent == null || !intent.getBooleanExtra("debug_open_voice", false)) return;
        getWindow().getDecorView().postDelayed(() -> {
            if (isFinishing()) return;
            android.content.Intent launch = new android.content.Intent(this, CloudVoiceActivity.class);
            String mock = intent.getStringExtra("mock_command_json");
            if (mock != null && !mock.isEmpty()) launch.putExtra("mock_command_json", mock);
            startActivity(launch);
        }, 700);
    }

    private void maybeDebugWakeTest(android.content.Intent intent) {
        if (intent == null || !intent.getBooleanExtra("debug_wake_test", false)) return;
        getWindow().getDecorView().postDelayed(() -> {
            if (isFinishing()) return;
            startService(new android.content.Intent(this, WakeWordService.class).setAction("TEST_WAKE"));
        }, 8000);
    }

    private void maybeDebugDialogue(android.content.Intent intent) {
        if (intent == null) return;
        String questions = intent.getStringExtra("debug_dialogue");
        String questionsFile = intent.getStringExtra("debug_dialogue_file");
        if ((questions == null || questions.trim().isEmpty())
                && (questionsFile == null || questionsFile.trim().isEmpty())) return;
        android.content.Intent service = new android.content.Intent(this, WakeWordService.class)
                .setAction("TEST_DIALOGUE");
        if (questionsFile != null && !questionsFile.trim().isEmpty()) {
            service.putExtra("questions_file", questionsFile.trim());
        } else {
            service.putExtra("questions", questions);
        }
        androidx.core.content.ContextCompat.startForegroundService(this, service);
    }

    private void maybeDebugWakeText(android.content.Intent intent) {
        if (intent == null) return;
        String text = intent.getStringExtra("debug_wake_text");
        if (text == null || text.trim().isEmpty()) return;
        getWindow().getDecorView().postDelayed(() -> {
            if (isFinishing()) return;
            android.content.Intent svc = new android.content.Intent(this, WakeWordService.class)
                    .setAction("TEST_WAKE_TEXT")
                    .putExtra("text", "你好小安，" + text.trim());
            startService(svc);
        }, 1500);
    }

    private void maybeOpenDebugLiveKit(android.content.Intent intent) {
        if (intent == null || !intent.getBooleanExtra("debug_open_livekit", false)) return;
        getWindow().getDecorView().postDelayed(() -> {
            if (isFinishing()) return;
            android.content.Intent launch = new android.content.Intent(this, LiveKitVoiceActivity.class);
            String query = intent.getStringExtra("debug_livekit_query");
            if (query != null && !query.isEmpty()) launch.putExtra("test_query", query);
            startActivity(launch);
        }, 900);
    }

    private void maybeOpenDebugQwen(android.content.Intent intent) {
        if (intent == null || !intent.getBooleanExtra("debug_open_qwen", false)) return;
        getWindow().getDecorView().postDelayed(() -> {
            if (isFinishing()) return;
            android.content.Intent launch = new android.content.Intent(this, RealtimeVoiceActivity.class);
            launch.putExtra("qwen_realtime", true);
            startActivity(launch);
        }, 900);
    }

    private void maybeDebugSpeak(android.content.Intent intent) {
        if (intent == null) return;
        String text = intent.getStringExtra("debug_speak_text");
        if (text == null || text.trim().isEmpty()) return;
        try {
            android.content.Intent service = new android.content.Intent(this, WakeWordService.class)
                    .setAction("TEST_SPEAK")
                    .putExtra("text", text.trim());
            androidx.core.content.ContextCompat.startForegroundService(this, service);
        } catch (Throwable ignored) {
        }
    }

    private void maybeOpenDebugRealtime(android.content.Intent intent) {
        if (intent == null || !intent.getBooleanExtra("debug_open_realtime", false)) return;
        getWindow().getDecorView().postDelayed(() -> {
            if (isFinishing()) return;
            android.content.Intent launch = new android.content.Intent(this, RealtimeVoiceActivity.class);
            String query = intent.getStringExtra("debug_voice_query");
            if (query != null && !query.isEmpty()) launch.putExtra("test_query", query);
            String sequence = intent.getStringExtra("debug_voice_sequence");
            if (sequence != null && !sequence.isEmpty()) launch.putExtra("test_sequence", sequence);
            startActivity(launch);
        }, 900);
    }

    /** debug-only: open ShareCardActivity from adb intent extras for task-81 evidence. */
    private void maybeOpenDebugShare(android.content.Intent intent) {
        if (intent == null || !intent.getBooleanExtra("debug_open_share", false)) return;
        getWindow().getDecorView().postDelayed(() -> {
            if (isFinishing()) return;
            startActivity(new android.content.Intent(this, ShareCardActivity.class));
        }, 700);
    }

    /** debug-only: open YC capability probe from adb (read-only, no binding). */
    private void maybeOpenDebugYcCaps(android.content.Intent intent) {
        if (intent == null || !intent.getBooleanExtra("debug_yc_caps", false)) return;
        intent.removeExtra("debug_yc_caps");
        getWindow().getDecorView().postDelayed(() -> {
            if (isFinishing()) return;
            startActivity(new android.content.Intent(this, YcCapabilityProbeActivity.class));
        }, 700);
    }

    /** debug-only: open ECG activity from adb intent extra for real-device evidence. */
    private void maybeOpenDebugEcg(android.content.Intent intent) {        if (intent == null || !intent.getBooleanExtra("debug_open_ecg", false)) return;
        getWindow().getDecorView().postDelayed(() -> {
            if (isFinishing()) return;
            startActivity(new android.content.Intent(this, EcgMeasureActivity.class));
        }, 700);
    }

    @Override
    protected void onResume() {
        super.onResume();
        HealthMonitorService.start(this);
        // 老人外出定位：以服务端设置为准，本机登录的就是被开启的老人时才采样。
        ElderLocationSync.refresh(this);
        // 用户开启过“小安”唤醒时，回到前台自动续启（后台/开机被清理后的兜底）。
        WakeWordService.resumeIfEnabled(this);
        WakeWordService.ensureStarted(this);
        WearableFrameworkSelfCheck.log(this);
        // task-57 P0：登录/回前台时校验本地智能穿戴设备绑定归属（账号切换/已绑其他账户则清除并断开）。
        RingSessionGuard.onLogin(this);
        // 2026-12-11 P0：已绑定但未设置设备密码的设备，进入 App 就补设（防止其他 App 用 0000 连接）
        // 2026-12-13 修复：更新提示优先级更高，提示显示期间 DevicePwdGuard 会让路；
        // 提示关闭后再补设，避免设备密码页抢前台把更新弹窗盖住（UPD-001）。
        DevicePwdGuard.check(this);
        scheduleDevicePwdAfterUpdate();
        // 2026-12-11 P0：未设设备密码时每 4 小时提醒一次
        DevicePwdReminder.checkAndNotify(this);
        // 2026-12-12 P0（用户强制）：血压个人校准必须对所有端口生效。
        // 每次回前台把本地校准同步到服务端，换手机/重装/多端登录后 ESP 也能用同一偏移。
        // 只在已校准时同步，避免新装设备用 0/0 覆盖掉服务端已有校准。
        try {
            BpCalibrationStore bpStore = new BpCalibrationStore(this);
            if (bpStore.hasCalibration()) bpStore.syncToServer();
        } catch (Throwable ignored) {
        }
        // task-35：打开 App 视为活动，重置久坐计时并检查每日提醒。
        SedentaryReminder.onAppOpened(this);
        SedentaryReminder.check(this);
        // task-51：更新包下载完成后回到 App 自动补弹安装提示（锁屏/后台时曾发通知）。
        UpdateDownloads.ensureChannel(this);
        UpdateDownloads.checkCompletion(this);
        if (UpdateDownloads.hasPendingPrompt(this)) {
            UpdateDownloads.clearPendingPrompt(this);
            try {
                startActivity(InstallPromptActivity.intent(this, UpdateDownloads.version(this)));
            } catch (Throwable ignored) {
            }
        }
        // 已配对过智能穿戴设备时，回到 App 静默自动连接并同步一次（详见 RingAutoSync）：
        // 用户不用再每次点进「智能穿戴设备」页才有数据。
        // 换新手机/重装/重登后本地缓存为空：先从后端恢复账号绑定的穿戴设备（MAC 绑账号），再自动同步。
        android.util.Log.i("MainActivity", "onResume: schedule ring restore + RingAutoSync");
        new android.os.Handler(android.os.Looper.getMainLooper()).postDelayed(() -> {
            RingDeviceRestore.maybeRestore(MainActivity.this, false, (restored, name) -> {
                if (restored) {
                    android.util.Log.i("MainActivity", "ring binding restored from cloud: " + name);
                    RingSessionGuard.onLogin(MainActivity.this);
                }
                RingAutoSync.maybeSync(MainActivity.this);
            });
        }, 1200);
        // 2026-12-12：回前台即广播一次"穿戴数据可能已变"，让首页/下钻页按同一机制刷新
        // （即使本轮 BLE 同步失败，页面也要重新判断新鲜度/过期横幅，而不是继续显示旧值）。
        new android.os.Handler(android.os.Looper.getMainLooper()).postDelayed(
                () -> WearableRefreshBus.notifyChanged(MainActivity.this, "resume"), 1600);
        FamilyJoinNotifier.checkAll(this);
        ReminderScheduler.refresh(this);
        // 用户自定义提醒（今日/我的康养页添加）：每次回前台按最新配置重排，防止杀后台后丢失。
        CustomReminderScheduler.rescheduleAll(this);
        ReminderScheduler.scheduleDailyRefresh(this);
        SleepGuard.ensureStarted(this);
        maybePromptFamilyNotifications();
        if (new SessionStore(this).token() != null
                && !new SessionStore(this).token().trim().isEmpty()) {
            RealtimeNotifyService.start(this);
        }
    }

    /** 检测到家庭待审核申请但通知被系统关闭时，引导开启。 */
    private void maybePromptFamilyNotifications() {
        if (!FamilyJoinNotifier.consumeNotificationBlocked(this)) return;
        if (!FamilyJoinNotifier.notificationsEnabled(this)) {
            new androidx.appcompat.app.AlertDialog.Builder(this)
                    .setTitle("家庭申请通知未开启")
                    .setMessage("有新的家庭成员申请，但系统通知权限被关闭，无法弹出提醒。请在系统设置中允许「灵动康养云」通知。")
                    .setNegativeButton("稍后", null)
                    .setPositiveButton("去开启", (d, w) -> {
                        try {
                            android.content.Intent intent = new android.content.Intent(
                                    android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS);
                            intent.putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, getPackageName());
                            startActivity(intent);
                        } catch (Throwable ignored) {
                        }
                    })
                    .show();
        }
    }

    /** 启动时同步账号级语言；其它端切换后，本机自动跟随。 */
    private void syncAccountLanguage(SessionStore store) {
        VoiceRobotClient client = new VoiceRobotClient();
        client.setBaseUrl(store.server());
        client.setToken(store.token());
        client.setRefreshToken(store.refreshToken());
        client.setLanguage(store.language());
        client.fetchPreferences(new VoiceRobotClient.JsonCallback() {
            @Override public void onSuccess(org.json.JSONObject data) {
                String code = data.optString("language", "").trim();
                if (code.isEmpty() || code.equals(store.language())) return;
                store.saveLanguage(code);
                AppLanguage.apply(MainActivity.this, code);
                recreate();
            }
            @Override public void onError(String message) { }
        });
    }

    public void selectTab(int index) {
        if (index < 0 || index >= fragments.length) return;
        currentTab = index;
        getSharedPreferences("main_state", MODE_PRIVATE).edit()
                .putInt("last_tab", index).apply();
        Fragment target = fragments[index];
        getSupportFragmentManager().beginTransaction()
                .setCustomAnimations(android.R.anim.fade_in, android.R.anim.fade_out)
                .replace(R.id.fragmentContainer, target)
                .commitNowAllowingStateLoss();
        for (int i = 0; i < navIds.length; i++) {
            boolean selected = i == index;
            ((ImageView) findViewById(iconIds[i])).setColorFilter(getColor(
                    selected ? R.color.care_purple : R.color.care_muted));
            ((TextView) findViewById(labelIds[i])).setTextColor(getColor(
                    selected ? R.color.care_purple : R.color.care_muted));
            findViewById(navIds[i]).setSelected(selected);
        }
    }

    public void openChat() {
        selectTab(1);
    }

    public void openCare() {
        selectTab(2);
    }

    public void openProfile() {
        selectTab(3);
    }

    public void openHome() {
        selectTab(0);
    }

    public int getCurrentTab() {
        return currentTab;
    }

    private void applyStatusBar() {
        Window window = getWindow();
        window.clearFlags(WindowManager.LayoutParams.FLAG_TRANSLUCENT_STATUS);
        window.addFlags(WindowManager.LayoutParams.FLAG_DRAWS_SYSTEM_BAR_BACKGROUNDS);
        window.setStatusBarColor(getColor(R.color.care_bg));
        window.setNavigationBarColor(getColor(R.color.care_white));
        View decor = window.getDecorView();
        decor.setSystemUiVisibility(View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR | View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR);
    }

    @Override
    protected void onNewIntent(Intent intent) {
        if (intent != null && intent.getStringExtra("open_metric") != null
                && !intent.getStringExtra("open_metric").isEmpty()) {
            Intent detail = new Intent(this, MetricDetailActivity.class);
            detail.putExtra(MetricDetailActivity.EXTRA_METRIC, intent.getStringExtra("open_metric"));
            startActivity(detail);
            return;
        }
        super.onNewIntent(intent);
        setIntent(intent);
        if (handleNotificationTarget(intent)) return;
        // 从「我的康养」等独立页面回到主界面时，按 extra 切到指定 tab（chat=1 / care=2）。
        if (intent != null && intent.hasExtra("tab")) {
            selectTab(intent.getIntExtra("tab", currentTab));
        }
        maybeDebugDialogue(intent);
        maybeDebugSpeak(intent);
        String referral = referralCodeFrom(intent);
        if (!referral.isEmpty()) {
            if (new SessionStore(this).token().trim().isEmpty()) {
                startActivity(new Intent(this, RegisterActivity.class)
                        .putExtra(RegisterActivity.EXTRA_REFERRAL_CODE, referral));
            } else {
                startActivity(new Intent(this, ReferralActivity.class));
            }
            return;
        }
        String code = inviteCodeFrom(intent);
        if (!code.isEmpty()) {
            if (new SessionStore(this).token().trim().isEmpty()) {
                startActivity(new Intent(this, RegisterActivity.class)
                        .putExtra(RegisterActivity.EXTRA_INVITE_CODE, code));
            } else {
                startActivity(new Intent(this, JoinFamilyActivity.class)
                        .putExtra(JoinFamilyActivity.EXTRA_CODE, code));
            }
            return;
        }
        if (intent != null && intent.hasExtra("tab")) {
            selectTab(intent.getIntExtra("tab", currentTab));
        }
        maybeShowDebugTokenDialog(intent);
        maybeOpenDebugShare(intent);
        maybeOpenDebugEcg(intent);
        maybeOpenDebugVoice(intent);
        maybeOpenDebugRealtime(intent);
        maybeFocusChatInput(intent);
    }

    /** 解析 lingdongkangyang://join?code=XXXX。 */
    private static String referralCodeFrom(Intent intent) {
        if (intent == null || intent.getData() == null) return "";
        android.net.Uri data = intent.getData();
        if (!"lingdongkangyang".equals(data.getScheme()) || !"referral".equals(data.getHost())) return "";
        String code = data.getQueryParameter("code");
        return code == null ? "" : code.trim().toUpperCase();
    }

    private static String inviteCodeFrom(Intent intent) {
        if (intent == null || intent.getData() == null) return "";
        android.net.Uri uri = intent.getData();
        if (!"lingdongkangyang".equals(uri.getScheme())) return "";
        String code = uri.getQueryParameter("code");
        return code == null ? "" : code.trim().toUpperCase();
    }

    /** 系统返回键：非首页先回首页，首页再按弹退出确认（BaseActivity 统一处理）。 */
    public void handleMainBack() {
        if (currentTab != 0) {
            selectTab(0);
        } else {
            showExitDialog();
        }
    }

    /**
     * 更新提示优先于「设备密码补设」。
     *
     * <p>UpdateManager.check() 是异步的，启动瞬间还不知道有没有新版本；
     * 这里轮询几次：只要检测到有提示在显示就继续等，等它关掉再补设设备密码。
     * 最多等 60 秒，避免设备密码补设被无限延后。</p>
     */
    private void scheduleDevicePwdAfterUpdate() {
        final android.os.Handler handler =
                new android.os.Handler(android.os.Looper.getMainLooper());
        final int[] attempts = {0};
        Runnable tick = new Runnable() {
            @Override
            public void run() {
                attempts[0]++;
                if (UpdateManager.isPromptActive()) {
                    if (attempts[0] < 30) {
                        handler.postDelayed(this, 2000);
                    }
                    return;
                }
                // 提示未显示：先给 UpdateManager 的异步检查一点时间，再补设设备密码。
                if (attempts[0] < 3) {
                    handler.postDelayed(this, 2000);
                    return;
                }
                DevicePwdGuard.retryAfterUpdatePrompt(MainActivity.this);
            }
        };
        handler.postDelayed(tick, 3000);
    }
}
