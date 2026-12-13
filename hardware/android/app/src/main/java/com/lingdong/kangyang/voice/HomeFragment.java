package com.lingdong.kangyang.voice;

import android.Manifest;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.PackageManager;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.core.content.ContextCompat;
import androidx.fragment.app.Fragment;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Calendar;
import java.util.Date;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/** 首页 - 问询式康养问询的日常入口。 */
public class HomeFragment extends Fragment {
    private final android.os.Handler pendingStateHandler = new android.os.Handler(android.os.Looper.getMainLooper());
    private boolean pendingStatePolling;
    private boolean syncingMemberContext;


    // 2026-12-11：更多健康指标默认展开，并放到指标网格后的空白区。
    private boolean extraExpanded = true;
    // 2026-12-11：个人基线趋势卡（默认展开；展开态首次渲染拉一次日序列，后续复用内存缓存）
    private boolean baselineExpanded = true;
    private JSONObject baselineCache;
    private String baselineCacheMetric;
    public static boolean pendingExpandExtra;
    /** true=「我的康养」聚合页模式；false=首页。两处复用同一套卡片逻辑，按模式显隐。 */
    private static final String ARG_CARE_ONLY = "care_only";
    private boolean careOnly;
    /** 首页「我的康养」入口摘要：重点条数 / 待办数，10 分钟缓存，避免首页多打接口。 */
    private TextView myCareEntrySubtitle;
    private static volatile int cachedAlertCount;
    private static volatile int cachedTodoCount = -1;
    private static volatile long cachedTodoAt;
    private static volatile String cachedTodoMember;
    private static volatile boolean todoFetching;
    private static final long SUMMARY_CACHE_MS = 10 * 60 * 1000L;

    public static HomeFragment newCareInstance() {
        HomeFragment fragment = new HomeFragment();
        Bundle args = new Bundle();
        args.putBoolean(ARG_CARE_ONLY, true);
        fragment.setArguments(args);
        return fragment;
    }

    private final Handler pollHandler = new Handler(Looper.getMainLooper());
    /** 长辈模式下动态卡片晚于首帧加载，需要周期性重新放大文字。 */
    private final Handler elderTuneHandler = new Handler(Looper.getMainLooper());
    private final Runnable elderTuneTask = new Runnable() {
        @Override public void run() {
            if (!isAdded()) return;
            try {
                if (ElderMode.isEnabled(requireContext()) && getActivity() != null) {
                    ElderMode.tune(getActivity());
                }
            } catch (Throwable ignored) {
            }
            elderTuneHandler.postDelayed(this, 1500);
        }
    };
    private int pollTicks;
    /** 防止 15s 轮询在请求未返回时不断取消/重启，造成“正在刷新”无限循环。 */
    private boolean homeMetricsLoading;
    private long homeMetricsRetryAt;
    private final android.os.Handler homeMetricsHandler = new android.os.Handler(android.os.Looper.getMainLooper());
    private final Runnable homeMetricsTimeout = this::handleHomeMetricsTimeout;

    private void handleHomeMetricsTimeout() {
        if (!homeMetricsLoading) return;
        homeMetricsLoading = false;
        homeMetricsRetryAt = System.currentTimeMillis() + 60_000L;
        if (homeMetricsProgress != null) {
            homeMetricsProgress.fail(getString(R.string.lk_refresh_failed_keep));
            homeMetricsProgress = null;
        }
    }

    private final Runnable pollTask = new Runnable() {
        @Override public void run() {
            View root = getView();
            if (root != null) {
                // 前端每 5 分钟刷新一次；真正写数据库仍由 10 分钟节流控制。
                loadHomeMetrics(root);
                if (!careOnly) refreshMyCareEntrySummary(root, false);
                // 5 分钟强制同步一次：即使上一次连接失败处于退避，也按用户规则重新尝试；
                // 数据仍按 10 分钟窗口落 LocalDataDb（见 saveHomeSnapshot/DataPrefetcher）。
                if (!careOnly) HomeWeather.bind(requireContext(), root);
                RingAutoSync.syncNow(requireContext());
                pollTicks++;
            }
            pollHandler.postDelayed(this, 5 * 60 * 1000L);
        }
    };
    private BroadcastReceiver ringSyncReceiver;
    /** 同步失败广播接收器（2026-12-12）：失败时立即刷新「数据过期」提示。 */
    private BroadcastReceiver syncFailReceiver;
    /** 统一刷新总线接收器：下钻/后台/手动同步成功后按同一机制刷新首页。 */
    private BroadcastReceiver refreshBusReceiver;
    private long lastBusRefreshAt;
    /** task-35：今日上报保存后刷新首页卡片。 */
    private BroadcastReceiver dailyReportReceiver;
    private BroadcastReceiver dataSyncReceiver;
    private long lastDataSyncRefreshAt;
    private View dailyReportCard;
    /** 今日准则生成中的「正在分析」提示（爱马仕橙 + 动态百分比）。 */
    private AnalysisProgress guidanceProgress;
    /** task-25：首页指标刷新中的橙色动态百分比（15s 轮询复用，先取消上一次）。 */
    private AnalysisProgress homeMetricsProgress;

    /** 从任意子 View 回溯到 root 的直接子 View。 */
    private static View directChildOf(View child, View root) {
        if (child == null || root == null) return null;
        View current = child;
        while (current != null) {
            if (current.getParent() == root) return current;
            if (!(current.getParent() instanceof View)) return null;
            current = (View) current.getParent();
        }
        return null;
    }

    private static boolean isDescendantOf(View child, View ancestor) {
        if (child == null || ancestor == null) return false;
        View current = child;
        while (current != null) {
            if (current == ancestor) return true;
            if (!(current.getParent() instanceof View)) return false;
            current = (View) current.getParent();
        }
        return false;
    }

    @Override
    public void onDestroyView() {
        // 首页这些卡片由字段引用；Fragment View 重建后旧引用会让新卡片不再插入（AI 今日行动消失的根因）。
        dailyReportCard = null;
        interventionCard = null;
        interventionBody = null;
        guidanceProgress = null;
        homeMetricsProgress = null;
        myCareEntrySubtitle = null;
        super.onDestroyView();
    }

    @Override
    public void onStart() {
        super.onStart();
        // 后台智能穿戴设备同步完成后刷新首页；前台每 60s 轮询一次，让数据接近即时。
        ringSyncReceiver = new BroadcastReceiver() {
            @Override public void onReceive(Context context, Intent intent) {
                View root = getView();
                if (root != null) {
                    updateRingBattery(root);
                    // 设备刚同步成功：必须绕过 10 分钟健康数据节流，强制拉最新 summary。
                    loadHomeMetrics(root, true);
                    loadGreetingSubtitle();
                    // 穿戴数据变化后强制请求一次准则；后端按异常数据签名判断，数据没变不会重复生成。
                    android.widget.TextView hero = root.findViewById(R.id.tvHeroBody);
                    if (hero != null) loadDailyGuidance(hero, false);
                }
            }
        };
        ContextCompat.registerReceiver(requireContext(), ringSyncReceiver,
                new IntentFilter(RingAutoSync.ACTION_RING_SYNCED), ContextCompat.RECEIVER_NOT_EXPORTED);
        // 同步失败也要立即刷新首页：否则用户只能在「一直不更新」里猜发生了什么（2026-12-12）。
        syncFailReceiver = new BroadcastReceiver() {
            @Override public void onReceive(Context context, Intent intent) {
                View root = getView();
                if (root != null) {
                    renderWearableStaleBanner(root);
                    updateRingBattery(root);
                    renderMetricsStatusChips(root, null);
                }
            }
        };
        ContextCompat.registerReceiver(requireContext(), syncFailReceiver,
                new IntentFilter(RingAutoSync.ACTION_RING_SYNC_FAILED),
                ContextCompat.RECEIVER_NOT_EXPORTED);
        // 统一刷新总线：首页与所有下钻页共用同一个"穿戴数据已变"信号。
        refreshBusReceiver = new BroadcastReceiver() {
            @Override public void onReceive(Context context, Intent intent) {
                if (WearableRefreshBus.shouldSkip(lastBusRefreshAt)) return;
                lastBusRefreshAt = System.currentTimeMillis();
                View root = getView();
                if (root == null) return;
                updateRingBattery(root);
                loadHomeMetrics(root, true);
                renderWearableStaleBanner(root);
                Log.i("HomeMetrics", "bus refresh reason="
                        + (intent == null ? "" : intent.getStringExtra("reason")));
            }
        };
        ContextCompat.registerReceiver(requireContext(), refreshBusReceiver,
                new IntentFilter(WearableRefreshBus.ACTION_WEARABLE_DATA),
                ContextCompat.RECEIVER_NOT_EXPORTED);
        dailyReportReceiver = new BroadcastReceiver() {
            @Override public void onReceive(Context context, Intent intent) {
                View root = getView();
                refreshDailyReportCard(root);
                insertHomeTodoCard(root);
                if (!careOnly) refreshCarePlanCard(root);
                if (careOnly) moveCareCardToTop(root, "home_todo_card");
                android.widget.TextView hero = root == null ? null : root.findViewById(R.id.tvHeroBody);
                if (hero != null) loadDailyGuidance(hero, false);
            }
        };
        ContextCompat.registerReceiver(requireContext(), dailyReportReceiver,
                new IntentFilter(DailyReportActivity.ACTION_DAILY_REPORT_SAVED),
                ContextCompat.RECEIVER_NOT_EXPORTED);
        dataSyncReceiver = new BroadcastReceiver() {
            @Override public void onReceive(Context context, Intent intent) {
                long now = System.currentTimeMillis();
                // 跨端数据变化只原地刷新卡片，不 recreate，不改变滚动位置。
                if (now - lastDataSyncRefreshAt < 5000) return;
                lastDataSyncRefreshAt = now;
                View root = getView();
                if (root == null) return;
                refreshDailyReportCard(root);
                insertHomeTodoCard(root);
                if (!careOnly) refreshCarePlanCard(root);
                if (careOnly) moveCareCardToTop(root, "home_todo_card");
                loadHomeMetrics(root, true);
                loadHomeAvatar(root);
                loadGreetingSubtitle();
                                loadInterventionToday(root);
                android.widget.TextView heroBody = root.findViewById(R.id.tvHeroBody);
                if (heroBody != null) loadDailyGuidance(heroBody, false);
            }
        };
        ContextCompat.registerReceiver(requireContext(), dataSyncReceiver,
                new IntentFilter(RealtimeNotifyService.ACTION_DATA_SYNC),
                ContextCompat.RECEIVER_NOT_EXPORTED);
        pollHandler.postDelayed(pollTask, 15000);
    }

    @Override
    public void onStop() {
        pollHandler.removeCallbacks(pollTask);
        elderTuneHandler.removeCallbacks(elderTuneTask);
        if (guidanceProgress != null) {
            guidanceProgress.cancel();
            guidanceProgress = null;
        }
        if (guidanceHandler != null) {
            guidanceHandler.removeCallbacksAndMessages(null);
            guidanceBoundary = null;
            stopGuidanceTicker();
            interventionCard = null;
            interventionBody = null;
        }
        if (ringSyncReceiver != null) {
            try {
                requireContext().unregisterReceiver(ringSyncReceiver);
            } catch (Throwable ignored) {
            }
            ringSyncReceiver = null;
        }
        if (syncFailReceiver != null) {
            try {
                requireContext().unregisterReceiver(syncFailReceiver);
            } catch (Throwable ignored) {
            }
            syncFailReceiver = null;
        }
        if (refreshBusReceiver != null) {
            try {
                requireContext().unregisterReceiver(refreshBusReceiver);
            } catch (Throwable ignored) {
            }
            refreshBusReceiver = null;
        }
        if (dailyReportReceiver != null) {
            try {
                requireContext().unregisterReceiver(dailyReportReceiver);
            } catch (Throwable ignored) {
            }
            dailyReportReceiver = null;
        }
        if (dataSyncReceiver != null) {
            try {
                requireContext().unregisterReceiver(dataSyncReceiver);
            } catch (Throwable ignored) {
            }
            dataSyncReceiver = null;
        }
        super.onStop();
    }
    @Override
    public void onCreate(@Nullable Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        careOnly = getArguments() != null && getArguments().getBoolean(ARG_CARE_ONLY, false);
    }

    @Nullable
    @Override
    public View onCreateView(@NonNull LayoutInflater inflater, @Nullable ViewGroup container,
                             @Nullable Bundle savedInstanceState) {
        return inflater.inflate(R.layout.fragment_home, container, false);
    }

    @Override
    public void onViewCreated(@NonNull View view, @Nullable Bundle savedInstanceState) {
        super.onViewCreated(view, savedInstanceState);
        // task-30：首帧同步渲染 LastKnownStore 快照，确保再次进入首页时健康数据卡立即有值。
        renderCachedHomeMetrics(view);
        SessionStore store = new SessionStore(requireContext());
        String name = store.displayName();
        TextView tvGreeting = view.findViewById(R.id.tvGreeting);
        TextView tvAvatar = view.findViewById(R.id.tvAvatar);
        TextView tvDate = view.findViewById(R.id.tvDate);
        tvAvatar.setText(name.isEmpty() ? "灵" : name.substring(0, 1));
        tvGreeting.setText(ChildModeStore.prefix(requireContext()) + greeting() + ", " + (name.isEmpty() ? getString(R.string.care_user) : name));
        String dateLabel = android.text.format.DateFormat.getDateFormat(requireContext()).format(new Date())
                + " · " + getString(R.string.daily_care);
        if (ElderMode.isEnabled(requireContext())) {
            tvDate.setText(getString(R.string.elder_ai_date));
        } else {
            tvDate.setText(UiTranslator.tr(requireContext(), "AI 康养师 · 24 小时在线") + " · " + dateLabel);
        }

        // 规范 V2.0 S1：首屏先给身份、能力与边界，再给入口；老人不用学第二遍。
        android.widget.TextView aiCapability = view.findViewById(R.id.tvAiCapability);
        if (aiCapability != null) {
            aiCapability.setText(ElderMode.isEnabled(requireContext())
                    ? getString(R.string.elder_ai_capability)
                    : UiTranslator.tr(requireContext(), "看得懂报告 · 判断轻重 · 给居家办法 · 听您说说"));
        }
        android.widget.TextView aiBoundary = view.findViewById(R.id.tvAiBoundary);
        if (aiBoundary != null) {
            aiBoundary.setText(ElderMode.isEnabled(requireContext())
                    ? getString(R.string.elder_ai_boundary)
                    : UiTranslator.tr(requireContext(), "我不开药、不下诊断；急症请拨 120，关键判断听医生的。"));
        }
        android.widget.TextView viewPlan = view.findViewById(R.id.tvViewCarePlan);
        if (viewPlan != null) {
            viewPlan.setText(ElderMode.isEnabled(requireContext())
                    ? getString(R.string.elder_view_plan)
                    : UiTranslator.tr(requireContext(), "查看今日康养方案"));
            viewPlan.setOnClickListener(v -> startActivity(
                    new Intent(requireContext(), DailyGuidanceActivity.class)));
        }
        android.widget.TextView dial120 = view.findViewById(R.id.tvDial120);
        if (dial120 != null) {
            dial120.setText(ElderMode.isEnabled(requireContext())
                    ? getString(R.string.elder_dial_120)
                    : UiTranslator.tr(requireContext(), "紧急情况，拨打 120"));
            dial120.setOnClickListener(v -> dialEmergency());
        }
        bindScenarioChip(view, R.id.chipScenarioReport, "报告看不懂", "报告看不懂");
        bindScenarioChip(view, R.id.chipScenarioBody, "身体不舒服", "身体不舒服");
        bindScenarioChip(view, R.id.chipScenarioSleep, "睡不着", "睡不着");
        bindScenarioChip(view, R.id.chipScenarioTalk, "想找人说说", "想找人说说");
        bindScenarioChip(view, R.id.chipScenarioConstitution, "测体质", "测体质");
        View emergencyChip = view.findViewById(R.id.chipScenarioEmergency);
        if (emergencyChip instanceof android.widget.TextView) {
            ((android.widget.TextView) emergencyChip).setText(
                    UiTranslator.tr(requireContext(), "紧急 · 拨 120"));
            emergencyChip.setOnClickListener(v -> dialEmergency());
        }

        // 常规手环/智能穿戴设备指标的唯一展示位：首页「健康数据」卡。
        // 健康分 + AI 解读在「健康状态」页（HealthStatusActivity），不在这里重复展示。
        if (new SessionStore(requireContext()).familyApprovalPending()) {
            showPendingApproval(view);
            return;
        }
        // 首页康养准则上方：当前城市天气 + 个性化穿衣提醒（每天 06:00 自动更新）。
        if (!careOnly) {
            HomeWeather.bind(requireContext(), view);
            requestWeatherLocationIfNeeded();
        }
        loadHomeMetrics(view, true);
        loadHomeAvatar(view);
        loadGreetingSubtitle();

        View metricsCard = view.findViewById(R.id.cardHomeMetrics);
        if (metricsCard != null) {
            metricsCard.setOnClickListener(v -> openHealthStatus());
        }
        TextView healthAnalysis = view.findViewById(R.id.tvHealthAnalysis);
        if (healthAnalysis != null) {
            healthAnalysis.setText(UiTranslator.tr(requireContext(), "体质分析"));
            healthAnalysis.setOnClickListener(v -> startActivity(
                    new Intent(requireContext(), HealthAnalysisActivity.class)));
        }
        if (careOnly) {
            // 我的康养：待办置顶 → 每日康养准则 → AI 今日行动。
            insertHomeTodoCard(view);
            insertCareGuidelinesCard(view);
            insertInterventionCard(view);
            moveCareCardToTop(view, "home_todo_card");
            moveCareCardAfter(view, "ai_action_card", "care_guidelines_card");
        } else {
            // 首页：只保留今日仪表盘与「我的康养」入口。
            insertHomeSosEntry(view);
            insertDailyReportCard(view);
            insertMyCareEntry(view);
            insertFamilyDeviceCard(view);
        }
        applyElderMode(view);
        applyModeVisibility(view);
        View healthDetail = view.findViewById(R.id.btnHealthDetail);
        if (healthDetail instanceof android.widget.TextView) {
            ((android.widget.TextView) healthDetail).setText(ElderMode.isEnabled(requireContext())
                    ? getString(R.string.elder_health_detail)
                    : com.lingdong.kangyang.voice.UiTranslator.tr(
                    requireContext(), "查看健康分与 AI 解读（详细版）"));
        }
        if (healthDetail != null) {
            healthDetail.setOnClickListener(v -> openHealthStatus());
        }

        NativePersonalData.load(requireContext(), new NativePersonalData.Listener() {
            @Override
            public void onLoaded(JSONObject data) {
                if (!isAdded() || getView() == null) return;
                JSONObject member = data.optJSONObject("member");
                String memberName = NativePersonalData.clean(member == null ? "" : member.optString("name", ""));
                if (memberName.isEmpty()) memberName = NativePersonalData.clean(data.optString("account_name", ""));
                if (memberName.isEmpty()) memberName = new SessionStore(requireContext()).displayName();
                tvAvatar.setText(memberName.isEmpty() ? "灵" : memberName.substring(0, 1));
                tvGreeting.setText(ChildModeStore.prefix(requireContext()) + greeting() + ", " + (memberName.isEmpty() ? getString(R.string.care_user) : memberName));
            }

            @Override
            public void onError(String message) {
                // 保留已保存的账号名称，不显示演示数据
            }
        });

        android.widget.TextView heroTitle = view.findViewById(R.id.tvHeroTitle);
        final android.widget.TextView heroBody = view.findViewById(R.id.tvHeroBody);
        if (heroTitle != null) heroTitle.setText(ElderMode.isEnabled(requireContext())
                ? getString(R.string.elder_ai_title)
                : UiTranslator.tr(requireContext(), "您好，我是您的 AI 康养师"));
        if (heroBody != null) heroBody.setText(getString(R.string.analysis_guidance, 5));
        com.google.android.material.button.MaterialButton startChat = view.findViewById(R.id.btnStartChat);
        if (startChat != null) {
            startChat.setText(UiTranslator.tr(requireContext(), "直接说"));
            startChat.setOnClickListener(v -> startActivity(
                    new Intent(requireContext(), VoiceActivity.class)));
        }
        if (heroBody != null) loadDailyGuidance(heroBody);
        view.findViewById(R.id.actionVoice).setOnClickListener(v ->
                startActivity(new Intent(requireContext(), VoiceActivity.class)));
        view.findViewById(R.id.actionRecords).setOnClickListener(v -> openCare());
        view.findViewById(R.id.actionFamily).setOnClickListener(v -> openCare());
        view.findViewById(R.id.btnBell).setOnClickListener(v ->
                startActivity(new Intent(requireContext(), GoalsTasksActivity.class)));
        view.findViewById(R.id.btnServices).setOnClickListener(v ->
                startActivity(new Intent(requireContext(), ServiceHubActivity.class)));
        view.findViewById(R.id.actionServices).setOnClickListener(v ->
                startActivity(new Intent(requireContext(), ServiceHubActivity.class)));
        view.findViewById(R.id.actionReminder).setOnClickListener(v ->
                startActivity(new Intent(requireContext(), GoalsTasksActivity.class)));


    }

    @Override
    public void onResume() {
        super.onResume();
        maybePublishGoodNews();
        maybePublishCareStatus();
        View root = getView();
        if (pendingExpandExtra) {
            pendingExpandExtra = false;
            extraExpanded = true;
        }
        if (root != null) {
            if (new SessionStore(requireContext()).familyApprovalPending()) {
                showPendingApproval(root);
                return;
            }
            checkPendingApprovalAsync(root);
            // task-30：切回首页先同步渲染最近一次记录，再后台刷新（首帧不空白）。
            renderCachedHomeMetrics(root);
            if (!careOnly) HomeWeather.bind(requireContext(), root);
            refreshDailyReportCard(root);
            insertHomeTodoCard(root);
            if (!careOnly) refreshCarePlanCard(root);
            if (careOnly) moveCareCardToTop(root, "home_todo_card");
            // 回到首页即强制刷新一次健康数据，避免打开后才取数。
            loadHomeMetrics(root, true);
            loadHomeAvatar(root);
            loadGreetingSubtitle();
            refreshMyCareEntrySummary(root, false);
                        android.widget.TextView heroBody = root.findViewById(R.id.tvHeroBody);
            if (heroBody != null) loadDailyGuidance(heroBody);
            insertInterventionCard(root);
            loadInterventionToday(root);
            if (careOnly) {
                moveCareCardToTop(root, "home_todo_card");
                moveCareCardAfter(root, "ai_action_card", "care_guidelines_card");
            }
            refreshGuidanceIfSlotChanged(heroBody);
            startGuidanceTicker();
            applyElderMode(root);
            elderTuneHandler.removeCallbacks(elderTuneTask);
            if (ElderMode.isEnabled(requireContext())) {
                elderTuneHandler.postDelayed(elderTuneTask, 500);
            }
            final android.app.Activity activity = getActivity();
            if (activity != null) {
                new android.os.Handler(android.os.Looper.getMainLooper()).postDelayed(() -> {
                    if (isAdded()) MorningGreeting.maybeShow(requireActivity(), false);
                }, 1500);
                new android.os.Handler(android.os.Looper.getMainLooper()).postDelayed(() -> {
                    if (isAdded()) DailyCareMonitor.checkNap(requireContext());
                }, 2500);
            }
        }
    }

    private String elderText(int normalRes, int elderRes) {
        return ElderMode.isEnabled(requireContext()) ? getString(elderRes) : getString(normalRes);
    }

    private String elderText(String normalText, int elderRes) {
        return ElderMode.isEnabled(requireContext()) ? getString(elderRes) : normalText;
    }

    private String ivTitle() {
        return ElderMode.isEnabled(requireContext()) ? getString(R.string.elder_iv_title)
                : getString(R.string.iv_title);
    }

    private String ivSubtitle() {
        return ElderMode.isEnabled(requireContext()) ? getString(R.string.elder_iv_subtitle)
                : getString(R.string.iv_subtitle);
    }

    /** task-81：长辈模式下首页精简：保留今日行动/语音，隐藏次要入口与数据卡。 */
    private void applyElderMode(View root) {
        if (root == null) return;
        boolean elder = ElderMode.isEnabled(requireContext());
        // 长辈模式不能删功能：不隐藏健康数据/上报/提醒/快捷入口，只调整字号、顺序和间距。
        // 旧版把 cardHomeMetrics 直接 GONE，导致长辈看不到穿戴设备数据，这是本次重排要修的核心问题。
        int[] ensureVisible = {R.id.actionRecords, R.id.actionReminder, R.id.actionFamily,
                R.id.actionServices, R.id.cardHomeMetrics, R.id.btnHealthDetail,
                R.id.btnServices, R.id.btnBell, R.id.actionVoice};
        for (int id : ensureVisible) {
            View view = root.findViewById(id);
            if (view != null) view.setVisibility(View.VISIBLE);
        }
        View dailyReport = root.findViewWithTag("daily_report_card");
        if (dailyReport != null) dailyReport.setVisibility(View.VISIBLE);
        View elderGuidance = root.findViewById(R.id.heroGuidanceBox);
        if (elderGuidance != null) elderGuidance.setVisibility(elder ? View.GONE : View.VISIBLE);
        TextView homeDisclaimer = root.findViewById(R.id.tvHomeDisclaimer);
        if (homeDisclaimer != null && elder) {
            homeDisclaimer.setText(R.string.elder_home_disclaimer);
        }
        if (elder) {
            if (careOnly) {
                convertElderQuickActions(root);
            } else {
                arrangeElderHome(root);
            }
            enlargeElderActions(root);
            // 长辈字号放大后，健康数据卡标题行容易被右侧电量/更新时间挤没；改成竖排大标题。
            TextView metricsTitle = root.findViewById(R.id.tvHomeMetricsTitle);
            if (metricsTitle != null) {
                metricsTitle.setVisibility(View.VISIBLE);
                metricsTitle.setText(getString(R.string.home_metrics_title));
                metricsTitle.setTextSize(20);
                metricsTitle.setSingleLine(true);
                metricsTitle.setMaxLines(1);
                metricsTitle.setEllipsize(android.text.TextUtils.TruncateAt.END);
                metricsTitle.setLayoutParams(new LinearLayout.LayoutParams(
                        0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
                if (metricsTitle.getParent() instanceof LinearLayout) {
                    LinearLayout row = (LinearLayout) metricsTitle.getParent();
                    row.setOrientation(LinearLayout.HORIZONTAL);
                    row.setGravity(android.view.Gravity.CENTER_VERTICAL);
                    // 电量/更新时间移到标题下一行，避免它们把标题挤成 0 宽度竖排。
                    if (row.getParent() instanceof LinearLayout) {
                        LinearLayout card = (LinearLayout) row.getParent();
                        View oldMeta = card.findViewWithTag("metrics_meta_row");
                        if (oldMeta != null) card.removeView(oldMeta);
                        View battery = row.findViewById(R.id.tvRingBattery);
                        View updated = row.findViewById(R.id.tvMetricsUpdated);
                        if (battery != null || updated != null) {
                            if (battery != null) row.removeView(battery);
                            if (updated != null) row.removeView(updated);
                            LinearLayout meta = new LinearLayout(requireContext());
                            meta.setTag("metrics_meta_row");
                            meta.setOrientation(LinearLayout.HORIZONTAL);
                            meta.setGravity(android.view.Gravity.END | android.view.Gravity.CENTER_VERTICAL);
                            if (battery != null) {
                                LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                                        ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                                lp.rightMargin = dp(8);
                                meta.addView(battery, lp);
                            }
                            if (updated != null) {
                                meta.addView(updated, new LinearLayout.LayoutParams(
                                        ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT));
                            }
                            LinearLayout.LayoutParams metaLp = new LinearLayout.LayoutParams(
                                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                            metaLp.topMargin = dp(2);
                            card.addView(meta, Math.min(card.indexOfChild(row) + 1, card.getChildCount()), metaLp);
                        }
                    }
                }
            }
        }
        View hero = root.findViewById(R.id.tvHeroTitle);
        if (hero instanceof TextView) {
            ((TextView) hero).setTextSize(elder ? 22 : 24);
        }
        View heroBody = root.findViewById(R.id.tvHeroBody);
        if (heroBody instanceof TextView) {
            ((TextView) heroBody).setTextSize(elder ? 16 : 16);
        }
        View aiVoice = root.findViewById(R.id.actionVoice);
        if (elder && aiVoice == null) {
            // no-op: voice quick entry hidden only when elder; emergency dial remains in VoiceActivity
        }
        applyModeVisibility(root);
    }

    /** 首页 / 我的康养 两种模式的显隐：首页只留仪表盘，我的康养只留 AI 行动区。 */
    private void applyModeVisibility(View root) {
        if (root == null) return;
        setVisible(root, R.id.homeHeader, !careOnly);
        setVisible(root, R.id.cardHomeWeather, !careOnly);
        setVisible(root, R.id.cardHomeMetrics, !careOnly);
        setVisible(root, R.id.btnHealthDetail, !careOnly);
        setVisible(root, R.id.heroCard, false);
        setVisible(root, R.id.scenarioChips, false);
        setVisible(root, R.id.quickActions, false);
        View entry = root.findViewWithTag("my_care_entry");
        if (entry != null) entry.setVisibility(careOnly ? View.GONE : View.VISIBLE);
    }

    private static void setVisible(View root, int id, boolean visible) {
        View view = root.findViewById(id);
        if (view != null) view.setVisibility(visible ? View.VISIBLE : View.GONE);
    }

    /** 首页「我的康养」入口：点击进入 AI 行动聚合页。 */
    /** 今日首屏常驻 SOS：不再要求先进「我的康养」才能找到急症入口。 */
    private void insertHomeSosEntry(View root) {
        View anchor = root.findViewById(R.id.cardHomeMetrics);
        if (anchor == null || !(anchor.getParent() instanceof ViewGroup)) return;
        ViewGroup parent = (ViewGroup) anchor.getParent();
        if (root.findViewWithTag("home_sos_entry") != null) return;
        com.google.android.material.card.MaterialCardView card = NativeUi.card(requireContext());
        card.setTag("home_sos_entry");
        card.setCardBackgroundColor(NativeUi.color(requireContext(), R.color.care_peach));
        LinearLayout row = NativeUi.row(requireContext());
        row.setPadding(dp(14), dp(12), dp(14), dp(12));
        row.setGravity(android.view.Gravity.CENTER_VERTICAL);
        row.addView(NativeUi.iconCircle(requireContext(), R.drawable.ic_shield,
                R.color.care_sos, R.color.care_white));
        LinearLayout texts = NativeUi.column(requireContext());
        texts.setPadding(dp(12), 0, 0, 0);
        texts.addView(NativeUi.text(requireContext(), "紧急求助", 14,
                NativeUi.color(requireContext(), R.color.care_sos), true));
        texts.addView(NativeUi.text(requireContext(), "通知家人 · 拨打 120", 10,
                NativeUi.color(requireContext(), R.color.care_sub), false));
        row.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        row.addView(NativeUi.text(requireContext(), "›", 20,
                NativeUi.color(requireContext(), R.color.care_sos), false));
        card.addView(row);
        card.setOnClickListener(v -> EmergencyActions.show(requireContext()));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(10);
        parent.addView(card, parent.indexOfChild(anchor), lp);
    }

    /**
     * 今日页「提醒时间」卡（2026-12-11 替换原「家人与设备」）：
     * 语音或手工添加一次性/周期提醒，到点通知 + 语音播报。
     */
    private void insertFamilyDeviceCard(View root) {
        View anchor = root.findViewById(R.id.tvHomeDisclaimer);
        if (anchor == null || !(anchor.getParent() instanceof ViewGroup)) return;
        final ViewGroup parent = (ViewGroup) anchor.getParent();
        View old = root.findViewWithTag("home_reminder_card");
        if (old != null && old.getParent() instanceof ViewGroup) {
            ((ViewGroup) old.getParent()).removeView(old);
        }
        com.google.android.material.card.MaterialCardView card = NativeUi.card(requireContext());
        card.setTag("home_reminder_card");
        LinearLayout content = NativeUi.column(requireContext());
        content.setPadding(dp(16), dp(14), dp(16), dp(12));

        LinearLayout head = NativeUi.row(requireContext());
        head.setGravity(android.view.Gravity.CENTER_VERTICAL);
        head.addView(NativeUi.text(requireContext(), "提醒时间", 15,
                        NativeUi.color(requireContext(), R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        head.addView(NativeUi.text(requireContext(), "到点语音播报", 9,
                NativeUi.color(requireContext(), R.color.care_muted), false));
        content.addView(head);
        TextView hint = NativeUi.text(requireContext(),
                "说一句「每天八点提醒我吃降压药」，或点下面手工添加。", 10,
                NativeUi.color(requireContext(), R.color.care_sub), false);
        hint.setPadding(0, dp(4), 0, dp(4));
        content.addView(hint);

        LinearLayout list = NativeUi.column(requireContext());
        final JSONArray items = CustomReminderStore.all(requireContext());
        if (items.length() == 0) {
            list.addView(NativeUi.text(requireContext(),
                    "还没有提醒。可以定时某刻，也可以设成每天/工作日/周末。", 10,
                    NativeUi.color(requireContext(), R.color.care_muted), false));
        } else {
            for (int i = 0; i < items.length(); i++) {
                JSONObject item = items.optJSONObject(i);
                if (item == null) continue;
                list.addView(customReminderRow(item));
            }
        }
        content.addView(list);

        LinearLayout actions = NativeUi.row(requireContext());
        MaterialButton voice = NativeUi.primaryButton(requireContext(), "语音说一句");
        voice.setTextSize(11);
        voice.setOnClickListener(v -> startVoiceReminderCapture());
        MaterialButton manual = NativeUi.ghostButton(requireContext(), "手工添加");
        manual.setTextSize(11);
        manual.setOnClickListener(v -> showAddReminderDialog(null));
        LinearLayout.LayoutParams leftLp = new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        actions.addView(voice, leftLp);
        LinearLayout.LayoutParams rightLp = new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        rightLp.leftMargin = dp(8);
        actions.addView(manual, rightLp);
        LinearLayout.LayoutParams actionsLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        actionsLp.topMargin = dp(10);
        content.addView(actions, actionsLp);

        card.addView(content);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        parent.addView(card, parent.indexOfChild(anchor), lp);
    }

    /** 单条自定义提醒行：时间 + 内容 + 周期，点删除。 */
    private LinearLayout customReminderRow(final JSONObject item) {
        LinearLayout row = NativeUi.row(requireContext());
        row.setGravity(android.view.Gravity.CENTER_VERTICAL);
        row.setPadding(0, dp(7), 0, dp(7));
        row.addView(NativeUi.text(requireContext(),
                        CustomReminderStore.normalizeTime(item.optString("time", "")), 14,
                        NativeUi.color(requireContext(), R.color.care_purple_deep), true),
                new LinearLayout.LayoutParams(dp(58), ViewGroup.LayoutParams.WRAP_CONTENT));
        LinearLayout texts = NativeUi.column(requireContext());
        texts.addView(NativeUi.text(requireContext(), item.optString("title", "康养提醒"), 12,
                NativeUi.color(requireContext(), R.color.care_ink), false));
        String repeat = CustomReminderStore.repeatLabel(item.optString("repeat", "daily"));
        boolean enabled = item.optBoolean("enabled", true);
        texts.addView(NativeUi.text(requireContext(),
                repeat + (enabled ? " · 已开启" : " · 已关闭"), 9,
                NativeUi.color(requireContext(), enabled ? R.color.care_sub : R.color.care_muted), false));
        row.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        TextView del = NativeUi.text(requireContext(), "删除", 10,
                NativeUi.color(requireContext(), R.color.care_muted), false);
        del.setPadding(dp(8), dp(4), 0, dp(4));
        final String id = item.optString("id", "");
        del.setOnClickListener(v -> {
            new androidx.appcompat.app.AlertDialog.Builder(requireContext())
                    .setTitle("删除这条提醒？")
                    .setMessage(item.optString("time", "") + " " + item.optString("title", ""))
                    .setNegativeButton("取消", null)
                    .setPositiveButton("删除", (d, w) -> {
                        CustomReminderStore.remove(requireContext(), id);
                        CustomReminderScheduler.rescheduleAll(requireContext());
                        insertFamilyDeviceCard(getView());
                    })
                    .show();
        });
        row.addView(del);
        return row;
    }

    /** 手工添加/编辑提醒：时间 + 内容 + 周期。 */
    private void showAddReminderDialog(final String presetText) {
        android.content.Context ctx = requireContext();
        LinearLayout box = NativeUi.column(ctx);
        box.setPadding(dp(18), dp(8), dp(18), 0);

        box.addView(NativeUi.text(ctx, "提醒内容", 10,
                NativeUi.color(ctx, R.color.care_sub), false));
        final android.widget.EditText titleInput = NativeUi.input(ctx, "", false);
        titleInput.setHint("例如：吃降压药 / 喝水 / 去散步");
        titleInput.setText(presetText == null ? "" : presetText);
        box.addView(titleInput);

        box.addView(NativeUi.text(ctx, "提醒时间（24 小时制，如 08:00）", 10,
                NativeUi.color(ctx, R.color.care_sub), false));
        final android.widget.EditText timeInput = NativeUi.input(ctx, "", false);
        timeInput.setHint("08:00");
        timeInput.setText("08:00");
        timeInput.setInputType(android.text.InputType.TYPE_CLASS_DATETIME);
        box.addView(timeInput);

        box.addView(NativeUi.text(ctx, "重复方式", 10,
                NativeUi.color(ctx, R.color.care_sub), false));
        final String[] repeats = {"每天", "工作日", "周末", "仅一次"};
        final String[] repeatKeys = {"daily", "weekdays", "weekend", "once"};
        final int[] picked = {0};
        LinearLayout chips = NativeUi.row(ctx);
        for (int i = 0; i < repeats.length; i++) {
            final int index = i;
            MaterialButton chip = NativeUi.ghostButton(ctx, repeats[i]);
            chip.setTextSize(10);
            chip.setOnClickListener(v -> {
                picked[0] = index;
                for (int k = 0; k < chips.getChildCount(); k++) {
                    View child = chips.getChildAt(k);
                    if (child instanceof MaterialButton) {
                        ((MaterialButton) child).setBackgroundTintList(
                                android.content.res.ColorStateList.valueOf(NativeUi.color(ctx,
                                        k == index ? R.color.care_purple : R.color.care_lavender)));
                    }
                }
            });
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
            if (i > 0) lp.leftMargin = dp(6);
            chips.addView(chip, lp);
        }
        LinearLayout.LayoutParams chipsLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        chipsLp.topMargin = dp(4);
        box.addView(chips, chipsLp);

        new androidx.appcompat.app.AlertDialog.Builder(ctx)
                .setTitle("添加提醒")
                .setView(box)
                .setNegativeButton("取消", null)
                .setPositiveButton("保存", (d, w) -> {
                    String title = titleInput.getText() == null
                            ? "" : titleInput.getText().toString().trim();
                    if (title.isEmpty()) title = "康养提醒";
                    String time = CustomReminderStore.normalizeTime(
                            timeInput.getText() == null ? "" : timeInput.getText().toString());
                    String repeat = repeatKeys[picked[0]];
                    String date = "once".equals(repeat) ? CustomReminderStore.today() : "";
                    final String finalTitle = title;
                    CustomReminderStore.add(ctx, title, time, repeat, date, true);
                    CustomReminderScheduler.rescheduleAll(ctx);
                    insertFamilyDeviceCard(getView());
                    NativeUi.toast(ctx, "已添加：" + time + " " + finalTitle);
                })
                .show();
    }

    /** 语音添加提醒：系统 SpeechRecognizer 识别一句话后解析时间/内容。 */
    private void startVoiceReminderCapture() {
        if (getActivity() == null) return;
        if (androidx.core.content.ContextCompat.checkSelfPermission(requireContext(),
                android.Manifest.permission.RECORD_AUDIO)
                != android.content.pm.PackageManager.PERMISSION_GRANTED) {
            NativeUi.toast(requireContext(), "需要麦克风权限才能语音添加");
            return;
        }
        if (!android.speech.SpeechRecognizer.isRecognitionAvailable(requireContext())) {
            NativeUi.toast(requireContext(), "这台手机没有语音识别，请用手工添加");
            showAddReminderDialog(null);
            return;
        }
        final android.speech.SpeechRecognizer recognizer =
                android.speech.SpeechRecognizer.createSpeechRecognizer(requireContext());
        final boolean[] handled = {false};
        recognizer.setRecognitionListener(new android.speech.RecognitionListener() {
            @Override public void onReadyForSpeech(android.os.Bundle params) {
                NativeUi.toast(requireContext(), "请说：每天八点提醒我吃降压药");
            }
            @Override public void onBeginningOfSpeech() { }
            @Override public void onRmsChanged(float rmsdB) { }
            @Override public void onBufferReceived(byte[] buffer) { }
            @Override public void onEndOfSpeech() { }
            @Override public void onError(int error) {
                if (handled[0]) return;
                handled[0] = true;
                try { recognizer.destroy(); } catch (Throwable ignored) { }
                if (isAdded()) {
                    NativeUi.toast(requireContext(), "没听清，请手工添加");
                    showAddReminderDialog(null);
                }
            }
            @Override public void onResults(android.os.Bundle results) {
                if (handled[0]) return;
                handled[0] = true;
                try { recognizer.destroy(); } catch (Throwable ignored) { }
                if (!isAdded()) return;
                java.util.ArrayList<String> list = results == null ? null
                        : results.getStringArrayList(android.speech.SpeechRecognizer.RESULTS_RECOGNITION);
                String spoken = list == null || list.isEmpty() ? "" : list.get(0);
                if (spoken.isEmpty()) {
                    NativeUi.toast(requireContext(), "没听清，请手工添加");
                    showAddReminderDialog(null);
                    return;
                }
                applySpokenReminder(spoken);
            }
            @Override public void onPartialResults(android.os.Bundle partialResults) { }
            @Override public void onEvent(int eventType, android.os.Bundle params) { }
        });
        android.content.Intent intent = new android.content.Intent(
                android.speech.RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                .putExtra(android.speech.RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                        android.speech.RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                .putExtra(android.speech.RecognizerIntent.EXTRA_LANGUAGE, "zh-CN")
                .putExtra(android.speech.RecognizerIntent.EXTRA_PARTIAL_RESULTS, false);
        try {
            recognizer.startListening(intent);
        } catch (Throwable exc) {
            NativeUi.toast(requireContext(), "语音识别启动失败，请手工添加");
            showAddReminderDialog(null);
        }
    }

    /**
     * 解析「每天八点提醒我吃降压药」：抽出周期、时间、内容，预览确认后保存。
     */
    private void applySpokenReminder(String spoken) {
        String text = spoken == null ? "" : spoken.trim();
        String repeat = CustomReminderStore.normalizeRepeat(text);
        String time = extractSpokenTime(text);
        String title = text
                .replaceAll("每天|每日|工作日|周末|一次", "")
                .replaceAll("(上午|早上|早晨|中午|下午|傍晚|晚上|夜里|凌晨)", "")
                .replaceAll("\\d{1,2}\\s*[点:：时]\\s*\\d{0,2}\\s*分?", "")
                .replaceAll("提醒我|提醒一下|提醒|帮我记着|记得|设置|添加|设个|设一个", "")
                .replaceAll("^[，,。\\s]+", "")
                .trim();
        if (title.isEmpty()) title = "康养提醒";
        final String finalTitle = title;
        final String finalTime = time;
        final String finalRepeat = repeat;
        new androidx.appcompat.app.AlertDialog.Builder(requireContext())
                .setTitle("确认提醒")
                .setMessage("时间：" + time + "\n内容：" + title
                        + "\n重复：" + CustomReminderStore.repeatLabel(repeat))
                .setNegativeButton("取消", null)
                .setPositiveButton("保存", (d, w) -> {
                    String date = "once".equals(finalRepeat) ? CustomReminderStore.today() : "";
                    CustomReminderStore.add(requireContext(), finalTitle, finalTime, finalRepeat, date, true);
                    CustomReminderScheduler.rescheduleAll(requireContext());
                    insertFamilyDeviceCard(getView());
                    NativeUi.toast(requireContext(), "已添加：" + finalTime + " " + finalTitle);
                })
                .show();
    }

    /** 从口语句子里抽 HH:mm（支持「八点/8点/八点半/下午3点/20:30」）。 */
    private String extractSpokenTime(String spoken) {
        String text = spoken == null ? "" : spoken;
        java.util.regex.Matcher colon = java.util.regex.Pattern
                .compile("(\\d{1,2})\\s*[:：]\\s*(\\d{1,2})").matcher(text);
        if (colon.find()) {
            return CustomReminderStore.normalizeTime(colon.group(1) + ":" + colon.group(2));
        }
        boolean afternoon = text.contains("下午") || text.contains("傍晚") || text.contains("晚上")
                || text.contains("夜里");
        java.util.regex.Matcher cn = java.util.regex.Pattern
                .compile("([一二三四五六七八九十两]{1,3}|\\d{1,2})\\s*[点时]\\s*(半|[一二三四五六七八九十]{1,2}|\\d{1,2})?")
                .matcher(text);
        if (!cn.find()) return "08:00";
        int hour = chineseNumber(cn.group(1));
        int minute = 0;
        String minuteText = cn.group(2);
        if (minuteText != null) {
            minute = "半".equals(minuteText) ? 30 : chineseNumber(minuteText);
        }
        if (afternoon && hour < 12) hour += 12;
        return CustomReminderStore.normalizeTime(hour + ":" + minute);
    }

    private int chineseNumber(String raw) {
        if (raw == null || raw.trim().isEmpty()) return 0;
        String text = raw.trim();
        if (text.matches("\\d+")) {
            try { return Integer.parseInt(text); } catch (NumberFormatException e) { return 0; }
        }
        String digits = "零一二三四五六七八九";
        if (text.length() == 1) {
            int index = digits.indexOf(text.charAt(0));
            return index >= 0 ? index : 0;
        }
        if (text.startsWith("十")) {
            int rest = text.length() > 1 ? digits.indexOf(text.charAt(1)) : 0;
            return 10 + Math.max(0, rest);
        }
        int tens = digits.indexOf(text.charAt(0));
        int ones = text.length() > 1 ? digits.indexOf(text.charAt(1)) : 0;
        if (tens < 0) return 0;
        return tens * 10 + Math.max(0, ones);
    }

    private String deviceStatusLine() {
        RingDeviceStore store = new RingDeviceStore(requireContext());
        if (!store.isBound()) return "连接 / 同步 / 电量";
        if (!RingConnectionState.isConnected()) {
            return "未连接 · 5 分钟内自动重连";
        }
        // 2026-12-12（WEAR-006 补漏）：这里原来直接 store.battery() 拼"N%"，
        // 绕过了唯一可信度判定，于是"1 格→1%"或一周前的旧高值会被播报给用户。
        // 统一走 WearableBattery：只有 FRESH/AGING 才当当前电量，其余明确说不可靠/旧值。
        WearableBattery.Verdict verdict = WearableBattery.evaluate(requireContext());
        long at = store.lastSyncAt();
        StringBuilder line = new StringBuilder();
        if (verdict.level != WearableBattery.Level.UNKNOWN) {
            line.append(WearableBattery.describe(requireContext(), verdict,
                    UiTranslator.tr(requireContext(), "电量")));
        }
        if (at > 0) {
            if (line.length() > 0) line.append(" · ");
            line.append(UiTranslator.tr(requireContext(), "最近同步")).append(" ").append(WearableFreshness.updatedLabel(at));
        }
        return line.length() > 0 ? line.toString() : "连接 / 同步 / 电量";
    }

    private LinearLayout homeFamilyDeviceRow(int icon, String title, String subtitle, View.OnClickListener click) {
        LinearLayout row = NativeUi.row(requireContext());
        row.setGravity(android.view.Gravity.CENTER_VERTICAL);
        row.setPadding(0, dp(8), 0, dp(8));
        row.addView(NativeUi.iconCircle(requireContext(), icon,
                R.color.care_purple, R.color.care_lavender));
        LinearLayout texts = NativeUi.column(requireContext());
        texts.setPadding(dp(12), 0, 0, 0);
        texts.addView(NativeUi.text(requireContext(), title, 13,
                NativeUi.color(requireContext(), R.color.care_ink), true));
        texts.addView(NativeUi.text(requireContext(), subtitle, 10,
                NativeUi.color(requireContext(), R.color.care_sub), false));
        row.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        row.addView(NativeUi.text(requireContext(), "›", 20,
                NativeUi.color(requireContext(), R.color.care_muted), false));
        row.setOnClickListener(click);
        return row;
    }

    private void insertMyCareEntry(View root) {        if (careOnly || root == null || !isAdded()) return;
        if (root.findViewWithTag("my_care_entry") != null) return;
        View weather = root.findViewById(R.id.cardHomeWeather);
        if (weather == null || !(weather.getParent() instanceof ViewGroup)) return;
        ViewGroup parent = (ViewGroup) weather.getParent();
        MaterialCardView card = NativeUi.card(requireContext());
        card.setTag("my_care_entry");
        LinearLayout row = NativeUi.row(requireContext());
        row.setGravity(android.view.Gravity.CENTER_VERTICAL);
        row.setPadding(dp(16), dp(14), dp(16), dp(14));
        row.addView(NativeUi.iconCircle(requireContext(), R.drawable.ic_logo_leaf,
                        R.color.care_purple, R.color.care_surface),
                new LinearLayout.LayoutParams(dp(40), dp(40)));
        LinearLayout texts = NativeUi.column(requireContext());
        texts.setPadding(dp(12), 0, 0, 0);
        texts.addView(NativeUi.text(requireContext(), "我的康养", 15,
                NativeUi.color(requireContext(), R.color.care_ink), true));
        myCareEntrySubtitle = NativeUi.text(requireContext(), "AI 康养师 · 今日行动与方案", 10,
                NativeUi.color(requireContext(), R.color.care_sub), false);
        myCareEntrySubtitle.setTag("my_care_entry_subtitle");
        texts.addView(myCareEntrySubtitle);
        row.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        row.addView(NativeUi.text(requireContext(), "›", 22,
                NativeUi.color(requireContext(), R.color.care_muted), false));
        card.addView(row);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        parent.addView(card, parent.indexOfChild(weather) + 1, lp);
        card.setOnClickListener(v -> startActivity(
                new Intent(requireContext(), MyCareActivity.class)));
        refreshMyCareEntrySummary(root, false);
    }

    /** 首页入口摘要：优先本地 AI 今日行动缓存（重点 N 项），待办数 10 分钟抓一次。 */
    private void refreshMyCareEntrySummary(View root, boolean force) {
        if (careOnly || root == null || !isAdded()) return;
        TextView subtitle = root.findViewWithTag("my_care_entry_subtitle");
        if (!(subtitle instanceof TextView)) return;
        myCareEntrySubtitle = (TextView) subtitle;
        String memberId = new SessionStore(requireContext()).memberId();
        if (memberId != null && !memberId.isEmpty()
                && !memberId.equals(cachedTodoMember)) {
            cachedTodoMember = memberId;
            cachedTodoCount = -1;
            cachedTodoAt = 0L;
        }
        int alerts = 0;
        if (memberId != null && !memberId.isEmpty()) {
            JSONObject intervention = InterventionTodayStore.get(requireContext(), memberId);
            if (intervention != null) {
                JSONArray arr = intervention.optJSONArray("alerts");
                alerts = arr == null ? 0 : arr.length();
            }
        }
        cachedAlertCount = alerts;
        long now = System.currentTimeMillis();
        if (force || cachedTodoCount < 0 || now - cachedTodoAt > SUMMARY_CACHE_MS) {
            fetchTodoCount(memberId);
        }
        renderMyCareEntrySummary();
    }

    private void renderMyCareEntrySummary() {
        if (myCareEntrySubtitle == null || !isAdded()) return;
        int alerts = cachedAlertCount;
        int todo = cachedTodoCount;
        String text;
        if (alerts > 0 && todo > 0) {
            text = String.format(UiTranslator.tr(requireContext(), "重点 %s 项 · 待办 %s"), alerts, todo);
        } else if (alerts > 0) {
            text = String.format(UiTranslator.tr(requireContext(), "重点 %s 项 · 暂无待办"), alerts);
        } else if (todo > 0) {
            text = String.format(UiTranslator.tr(requireContext(), "待办 %s 项 · AI 今日行动"), todo);
        } else {
            text = UiTranslator.tr(requireContext(), "AI 康养师 · 今日行动与方案");
        }
        myCareEntrySubtitle.setText(text);
    }

    /** 轻量取待办数：与待办卡同一套分析/过滤，只计数不渲染。 */
    private void fetchTodoCount(final String memberId) {
        if (todoFetching || memberId == null || memberId.isEmpty() || !isAdded()) return;
        todoFetching = true;
        new ApiClient(requireContext()).get("/api/v1/records/members/" + memberId + "/checkups?limit=50",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        JSONArray items = data == null ? null : data.optJSONArray("items");
                        final java.util.List<CareTrendPlanner.Plan> plans =
                                CareTrendPlanner.analyze(items, null);
                        new ApiClient(requireContext()).get(
                                "/api/v1/records/members/" + memberId + "/tasks?status=pending",
                                new ApiClient.JsonCallback() {
                                    @Override public void onSuccess(JSONObject taskData) {
                                        todoFetching = false;
                                        cachedTodoCount = countVisibleTodos(plans);
                                        cachedTodoAt = System.currentTimeMillis();
                                        renderMyCareEntrySummary();
                                    }

                                    @Override public void onError(String message) {
                                        todoFetching = false;
                                        cachedTodoAt = System.currentTimeMillis();
                                        renderMyCareEntrySummary();
                                    }
                                });
                    }

                    @Override public void onError(String message) {
                        todoFetching = false;
                        cachedTodoAt = System.currentTimeMillis();
                    }
                });
    }

    private int countVisibleTodos(java.util.List<CareTrendPlanner.Plan> plans) {
        if (plans == null) return 0;
        int count = 0;
        java.time.LocalDateTime now = java.time.LocalDateTime.now();
        for (CareTrendPlanner.Plan plan : plans) {
            if (plan == null || plan.nextDateIso == null || plan.nextDateIso.isEmpty()) continue;
            if (PlanTodoStore.isHandled(requireContext(), plan)) continue;
            if (!PlanUrgency.todoVisible(plan, now)) continue;
            count++;
        }
        return count;
    }

    /**
     * 长辈快捷入口改为竖排大按钮：语音问询/健康档案/今日提醒/家庭/全部服务全部一屏可见，
     * 不依赖横向滑动，老人不用猜右边还有入口。
     */
    private void convertElderQuickActions(View root) {
        if (root == null) return;
        if (root.findViewWithTag("elder_quick_list") != null) return;
        View voice = root.findViewById(R.id.actionVoice);
        if (voice == null || !(voice.getParent() instanceof ViewGroup)) return;
        ViewGroup row = (ViewGroup) voice.getParent();
        if (!(row.getParent() instanceof android.widget.HorizontalScrollView)) return;
        android.widget.HorizontalScrollView scroll = (android.widget.HorizontalScrollView) row.getParent();
        if (!(scroll.getParent() instanceof ViewGroup)) return;
        ViewGroup content = (ViewGroup) scroll.getParent();
        int index = content.indexOfChild(scroll);
        android.widget.GridLayout grid = new android.widget.GridLayout(requireContext());
        grid.setTag("elder_quick_list");
        grid.setColumnCount(2);
        int[] ids = {R.id.actionVoice, R.id.actionRecords, R.id.actionReminder,
                R.id.actionFamily, R.id.actionServices};
        int tileIndex = 0;
        for (int id : ids) {
            View tile = root.findViewById(id);
            if (tile == null) continue;
            addElderGridTile(grid, tile, tileIndex++);
        }
        // 市面长辈模式普遍有一键求助；这里补一个醒目的“求助”大按钮。
        grid.addView(buildElderHelpTile(), gridLayoutParams(tileIndex));
        if (grid.getChildCount() == 0) return;
        ViewGroup.LayoutParams lp = scroll.getLayoutParams();
        content.removeView(scroll);
        content.addView(grid, Math.min(index, content.getChildCount()), lp);
    }

    private android.widget.GridLayout.LayoutParams gridLayoutParams(int index) {
        android.widget.GridLayout.LayoutParams lp = new android.widget.GridLayout.LayoutParams(
                android.widget.GridLayout.spec(index / 2, 1),
                android.widget.GridLayout.spec(index % 2, 1, 1f));
        lp.width = 0;
        lp.height = dp(112);
        lp.setMargins(dp(5), dp(5), dp(5), dp(5));
        return lp;
    }

    private void addElderGridTile(android.widget.GridLayout grid, View tile, int index) {
        if (tile.getParent() instanceof ViewGroup) ((ViewGroup) tile.getParent()).removeView(tile);
        tile.setLayoutParams(gridLayoutParams(index));
        if (tile instanceof LinearLayout) {
            LinearLayout linear = (LinearLayout) tile;
            linear.setOrientation(LinearLayout.VERTICAL);
            linear.setGravity(android.view.Gravity.CENTER);
            linear.setPadding(dp(8), dp(8), dp(8), dp(8));
            for (int i = 0; i < linear.getChildCount(); i++) {
                View child = linear.getChildAt(i);
                if (child instanceof android.widget.FrameLayout) {
                    child.setLayoutParams(new LinearLayout.LayoutParams(dp(48), dp(48)));
                } else if (child instanceof TextView) {
                    TextView label = (TextView) child;
                    LinearLayout.LayoutParams labelLp = new LinearLayout.LayoutParams(
                            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                    labelLp.topMargin = dp(6);
                    label.setLayoutParams(labelLp);
                    label.setGravity(android.view.Gravity.CENTER);
                    label.setMaxLines(1);
                    label.setTextSize(17);
                }
            }
        }
        grid.addView(tile);
    }

    private View buildElderHelpTile() {
        LinearLayout tile = NativeUi.column(requireContext());
        tile.setGravity(android.view.Gravity.CENTER);
        tile.setPadding(dp(8), dp(8), dp(8), dp(8));
        tile.setBackgroundResource(R.drawable.bg_card);
        tile.setClickable(true);
        tile.setFocusable(true);
        android.widget.FrameLayout iconBox = new android.widget.FrameLayout(requireContext());
        iconBox.setBackground(NativeUi.rounded(requireContext(),
                NativeUi.color(requireContext(), R.color.care_hermes_orange), 24));
        iconBox.addView(NativeUi.icon(requireContext(), R.drawable.ic_bell, R.color.care_white),
                new android.widget.FrameLayout.LayoutParams(dp(24), dp(24), android.view.Gravity.CENTER));
        tile.addView(iconBox, new LinearLayout.LayoutParams(dp(48), dp(48)));
        TextView label = NativeUi.text(requireContext(), getString(R.string.elder_help_tile), 17,
                NativeUi.color(requireContext(), R.color.care_ink), true);
        label.setGravity(android.view.Gravity.CENTER);
        LinearLayout.LayoutParams labelLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        labelLp.topMargin = dp(6);
        tile.addView(label, labelLp);
        tile.setOnClickListener(v -> showElderHelpDialog());
        return tile;
    }

    private void showElderHelpDialog() {
        new androidx.appcompat.app.AlertDialog.Builder(requireContext())
                .setTitle(R.string.elder_help_title)
                .setMessage(R.string.elder_help_message)
                .setPositiveButton(R.string.elder_help_call, (dialog, which) -> dialEmergency())
                .setNegativeButton(R.string.elder_help_cancel, null)
                .show();
    }

    /** 长辈模式快捷入口：把固定 98dp 小方块放大，避免“语音问询/健康档案”被裁剪。 */
    private void enlargeElderActions(View root) {
        if (root == null) return;
        int[] ids = {R.id.actionVoice, R.id.actionRecords, R.id.actionReminder,
                R.id.actionFamily, R.id.actionServices};
        for (int id : ids) {
            View tile = root.findViewById(id);
            if (tile == null) continue;
            android.view.ViewParent tileParent = tile.getParent();
            if (tileParent instanceof View
                    && "elder_quick_list".equals(((View) tileParent).getTag())) {
                continue;
            }
            ViewGroup.LayoutParams lp = tile.getLayoutParams();
            if (lp != null && lp.width > 0) {
                lp.width = dp(132);
                lp.height = dp(126);
                tile.setLayoutParams(lp);
            }
            if (tile instanceof ViewGroup) {
                ViewGroup group = (ViewGroup) tile;
                for (int i = 0; i < group.getChildCount(); i++) {
                    View child = group.getChildAt(i);
                    if (child instanceof TextView) {
                        ((TextView) child).setMaxLines(2);
                        child.setPadding(dp(2), 0, dp(2), 0);
                    }
                }
            }
        }
    }

    /**
     * 长辈首页重排：
     * 1) 健康数据紧跟 AI 今日行动，保证穿戴数据第一屏可见；
     * 2) 保留全部功能卡，只调整顺序，不隐藏入口；
     * 3) 快捷入口/上报/提醒仍在下方，需要时滚动即可。
     */
    private void arrangeElderHome(View root) {
        if (root == null) return;
        View metrics = root.findViewById(R.id.cardHomeMetrics);
        if (metrics == null || !(metrics.getParent() instanceof ViewGroup)) return;
        ViewGroup parent = (ViewGroup) metrics.getParent();
        // 长辈优先看健康数据：放到问候头之后（第一屏），不让巨大的 AI 介绍把穿戴数据挤下去。
        int target = 1;
        if (parent.getChildCount() <= 1) target = parent.getChildCount();
        if (target > parent.indexOfChild(metrics)) target--;
        if (target < 0) target = 0;
        if (target == parent.indexOfChild(metrics)) return;
        ViewGroup.LayoutParams lp = metrics.getLayoutParams();
        parent.removeView(metrics);
        parent.addView(metrics, Math.min(target, parent.getChildCount()), lp);
        metrics.requestLayout();
        parent.requestLayout();
        root.requestLayout();
    }

    /**
     * 老年人模式推荐：依据档案年龄（50+）在首页给一次“开启长辈模式”的提示卡。
     * 不强制开启，用户可点“暂不”；开启后全局字号放大、首页精简。
     */
    private void maybeRecommendElderMode(View root, int age) {
        if (careOnly) return;
        if (!isAdded() || root == null || ElderMode.isEnabled(requireContext())) return;
        if (root.findViewWithTag("elder_mode_recommend_card") != null) return;
        final boolean debug = getActivity() != null && getActivity().getIntent() != null
                && getActivity().getIntent().getBooleanExtra("debug_elder_recommend", false);
        int effectiveAge = debug ? 62 : age;
        Log.i("ElderMode", "recommend check age=" + effectiveAge + " debug=" + debug
                + " enabled=" + ElderMode.isEnabled(requireContext())
                + " recommend=" + ElderMode.shouldRecommend(requireContext(), effectiveAge));
        if (!ElderMode.shouldRecommend(requireContext(), effectiveAge)) return;
        insertElderRecommendCard(root, effectiveAge);
    }

    private void insertElderRecommendCard(View root, int age) {
        if (!isAdded() || root == null) return;
        View old = root.findViewWithTag("elder_mode_recommend_card");
        if (old != null && old.getParent() instanceof ViewGroup) {
            ((ViewGroup) old.getParent()).removeView(old);
        }
        View metricsCard = root.findViewById(R.id.cardHomeMetrics);
        if (metricsCard == null || !(metricsCard.getParent() instanceof ViewGroup)) return;
        ViewGroup parent = (ViewGroup) metricsCard.getParent();
        // 推荐条放在场景入口之后、AI 今日行动之前：50+ 用户一进首页就能看到，AI 主栏目紧接其后。
        View anchor = directChildOf(root.findViewById(R.id.chipScenarioReport), parent);
        if (anchor == null) anchor = metricsCard;
        com.google.android.material.card.MaterialCardView card = NativeUi.card(requireContext());
        card.setTag("elder_mode_recommend_card");
        card.setStrokeColor(NativeUi.color(requireContext(), R.color.care_hermes_orange));
        card.setStrokeWidth(NativeUi.dp(requireContext(), 1));
        LinearLayout body = NativeUi.column(requireContext());
        body.setPadding(NativeUi.dp(requireContext(), 16), NativeUi.dp(requireContext(), 14),
                NativeUi.dp(requireContext(), 16), NativeUi.dp(requireContext(), 14));
        body.addView(NativeUi.text(requireContext(), getString(R.string.elder_mode_recommend_title),
                14, NativeUi.color(requireContext(), R.color.care_ink), true));
        TextView desc = NativeUi.text(requireContext(),
                String.format(getString(R.string.elder_mode_recommend_desc), age), 10,
                NativeUi.color(requireContext(), R.color.care_sub), false);
        desc.setPadding(0, NativeUi.dp(requireContext(), 4), 0, NativeUi.dp(requireContext(), 4));
        body.addView(desc);
        LinearLayout actions = NativeUi.row(requireContext());
        MaterialButton enable = NativeUi.primaryButton(requireContext(), getString(R.string.elder_mode_enable));
        enable.setTextSize(10);
        enable.setOnClickListener(v -> {
            ElderMode.setEnabled(requireContext(), true);
            NativeUi.toast(requireContext(), getString(R.string.elder_mode_on));
            if (getActivity() != null) getActivity().recreate();
        });
        MaterialButton later = NativeUi.ghostButton(requireContext(), getString(R.string.elder_mode_later));
        later.setTextSize(10);
        later.setOnClickListener(v -> {
            ElderMode.dismissRecommendation(requireContext());
            if (card.getParent() instanceof ViewGroup) {
                ((ViewGroup) card.getParent()).removeView(card);
            }
        });
        actions.addView(enable, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        LinearLayout.LayoutParams laterLp = new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        laterLp.leftMargin = NativeUi.dp(requireContext(), 6);
        actions.addView(later, laterLp);
        LinearLayout.LayoutParams actionsLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        actionsLp.topMargin = NativeUi.dp(requireContext(), 6);
        body.addView(actions, actionsLp);
        card.addView(body);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(requireContext(), 12);
        parent.addView(card, parent.indexOfChild(anchor) + 1, lp);
    }

    /** 场景快捷入口：点击后带着专业意图进入问答，减少老人打字与选菜单成本。 */
    private void bindScenarioChip(View root, int chipId, String label, String prompt) {
        View chip = root.findViewById(chipId);
        if (!(chip instanceof android.widget.TextView)) return;
        ((android.widget.TextView) chip).setText(UiTranslator.tr(requireContext(), label));
        chip.setOnClickListener(v -> openChatWithPrompt(UiTranslator.tr(requireContext(), prompt)));
    }

    private void openChatWithPrompt(String prompt) {
        ChatFragment.startNewConversationWith(prompt);
        if (getActivity() instanceof MainActivity) {
            ((MainActivity) getActivity()).openChat();
        } else if (isAdded()) {
            // 「我的康养」是独立页面：回到主界面问询 tab，pendingPrompt 由 ChatFragment 消费。
            Intent intent = new Intent(requireContext(), MainActivity.class);
            intent.putExtra("tab", 1);
            intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
            startActivity(intent);
        }
    }

    private void dialEmergency() {
        // 2026-12-06：统一到 EmergencyActions（通知家人 SOS 或拨打 120），不自动拨号。
        EmergencyActions.show(requireContext());
    }

    private void openHealthStatusBrief() {
        android.content.Intent intent = new android.content.Intent(
                requireContext(), HealthStatusActivity.class);
        intent.putExtra(HealthStatusActivity.EXTRA_OPEN_BRIEF, true);
        startActivity(intent);
    }

    /** 家庭邀请待审核：首页只显示待审核状态，功能不可用。 */
    private void showPendingApproval(final View root) {
        if (root == null) return;
        android.view.ViewGroup group = (android.view.ViewGroup) root;
        group.removeAllViews();
        android.widget.LinearLayout box = NativeUi.column(requireContext());
        box.setPadding(dp(22), dp(30), dp(22), dp(24));
        android.widget.FrameLayout icon = new android.widget.FrameLayout(requireContext());
        icon.setBackground(NativeUi.rounded(requireContext(),
                NativeUi.color(requireContext(), R.color.care_lavender), 46));
        icon.addView(NativeUi.icon(requireContext(), R.drawable.ic_bell, R.color.care_purple),
                new android.widget.FrameLayout.LayoutParams(dp(34), dp(34), android.view.Gravity.CENTER));
        box.addView(icon, new android.widget.LinearLayout.LayoutParams(dp(92), dp(92)));
        box.addView(NativeUi.eyebrow(requireContext(), "FAMILY REVIEW"));
        box.addView(NativeUi.title(requireContext(), "家庭申请待审核"));
        android.widget.TextView tips = NativeUi.body(requireContext(),
                "你通过家庭邀请注册，加入申请已提交。家庭创建者审核通过前，首页功能暂不可用；审核结果会自动检测，也可以点下方刷新。");
        tips.setPadding(0, dp(8), 0, dp(16));
        box.addView(tips);
        com.google.android.material.card.MaterialCardView card = NativeUi.card(requireContext());
        android.widget.LinearLayout cardBody = NativeUi.column(requireContext());
        cardBody.setPadding(dp(18), dp(18), dp(18), dp(18));
        cardBody.addView(NativeUi.text(requireContext(), "申请家庭", 10,
                NativeUi.color(requireContext(), R.color.care_sub), false));
        final android.widget.TextView familyView = NativeUi.text(requireContext(), "家庭", 20,
                NativeUi.color(requireContext(), R.color.care_purple_deep), true);
        cardBody.addView(familyView);
        final android.widget.TextView statusView = NativeUi.body(requireContext(), "状态：等待家庭创建者审核");
        cardBody.addView(statusView);
        com.google.android.material.button.MaterialButton refresh =
                NativeUi.primaryButton(requireContext(), "刷新审核状态");
        refresh.setOnClickListener(v -> refreshPendingStatus(root, familyView, statusView));
        android.widget.LinearLayout.LayoutParams refreshLp = new android.widget.LinearLayout.LayoutParams(
                android.view.ViewGroup.LayoutParams.MATCH_PARENT, android.view.ViewGroup.LayoutParams.WRAP_CONTENT);
        refreshLp.topMargin = dp(12);
        cardBody.addView(refresh, refreshLp);
        card.addView(cardBody);
        android.widget.LinearLayout.LayoutParams cardLp = new android.widget.LinearLayout.LayoutParams(
                android.view.ViewGroup.LayoutParams.MATCH_PARENT, android.view.ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.topMargin = dp(16);
        box.addView(card, cardLp);
        com.google.android.material.button.MaterialButton logout =
                NativeUi.ghostButton(requireContext(), "退出登录");
        logout.setOnClickListener(v -> {
            RealtimeNotifyService.stop(requireContext());
            RingSessionGuard.onLogout(requireContext());
                        new SessionStore(requireContext()).clear();
            android.content.Intent login = new android.content.Intent(requireContext(), LoginActivity.class);
            login.addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK | android.content.Intent.FLAG_ACTIVITY_CLEAR_TASK);
            startActivity(login);
            if (getActivity() != null) getActivity().finish();
        });
        android.widget.LinearLayout.LayoutParams logoutLp = new android.widget.LinearLayout.LayoutParams(
                android.view.ViewGroup.LayoutParams.MATCH_PARENT, android.view.ViewGroup.LayoutParams.WRAP_CONTENT);
        logoutLp.topMargin = dp(12);
        box.addView(logout, logoutLp);
        box.addView(NativeUi.text(requireContext(),
                "审核通过后会自动恢复首页；也可稍后重新打开 App 查看。", 9,
                NativeUi.color(requireContext(), R.color.care_muted), false));
        group.addView(box);
        refreshPendingStatus(root, familyView, statusView);
    }

    private void refreshPendingStatus(final View root, final android.widget.TextView familyView,
                                      final android.widget.TextView statusView) {
        new ApiClient(requireContext()).get("/api/v1/invites/my-requests", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                if (!isAdded()) return;
                org.json.JSONArray items = data == null ? null : data.optJSONArray("items");
                if (items == null || items.length() == 0) {
                    new SessionStore(requireContext()).setFamilyApprovalPending(false);
                    // 不整页 recreate：避免审核状态轮询把用户滚动位置重置到顶部。
                    stopPendingPolling();
                    return;
                }
                org.json.JSONObject latest = items.optJSONObject(0);
                String status = latest == null ? "" : latest.optString("status", "");
                String family = latest == null ? "" : latest.optString("family_name", "");
                if (!family.isEmpty() && familyView != null) familyView.setText(family);
                if ("approved".equals(status) || "joined".equals(status)) {
                    new SessionStore(requireContext()).setFamilyApprovalPending(false);
                    if (isAdded()) {
                        NativeUi.toast(requireContext(), "审核已通过，正在恢复首页");
                        requireActivity().recreate();
                    }
                } else if ("rejected".equals(status)) {
                    stopPendingPolling();
                    if (statusView != null) statusView.setText("状态：申请未通过，请联系家庭创建者或退出登录");
                } else if (statusView != null) {
                    statusView.setText("状态：等待家庭创建者审核");
                }
            }

            @Override public void onError(String message) {
            }
        });
        pendingStateHandler.removeCallbacksAndMessages(null);
        pendingStateHandler.postDelayed(new Runnable() {
            @Override public void run() {
                if (!isAdded()) return;
                if (new SessionStore(requireContext()).familyApprovalPending()) {
                    refreshPendingStatus(root, familyView, statusView);
                }
            }
        }, 5000);
    }

    private void stopPendingPolling() {
        pendingStatePolling = false;
        pendingStateHandler.removeCallbacksAndMessages(null);
    }

    private void checkPendingApprovalAsync(final View root) {
        new ApiClient(requireContext()).get("/api/v1/invites/my-requests", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                if (!isAdded() || data == null) return;
                org.json.JSONArray items = data.optJSONArray("items");
                if (items == null) return;
                for (int i = 0; i < items.length(); i++) {
                    org.json.JSONObject item = items.optJSONObject(i);
                    if (item != null && "pending".equals(item.optString("status", ""))) {
                        new SessionStore(requireContext()).setFamilyApprovalPending(true);
                        showPendingApproval(root);
                        return;
                    }
                }
            }

            @Override public void onError(String message) {
            }
        });
    }

    private int dp(int value) {
        return NativeUi.dp(requireContext(), value);
    }

    /** 首页问候副标题：结合昨夜睡眠/心率/风险给一句专业摘要，不再用空泛口号。 */
    /**
     * W4 家人好消息：每天最多一次，把“昨晚睡得好/今天走得够”主动推给家人。
     * 后端幂等（同一天同家庭只会有一条），失败静默，不影响首页。
     */
    private void maybePublishGoodNews() {
        if (!isAdded() || getContext() == null) return;
        String memberId = new SessionStore(requireContext()).memberId();
        if (memberId == null || memberId.isEmpty()) return;
        String today = new java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.CHINA)
                .format(new java.util.Date());
        android.content.SharedPreferences prefs = requireContext()
                .getSharedPreferences("good_news", android.content.Context.MODE_PRIVATE);
        if (today.equals(prefs.getString("published_date", ""))) return;
        new ApiClient(requireContext()).get("/api/v1/family/good-news",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        prefs.edit().putString("published_date", today).apply();
                    }

                    @Override public void onError(String message) {
                        // 今天没发布成功就下次回首页再试
                    }
                });
    }

    /** S4/S6：久未出门、设备可能没戴，每天最多检查一次（后端每天最多一条提醒）。 */
    private void maybePublishCareStatus() {
        if (!isAdded() || getContext() == null) return;
        String memberId = new SessionStore(requireContext()).memberId();
        if (memberId == null || memberId.isEmpty()) return;
        String today = new java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.CHINA)
                .format(new java.util.Date());
        android.content.SharedPreferences prefs = requireContext()
                .getSharedPreferences("care_status", android.content.Context.MODE_PRIVATE);
        if (today.equals(prefs.getString("published_date", ""))) return;
        new ApiClient(requireContext()).get("/api/v1/care/status",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        prefs.edit().putString("published_date", today).apply();
                    }

                    @Override public void onError(String message) {
                    }
                });
    }

    private void loadGreetingSubtitle() {
        if (careOnly) return;
        if (!isAdded() || getView() == null) return;
        final android.widget.TextView sub = getView().findViewById(R.id.tvGreetingSub);
        if (sub == null) return;
        // 已有内容时不要在刷新期间覆盖成“正在读取”，避免返回首页时闪回空态。
        CharSequence old = sub.getText();
        if (old == null || old.toString().trim().isEmpty()
                || old.toString().contains("正在读取")) {
            sub.setText(UiTranslator.tr(requireContext(), "正在读取最近睡眠数据…"));
        }
        final int slot = GuidanceSlot.indexNow();
        final String date = new java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.CHINA)
                .format(new java.util.Date());
        final String memberId = new SessionStore(requireContext()).memberId();
        final String morningKey = LastKnownStore.key("home_morning", memberId, date,
                String.valueOf(slot));
        final JSONObject cachedMorning = LastKnownStore.get(requireContext(), morningKey);
        if (cachedMorning != null) renderMorningSubtitle(sub, cachedMorning);
        // 2026-12-12：副标题内容口径变更（改为「AI 今日运势」）后，
        // 旧缓存会继续显示 2 小时「昨天您提到…」。旧格式一律视为过期，强制刷新。
        // 口径再变更（去掉“卦象”字样）时同样按旧缓存处理。
        final String cachedLifeText = cachedMorning == null ? ""
                : cachedMorning.optString("life_text", "");
        final boolean cachedOutdated = cachedMorning != null
                && (!cachedLifeText.contains("今日运势") || cachedLifeText.contains("卦象"));
        if (cachedOutdated) {
            Log.i("HomeMorning", "cached subtitle is old format, force refresh");
        }
        // 用户强制规则：问候内容按 2 小时时段预取；当前时段已有快照就不再重复请求。
        if (!cachedOutdated && cachedMorning != null
                && AiSlotCache.isCurrentSlot(requireContext(), memberId,
                AiSlotCache.KIND_MORNING)) {
            Log.i("HomeMorning", "slot prefetch fresh, skip refresh slot=" + slot);
            return;
        }
        if (nearSlotBoundary()) {
            Log.i("HomeMorning", "near slot boundary, wait background prefetch");
            return;
        }
        new ApiClient(requireContext()).get("/api/v1/daily-care/morning?local_hour=" + (slot * 2)
                + "&local_date=" + date, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                if (!isAdded() || data == null) return;
                LastKnownStore.put(requireContext(), morningKey, data);
                AiSlotCache.markCurrent(requireContext(), memberId, AiSlotCache.KIND_MORNING);
                renderMorningSubtitle(sub, data);
            }

            @Override public void onError(String message) {
                if (!isAdded()) return;
                if (cachedMorning != null) {
                    renderMorningSubtitle(sub, cachedMorning);
                    return;
                }
                // 会员到期/离线时 /daily-care/morning 可能 403：退回档案驱动的今日重点，不显示空泛兜底。
                HealthContext.load(requireContext(), ctx -> {
                    if (!isAdded() || getView() == null) return;
                    PersonalCarePlan plan = PersonalCarePlan.build(ctx);
                    if (ctx.conditions.isEmpty() && ctx.constitution.isEmpty()
                            && ctx.fallbackText.isEmpty()) {
                        sub.setText(UiTranslator.tr(requireContext(), "AI 康养师 · 结合最近睡眠安排今天"));
                    } else {
                        sub.setText(DisplayText.brief("今日重点：" + plan.activity(), 38));
                    }
                });
            }
        });
    }

    /** 距离当前 2 小时时段结束不足 1 分钟：等待后台预取，不在页面里现场请求。 */
    private boolean nearSlotBoundary() {
        long now = System.currentTimeMillis();
        long boundary = GuidanceSlot.validUntil(GuidanceSlot.indexNow(), now);
        return boundary - now <= 60_000L;
    }

    private void renderMorningSubtitle(final android.widget.TextView sub, final JSONObject morning) {
        if (sub == null || morning == null) return;
        // W1/W2：后端返回“生活关怀 + 被记住”的短句（今天有雨带伞 / 昨天您去了公园），
        // 优先显示它，让首页第一眼是像家人说的话，而不是指标。
        String lifeText = morning.optString("life_text", "").trim();
        if (!lifeText.isEmpty()) {
            sub.setText(DisplayText.brief(lifeText, 40));
            return;
        }
        // YC 本机没有睡眠记录时，后端 morning 仍可能带旧 C16 的午睡；先给诚实的无数据问候。
        if (isCurrentYucheng() && !hasLocalYuchengSleep()) {
            sub.setText(UiTranslator.tr(requireContext(), "AI 康养师 · 今天按平时节奏安排"));
            return;
        }
        // 后端 sleep 值可能是昨夜，也可能是今天午睡；用实际 latest_at 语义纠正，不能一律写“昨夜”。
        SleepInsight.resolve(requireContext(), insight -> {
            if (!isAdded() || getView() == null) return;
            String status = firstJsonText(morning.optJSONArray("status_lines"));
            String advice = firstJsonText(morning.optJSONArray("advice"));
            status = SleepInsight.correctStatus(status, insight);
            if (ElderMode.isEnabled(requireContext()) && insight != null) {
                String shortLine = (insight.nap ? "今天中午睡了 " : "昨夜睡了 ")
                        + SleepInsight.formatHours(insight.hours) + " 小时";
                if (!insight.nap && insight.hours < 6) shortLine += "，今天慢一点";
                sub.setText(shortLine);
                return;
            }
            StringBuilder line = new StringBuilder();
            if (!status.isEmpty()) line.append(compactGreetingStatus(status));
            String keyAdvice = compactGreetingAdvice(advice);
            if (insight != null && insight.nap && keyAdvice.contains("睡眠")) {
                keyAdvice = "午后短暂休息，今晚正常入睡";
            }
            if (!keyAdvice.isEmpty()) {
                if (line.length() > 0) line.append(" · ");
                line.append(keyAdvice);
            }
            if (line.length() == 0) line.append(UiTranslator.tr(requireContext(),
                    "AI 康养师 · 结合最近睡眠安排今天"));
            sub.setText(DisplayText.brief(line.toString(), 38));
        });
    }

    private static String compactGreetingStatus(String status) {
        String text = DisplayText.clean(status);
        return text.replace("昨夜睡眠约 ", "昨夜睡眠 ")
                .replace("，时长基本正常", "")
                .replace("，偏少，今天优先补恢复", "（偏少）")
                .replace("，偏多，起床后先活动唤醒", "（偏多）")
                .replace("综合健康评分 ", "健康分 ");
    }

    /** 问候里只留一个最相关的专业动作，不把整段建议塞进首屏。 */
    private static String compactGreetingAdvice(String advice) {
        String text = DisplayText.clean(advice);
        if (text.isEmpty()) return "";
        if (text.contains("血压")) return "晨起测血压、按医嘱服药";
        if (text.contains("血糖")) return "按时测血糖、餐后活动";
        if (text.contains("复查")) return "按报告安排复查";
        if (text.contains("睡眠")) return "固定作息、睡前放松";
        if (text.contains("饮食")) return "按时吃饭、清淡七分饱";
        int cut = text.indexOf('；');
        if (cut < 0) cut = text.indexOf('。');
        if (cut > 0) text = text.substring(0, cut);
        return DisplayText.brief(text, 20);
    }

    private static String firstJsonText(JSONArray array) {
        if (array == null) return "";
        for (int i = 0; i < array.length(); i++) {
            String value = DisplayText.clean(array.optString(i, ""));
            if (!value.isEmpty()) return value;
        }
        return "";
    }

    private void loadHomeAvatar(View root) {
        if (careOnly) return;
        if (root == null) return;
        android.widget.ImageView image = root.findViewById(R.id.ivHomeAvatar);
        android.widget.TextView fallback = root.findViewById(R.id.tvAvatar);
        if (image == null) return;
        String memberId = new SessionStore(requireContext()).memberId();
        if (memberId == null || memberId.isEmpty()) return;
        new ApiClient(requireContext()).get("/api/v1/records/members/" + memberId,
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        if (!isAdded()) return;
                        JSONObject member = data == null ? null : data.optJSONObject("member");
                        if (member == null) return;
                        String avatar = member.optString("avatar_url", "");
                        if (!avatar.isEmpty()) {
                            AvatarImageLoader.load(requireContext(), image, fallback, avatar);
                        }
                    }

                    @Override public void onError(String message) {
                    }
                });
    }

    /** 首页准则行：紫色加粗小标签 + 深色正文，保证醒目。 */
    private void appendGuidanceLine(android.text.SpannableStringBuilder sb, String label, String content,
                                    int labelSize, int contentSize, int labelColor, int textColor,
                                    boolean strong) {
        int start = sb.length();
        sb.append(label);
        sb.setSpan(new android.text.style.StyleSpan(android.graphics.Typeface.BOLD),
                start, sb.length(), android.text.Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
        sb.setSpan(new android.text.style.ForegroundColorSpan(labelColor),
                start, sb.length(), android.text.Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
        sb.setSpan(new android.text.style.AbsoluteSizeSpan(labelSize),
                start, sb.length(), android.text.Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
        sb.append("  ");
        start = sb.length();
        sb.append(content == null ? "" : content);
        sb.setSpan(new android.text.style.ForegroundColorSpan(textColor),
                start, sb.length(), android.text.Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
        sb.setSpan(new android.text.style.AbsoluteSizeSpan(contentSize),
                start, sb.length(), android.text.Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
        if (strong) {
            sb.setSpan(new android.text.style.StyleSpan(android.graphics.Typeface.BOLD),
                    start, sb.length(), android.text.Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
        }
    }

    private String shortenGuidance(String text, int max) {
        if (text == null) return "";
        String value = text.trim();
        if (value.length() <= max) return value;
        int cut = Math.max(value.lastIndexOf('。', max), value.lastIndexOf('；', max));
        if (cut < 12) cut = max;
        return value.substring(0, cut).trim() + "…";
    }

    /** 首页时段准则卡：时段标签 + headline + 2–3 条 slot_advice + 最近更新时间（task-40）。 */
    // ---------------------------------------------------------------
    // task-93: AI 今日行动卡（后端 /api/v1/interventions/members/{id}/today）
    // ---------------------------------------------------------------
    private void insertInterventionCard(View root) {
        if (!careOnly) return;
        if (root == null || !isAdded()) return;
        // AI 今日行动是首页主栏目，不能因为 View 重建/旧字段非空而消失。
        View oldByTag = root.findViewWithTag("ai_action_card");
        if (oldByTag != null && oldByTag.getParent() instanceof ViewGroup) {
            ((ViewGroup) oldByTag.getParent()).removeView(oldByTag);
        }
        if (interventionCard != null && interventionCard.getParent() instanceof ViewGroup) {
            ((ViewGroup) interventionCard.getParent()).removeView(interventionCard);
        }
        interventionCard = null;
        interventionBody = null;
        // AI 今日行动是首页主栏目：固定放在场景快捷入口之后、健康数据之前，避免被下方卡片挤到折叠区。
        View metricsCard = root.findViewById(R.id.cardHomeMetrics);
        if (metricsCard == null || !(metricsCard.getParent() instanceof LinearLayout)) return;
        LinearLayout parent = (LinearLayout) metricsCard.getParent();
        View anchor = directChildOf(root.findViewById(R.id.chipScenarioReport), parent);
        if (anchor == null) anchor = metricsCard;
        if (anchor.getParent() != parent) return;
        com.google.android.material.card.MaterialCardView card = NativeUi.card(requireContext());
        card.setTag("ai_action_card");
        interventionCard = card;
        interventionBody = NativeUi.column(requireContext());
        interventionBody.setPadding(dp(16), dp(14), dp(16), dp(14));
        card.addView(interventionBody);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        parent.addView(card, parent.indexOfChild(anchor) + 1, lp);
        loadInterventionToday(root);
    }

    private void loadInterventionToday(final View root) {
        if (!isAdded() || interventionBody == null) return;
        final String memberId = new SessionStore(requireContext()).memberId();
        if (memberId == null || memberId.isEmpty()) return;
        final JSONObject cached = InterventionTodayStore.get(requireContext(), memberId);
        if (cached != null) {
            long savedAt = InterventionTodayStore.savedAt(requireContext(), memberId);
            renderIntervention(cached, savedAt, "");
            if (AiSlotCache.isCurrentSlot(requireContext(), memberId,
                    AiSlotCache.KIND_INTERVENTION)) {
                Log.i("AIAction", "slot prefetch fresh, skip refresh slot="
                        + GuidanceSlot.indexNow());
                return;
            }
            Log.i("AIAction", "slot prefetch missing/stale, render then refresh slot="
                    + GuidanceSlot.indexNow());
        }
        // 边界前 1 分钟不现场请求：后台 AiSlotPrefetcher 正在生成下一时段，避免覆盖预取。
        if (nearSlotBoundary()) {
            Log.i("AIAction", "near slot boundary, wait background prefetch");
            return;
        }
        if (interventionLoading) return;
        interventionLoading = true;
        if (cached == null) renderInterventionLoading();
        String lang = new SessionStore(requireContext()).language();
        if (lang == null || lang.isEmpty()) lang = "zh-CN";
        String url = "/api/v1/interventions/members/" + memberId + "/today?lang=" + android.net.Uri.encode(lang);
        new ApiClient(requireContext()).get(url, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                interventionLoading = false;
                if (!isAdded() || data == null || interventionBody == null) return;
                InterventionTodayStore.save(requireContext(), memberId, data);
                AiSlotCache.markCurrent(requireContext(), memberId,
                        AiSlotCache.KIND_INTERVENTION);
                renderIntervention(data, System.currentTimeMillis(), "");
                Log.i("AIAction", "today loaded protocols=" + (data.optJSONArray("protocols") == null
                        ? 0 : data.optJSONArray("protocols").length()));
            }

            @Override public void onError(String message) {
                interventionLoading = false;
                if (!isAdded() || interventionBody == null) return;
                JSONObject last = InterventionTodayStore.get(requireContext(), memberId);
                if (last != null) {
                    renderIntervention(last, InterventionTodayStore.savedAt(requireContext(), memberId),
                            getString(R.string.iv_kept_previous,
                                    WearableFreshness.format(InterventionTodayStore.savedAt(requireContext(), memberId))));
                } else {
                    renderInterventionFallback();
                }
                Log.i("AIAction", "today failed, kept=" + (last != null) + " msg=" + message);
            }
        });
    }

    private void renderInterventionLoading() {
        if (interventionBody == null) return;
        if (interventionCard != null) interventionCard.setVisibility(View.VISIBLE);
        interventionBody.removeAllViews();
        interventionBody.addView(NativeUi.text(requireContext(), ivTitle(), 14,
                NativeUi.color(requireContext(), R.color.care_ink), true));
        interventionBody.addView(NativeUi.text(requireContext(), getString(R.string.iv_loading), 10,
                NativeUi.color(requireContext(), R.color.care_hermes_orange), false));
    }

    /** AI 行动卡兜底：接口失败且无缓存时也保持入口可见，提供重试，不再整卡消失。 */
    private void renderInterventionFallback() {
        if (interventionBody == null || !isAdded()) return;
        if (interventionCard != null) interventionCard.setVisibility(View.VISIBLE);
        interventionBody.removeAllViews();
        interventionBody.addView(NativeUi.text(requireContext(), ivTitle(), 14,
                NativeUi.color(requireContext(), R.color.care_ink), true));
        interventionBody.addView(NativeUi.text(requireContext(),
                "今日 AI 行动建议暂时没有取到；点击下方重试，或稍后回到首页自动刷新。",
                10, NativeUi.color(requireContext(), R.color.care_sub), false));
        com.google.android.material.button.MaterialButton retry =
                NativeUi.ghostButton(requireContext(), "重新获取 AI 建议");
        retry.setTextSize(10);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(8);
        retry.setOnClickListener(v -> {
            if (isAdded() && getView() != null) loadInterventionToday(getView());
        });
        interventionBody.addView(retry, lp);
    }

    private void renderIntervention(JSONObject data, long savedAt, String note) {
        if (interventionBody == null || data == null) return;
        if (interventionCard != null) interventionCard.setVisibility(View.VISIBLE);
        interventionBody.removeAllViews();
        String memberId = new SessionStore(requireContext()).memberId();

        LinearLayout titleRow = NativeUi.row(requireContext());
        titleRow.setGravity(android.view.Gravity.CENTER_VERTICAL);
        titleRow.addView(NativeUi.text(requireContext(), ivTitle(), 14,
                NativeUi.color(requireContext(), R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        String level = "";
        JSONArray alerts = data.optJSONArray("alerts");
        if (alerts != null) {
            int best = 9;
            for (int i = 0; i < alerts.length(); i++) {
                JSONObject alert = alerts.optJSONObject(i);
                if (alert == null) continue;
                String value = alert.optString("level", "weekly");
                best = Math.min(best, "call".equals(value) ? 0 : ("immediate".equals(value) ? 1 : 2));
            }
            if (best < 9) level = best == 0 ? "call" : (best == 1 ? "immediate" : "weekly");
        }
        if (!level.isEmpty()) {
            android.widget.TextView chip = NativeUi.text(requireContext(), levelLabel(level), 9, NativeUi.color(requireContext(), R.color.care_white), true);
            chip.setBackground(NativeUi.rounded(requireContext(),
                    NativeUi.color(requireContext(), "call".equals(level) ? R.color.care_risk_high
                            : ("immediate".equals(level) ? R.color.care_hermes_orange : R.color.care_sub)), 10));
            chip.setPadding(dp(8), dp(2), dp(8), dp(2));
            titleRow.addView(chip);
        }
        interventionBody.addView(titleRow);
        interventionBody.addView(NativeUi.text(requireContext(), ivSubtitle(), 9,
                NativeUi.color(requireContext(), R.color.care_sub), false));

        // 依从率 + 连续天数
        if (!ElderMode.isEnabled(requireContext())) {
            LinearLayout stats = NativeUi.row(requireContext());
            stats.setPadding(0, dp(6), 0, dp(2));
            stats.addView(NativeUi.text(requireContext(), adherenceText(data), 10,
                    NativeUi.color(requireContext(), R.color.care_purple_deep), true),
                    new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
            int streak = InterventionTodayStore.streak(requireContext(), memberId);
            stats.addView(NativeUi.text(requireContext(),
                    streak > 0 ? getString(R.string.iv_streak, streak) : getString(R.string.iv_streak_zero),
                    9, NativeUi.color(requireContext(), R.color.care_sub), false));
            interventionBody.addView(stats);
        }

        // 协议 2-3 条
        JSONArray protocols = data.optJSONArray("protocols");
        int shown = 0;
        if (protocols != null) {
            for (int i = 0; i < protocols.length() && shown < 3; i++) {
                JSONObject protocol = protocols.optJSONObject(i);
                if (protocol == null) continue;
                addProtocolRow(protocol, memberId);
                shown++;
            }
        }

        // 异常分级（长辈模式收起：首页只留能做的动作，避免密密麻麻）
        if (!ElderMode.isEnabled(requireContext()) && alerts != null && alerts.length() > 0) {
            interventionBody.addView(NativeUi.text(requireContext(), getString(R.string.iv_alerts_title), 10,
                    NativeUi.color(requireContext(), R.color.care_ink), true));
            int alertShown = 0;
            for (int i = 0; i < alerts.length() && alertShown < 2; i++) {
                JSONObject alert = alerts.optJSONObject(i);
                if (alert == null) continue;
                String title = alert.optString("title", "").trim();
                String why = alert.optString("why", "").trim();
                String line = levelLabel(alert.optString("level", "weekly"))
                        + (title.isEmpty() ? "" : " · " + title) + (why.isEmpty() ? "" : "：" + why);
                interventionBody.addView(NativeUi.text(requireContext(), line, 9,
                        NativeUi.color(requireContext(), R.color.care_sub), false));
                alertShown++;
            }
        } else if (!ElderMode.isEnabled(requireContext())) {
            interventionBody.addView(NativeUi.text(requireContext(), getString(R.string.iv_empty), 9,
                    NativeUi.color(requireContext(), R.color.care_muted), false));
        }

        if (ElderMode.isEnabled(requireContext())) {
            MaterialButton shareElder = NativeUi.ghostButton(requireContext(), getString(R.string.share_entry_title));
            shareElder.setOnClickListener(v -> startActivity(
                    new android.content.Intent(requireContext(), ShareCardActivity.class)));
            LinearLayout.LayoutParams shareElderLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            shareElderLp.topMargin = dp(8);
            interventionBody.addView(shareElder, shareElderLp);
            return;
        }

        TextView hint = NativeUi.text(requireContext(), getString(R.string.iv_trust_hint), 9, NativeUi.color(requireContext(), R.color.care_muted), false);
        hint.setPadding(0, dp(8), 0, 0);
        interventionBody.addView(hint);
        String footer = note;
        if (footer.isEmpty() && savedAt > 0) {
            footer = getString(R.string.iv_updated, WearableFreshness.format(savedAt));
        }
        if (!footer.isEmpty()) {
            interventionBody.addView(NativeUi.text(requireContext(), footer, 9, NativeUi.color(requireContext(), R.color.care_muted), false));
        }
        TextView disclaimer = NativeUi.text(requireContext(), getString(R.string.iv_disclaimer), 9, NativeUi.color(requireContext(), R.color.care_muted), false);
        disclaimer.setPadding(0, dp(4), 0, 0);
        interventionBody.addView(disclaimer);

        MaterialButton share = NativeUi.ghostButton(requireContext(), getString(R.string.share_entry_title));
        share.setTextSize(10);
        LinearLayout.LayoutParams shareLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        shareLp.topMargin = dp(8);
        share.setOnClickListener(v -> startActivity(
                new android.content.Intent(requireContext(), ShareCardActivity.class)));
        interventionBody.addView(share, shareLp);
    }

    private void addProtocolRow(final JSONObject protocol, final String memberId) {
        String key = protocol.optString("key", protocol.optString("protocol_key", "")).trim();
        if (key.isEmpty()) return;
        LinearLayout box = NativeUi.column(requireContext());
        box.setPadding(0, dp(8), 0, dp(4));
        LinearLayout row = NativeUi.row(requireContext());
        row.setGravity(android.view.Gravity.CENTER_VERTICAL);
        row.addView(NativeUi.text(requireContext(), protocol.optString("title", key), 12,
                NativeUi.color(requireContext(), R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        android.widget.TextView trust = NativeUi.text(requireContext(),
                trustLabel(protocol.optString("trust", "behavior")), 9, NativeUi.color(requireContext(), R.color.care_green), false);
        trust.setBackground(NativeUi.rounded(requireContext(), 0x1A2E6B57, 10));
        trust.setPadding(dp(6), dp(1), dp(6), dp(1));
        if (!ElderMode.isEnabled(requireContext())) row.addView(trust);
        box.addView(row);
        String why = protocol.optString("why", "").trim();
        if (!why.isEmpty() && !ElderMode.isEnabled(requireContext())) {
            TextView whyView = NativeUi.text(requireContext(),
                    getString(R.string.iv_why) + "：" + why, 9,
                    NativeUi.color(requireContext(), R.color.care_sub), false);
            whyView.setPadding(0, dp(2), 0, 0);
            box.addView(whyView);
        }
        String status = protocol.optString("status", "pending");
        LinearLayout actions = NativeUi.row(requireContext());
        actions.setPadding(0, dp(6), 0, 0);
        if ("done".equals(status)) {
            actions.addView(statusChip(getString(R.string.iv_status_done), R.color.care_green));
        } else if ("skipped".equals(status)) {
            actions.addView(statusChip(getString(R.string.iv_status_skipped), R.color.care_muted));
        } else {
            final MaterialButton done = NativeUi.primaryButton(requireContext(), getString(R.string.iv_done));
            final MaterialButton skip = NativeUi.ghostButton(requireContext(), getString(R.string.iv_skip));
            LinearLayout.LayoutParams doneLp = new LinearLayout.LayoutParams(0,
                    ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
            doneLp.rightMargin = dp(8);
            actions.addView(done, doneLp);
            actions.addView(skip, new LinearLayout.LayoutParams(0,
                    ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
            done.setOnClickListener(v -> postInterventionAction(key, "done", done, skip));
            skip.setOnClickListener(v -> postInterventionAction(key, "skip", done, skip));
        }
        box.addView(actions);
        interventionBody.addView(box);
    }

    private android.widget.TextView statusChip(String text, int color) {
        android.widget.TextView chip = NativeUi.text(requireContext(), text, 9,
                NativeUi.color(requireContext(), R.color.care_white), true);
        chip.setBackground(NativeUi.rounded(requireContext(), NativeUi.color(requireContext(), color), 10));
        chip.setPadding(dp(8), dp(2), dp(8), dp(2));
        return chip;
    }

    private void postInterventionAction(final String key, final String action,
                                        final MaterialButton done, final MaterialButton skip) {
        final String memberId = new SessionStore(requireContext()).memberId();
        if (memberId == null || memberId.isEmpty()) return;
        done.setEnabled(false);
        skip.setEnabled(false);
        String lang = new SessionStore(requireContext()).language();
        if (lang == null || lang.isEmpty()) lang = "zh-CN";
        try {
            JSONObject body = new JSONObject();
            body.put("action", action);
            body.put("lang", lang);
            String url = "/api/v1/interventions/members/" + memberId
                    + "/protocols/" + android.net.Uri.encode(key) + "/action";
            new ApiClient(requireContext()).post(url, body, new ApiClient.JsonCallback() {
                @Override public void onSuccess(JSONObject data) {
                    if (!isAdded()) return;
                    InterventionTodayStore.recordAction(requireContext(), memberId, action);
                    NativeUi.toast(requireContext(), getString("done".equals(action)
                            ? R.string.iv_action_done : R.string.iv_action_skipped));
                    Log.i("AIAction", "action=" + action + " key=" + key + " ok");
                    loadInterventionToday(getView());
                }

                @Override public void onError(String message) {
                    if (!isAdded()) return;
                    done.setEnabled(true);
                    skip.setEnabled(true);
                    NativeUi.toast(requireContext(), getString(R.string.iv_action_failed));
                    Log.i("AIAction", "action=" + action + " key=" + key + " failed=" + message);
                }
            });
        } catch (Exception e) {
            done.setEnabled(true);
            skip.setEnabled(true);
        }
    }

    private String adherenceText(JSONObject data) {
        JSONObject adherence = data.optJSONObject("adherence");
        int behavior = percent(adherence == null ? null : adherence.optJSONObject("behaviors"));
        int medication = percent(adherence == null ? null : adherence.optJSONObject("medication"));
        if (behavior < 0 && medication < 0) return getString(R.string.iv_adherence);
        return getString(R.string.iv_adherence_format, Math.max(0, behavior), Math.max(0, medication));
    }

    private int percent(JSONObject block) {
        if (block == null) return -1;
        double rate = block.optDouble("rate", -1);
        if (rate < 0) return -1;
        return (int) Math.round(rate <= 1 ? rate * 100 : rate);
    }

    private String levelLabel(String level) {
        if ("call".equals(level)) return getString(R.string.iv_level_call);
        if ("immediate".equals(level)) return getString(R.string.iv_level_immediate);
        return getString(R.string.iv_level_weekly);
    }

    private String trustLabel(String trust) {
        if ("trend".equals(trust)) return getString(R.string.iv_trust_trend);
        if ("external".equals(trust)) return getString(R.string.iv_trust_external);
        return getString(R.string.iv_trust_behavior);
    }

    /** task-93: 回到前台/周期检查时段；跨 slot 或 valid_until 过期时静默刷新。 */
    private void refreshGuidanceIfSlotChanged(android.widget.TextView heroBody) {
        if (!careOnly) return;
        if (heroBody == null || !isAdded()) return;
        String memberId = new SessionStore(requireContext()).memberId();
        if (memberId == null || memberId.isEmpty()) return;
        boolean valid = DailyGuidanceCache.isValidForCurrentSlot(requireContext(), memberId);
        boolean slotChanged = DailyGuidanceCache.cachedSlot(requireContext(), memberId) != GuidanceSlot.indexNow();
        long validUntil = DailyGuidanceCache.validUntil(requireContext(), memberId);
        Log.i("HomeSlot", "check slot=" + GuidanceSlot.indexNow()
                + " cached=" + DailyGuidanceCache.cachedSlot(requireContext(), memberId)
                + " valid=" + valid + " validUntil=" + validUntil
                + " now=" + System.currentTimeMillis());
        if (!valid || slotChanged || (validUntil > 0 && validUntil <= System.currentTimeMillis())) {
            // 强制规则：跨 07/12/16/20 边界必须换内容；先失效旧缓存，避免网络慢时继续显示上一时段。
            if (slotChanged || validUntil <= System.currentTimeMillis()) {
                DailyGuidanceCache.invalidate(requireContext(), memberId);
            }
            // 强制规则：2 小时边界只读本地预取快照，不等待设备同步。
            loadDailyGuidance(heroBody, false);
        }
    }

    /**
     * 时段问候/准则前强制同步一次可穿戴数据；未绑定直接执行，
     * 已绑定等待同步广播或 15s 超时，避免长时间卡住。
     */
    private void syncWearablesThen(final Runnable action) {
        boolean bound = false;
        try {
            bound = new RingDeviceStore(requireContext()).isBound();
        } catch (Throwable ignored) {
        }
        if (!bound) {
            action.run();
            return;
        }
        final boolean[] finished = new boolean[]{false};
        final BroadcastReceiver[] receiverRef = new BroadcastReceiver[1];
        final Handler handler = new Handler(Looper.getMainLooper());
        final Runnable finish = () -> {
            if (finished[0]) return;
            finished[0] = true;
            try {
                if (receiverRef[0] != null) requireContext().unregisterReceiver(receiverRef[0]);
            } catch (Throwable ignored) {
            }
            handler.post(() -> {
                if (isAdded()) action.run();
            });
        };
        receiverRef[0] = new BroadcastReceiver() {
            @Override public void onReceive(Context context, Intent intent) {
                finish.run();
            }
        };
        try {
            ContextCompat.registerReceiver(requireContext(), receiverRef[0],
                    new IntentFilter(RingAutoSync.ACTION_RING_SYNCED),
                    ContextCompat.RECEIVER_NOT_EXPORTED);
        } catch (Throwable ignored) {
            action.run();
            return;
        }
        handler.postDelayed(finish, 15000L);
        try {
            RingAutoSync.syncNow(requireContext());
        } catch (Throwable ignored) {
            finish.run();
        }
    }

    private void startGuidanceTicker() {
        stopGuidanceTicker();
        lastAiSlot = GuidanceSlot.indexNow();
        interventionTicker = new Runnable() {
            @Override public void run() {
                if (!isAdded() || getView() == null) return;
                View root = getView();
                // 天气卡只在首页按时段换色/换插画（清晨/上午/午间/午后/傍晚/夜间），15s 检查一次。
                if (!careOnly) HomeWeather.refreshPeriod(requireContext(), root);
                android.widget.TextView body = root.findViewById(R.id.tvHeroBody);
                // 2 小时边界到点：先切换到后台预取好的最新 AI 栏目内容。
                int slot = GuidanceSlot.indexNow();
                if (slot != lastAiSlot) {
                    lastAiSlot = slot;
                    Log.i("HomeSlot", "AI slot changed -> " + slot + ", render prefetched cards");
                    loadInterventionToday(root);
                    if (!careOnly) loadGreetingSubtitle();
                }
                refreshGuidanceIfSlotChanged(body);
                guidanceHandler.postDelayed(this, 15000L);
            }
        };
        // 立即检查一次，避免 2 小时边界后首批 90s 延迟；之后每 15s 检查（只在跨边界时刷新）。
        guidanceHandler.post(interventionTicker);
        Log.i("HomeSlot", "ticker started interval=15s");
    }

    private void stopGuidanceTicker() {
        if (interventionTicker != null) {
            guidanceHandler.removeCallbacks(interventionTicker);
            interventionTicker = null;
        }
    }


    private void renderGuidanceBox(LinearLayout box, JSONObject data) {
        box.removeAllViews();
        box.setBackground(NativeUi.rounded(requireContext(), 0xE8FFFFFF, 20));
        box.setPadding(dp(18), dp(14), dp(18), dp(14));
        String range = GuidanceSlot.rangeLabel(requireContext(), data.optJSONObject("slot"));
        android.widget.TextView tag = NativeUi.text(requireContext(),
                getString(R.string.gd_ai_tag) + " · " + range, 9,
                NativeUi.color(requireContext(), R.color.care_purple_deep), true);
        tag.setLetterSpacing(0.08f);
        box.addView(tag);
        String headline = DisplayText.clean(data.optString("home_headline", ""));
        if (headline.isEmpty()) headline = DisplayText.clean(data.optString("headline", ""));
        // 首页只放"今天先照顾什么"的平实一句话；风险/复查细节留给方案页，避免把档案术语和扣分机制搬上首屏。
        if (headline.contains("高风险") || headline.contains("异常指标") || headline.contains("档案提示")) {
            // 不覆盖个性化标题；只在下面补一句安全边界，避免所有时段都变成同一句。
            String riskHint = UiTranslator.tr(requireContext(),
                    "复查按报告安排，不用一次做完；身体明显不舒服时及时就医。");
            android.widget.TextView hintView = NativeUi.text(requireContext(), riskHint, 11,
                    NativeUi.color(requireContext(), R.color.care_hermes_orange), false);
            hintView.setLineSpacing(dp(2), 1f);
            LinearLayout.LayoutParams hintLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            hintLp.topMargin = dp(4);
            box.addView(hintView, hintLp);
        }
        if (!headline.isEmpty()) {
            android.widget.TextView head = NativeUi.text(requireContext(),
                    shortenGuidance(DisplayText.clean(headline), 42),
                    16, NativeUi.color(requireContext(), R.color.care_ink), true);
            head.setLineSpacing(dp(3), 1f);
            LinearLayout.LayoutParams headLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            headLp.topMargin = dp(6);
            box.addView(head, headLp);
        }
        JSONArray advice = data.optJSONArray("home_advice");
        if (advice == null) advice = data.optJSONArray("slot_advice");
        int shown = 0;
        if (advice != null) {
            for (int i = 0; i < advice.length() && shown < 2; i++) {
                JSONObject item = advice.optJSONObject(i);
                if (item == null) continue;
                String title = DisplayText.clean(item.optString("title", ""));
                String content = friendlyGuidanceText(item.optString("body", ""), 80);
                if (title.isEmpty() && content.isEmpty()) continue;
                if (!title.isEmpty()) {
                    android.view.View divider = new android.view.View(requireContext());
                    divider.setBackgroundColor(0x14000000);
                    LinearLayout.LayoutParams dividerLp = new LinearLayout.LayoutParams(
                            ViewGroup.LayoutParams.MATCH_PARENT, dp(1));
                    dividerLp.topMargin = dp(10);
                    box.addView(divider, dividerLp);
                    android.widget.TextView titleView = NativeUi.text(requireContext(), title, 10,
                            NativeUi.color(requireContext(), R.color.care_purple_deep), true);
                    LinearLayout.LayoutParams titleLp = new LinearLayout.LayoutParams(
                            ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                    titleLp.topMargin = dp(8);
                    box.addView(titleView, titleLp);
                }
                if (!content.isEmpty()) {
                    android.widget.TextView bodyView = NativeUi.body(requireContext(), content);
                    bodyView.setTextColor(NativeUi.color(requireContext(), R.color.care_ink));
                    bodyView.setTextSize(13);
                    bodyView.setLineSpacing(dp(3), 1f);
                    LinearLayout.LayoutParams bodyLp = new LinearLayout.LayoutParams(
                            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                    bodyLp.topMargin = dp(3);
                    box.addView(bodyView, bodyLp);
                }
                shown++;
            }
        }
        if (shown == 0) {
            // 兼容旧后端：无 slot_advice 时展示 exercise / breakfast 摘要。
            String exercise = friendlyGuidanceText(data.optString("exercise", ""), 80);
            if (!exercise.isEmpty()) addGuidanceRow(box, "·", exercise);
            JSONObject meals = data.optJSONObject("meals");
            String breakfast = meals == null ? "" : friendlyGuidanceText(meals.optString("breakfast", ""), 80);
            if (!breakfast.isEmpty()) addGuidanceRow(box, "·", breakfast);
        }
        String memberId = new SessionStore(requireContext()).memberId();
        long savedAt = DailyGuidanceCache.savedAt(requireContext(), memberId);
        if (savedAt > 0) {
            android.widget.TextView updated = NativeUi.text(requireContext(),
                    getString(R.string.gd_updated_at, WearableFreshness.format(savedAt)), 9, NativeUi.color(requireContext(), R.color.care_muted), false);
            LinearLayout.LayoutParams updatedLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            updatedLp.topMargin = dp(8);
            box.addView(updated, updatedLp);
        }
    }

    /** 首页准则去技术化：把检查/血压术语换成普通人能懂的说法，再截短。 */
    private String friendlyGuidanceText(String raw, int maxLen) {
        String text = DisplayText.guidance(raw);
        if (text.isEmpty()) return "";
        text = text.replace("非杓型/夜间高血压", "夜间血压波动")
                .replace("非杓型", "夜间血压节律")
                .replace("动态血压提示", "血压记录提示")
                .replace("高风险复查优先｜", "复查优先：")
                .replace("档案提示", "")
                .replace("档案记录", "健康记录")
                .replace("具体品牌未明确", "")
                .replace("原文未明确", "");
        return shortenGuidance(text, maxLen);
    }

    private void addGuidanceRow(LinearLayout box, String label, String content) {
        if (content == null || content.trim().isEmpty()) return;
        android.view.View line = new android.view.View(requireContext());
        line.setBackgroundColor(0x14000000);
        LinearLayout.LayoutParams lineLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(1));
        lineLp.topMargin = dp(11);
        box.addView(line, lineLp);
        android.widget.TextView labelView = NativeUi.text(requireContext(), label, 10,
                NativeUi.color(requireContext(), R.color.care_purple_deep), true);
        labelView.setLetterSpacing(0.08f);
        LinearLayout.LayoutParams labelLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        labelLp.topMargin = dp(9);
        box.addView(labelView, labelLp);
        android.widget.TextView contentView = NativeUi.body(requireContext(), content.trim());
        contentView.setTextColor(NativeUi.color(requireContext(), R.color.care_ink));
        contentView.setTextSize(13);
        contentView.setLineSpacing(dp(3), 1f);
        LinearLayout.LayoutParams contentLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        contentLp.topMargin = dp(3);
        box.addView(contentView, contentLp);
    }

    private static boolean guidanceLoading;
    private final Handler guidanceHandler = new Handler(Looper.getMainLooper());
    private Runnable guidanceBoundary;
    /** 前端健康数据刷新节奏：用户强制规则 5 分钟一次（数据表仍 10 分钟写一次）。 */
    private static final long FRONTEND_SYNC_MS = 5 * 60 * 1000L;
    /** 数据表写入节奏：用户强制规则 10 分钟一次。 */
    private static final long DB_SAVE_MS = 10 * 60 * 1000L;
    /** 记录首页已展示的 AI 时段，2 小时边界变化时自动换最新预取内容。 */
    private int lastAiSlot = -1;

    // task-93: AI today actions card + slot ticker
    private View interventionCard;
    private LinearLayout interventionBody;
    private static boolean interventionLoading;
    private boolean personalCareLoading;
    private Runnable interventionTicker;

    /** 首页康养准则：按 2 小时时段动态刷新；缓存优先渲染，过期/跨时段自动重拉（task-40）。 */
    private void loadDailyGuidance(final TextView body) {
        loadDailyGuidance(body, false);
    }

    private void loadDailyGuidance(final TextView body, final boolean forceRefresh) {
        loadDailyGuidance(body, forceRefresh, null);
    }

    /**
     * @param preSlot 非空表示提前生成指定时段（如 06:59 预生成 07:00 晨间准则）；
     *                为空则取当前时段。
     */
    private void loadDailyGuidance(final TextView body, final boolean forceRefresh, final Integer preSlot) {
        if (!careOnly) return;
        if (body == null || !isAdded()) return;
        final String memberId = new SessionStore(requireContext()).memberId();
        if (memberId == null || memberId.isEmpty()) return;
        final int slot = preSlot == null ? GuidanceSlot.indexNow() : preSlot;
        // 23:59 预生成 00–02 时，slot 日期必须是明天，否则整点读不到预取。
        java.util.Calendar slotCal = java.util.Calendar.getInstance();
        if (preSlot != null && GuidanceSlot.indexNow() == 11 && preSlot == 0) {
            slotCal.add(java.util.Calendar.DAY_OF_MONTH, 1);
        }
        final String slotDate = new java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.US)
                .format(slotCal.getTime());
        // 先读本地数据表当前时段的最后一份记录；没有才读兼容 prefs。
        JSONObject stored = LocalDataDb.get(requireContext()).getGuidance(memberId, slot, slotDate);
        if (stored == null) stored = DailyGuidanceCache.get(requireContext(), memberId);
        final JSONObject cached = stored;
        final boolean valid = cached != null
                && (LocalDataDb.get(requireContext()).getGuidance(memberId, slot, slotDate) != null
                || DailyGuidanceCache.isValidForCurrentSlot(requireContext(), memberId));
        // 先渲染最近一次准则（不闪空），但旧 4 时段缓存（rules_version<3）不能继续显示。
        if (cached != null && cached.optInt("rules_version", 0) >= 3) {
            HealthNarrativeCorrector.correctCached(requireContext(), cached);
            renderGuidanceJson(body, cached);
        }
        // 全局快照规则：10 分钟内只展示数据库里的最近一份，不再请求；
        // 超过 10 分钟才后台刷新，刷新失败保留旧内容。
        int cachedSlot = -1;
        if (cached != null) {
            JSONObject cachedSlotObj = cached.optJSONObject("slot");
            cachedSlot = cachedSlotObj == null ? cached.optInt("slot_index", -1)
                    : cachedSlotObj.optInt("index", -1);
        }
        boolean slotChanged = cached != null && cachedSlot >= 0 && cachedSlot != slot;
        long cachedAt = Math.max(DailyGuidanceCache.savedAt(requireContext(), memberId),
                LocalDataDb.get(requireContext()).getGuidanceGeneratedAt(memberId, slot, slotDate));
        // 用户强制规则：每个 2 小时时段只由后台/边界预取生成一次；当前 slot 已有快照就直接展示，
        // 不再用“10 分钟新鲜度”重复触发 AI 分析。
        if (!forceRefresh && stored != null && stored.optInt("rules_version", 0) >= 3) {
            Log.i("DailyGuidance", "slot prefetched, skip regeneration slot=" + slot
                    + " date=" + slotDate);
            return;
        }
        final boolean hasCached = cached != null && valid;
        if (guidanceLoading) return;
        guidanceLoading = true;
        body.setVisibility(android.view.View.VISIBLE);
        if (!hasCached) {
            if (guidanceProgress != null) guidanceProgress.cancel();
            guidanceProgress = AnalysisProgress.start(body, getString(R.string.analysis_guidance));
        }
        String lang = new SessionStore(requireContext()).language();
        String url = "/api/v1/daily-guidance/members/" + memberId
                + "?lang=" + (lang == null || lang.isEmpty() ? "zh-CN" : lang)
                + "&slot=" + slot
                + ((forceRefresh) ? "&refresh=true" : "");
        new ApiClient(requireContext()).get(url, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                guidanceLoading = false;
                if (guidanceProgress != null) {
                    guidanceProgress.succeed();
                    guidanceProgress = null;
                }
                if (!isAdded() || data == null) return;
                HealthNarrativeCorrector.correctAsync(requireContext(), data, corrected -> {
                    if (!isAdded()) return;
                    JSONObject safe = corrected == null ? data : corrected;
                    DailyGuidanceCache.save(requireContext(), memberId, safe);
                    LocalDataDb.get(requireContext()).saveGuidance(memberId, slot, slotDate, safe,
                            System.currentTimeMillis());
                    renderGuidanceJson(body, safe);
                    scheduleGuidanceBoundary(body);
                });
            }

            @Override public void onError(String message) {
                guidanceLoading = false;
                if (guidanceProgress != null) {
                    long savedAt = DailyGuidanceCache.savedAt(requireContext(), memberId);
                    guidanceProgress.fail(cached != null && savedAt > 0
                            ? getString(R.string.gd_kept_previous, WearableFreshness.format(savedAt))
                            : getString(R.string.analysis_failed));
                    guidanceProgress = null;
                }
                if (!isAdded()) return;
                if (cached == null) showGuidanceMessage(body, getString(R.string.analysis_failed));
            }
        });
    }

    /** 到下一个时段边界前 60 秒预生成；页面不可见时不再触发。 */
    private void scheduleGuidanceBoundary(final TextView body) {
        if (!isAdded() || guidanceHandler == null) return;
        guidanceHandler.removeCallbacks(guidanceBoundary == null ? () -> { } : guidanceBoundary);
        String memberId = new SessionStore(requireContext()).memberId();
        long validUntil = DailyGuidanceCache.validUntil(requireContext(), memberId);
        long delay = validUntil > 0 ? validUntil - System.currentTimeMillis() - 60_000L
                : GuidanceSlot.validUntil(GuidanceSlot.indexNow(), System.currentTimeMillis())
                - System.currentTimeMillis() - 60_000L;
        if (delay < 1000L) delay = 1000L;
        guidanceBoundary = () -> {
            if (!isAdded()) return;
            // 用户强制规则：2 小时边界前 1 分钟，统一预取下一时段全部 AI 栏目；
            // 页面到点只读预取快照，不在整点现场等网络。
            AiSlotPrefetcher.prefetchNextSlot(requireContext(), "home-boundary");
        };
        guidanceHandler.postDelayed(guidanceBoundary, Math.min(delay, 2 * 60 * 60 * 1000L));
    }

    private void renderGuidanceJson(TextView body, JSONObject data) {
        if (body == null || data == null) return;
        try {
            data = HomeGuidancePersonalizer.apply(requireContext(), data);
            ViewGroup parent = (ViewGroup) body.getParent();
            LinearLayout box = parent == null ? null : parent.findViewById(R.id.heroGuidanceBox);
            if (ElderMode.isEnabled(requireContext())) {
                // 长辈模式首屏不再铺长段 AI 建议；完整方案仍可从「今日方案」进入。
                body.setVisibility(android.view.View.GONE);
                if (box != null) box.setVisibility(android.view.View.GONE);
                return;
            }
            if (box != null) {
                body.setVisibility(android.view.View.GONE);
                box.setVisibility(android.view.View.VISIBLE);
                renderGuidanceBox(box, data);
            } else {
                body.setVisibility(android.view.View.VISIBLE);
                String homeHeadline = data.optString("home_headline", "").trim();
                body.setText(homeHeadline.isEmpty() ? data.optString("headline", "") : homeHeadline);
            }
        } catch (Exception ignored) {
        }
    }

    private void showGuidanceMessage(TextView body, String message) {
        body.setVisibility(android.view.View.VISIBLE);
        // 2026-12-12（R9）：动态文本统一过 DisplayText.clean，避免把 null / 原始 JSON 直接显示出来。
        body.setText(DisplayText.paragraphs(DisplayText.clean(message)));
    }

    private void openHealthStatus() {
        startActivity(new Intent(requireContext(), HealthStatusActivity.class));
    }

    // ---------------------------------------------------------------
    // 首页健康数据网格：展示全部常规手环/智能穿戴设备指标（近 1 天）
    // ---------------------------------------------------------------
    /** 家庭审核通过后账号从「无成员」变为家庭成员：同步 member_id/family 再加载数据。 */
    private void syncMemberContext(final View root) {
        if (syncingMemberContext || !isAdded()) return;
        syncingMemberContext = true;
        new ApiClient(requireContext()).get("/api/v1/onboarding/status", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                syncingMemberContext = false;
                if (!isAdded() || data == null) return;
                String memberId = data.optString("member_id", "");
                String familyId = data.optString("family_id", "");
                String familyName = data.optString("family_name", "");
                if (!memberId.isEmpty()) {
                    new SessionStore(requireContext()).saveMembership(memberId, familyId, familyName);
                }
                if (root != null) {
                    loadHomeMetrics(root);
                    loadHomeAvatar(root);
                    android.widget.TextView heroBody = root.findViewById(R.id.tvHeroBody);
                    if (heroBody != null) loadDailyGuidance(heroBody);
                }
            }

            @Override public void onError(String message) {
                syncingMemberContext = false;
            }
        });
    }

    private void loadHomeMetrics(final View root) {
        loadHomeMetrics(root, false);
    }

    private void loadHomeMetrics(final View root, final boolean force) {
        if (careOnly) return;
        final SessionStore store = new SessionStore(requireContext());
        String homeMember = store.memberId();
        if (homeMember == null || homeMember.isEmpty()) {
            syncMemberContext(root);
            return;
        }
        final String memberId = store.memberId();
        // 已有一次请求在飞：轮询不要取消它再重启；失败后至少等 60s 再自动重试。
        if (!force && (homeMetricsLoading
                || System.currentTimeMillis() < homeMetricsRetryAt)) {
            renderCachedHomeMetrics(root);
            return;
        }
        final String cacheKey = LastKnownStore.key("home_metrics", memberId);
        final JSONObject dbSnapshot = LocalDataDb.get(requireContext()).getHealthSnapshot(memberId);
        long lastFetch = dbSnapshot == null ? 0L
                : LocalDataDb.get(requireContext()).getLastFetchAt(memberId);
        // 用户强制规则：前端健康数据每 5 分钟刷新一次；数据表仍按 10 分钟写一次（见 saveHomeSnapshot）。
        // 表里已有快照时，5 分钟内只展示本地快照；到 5 分钟才允许重新拉取。
        // force=true 表示设备刚同步成功/回到前台：必须绕过 5 分钟快照门禁，
        // 否则设备页 08:48 已更新，首页还会拿 00:30 的旧快照顶 5 分钟。
        if (!force && dbSnapshot != null
                && System.currentTimeMillis() - lastFetch < FRONTEND_SYNC_MS) {
            renderCachedHomeMetrics(root);
            return;
        }
        // task-25：先用本地数据表/最近一次成功响应渲染，再后台刷新；刷新中不清空、失败保留旧数据。
        JSONObject cached = dbSnapshot != null ? dbSnapshot : LastKnownStore.get(requireContext(), cacheKey);
        if (cached != null) {
            renderHomeMetricsWithFallback(root, cached.optJSONObject("summary"),
                    cached.optJSONObject("metrics"));
            TextView cachedUpdated = root.findViewById(R.id.tvMetricsUpdated);
            long savedAt = LastKnownStore.savedAt(requireContext(), cacheKey);
            if (cachedUpdated != null) {
                cachedUpdated.setText(getString(R.string.lk_cached_at,
                        WearableFreshness.format(savedAt)));
            }
        }
        final TextView updatedView = root.findViewById(R.id.tvMetricsUpdated);
        if (homeMetricsProgress != null) {
            homeMetricsProgress.cancel();
            homeMetricsProgress = null;
        }
        homeMetricsLoading = true;
        homeMetricsHandler.removeCallbacks(homeMetricsTimeout);
        homeMetricsHandler.postDelayed(homeMetricsTimeout, 20_000L);
        // 有缓存时不用动态百分比遮住“昨天 17:00”的旧值；只保留静态更新时间，后台刷新。
        final AnalysisProgress loading = (cached != null || updatedView == null) ? null
                : AnalysisProgress.start(updatedView, getString(R.string.lk_loading));
        homeMetricsProgress = loading;
        if (cached != null) {
            long saved = LastKnownStore.savedAt(requireContext(), cacheKey);
            if (updatedView != null && saved > 0) {
                updatedView.setText(getString(R.string.lk_cached_at, WearableFreshness.format(saved)));
            }
        }
        final String summaryPath = "/api/v1/members/" + memberId
                + "/wearables/summary?days=1" + (force ? "&refresh=true" : "");
        // 与指标详情页统一取 500 条，避免 300 条截断把较早的步数/能量/距离记录漏掉。
        final String metricsPath = "/api/v1/members/" + memberId
                + "/wearables/metrics?days=1&limit=500" + (force ? "&refresh=true" : "");
        new ApiClient(requireContext()).get(summaryPath,
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        if (!isAdded() || getView() == null) {
                            homeMetricsLoading = false;
                            homeMetricsHandler.removeCallbacks(homeMetricsTimeout);
                            if (loading != null) loading.cancel();
                            return;
                        }
                        // 后端 summary 的累计型指标按 UTC 天聚合，跨零点的步数会混进"今天"；
                        // 再拉一次明细，按本地日期重算 steps/active_energy/distance，和智能穿戴设备页一致。
                        new ApiClient(requireContext()).get(metricsPath,
                                new ApiClient.JsonCallback() {
                                    @Override public void onSuccess(JSONObject metrics) {
                                        homeMetricsLoading = false;
                                        homeMetricsRetryAt = 0L;
                                        homeMetricsHandler.removeCallbacks(homeMetricsTimeout);
                                        if (loading != null) loading.cancel();
                                        if (isAdded() && getView() != null) {
                                            saveHomeSnapshot(memberId, data, metrics);
                                            renderHomeMetricsWithFallback(root, data, metrics);
                                        }
                                    }

                                    @Override public void onError(String message) {
                                        homeMetricsLoading = false;
                                        homeMetricsRetryAt = System.currentTimeMillis() + 60_000L;
                                        homeMetricsHandler.removeCallbacks(homeMetricsTimeout);
                                        if (loading != null) loading.cancel();
                                        if (isAdded() && getView() != null) {
                                            saveHomeSnapshot(memberId, data, null);
                                            renderHomeMetricsWithFallback(root, data, null);
                                        }
                                    }
                                });
                    }

                    @Override public void onError(String message) {
                        homeMetricsLoading = false;
                        homeMetricsRetryAt = System.currentTimeMillis() + 60_000L;
                        homeMetricsHandler.removeCallbacks(homeMetricsTimeout);
                        if (!isAdded() || getView() == null) {
                            if (loading != null) loading.cancel();
                            return;
                        }
                        JSONObject keep = LastKnownStore.get(requireContext(), cacheKey);
                        if (keep != null) {
                            // 刷新失败保留最近记录，只把提示行改成"刷新失败"。
                            if (loading != null) {
                                loading.fail(getString(R.string.lk_refresh_failed_keep));
                            } else {
                                TextView updated = root.findViewById(R.id.tvMetricsUpdated);
                                if (updated != null) updated.setText(R.string.lk_refresh_failed_keep);
                            }
                            return;
                        }
                        if (loading != null) {
                            loading.fail(getString(R.string.lk_refresh_failed_keep));
                        } else {
                            TextView updated = root.findViewById(R.id.tvMetricsUpdated);
                            if (updated != null) updated.setText(R.string.lk_refresh_failed_keep);
                        }
                        // 失败不清空已有指标：保留当前页面上的最近记录，等待 5 分钟轮询重试。
                    }
                });
    }

    /** 保存首页指标区最近一次成功响应：前端快照每次刷新都更新；数据表严格 10 分钟写一次。 */
    private void saveHomeSnapshot(String memberId, JSONObject summary, JSONObject metrics) {
        summary = filterHomeSummaryForCurrentDevice(summary);
        try {
            LocalDataDb db = LocalDataDb.get(requireContext());
            long now = System.currentTimeMillis();
            long lastDb = db.getLastFetchAt(memberId);
            if (lastDb <= 0 || now - lastDb >= DB_SAVE_MS) {
                db.saveHealthSnapshot(memberId, summary, metrics, now);
                Log.i("HomeMetrics", "db snapshot saved (10min window) age="
                        + (lastDb <= 0 ? -1 : now - lastDb) + "ms");
            } else {
                Log.i("HomeMetrics", "db snapshot skipped, 10min window remaining="
                        + (DB_SAVE_MS - (now - lastDb)) + "ms");
            }
            JSONObject snapshot = new JSONObject();
            snapshot.put("summary", summary == null ? new JSONObject() : summary);
            if (metrics != null) snapshot.put("metrics", metrics);
            LastKnownStore.put(requireContext(), LastKnownStore.key("home_metrics", memberId), snapshot);
        } catch (Exception ignored) {
        }
    }

    /** task-35：在健康数据卡下方插入「今日情况上报」卡（未上报橙色描边，已上报摘要 chips）。 */
    private void insertDailyReportCard(View root) {
        if (careOnly) return;
        if (root == null || !isAdded()) return;
        // 视图重建后字段可能还指向旧 View；先按 tag 清掉旧卡，绝不因旧字段提前 return。
        View oldByTag = root.findViewWithTag("daily_report_card");
        if (oldByTag != null && oldByTag.getParent() instanceof ViewGroup) {
            ((ViewGroup) oldByTag.getParent()).removeView(oldByTag);
        }
        if (dailyReportCard != null && dailyReportCard.getParent() instanceof ViewGroup) {
            ((ViewGroup) dailyReportCard.getParent()).removeView(dailyReportCard);
        }
        dailyReportCard = null;
        View metricsCard = root.findViewById(R.id.cardHomeMetrics);
        if (metricsCard == null || !(metricsCard.getParent() instanceof LinearLayout)) return;
        LinearLayout parent = (LinearLayout) metricsCard.getParent();
        dailyReportCard = buildDailyReportCard();
        dailyReportCard.setTag("daily_report_card");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(requireContext(), 12);
        parent.addView(dailyReportCard, parent.indexOfChild(metricsCard) + 1, lp);
    }

    /**
     * 首页「待办」：计划复查前一天 12:00 起自动出现；提前 7 天橙色、超期 7 天以上红色；
     * 支持「已办」「忽略」，并尽量同步完成/取消服务端的复查任务。
     */
    private void insertHomeTodoCard(View root) {
        if (!careOnly) return;
        if (root == null || !isAdded()) return;
        View old = root.findViewWithTag("home_todo_card");
        if (old != null && old.getParent() instanceof ViewGroup) {
            ((ViewGroup) old.getParent()).removeView(old);
        }
        View metricsCard = root.findViewById(R.id.cardHomeMetrics);
        if (metricsCard == null || !(metricsCard.getParent() instanceof ViewGroup)) return;
        final com.google.android.material.card.MaterialCardView card = NativeUi.card(requireContext());
        card.setTag("home_todo_card");
        final LinearLayout body = NativeUi.column(requireContext());
        body.setPadding(NativeUi.dp(requireContext(), 16), NativeUi.dp(requireContext(), 14),
                NativeUi.dp(requireContext(), 16), NativeUi.dp(requireContext(), 14));
        LinearLayout head = NativeUi.row(requireContext());
        head.setGravity(android.view.Gravity.CENTER_VERTICAL);
        head.addView(NativeUi.text(requireContext(), elderText("待办", R.string.elder_todo_title), 15,
                        NativeUi.color(requireContext(), R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        if (!ElderMode.isEnabled(requireContext())) {
            head.addView(NativeUi.text(requireContext(), "临近复查自动出现", 9,
                    NativeUi.color(requireContext(), R.color.care_muted), false));
        }
        body.addView(head);
        final LinearLayout list = NativeUi.column(requireContext());
        LinearLayout.LayoutParams listLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        listLp.topMargin = NativeUi.dp(requireContext(), 4);
        body.addView(list, listLp);
        card.addView(body);
        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.topMargin = NativeUi.dp(requireContext(), 12);
        final ViewGroup parent = (ViewGroup) metricsCard.getParent();
        parent.addView(card, parent.indexOfChild(metricsCard), cardLp);

        final String memberId = new SessionStore(requireContext()).memberId();
        if (memberId == null || memberId.isEmpty()) {
            renderTodoEmpty(list);
            return;
        }
        new ApiClient(requireContext()).get("/api/v1/records/members/" + memberId + "/checkups?limit=50",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        if (!isAdded() || getView() == null) return;
                        JSONArray items = data == null ? null : data.optJSONArray("items");
                        java.util.List<CareTrendPlanner.Plan> analyzed = CareTrendPlanner.analyze(items, null);
                        if (getActivity() != null && getActivity().getIntent() != null
                                && getActivity().getIntent().getBooleanExtra("debug_todo_demo", false)) {
                            analyzed = debugTodoPlans();
                        }
                        final java.util.List<CareTrendPlanner.Plan> plans = analyzed;
                        new ApiClient(requireContext()).get(
                                "/api/v1/records/members/" + memberId + "/tasks?status=pending",
                                new ApiClient.JsonCallback() {
                                    @Override public void onSuccess(JSONObject taskData) {
                                        if (!isAdded() || getView() == null) return;
                                        renderTodoList(card, list, plans,
                                                taskData == null ? null : taskData.optJSONArray("items"), memberId);
                                    }

                                    @Override public void onError(String message) {
                                        if (isAdded() && getView() != null) {
                                            renderTodoList(card, list, plans, null, memberId);
                                        }
                                    }
                                });
                    }

                    @Override public void onError(String message) {
                        if (isAdded() && getView() != null) renderTodoEmpty(list);
                    }
                });
    }

    /** debug-only：用两条假计划验证“提前 7 天橙色 / 超期 7 天红色 / 前一天下午出现”。 */
    private java.util.List<CareTrendPlanner.Plan> debugTodoPlans() {
        java.util.List<CareTrendPlanner.Plan> list = new java.util.ArrayList<>();
        CareTrendPlanner.Plan near = new CareTrendPlanner.Plan();
        near.title = "复查演示（临近）";
        near.nextDateIso = java.time.LocalDate.now().plusDays(1).toString();
        near.sourceId = "demo:near";
        near.summary = "演示数据，不写入服务端。";
        near.notes = "演示：计划前一天 12:00 起进入待办，日期显示爱马仕橙。";
        near.priority = "medium";
        list.add(near);
        CareTrendPlanner.Plan overdue = new CareTrendPlanner.Plan();
        overdue.title = "复查演示（超期）";
        overdue.nextDateIso = java.time.LocalDate.now().minusDays(8).toString();
        overdue.sourceId = "demo:overdue";
        overdue.summary = "演示数据，不写入服务端。";
        overdue.notes = "演示：超期 7 天以上，日期显示红色。";
        overdue.priority = "high";
        list.add(overdue);
        return list;
    }

    private void renderTodoEmpty(LinearLayout list) {
        if (list == null) return;
        list.removeAllViews();
        list.addView(NativeUi.text(requireContext(),
                ElderMode.isEnabled(requireContext()) ? getString(R.string.elder_todo_empty)
                        : "暂无临近的复查待办；计划日前一天下午会自动出现在这里。",
                10, NativeUi.color(requireContext(), R.color.care_muted), false));
    }

    private void renderTodoList(com.google.android.material.card.MaterialCardView card,
                                LinearLayout list,
                                java.util.List<CareTrendPlanner.Plan> plans,
                                JSONArray tasks, String memberId) {
        if (list == null || card == null) return;
        list.removeAllViews();
        if (plans == null) plans = new java.util.ArrayList<>();
        java.time.LocalDateTime now = java.time.LocalDateTime.now();
        java.util.List<CareTrendPlanner.Plan> visible = new java.util.ArrayList<>();
        for (CareTrendPlanner.Plan plan : plans) {
            if (plan == null || plan.nextDateIso == null || plan.nextDateIso.isEmpty()) continue;
            if (PlanTodoStore.isHandled(requireContext(), plan)) continue;
            if (!PlanUrgency.todoVisible(plan, now)) continue;
            visible.add(plan);
        }
        visible.sort((a, b) -> {
            LocalDateHolder da = new LocalDateHolder(PlanUrgency.dueDate(a));
            LocalDateHolder db = new LocalDateHolder(PlanUrgency.dueDate(b));
            return da.compareTo(db);
        });
        if (visible.isEmpty()) {
            cachedTodoCount = 0;
            cachedTodoAt = System.currentTimeMillis();
            renderTodoEmpty(list);
            card.setStrokeWidth(0);
            return;
        }
        cachedTodoCount = visible.size();
        cachedTodoAt = System.currentTimeMillis();
        int critical = 0;
        for (CareTrendPlanner.Plan plan : visible) {
            if (PlanUrgency.state(plan) == PlanUrgency.CRITICAL) critical++;
        }
        if (critical > 0) {
            card.setStrokeColor(NativeUi.color(requireContext(), R.color.care_sos));
            card.setStrokeWidth(NativeUi.dp(requireContext(), 1));
        } else {
            card.setStrokeColor(NativeUi.color(requireContext(), R.color.care_hermes_orange));
            card.setStrokeWidth(NativeUi.dp(requireContext(), 1));
        }
        for (int i = 0; i < visible.size(); i++) {
            final CareTrendPlanner.Plan plan = visible.get(i);
            if (i > 0) list.addView(NativeUi.divider(requireContext()));
            LinearLayout row = NativeUi.column(requireContext());
            row.setPadding(0, NativeUi.dp(requireContext(), 8), 0, NativeUi.dp(requireContext(), 4));
            LinearLayout titleRow = NativeUi.row(requireContext());
            titleRow.setGravity(android.view.Gravity.CENTER_VERTICAL);
            titleRow.addView(NativeUi.text(requireContext(), "复查 · " + plan.title, 12,
                            NativeUi.color(requireContext(), R.color.care_ink), true),
                    new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
            TextView date = NativeUi.text(requireContext(),
                    plan.nextDateIso + " · " + PlanUrgency.label(plan), 10,
                    NativeUi.color(requireContext(), PlanUrgency.colorRes(plan)), true);
            titleRow.addView(date);
            row.addView(titleRow);
            if (plan.notes != null && !plan.notes.isEmpty()) {
                TextView note = NativeUi.text(requireContext(), DisplayText.brief(plan.notes, 40), 9,
                        NativeUi.color(requireContext(), R.color.care_muted), false);
                note.setPadding(0, NativeUi.dp(requireContext(), 3), 0, 0);
                row.addView(note);
            }
            LinearLayout actions = NativeUi.row(requireContext());
            MaterialButton ignore = NativeUi.ghostButton(requireContext(), "忽略");
            ignore.setTextSize(9);
            MaterialButton done = NativeUi.ghostButton(requireContext(), "已办");
            done.setTextSize(9);
            final String taskId = findTaskId(tasks, plan.sourceId);
            ignore.setOnClickListener(v -> {
                PlanTodoStore.markIgnored(requireContext(), plan);
                if (taskId != null) {
                    new ApiClient(requireContext()).post("/api/v1/records/tasks/" + taskId + "/cancel",
                            new JSONObject(), new ApiClient.JsonCallback() {
                                @Override public void onSuccess(JSONObject data) { }
                                @Override public void onError(String message) { }
                            });
                }
                NativeUi.toast(requireContext(), "已忽略这条复查待办");
                insertHomeTodoCard(getView());
            });
            done.setOnClickListener(v -> {
                PlanTodoStore.markDone(requireContext(), plan);
                if (taskId != null) {
                    new ApiClient(requireContext()).post("/api/v1/records/tasks/" + taskId + "/complete",
                            new JSONObject(), new ApiClient.JsonCallback() {
                                @Override public void onSuccess(JSONObject data) { }
                                @Override public void onError(String message) { }
                            });
                }
                NativeUi.toast(requireContext(), "已标记为已办，辛苦了");
                insertHomeTodoCard(getView());
            });
            LinearLayout.LayoutParams actionLp = new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
            actionLp.topMargin = NativeUi.dp(requireContext(), 4);
            actions.addView(ignore, actionLp);
            LinearLayout.LayoutParams doneLp = new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
            doneLp.leftMargin = NativeUi.dp(requireContext(), 6);
            actions.addView(done, doneLp);
            row.addView(actions);
            list.addView(row);
        }
    }

    /** 与服务端 pending 任务按 source_id 对应，找不到就只做本地状态。 */
    private String findTaskId(JSONArray tasks, String sourceId) {
        if (tasks == null || sourceId == null || sourceId.isEmpty()) return null;
        for (int i = 0; i < tasks.length(); i++) {
            JSONObject task = tasks.optJSONObject(i);
            if (task == null) continue;
            if (sourceId.equals(NativePersonalData.clean(task.optString("source_id", "")))) {
                return NativePersonalData.clean(task.optString("id", ""));
            }
        }
        return null;
    }

    private static final class LocalDateHolder implements Comparable<LocalDateHolder> {
        private final java.time.LocalDate date;
        LocalDateHolder(java.time.LocalDate date) { this.date = date; }
        @Override public int compareTo(LocalDateHolder other) {
            if (date == null && (other == null || other.date == null)) return 0;
            if (date == null) return 1;
            if (other == null || other.date == null) return -1;
            return date.compareTo(other.date);
        }
    }

    /**
     * 首页「适合你的活动与三餐」：按体质/慢病档案给主动方案，并显示今日三餐自动评估。
     * 不依赖后端新增接口；记录保存后通过广播原地刷新。
     */
    /** careOnly 只保留 AI 今日行动；首页保留原个人护理卡。 */
    private void refreshCarePlanCard(View root) {
        if (careOnly) insertCareGuidelinesCard(root);
        else insertPersonalCareCard(root);
    }

    /**
     * 「我的康养」每日康养准则：只显示三块——
     * 每日三餐、每日运动、其他康养建议（含未来 3 天趋势/内在风险观察）。
     * 数据来自 daily-guidance（档案 + 近 5 天记录 + 昨天睡眠 + 今日状态）。
     */
    private void insertCareGuidelinesCard(View root) {
        if (!careOnly || root == null || !isAdded()) return;
        View old = root.findViewWithTag("care_guidelines_card");
        if (old != null && old.getParent() instanceof ViewGroup) {
            ((ViewGroup) old.getParent()).removeView(old);
        }
        View oldPersonal = root.findViewWithTag("personal_care_card");
        if (oldPersonal != null && oldPersonal.getParent() instanceof ViewGroup) {
            ((ViewGroup) oldPersonal.getParent()).removeView(oldPersonal);
        }
        View metricsCard = root.findViewById(R.id.cardHomeMetrics);
        if (metricsCard == null || !(metricsCard.getParent() instanceof ViewGroup)) return;

        MaterialCardView card = NativeUi.card(requireContext());
        card.setTag("care_guidelines_card");
        LinearLayout body = NativeUi.column(requireContext());
        body.setPadding(dp(16), dp(14), dp(16), dp(14));
        LinearLayout titleRow = NativeUi.row(requireContext());
        titleRow.setGravity(android.view.Gravity.CENTER_VERTICAL);
        titleRow.addView(NativeUi.text(requireContext(), "每日康养准则", 15,
                        NativeUi.color(requireContext(), R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        titleRow.addView(NativeUi.text(requireContext(), "持续校准", 9,
                NativeUi.color(requireContext(), R.color.care_purple), true));
        body.addView(titleRow);
        TextView basis = NativeUi.text(requireContext(),
                "依据近 5 天饮食、运动、睡眠与身体档案生成", 9,
                NativeUi.color(requireContext(), R.color.care_muted), false);
        basis.setPadding(0, dp(3), 0, dp(8));
        body.addView(basis);

        body.addView(sectionTitle("1 · 每日三餐"));
        final TextView meals = NativeUi.text(requireContext(), "正在读取…", 11,
                NativeUi.color(requireContext(), R.color.care_ink), false);
        meals.setLineSpacing(dp(2), 1.05f);
        body.addView(meals);

        body.addView(NativeUi.divider(requireContext()));
        body.addView(sectionTitle("2 · 每日运动"));
        final TextView exercise = NativeUi.text(requireContext(), "正在读取…", 11,
                NativeUi.color(requireContext(), R.color.care_ink), false);
        exercise.setLineSpacing(dp(2), 1.05f);
        body.addView(exercise);
        final LinearLayout videosBox = NativeUi.column(requireContext());
        body.addView(videosBox);

        body.addView(NativeUi.divider(requireContext()));
        body.addView(sectionTitle("3 · 其他康养建议"));
        final TextView other = NativeUi.text(requireContext(), "正在读取…", 11,
                NativeUi.color(requireContext(), R.color.care_sub), false);
        other.setLineSpacing(dp(2), 1.05f);
        body.addView(other);

        LinearLayout buttons = NativeUi.row(requireContext());
        MaterialButton record = NativeUi.ghostButton(requireContext(), "记录/修改三餐");
        record.setOnClickListener(v -> requireContext().startActivity(
                new Intent(requireContext(), DailyReportActivity.class)));
        MaterialButton plan = NativeUi.ghostButton(requireContext(), "查看今日方案");
        plan.setOnClickListener(v -> requireContext().startActivity(
                new Intent(requireContext(), DailyGuidanceActivity.class)));
        buttons.addView(record, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        buttons.addView(plan, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        LinearLayout.LayoutParams buttonsLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        buttonsLp.topMargin = dp(10);
        body.addView(buttons, buttonsLp);

        card.addView(body);
        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.topMargin = dp(12);
        ViewGroup parent = (ViewGroup) metricsCard.getParent();
        parent.addView(card, parent.indexOfChild(metricsCard), cardLp);

        String memberId = new SessionStore(requireContext()).memberId();
        JSONObject cached = DailyGuidanceCache.get(requireContext(), memberId);
        if (cached != null) {
            JSONObject cachedForecast = cached.optJSONObject("health_forecast");
            int cachedVersion = cachedForecast == null ? 0 : cachedForecast.optInt("version", 0);
            if (cachedVersion >= 5) {
                renderCareGuidelines(requireContext(), cached, meals, exercise, other, basis, videosBox);
            }
        }
        final String mid = memberId == null ? "" : memberId;
        if (mid.isEmpty()) return;
        // 2026-12-12（C8/C9）：AI 栏目按 2 小时 slot 预取，**当前 slot 已有快照就直接展示**，
        // 不得每次重建卡片都再请求一次 `/daily-guidance`（那等于重复触发 AI 分析）。
        // 旧实现只在前面对 cached 做了一次版本判断，无论 slot 是否命中都会往下走网络请求。
        if (cached != null
                && AiSlotCache.isCurrentSlot(requireContext(), mid, AiSlotCache.KIND_GUIDANCE)) {
            Log.i("HomeCare", "current slot snapshot hit, skip request member=" + mid);
            return;
        }
        int slot = GuidanceSlot.indexNow();
        String lang = new SessionStore(requireContext()).language();
        String url = "/api/v1/daily-guidance/members/" + mid + "?slot=" + slot
                + "&lang=" + (lang == null || lang.isEmpty() ? "zh-CN" : lang);
        new ApiClient(requireContext()).get(url, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                if (!isAdded() || data == null) return;
                DailyGuidanceCache.save(requireContext(), mid, data);
                // 记下快照所属 slot/日期，供下一次 isCurrentSlot 判断（否则永远不命中，会反复请求）
                AiSlotCache.markCurrent(requireContext(), mid, AiSlotCache.KIND_GUIDANCE);
                renderCareGuidelines(requireContext(), data, meals, exercise, other, basis, videosBox);
            }

            @Override public void onError(String message) {
                if (!isAdded()) return;
                if (cached == null) {
                    basis.setText("暂时没读取到最新方案，稍后会自动重试");
                }
            }
        });
    }

    private void moveCareCardToTop(View root, String tag) {
        View card = root == null ? null : root.findViewWithTag(tag);
        if (card == null || !(card.getParent() instanceof LinearLayout)) return;
        LinearLayout parent = (LinearLayout) card.getParent();
        if (parent.indexOfChild(card) == 0) return;
        ViewGroup.LayoutParams lp = card.getLayoutParams();
        parent.removeView(card);
        parent.addView(card, 0, lp);
    }

    private void moveCareCardAfter(View root, String tag, String anchorTag) {
        View card = root == null ? null : root.findViewWithTag(tag);
        View anchor = root == null ? null : root.findViewWithTag(anchorTag);
        if (card == null || anchor == null || card == anchor
                || !(card.getParent() instanceof LinearLayout)
                || card.getParent() != anchor.getParent()) return;
        LinearLayout parent = (LinearLayout) card.getParent();
        if (parent.indexOfChild(card) == parent.indexOfChild(anchor) + 1) return;
        ViewGroup.LayoutParams lp = card.getLayoutParams();
        int index = parent.indexOfChild(anchor);
        parent.removeView(card);
        parent.addView(card, Math.min(index + 1, parent.getChildCount()), lp);
    }

    private TextView sectionTitle(String text) {
        TextView view = NativeUi.text(requireContext(), text, 12,
                NativeUi.color(requireContext(), R.color.care_purple_deep), true);
        view.setPadding(0, dp(8), 0, dp(4));
        return view;
    }

    private void renderCareGuidelines(Context context, JSONObject data,
                                      TextView mealsView, TextView exerciseView,
                                      TextView otherView, TextView basisView,
                                      LinearLayout videosView) {
        if (data == null) return;
        JSONObject blocks = data.optJSONObject("care_blocks");
        JSONObject meals = blocks == null ? null : blocks.optJSONObject("meals");
        if (meals == null) meals = data.optJSONObject("meals");
        String mealText = "";
        if (meals != null) {
            // 每餐之间空一行，避免三顿挤成一段。
            mealText = "早餐：" + meals.optString("breakfast", "") + "\n\n"
                    + "午餐：" + meals.optString("lunch", "") + "\n\n"
                    + "晚餐：" + meals.optString("dinner", "");
        }
        if (mealText.replace("早餐：", "").replace("午餐：", "").replace("晚餐：", "").trim().isEmpty()) {
            mealsView.setText("今天还没有匹配的三餐建议，先记录昨天/今天吃了什么，我会持续校准。");
        } else {
            mealsView.setText(DisplayText.paragraphs(mealText.trim()));
        }

        String exercise = blocks == null ? "" : blocks.optString("exercise", "");
        if (exercise.isEmpty()) exercise = data.optString("exercise", "");
        exerciseView.setText(DisplayText.paragraphs(exercise.isEmpty()
                ? "暂无运动建议；先按身体感受散步 10–20 分钟。" : exercise));
        renderExerciseVideos(context, data, videosView);

        StringBuilder other = new StringBuilder();
        JSONObject forecast = data.optJSONObject("health_forecast");
        if (forecast == null && blocks != null) {
            forecast = blocks.optJSONObject("other") == null
                    ? null : blocks.optJSONObject("other").optJSONObject("forecast");
        }
        if (forecast != null) {
            String trend = forecast.optString("trend", "");
            if (!trend.isEmpty()) other.append("趋势：").append(trend).append("\n");
            JSONArray watch = forecast.optJSONArray("watch");
            if (watch != null && watch.length() > 0) {
                other.append("未来 3 天重点观察：");
                for (int i = 0; i < Math.min(3, watch.length()); i++) {
                    if (i > 0) other.append("；");
                    other.append(watch.optString(i));
                }
                other.append("\n");
            }
            String internal = forecast.optString("internal_risk", "");
            if (!internal.isEmpty()) other.append("内在风险观察：").append(internal).append("\n");
            // 2026-12-11 用户要求：不再展示「知识库参考 / 内置模型 / 样本库」这类技术性据来源描述。
        }
        String headline = data.optString("headline", "");
        if (other.length() == 0 && !headline.isEmpty()) other.append(headline);
        String suggestions = data.optString("suggestions", "");
        if (other.length() == 0 && !suggestions.isEmpty()) other.append(suggestions);
        if (other.length() == 0) other.append("暂无足够数据生成趋势预测，继续记录几天后会自动更新。");
        otherView.setText(DisplayText.paragraphs(other.toString().trim()));

        // 后端 basis 是数组，必须先按 JSONArray 读；直接 optString 会拿到 "[]" 之类。
        JSONArray basisArray = data.optJSONArray("basis");
        String basis = "";
        if (basisArray != null) {
            StringBuilder sb = new StringBuilder();
            for (int i = 0; i < basisArray.length(); i++) {
                String item = basisArray.optString(i, "").trim();
                if (item.isEmpty() || "[]".equals(item)) continue;
                if (sb.length() > 0) sb.append("；");
                sb.append(item);
            }
            basis = sb.toString();
        }
        if (basis.isEmpty()) basis = data.optString("basis", "").trim();
        if (basis.startsWith("[") || "[]".equals(basis)) basis = "";
        if (!basis.isEmpty()) basisView.setText("依据：" + DisplayText.brief(basis, 70));
        else basisView.setText("依据：近 5 天饮食/运动记录、健康档案与体质、最近睡眠与血压");
    }

    private void renderExerciseVideos(Context context, JSONObject data, LinearLayout container) {
        if (container == null) return;
        container.removeAllViews();
        JSONArray videos = data == null ? null : data.optJSONArray("exercise_videos");
        if (videos == null || videos.length() == 0) return;
        container.addView(NativeUi.text(context, "免费跟练视频（最多 5 条）", 10,
                NativeUi.color(context, R.color.care_purple_deep), true),
                marginLp(10));
        // 每条：标题 + 来源/时长 + 一句说明，点整行打开浏览器。
        for (int i = 0; i < Math.min(5, videos.length()); i++) {
            JSONObject video = videos.optJSONObject(i);
            if (video == null) continue;
            String title = video.optString("title", "跟练视频");
            String duration = video.optString("duration", "");
            String url = video.optString("url", "");
            String source = video.optString("source", "");
            String desc = video.optString("desc", "");
            if (url.isEmpty()) continue;
            LinearLayout rowBox = NativeUi.column(context);
            rowBox.setBackground(NativeUi.rounded(context,
                    NativeUi.color(context, R.color.care_lavender), 14));
            rowBox.setPadding(dp(12), dp(9), dp(12), dp(9));
            rowBox.setClickable(true);
            TextView titleView = NativeUi.text(context, "▶ " + title, 11,
                    NativeUi.color(context, R.color.care_ink), true);
            titleView.setLineSpacing(dp(2), 1.05f);
            rowBox.addView(titleView);
            StringBuilder meta = new StringBuilder();
            if (!source.isEmpty()) meta.append(source);
            if (!duration.isEmpty()) {
                if (meta.length() > 0) meta.append(" · ");
                meta.append(duration);
            }
            if (meta.length() > 0) {
                TextView metaView = NativeUi.text(context, meta.toString(), 9,
                        NativeUi.color(context, R.color.care_purple), false);
                metaView.setPadding(0, dp(2), 0, 0);
                rowBox.addView(metaView);
            }
            if (!desc.isEmpty()) {
                TextView descView = NativeUi.text(context, desc, 9,
                        NativeUi.color(context, R.color.care_sub), false);
                descView.setLineSpacing(dp(2), 1.05f);
                descView.setPadding(0, dp(3), 0, 0);
                rowBox.addView(descView);
            }
            rowBox.setOnClickListener(v -> openExerciseVideo(context, title, url));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = dp(6);
            container.addView(rowBox, lp);
        }
        JSONArray history = ExerciseVideoStore.history(context);
        if (history.length() > 0) {
            TextView historyButton = NativeUi.text(context, "历史跟练视频（" + history.length() + "）", 10,
                    NativeUi.color(context, R.color.care_purple), true);
            historyButton.setPadding(0, dp(10), 0, dp(2));
            historyButton.setOnClickListener(v -> showExerciseVideoHistory(context));
            container.addView(historyButton);
        }
    }

    private void openExerciseVideo(Context context, String title, String url) {
        try {
            ExerciseVideoStore.record(context, title, url);
            if (url.toLowerCase(java.util.Locale.ROOT).endsWith(".mp4")) {
                android.app.DownloadManager dm =
                        (android.app.DownloadManager) context.getSystemService(Context.DOWNLOAD_SERVICE);
                if (dm != null) {
                    android.app.DownloadManager.Request request =
                            new android.app.DownloadManager.Request(android.net.Uri.parse(url));
                    request.setTitle(title);
                    request.setDescription("康养跟练视频");
                    request.setNotificationVisibility(
                            android.app.DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED);
                    dm.enqueue(request);
                    NativeUi.toast(context, "已开始缓存视频，可在历史跟练中回看");
                    return;
                }
            }
            context.startActivity(new Intent(Intent.ACTION_VIEW, android.net.Uri.parse(url)));
            NativeUi.toast(context, "已加入跟练历史，视频将在浏览器打开");
        } catch (Throwable exc) {
            NativeUi.toast(context, "暂时无法打开视频链接");
        }
    }

    private void showExerciseVideoHistory(Context context) {
        JSONArray history = ExerciseVideoStore.history(context);
        if (history.length() == 0) return;
        String[] titles = new String[history.length()];
        String[] urls = new String[history.length()];
        for (int i = 0; i < history.length(); i++) {
            JSONObject item = history.optJSONObject(i);
            titles[i] = item == null ? "跟练视频" : item.optString("title", "跟练视频");
            urls[i] = item == null ? "" : item.optString("url", "");
        }
        new androidx.appcompat.app.AlertDialog.Builder(context)
                .setTitle("历史跟练视频")
                .setItems(titles, (dialog, which) -> {
                    if (which >= 0 && which < urls.length && !urls[which].isEmpty()) {
                        openExerciseVideo(context, titles[which], urls[which]);
                    }
                })
                .setNegativeButton("关闭", null)
                .show();
    }

    private void insertPersonalCareCard(View root) {
        if (!careOnly) return;
        if (root == null || !isAdded()) return;
        View old = root.findViewWithTag("personal_care_card");
        if (old != null && old.getParent() instanceof ViewGroup) {
            ((ViewGroup) old.getParent()).removeView(old);
        }
        View metricsCard = root.findViewById(R.id.cardHomeMetrics);
        if (metricsCard == null || !(metricsCard.getParent() instanceof ViewGroup)) return;
        com.google.android.material.card.MaterialCardView card = NativeUi.card(requireContext());
        card.setTag("personal_care_card");
        LinearLayout body = NativeUi.column(requireContext());
        body.setPadding(NativeUi.dp(requireContext(), 16), NativeUi.dp(requireContext(), 14),
                NativeUi.dp(requireContext(), 16), NativeUi.dp(requireContext(), 14));
        LinearLayout titleRow = NativeUi.row(requireContext());
        titleRow.setGravity(android.view.Gravity.CENTER_VERTICAL);
        titleRow.addView(NativeUi.text(requireContext(), elderText("适合你的活动与三餐", R.string.elder_care_title), 14,
                        NativeUi.color(requireContext(), R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        titleRow.addView(NativeUi.text(requireContext(), "按我的档案", 9,
                NativeUi.color(requireContext(), R.color.care_purple), true));
        body.addView(titleRow);
        final TextView basis = NativeUi.text(requireContext(), "正在读取你的体质与健康档案…", 9,
                NativeUi.color(requireContext(), R.color.care_muted), false);
        basis.setPadding(0, NativeUi.dp(requireContext(), 3), 0, NativeUi.dp(requireContext(), 6));
        body.addView(basis);
        final TextView activity = NativeUi.text(requireContext(), "", 10,
                NativeUi.color(requireContext(), R.color.care_ink), false);
        final TextView meals = NativeUi.text(requireContext(), "", 10,
                NativeUi.color(requireContext(), R.color.care_ink), false);
        final TextView avoid = NativeUi.text(requireContext(), "", 9,
                NativeUi.color(requireContext(), R.color.care_sub), false);
        final TextView review = NativeUi.text(requireContext(), "记录三餐后，我会对照你的档案自动提示。", 10,
                NativeUi.color(requireContext(), R.color.care_muted), false);
        boolean elderCare = ElderMode.isEnabled(requireContext());
        for (TextView view : new TextView[]{activity, meals, avoid, review}) {
            view.setPadding(0, NativeUi.dp(requireContext(), 3), 0, NativeUi.dp(requireContext(), 3));
            body.addView(view);
            if (elderCare) view.setVisibility(View.GONE);
        }
        LinearLayout buttons = NativeUi.row(requireContext());
        MaterialButton record = NativeUi.ghostButton(requireContext(),
                elderText("记录/修改三餐", R.string.elder_record_meal));
        record.setOnClickListener(v -> requireContext().startActivity(
                new Intent(requireContext(), DailyReportActivity.class)));
        MaterialButton plan = NativeUi.ghostButton(requireContext(),
                elderText("查看今日方案", R.string.elder_view_plan));
        plan.setOnClickListener(v -> requireContext().startActivity(
                new Intent(requireContext(), DailyGuidanceActivity.class)));
        buttons.addView(record, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        buttons.addView(plan, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        LinearLayout.LayoutParams buttonsLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        buttonsLp.topMargin = NativeUi.dp(requireContext(), 6);
        body.addView(buttons, buttonsLp);
        card.addView(body);
        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.topMargin = NativeUi.dp(requireContext(), 12);
        final ViewGroup parent = (ViewGroup) metricsCard.getParent();
        parent.addView(card, parent.indexOfChild(metricsCard), cardLp);

        final String memberId = new SessionStore(requireContext()).memberId();
        final JSONObject cached = AiSnapshotStore.load(requireContext(), memberId, "personal_care_plan");
        final PersonalCarePlan cachedPlan = PersonalCarePlan.fromJson(cached);
        if (cachedPlan != null) {
            // 先读数据库里的最近一次方案立即展示；即使网络慢/失败也不是白板。
            renderPersonalCarePlan(cachedPlan, basis, activity, meals, avoid, review);
            if (AiSnapshotStore.isFresh(cached)) {
                Log.i("PersonalCare", "db cache fresh, skip refresh age="
                        + (System.currentTimeMillis() - AiSnapshotStore.savedAt(cached)) + "ms");
                return;
            }
            Log.i("PersonalCare", "db cache stale, render then refresh age="
                    + (System.currentTimeMillis() - AiSnapshotStore.savedAt(cached)) + "ms");
        }
        if (personalCareLoading) return;
        personalCareLoading = true;
        HealthContext.load(requireContext(), ctx -> {
            personalCareLoading = false;
            if (!isAdded() || getView() == null) return;
            maybeRecommendElderMode(root, ctx.age);
            if (!ctx.hasMeaningfulData() && cachedPlan != null) {
                // 档案接口失败时保留旧快照，不用通用模板覆盖。
                renderPersonalCarePlan(cachedPlan, basis, activity, meals, avoid, review);
                return;
            }
            PersonalCarePlan personal = PersonalCarePlan.build(ctx);
            renderPersonalCarePlan(personal, basis, activity, meals, avoid, review);
            if (ctx.hasMeaningfulData()) {
                AiSnapshotStore.save(requireContext(), memberId, "personal_care_plan", personal.toJson());
                Log.i("PersonalCare", "saved new snapshot");
            } else {
                basis.setText("暂时没读到最新档案，先按通用建议；稍后会自动重试。");
            }
            if (!ElderMode.isEnabled(requireContext()) && ctx.hasMeaningfulData()) {
                loadHomeMealReview(review, ctx);
            }
        });
    }

    private void renderPersonalCarePlan(PersonalCarePlan plan, TextView basis, TextView activity,
                                       TextView meals, TextView avoid, TextView review) {
        if (plan == null) return;
        basis.setText(ElderMode.isEnabled(requireContext())
                ? DisplayText.brief(plan.basis(), 26)
                : plan.basis());
        activity.setText("动：" + plan.activity());
        meals.setText("吃：" + plan.meals());
        avoid.setText("少碰：" + plan.avoid());
        if (review.getText() == null || review.getText().length() == 0) {
            review.setText("记录三餐后，我会对照你的档案自动提示。");
        }
    }

    private void loadHomeMealReview(TextView review, HealthContext ctx) {
        String memberId = new SessionStore(requireContext()).memberId();
        if (memberId == null || memberId.isEmpty()) return;
        // 2026-12-12（R8）：必须带本地日期。服务端按 UTC 判“今天”，
        // 本地 00:00–08:00 会拿到昨天的三餐，首页饮食复盘就会串天。
        String today = new java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.CHINA)
                .format(new java.util.Date());
        new ApiClient(requireContext()).get("/api/v1/records/members/" + memberId
                        + "/daily-reports/today?date=" + today,
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        if (!isAdded()) return;
                        JSONObject report = data == null ? null : data.optJSONObject("report");
                        if (report == null) report = data;
                        if (report == null || report.optJSONObject("meals") == null) {
                            report = localMealReport();
                        }
                        renderHomeMealReview(review, ctx, report);
                    }

                    @Override public void onError(String message) {
                        if (!isAdded()) return;
                        // 会员到期/离线时接口可能失败：用本机最近一次上报/草稿继续做饮食提示。
                        renderHomeMealReview(review, ctx, localMealReport());
                    }
                });
    }

    private JSONObject localMealReport() {
        JSONObject report = DailyReportStore.lastReport(requireContext());
        if (report == null || report.optJSONObject("meals") == null) {
            report = DailyReportStore.loadDraft(requireContext());
        }
        return report;
    }

    private void renderHomeMealReview(TextView review, HealthContext ctx, JSONObject report) {
        MealGuard.Result result = MealGuard.analyze(ctx, report);
        String trend = MealReviewStore.trendLine(requireContext());
        if (!result.hasMeals) {
            review.setText("今天还没记录三餐；记录后自动对照档案提示。"
                    + (trend.isEmpty() ? "" : "\n" + trend));
            review.setTextColor(NativeUi.color(requireContext(), R.color.care_muted));
        } else {
            review.setText("今日饮食：" + result.line() + (trend.isEmpty() ? "" : "\n" + trend));
            review.setTextColor(NativeUi.color(requireContext(), result.colorRes()));
        }
    }

    private View buildDailyReportCard() {
        com.google.android.material.card.MaterialCardView card = NativeUi.card(requireContext());
        boolean reported = DailyReportStore.reportedToday(requireContext());
        if (!reported) {
            card.setStrokeColor(NativeUi.color(requireContext(), R.color.care_hermes_orange));
            card.setStrokeWidth(NativeUi.dp(requireContext(), 1));
        }
        LinearLayout body = NativeUi.column(requireContext());
        body.setPadding(NativeUi.dp(requireContext(), 16), NativeUi.dp(requireContext(), 14),
                NativeUi.dp(requireContext(), 16), NativeUi.dp(requireContext(), 14));
        LinearLayout titleRow = NativeUi.row(requireContext());
        titleRow.setGravity(android.view.Gravity.CENTER_VERTICAL);
        titleRow.addView(NativeUi.text(requireContext(),
                        elderText(R.string.dr_home_title, R.string.elder_dr_title), 13,
                        NativeUi.color(requireContext(), R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        if (reported) {
            TextView chip = NativeUi.text(requireContext(),
                    requireContext().getString(R.string.dr_home_reported), 9,
                    NativeUi.color(requireContext(), R.color.care_white), true);
            chip.setBackground(NativeUi.rounded(requireContext(),
                    NativeUi.color(requireContext(), R.color.care_green), 10));
            chip.setPadding(NativeUi.dp(requireContext(), 8), NativeUi.dp(requireContext(), 2),
                    NativeUi.dp(requireContext(), 8), NativeUi.dp(requireContext(), 2));
            titleRow.addView(chip);
        }
        body.addView(titleRow);
        String summary = DailyReportStore.summaryText(requireContext());
        TextView subtitle = NativeUi.text(requireContext(),
                reported && !summary.isEmpty() ? summary
                        : requireContext().getString(R.string.dr_home_subtitle),
                10, NativeUi.color(requireContext(), R.color.care_sub), false);
        subtitle.setPadding(0, NativeUi.dp(requireContext(), 4), 0,
                NativeUi.dp(requireContext(), 6));
        if (ElderMode.isEnabled(requireContext())) subtitle.setVisibility(View.GONE);
        body.addView(subtitle);
        MaterialButton go = NativeUi.primaryButton(requireContext(),
                requireContext().getString(reported ? R.string.dr_home_continue : R.string.dr_home_go));
        go.setOnClickListener(v -> requireContext().startActivity(
                new Intent(requireContext(), DailyReportActivity.class)));
        body.addView(go);
        card.addView(body);
        return card;
    }

    /** task-35：上报保存/返回首页后刷新卡片状态（橙色描边 ↔ 摘要 chips）。 */
    private void refreshDailyReportCard(View root) {
        if (root == null) return;
        if (dailyReportCard == null || !isDescendantOf(dailyReportCard, root)) {
            insertDailyReportCard(root);
            return;
        }
        ViewGroup parent = (ViewGroup) dailyReportCard.getParent();
        if (parent == null) {
            insertDailyReportCard(root);
            return;
        }
        int index = parent.indexOfChild(dailyReportCard);
        ViewGroup.LayoutParams lp = dailyReportCard.getLayoutParams();
        parent.removeView(dailyReportCard);
        dailyReportCard = buildDailyReportCard();
        dailyReportCard.setTag("daily_report_card");
        parent.addView(dailyReportCard, index, lp);
    }

    /**
     * task-30：首帧同步渲染首页健康数据卡（不发起网络兜底），保证再次进入页面时立刻显示最近记录。
     * 之后 {@link #loadHomeMetrics(View)} 再后台刷新并更新快照。
     */
    private void renderCachedHomeMetrics(View root) {
        if (careOnly) return;
        if (root == null) return;
        String memberId = new SessionStore(requireContext()).memberId();
        if (memberId.isEmpty()) return;
        // 第一优先：本地数据表最后一份快照。打开首页先展示表里的最新记录。
        JSONObject dbSnap = LocalDataDb.get(requireContext()).getHealthSnapshot(memberId);
        if (dbSnap != null) {
            JSONObject summary = dbSnap.optJSONObject("summary");
            JSONObject metrics = dbSnap.optJSONObject("metrics");
            renderHomeMetrics(root, summary == null ? new JSONObject() : summary, metrics,
                    java.util.Collections.<String, WearableLatest.Record>emptyMap());
            TextView updated = root.findViewById(R.id.tvMetricsUpdated);
            if (updated != null) updated.setText(getString(R.string.lk_cached_at,
                    WearableFreshness.format(dbSnap.optLong("fetched_at", dbSnap.optLong("updated_at", 0)))));
            return;
        }
        String cacheKey = LastKnownStore.key("home_metrics", memberId);
        JSONObject cached = LastKnownStore.get(requireContext(), cacheKey);
        if (cached == null) return;
        JSONObject summary = cached.optJSONObject("summary");
        JSONObject metrics = cached.optJSONObject("metrics");
        LocalDataDb.get(requireContext()).saveHealthSnapshot(memberId, summary, metrics,
                LastKnownStore.savedAt(requireContext(), cacheKey));
        renderHomeMetrics(root, summary == null ? new JSONObject() : summary, metrics,
                java.util.Collections.<String, WearableLatest.Record>emptyMap());
        TextView updated = root.findViewById(R.id.tvMetricsUpdated);
        if (updated != null) {
            updated.setText(getString(R.string.lk_cached_at,
                    WearableFreshness.format(LastKnownStore.savedAt(requireContext(), cacheKey))));
        }
    }

    private boolean hasLocalYuchengSleep() {
        try {
            RingDeviceStore store = new RingDeviceStore(requireContext());
            if (store.sleepStructure() != null) return true;
            String metrics = store.lastMetricsJson();
            return metrics != null && metrics.contains("\"metric_type\":\"sleep\"");
        } catch (Throwable ignored) {
            return false;
        }
    }

    private boolean isCurrentYucheng() {
        try {
            WearableProfile p = WearableProfiles.current(requireContext());
            return p != null && "yucheng".equalsIgnoreCase(p.protocol);
        } catch (Throwable ignored) {
            return false;
        }
    }

    /**
     * 后端 active-device 过滤部署前，客户端先按 summary.types[*].last_device_id 过滤，
     * 防止已解绑 C16 的 HRV/压力/睡眠继续显示在 YC 首页。
     */
    private JSONObject filterHomeSummaryForCurrentDevice(JSONObject summary) {
        if (summary == null || !isCurrentYucheng()) return summary;
        String deviceId;
        try {
            deviceId = new RingDeviceStore(requireContext()).deviceId();
        } catch (Throwable ignored) {
            return summary;
        }
        if (deviceId == null || deviceId.isEmpty()) return summary;
        try {
            JSONObject out = new JSONObject();
            java.util.Iterator<String> keys = summary.keys();
            while (keys.hasNext()) {
                String key = keys.next();
                if ("types".equals(key) || "blood_pressure_latest".equals(key)) continue;
                out.put(key, summary.opt(key));
            }
            JSONObject types = summary.optJSONObject("types");
            JSONObject filtered = new JSONObject();
            if (types != null) {
                java.util.Iterator<String> tk = types.keys();
                while (tk.hasNext()) {
                    String type = tk.next();
                    JSONObject item = types.optJSONObject(type);
                    if (item == null) continue;
                    String itemDevice = item.optString("last_device_id", "");
                    if (itemDevice.isEmpty() || itemDevice.equalsIgnoreCase(deviceId)) {
                        filtered.put(type, item);
                    }
                }
            }
            out.put("types", filtered);
            JSONObject bp = summary.optJSONObject("blood_pressure_latest");
            if (bp != null) out.put("blood_pressure_latest", bp);
            injectLocalYuchengMetrics(out, filtered, deviceId);
            return out;
        } catch (Throwable ignored) {
            return summary;
        }
    }

    /** 后端 summary 尚未按 active 设备刷新时，用本机 YC 最近上报快照补当前设备指标。 */
    private void injectLocalYuchengMetrics(JSONObject out, JSONObject types, String deviceId) {
        try {
            // 血压统一用后端档案最新值（再走个人校准），不再用本机旧快照覆盖。
            RingDeviceStore store = new RingDeviceStore(requireContext());
            String raw = store.lastMetricsJson();
            if (raw == null || raw.isEmpty()) return;
            org.json.JSONArray arr = new org.json.JSONArray(raw);
            for (int i = 0; i < arr.length(); i++) {
                org.json.JSONObject m = arr.optJSONObject(i);
                if (m == null) continue;
                String type = m.optString("metric_type", "");
                String at = m.optString("start_at", "");
                JSONObject item = types.optJSONObject(type);
                if (item == null) item = new JSONObject();
                item.put("latest_at", at);
                item.put("last_device_id", deviceId);
                double value = m.optDouble("value", Double.NaN);
                if (!Double.isNaN(value)) {
                    item.put("latest", value);
                    if ("steps".equals(type) || "active_energy".equals(type) || "distance".equals(type)) {
                        item.put("total", value);
                    }
                }
                if (!m.optString("unit", "").isEmpty()) item.put("unit", m.optString("unit"));
                types.put(type, item);
            }
        } catch (Throwable ignored) {
        }
    }

    /**
     * 首页健康数据兜底（task-14）：summary 缺某指标时回退 /wearables/metrics 取最近一条，
     * 以"最近记录 · 时间"展示；只有数据库里确实没有该指标才显示 -- / 待同步。
     */
    private void renderHomeMetricsWithFallback(View root, JSONObject summary, JSONObject metricsData) {
        String memberId = new SessionStore(requireContext()).memberId();
        JSONObject types = summary.optJSONObject("types");
        List<String> missing = new ArrayList<>();
        if ("--".equals(metricValue(types, "heart_rate", "latest", 0))) missing.add("heart_rate");
        if (bpText(summary.optJSONObject("blood_pressure_latest")).isEmpty()) missing.add("blood_pressure");
        if ("--".equals(metricValue(types, "spo2", "latest", 0))) missing.add("spo2");
        if ("--".equals(metricValue(types, "hrv", "latest", 0))) missing.add("hrv");
        if ("--".equals(metricValue(types, "temperature", "latest", 1))) missing.add("temperature");
        if ("--".equals(metricValue(types, "stress", "latest", 0))) missing.add("stress");
        JSONObject sleepItem = types == null ? null : types.optJSONObject("sleep");
        double sleepHours = sleepItem == null ? Double.NaN : sleepItem.optDouble("latest", Double.NaN);
        if (Double.isNaN(sleepHours) || sleepHours <= 0) missing.add("sleep");
        JSONObject stepsItem = types == null ? null : types.optJSONObject("steps");
        double stepsTotal = stepsItem == null ? 0 : stepsItem.optDouble("total", 0);
        if (stepsTotal <= 0 && localDaySumText(metricsData, "steps", 0).isEmpty()) missing.add("steps");
        JSONObject energyItem = types == null ? null : types.optJSONObject("active_energy");
        double energyTotal = energyItem == null ? 0 : energyItem.optDouble("total", 0);
        if (energyTotal <= 0 && localDaySumText(metricsData, "active_energy", 0).isEmpty()) {
            missing.add("active_energy");
        }
        JSONObject distanceItem = types == null ? null : types.optJSONObject("distance");
        double distanceTotal = distanceItem == null ? 0 : distanceItem.optDouble("total", 0);
        if (distanceTotal <= 0 && localDaySumText(metricsData, "distance", 2).isEmpty()) missing.add("distance");
        if (missing.isEmpty() || memberId.isEmpty() || isCurrentYucheng()) {
            // YC 无数据的指标（睡眠/HRV/压力）不能回退到后端旧 C16 最近记录；
            // 后端 active-device 过滤部署前，客户端先保证不展示别的设备数据。
            renderHomeMetrics(root, summary, metricsData, java.util.Collections.emptyMap());
            return;
        }
        WearableLatest.fetch(requireContext(), memberId, missing, new WearableLatest.Listener() {
            @Override public void onDone(Map<String, WearableLatest.Record> records) {
                if (!isAdded() || getView() == null) return;
                renderHomeMetrics(root, summary, metricsData, records);
            }
        });
    }

    /** 后端 blood_pressure_latest 的展示文本：优先 value_text，缺失回退收缩压。 */
    private static String bpText(JSONObject bp) {
        if (bp == null) return "";
        String text = bp.optString("value_text", "").trim();
        if (!text.isEmpty()) return text;
        double sys = bp.optDouble("value", Double.NaN);
        if (!Double.isNaN(sys) && sys > 0) return String.format(Locale.CHINA, "%.0f", sys);
        return "";
    }

    private String recentRecordLabel(WearableLatest.Record record) {
        String time = record == null ? "" : record.timeLabel();
        return getString(R.string.fb_recent_record, time.isEmpty() ? "--" : time);
    }

    private static String recentNumber(double value, int decimals) {
        if (Double.isNaN(value)) return "--";
        if (decimals <= 0) return String.format(Locale.CHINA, "%.0f", value);
        return String.format(Locale.CHINA, "%." + decimals + "f", value);
    }

    private void renderHomeMetrics(View root, JSONObject data) {
        renderHomeMetrics(root, data, null, java.util.Collections.<String, WearableLatest.Record>emptyMap());
    }

    /**
     * 手环/智能穿戴设备电量：优先本地数据表最后记录；无数据时显示 "--"。
     *
     * <p>2026-12-12 用户反馈：23:53 首页仍显示「电量 81%」，而设备实际从 16:43 就没上报过，
     * 那个 81% 是 6 小时前的旧值 —— 用户据此误判"设备有电只是没同步"。
     * 现在必须区分两种状态：
     * <ul>
     *   <li>电量读取时间在 5 分钟硬规则内 → 正常显示；</li>
     *   <li>电量是旧值 → 数字后标注「(旧)」并用橙色，且低于 10% 时叠加充电提醒。</li>
     * </ul>
     */
    private void updateRingBattery(View root) {
        if (root == null) return;
        TextView battery = root.findViewById(R.id.tvRingBattery);
        if (battery == null) return;
        String memberId = new SessionStore(requireContext()).memberId();
        RingDeviceStore ringStore = new RingDeviceStore(requireContext());
        // 2026-12-12（用户强制）：电量必须走唯一可信度判定，页面不再自己拼"电量 N%"。
        // 旧实现直接把 store.battery() 写屏，于是"一周没充电仍是 81%"这类旧值/档位误读
        // 会一直被当成当前电量展示，用户据此误判成"设备有电、只是同步坏了"。
        WearableBattery.Snapshot snapshot = WearableBattery.snapshot(requireContext());
        if (!snapshot.hasValue()) {
            // 本地没有读数时，才允许用 AI 数据表里上一次"可信"电量兜底，且必须仍是新鲜值。
            snapshot = cloudBatteryFallback(memberId);
        }
        WearableBattery.Verdict verdict = WearableBattery.evaluate(snapshot,
                ringStore.lastSyncAt(), ringStore.batteryDropAt(), ringStore.batterySameSince());
        // AI 数据表仍记录当前可信值，供其他页面/分析复用（不存旧值）。
        if (verdict.current && verdict.percent > 0) {
            try {
                JSONObject payload = new JSONObject();
                payload.put("percent", verdict.percent);
                payload.put("at", verdict.atMillis);
                payload.put("charging", verdict.charging);
                LocalDataDb.get(requireContext()).putAiData(memberId, "ring_battery", payload,
                        System.currentTimeMillis());
            } catch (Exception ignored) {
            }
        }
        if (verdict.level == WearableBattery.Level.UNKNOWN) {
            battery.setText(WearableBattery.unknownText(requireContext()));
            battery.setTextColor(NativeUi.color(requireContext(), R.color.care_muted));
            return;
        }
        // 低于 10% 且读数可信 → 明确提醒充电（用户强制要求）。
        if (WearableBattery.shouldWarnLow(verdict)) {
            battery.setText(getString(R.string.wearable_low_battery_10, verdict.percent));
            battery.setTextColor(NativeUi.color(requireContext(), R.color.care_sos));
            return;
        }
        String text = WearableBattery.describe(requireContext(), verdict,
                getString(R.string.wearable_battery_label));
        battery.setText(text);
        int color;
        switch (verdict.level) {
            case FRESH:
                color = R.color.care_purple_deep;
                break;
            case AGING:
            case STALE:
            case SUSPECT:
                color = R.color.care_hermes_orange;
                break;
            default:
                color = R.color.care_muted;
                break;
        }
        battery.setTextColor(NativeUi.color(requireContext(), color));
    }

    /** 本地完全没有电量读数时，才允许用数据表里上一次记录兜底（仍按新鲜度判定）。 */
    private WearableBattery.Snapshot cloudBatteryFallback(String memberId) {
        if (memberId == null || memberId.isEmpty()) {
            return WearableBattery.of(-1, 0L, false);
        }
        JSONObject stored = LocalDataDb.get(requireContext()).getAiData(memberId, "ring_battery");
        if (stored == null) return WearableBattery.of(-1, 0L, false);
        int percent = stored.optInt("percent", -1);
        long at = stored.optLong("at", 0L);
        if (percent <= 0 || percent > 100 || at <= 0) return WearableBattery.of(-1, 0L, false);
        return WearableBattery.of(percent, at, stored.optBoolean("charging", false));
    }

    private void renderHomeMetrics(View root, JSONObject data, JSONObject metricsData,
                                   Map<String, WearableLatest.Record> recent) {
        data = filterHomeSummaryForCurrentDevice(data);
        LinearLayout grid = root.findViewById(R.id.homeMetricsGrid);
        TextView updated = root.findViewById(R.id.tvMetricsUpdated);
        TextView hint = root.findViewById(R.id.tvMetricsHint);
        if (grid == null) return;
        JSONObject types = data.optJSONObject("types");
        JSONObject bp = data.optJSONObject("blood_pressure_latest");
        int recentCount = 0;
        // 手环（C16）：产品能力不含血压/HRV/压力（origin 包里的历史估算位不可信），不展示这些卡片；
        // 累计指标（步数/卡路里/距离）用设备自身当日累计，避免多设备切换后后端 sum 把两台设备的步数相加。
        boolean band = WearableProfiles.isBandDevice(requireContext());
        // 指标卡片按能力位显隐：C16 无 BP/HRV/压力/体温，K6 有；不能只用 isBandDevice 一刀切。
        boolean capsBp = WearableProfiles.supports(requireContext(), "blood_pressure");
        boolean capsHrv = WearableProfiles.supports(requireContext(), "hrv");
        boolean capsStress = WearableProfiles.supports(requireContext(), "stress");
        boolean capsTemp = WearableProfiles.supports(requireContext(), "temperature");
        long bandBoundAt = 0;
        JSONObject deviceLast = null;
        // 2026-12-13（REC-037）：步数/卡路里/距离不能只对手环展示。
        // RingReader 对戒指同样会 saveDayTotals（无可靠热量时存 -1），
        // 之前用 `if (band)` 把戒指整段跳过，导致戒指用户首页永远看不到步数。
        // 改为：手环 **或** 本地已有当日累计数据，就读取。
        boolean hasDayTotals = false;
        try {
            RingDeviceStore probe = new RingDeviceStore(requireContext());
            hasDayTotals = java.time.LocalDate.now().toString().equals(probe.dayTotalDate())
                    && probe.dayStepsTotal() >= 0;
        } catch (Throwable ignored) {
        }
        if (band || hasDayTotals) {
            try {
                RingDeviceStore ringStore = new RingDeviceStore(requireContext());
                bandBoundAt = ringStore.boundAt();
                boolean dayToday = java.time.LocalDate.now().toString().equals(ringStore.dayTotalDate());
                if (dayToday && ringStore.dayStepsTotal() >= 0) {
                    // 用"设备当日累计（绑定日=绑定后增量）"，避免后端日 sum 被历史重复上报/多设备相加污染。
                    deviceLast = new JSONObject();
                    deviceLast.put("steps", ringStore.dayStepsTotal());
                    deviceLast.put("kcal", ringStore.dayKcalTotal());
                    deviceLast.put("distance", ringStore.dayDistanceTotal());
                    deviceLast.put("dayTotal", true);
                } else {
                    JSONObject last = ringStore.lastRead();
                    long at = last.optLong("atMs", 0);
                    if (at <= 0) {
                        try {
                            at = java.time.OffsetDateTime.parse(last.optString("at", ""))
                                    .toInstant().toEpochMilli();
                        } catch (Throwable ignored) {
                            at = 0;
                        }
                    }
                    boolean today = at > 0 && java.time.LocalDate.now().equals(
                            java.time.Instant.ofEpochMilli(at)
                                    .atZone(java.time.ZoneId.systemDefault()).toLocalDate());
                    if (today) deviceLast = last;
                }
            } catch (Throwable ignored) {
                deviceLast = null;
            }
        }

        // 睡眠：summary 有则"昨夜"，否则回退最近一条 sleep 记录（含深睡/浅睡 value_text）。
        String sleep = "--", sleepTime = "", sleepExtra = "";
        JSONObject sleepItem = types == null ? null : types.optJSONObject("sleep");
        if (sleepItem != null) {
            double hours = sleepItem.optDouble("latest", Double.NaN);
            if (!Double.isNaN(hours) && hours > 0) {
                sleep = formatSleep(hours);
                sleepTime = SleepInsight.labelFromAt(sleepItem.optString("latest_at", ""));
            }
        }
        WearableLatest.Record sleepRecent = recent == null ? null : recent.get("sleep");
        if ("--".equals(sleep) && sleepRecent != null) {
            double hours = sleepRecent.value;
            if (!Double.isNaN(hours) && hours > 0) {
                sleep = formatSleep(hours);
                sleepExtra = sleepRecent.valueText;
                sleepTime = SleepInsight.labelFromMillis(sleepRecent.atMillis);
                recentCount++;
            }
        }
        // 绑定当天：绑定前夜睡眠来自设备里的旧数据（可能是前任使用者/测试），不展示。
        if (band && bandBoundAt > 0 && !"--".equals(sleep)) {
            long sleepAt = parseServerUtcMs(sleepItem == null ? "" : sleepItem.optString("latest_at", ""));
            if (sleepAt > 0 && sleepAt < bandBoundAt) {
                Log.i("HomeFragment", "sleep hidden: recorded " + sleepAt + " before bound " + bandBoundAt);
                sleep = "--";
                sleepTime = "";
                sleepExtra = "";
            }
        }

        // 步数：优先本地日期明细，其次 summary total，最后最近一条记录。
        String steps = "--", stepsTime = "";
        JSONObject stepsItem = types == null ? null : types.optJSONObject("steps");
        if (stepsItem != null) {
            double total = stepsItem.optDouble("total", 0);
            if (total > 0) steps = String.format(Locale.CHINA, "%,.0f", total);
        }
        String stepsToday = localDaySumText(metricsData, "steps", 0);
        if (!stepsToday.isEmpty()) steps = stepsToday;
        WearableLatest.Record stepsRecent = recent == null ? null : recent.get("steps");
        if ("--".equals(steps) && stepsRecent != null && stepsRecent.value > 0) {
            steps = recentNumber(stepsRecent.value, 0);
            stepsTime = recentRecordLabel(stepsRecent);
            recentCount++;
        }

        String kcalToday = localDaySumText(metricsData, "active_energy", 0);
        String distanceToday = localDaySumText(metricsData, "distance", 2);
        String kcalValue = kcalToday.isEmpty() ? metricValue(types, "active_energy", "total", 0) : kcalToday;
        String kcalTime = "";
        WearableLatest.Record energyRecent = recent == null ? null : recent.get("active_energy");
        if ("--".equals(kcalValue) && energyRecent != null && energyRecent.value > 0) {
            kcalValue = recentNumber(energyRecent.value, 0);
            kcalTime = recentRecordLabel(energyRecent);
            recentCount++;
        }
        String distanceValue = distanceToday.isEmpty() ? metricValue(types, "distance", "total", 2) : distanceToday;
        String distanceTime = "";
        WearableLatest.Record distanceRecent = recent == null ? null : recent.get("distance");
        if ("--".equals(distanceValue) && distanceRecent != null && distanceRecent.value > 0) {
            distanceValue = recentNumber(distanceRecent.value, 2);
            distanceTime = recentRecordLabel(distanceRecent);
            recentCount++;
        }
        // 手环：累计指标以设备快照为准（设备当天自身累计），与手环屏幕一致。
        if (band && deviceLast != null) {
            int devSteps = deviceLast.optInt("steps", -1);
            if (devSteps >= 0) {
                steps = String.format(Locale.CHINA, "%,.0f", (double) devSteps);
                stepsTime = "设备";
            }
            double devKcal = deviceLast.optDouble("kcal", -1);
            if (devKcal >= 0) {
                kcalValue = String.format(Locale.CHINA, "%.0f", devKcal);
                kcalTime = "设备";
            }
            double devDistance = deviceLast.optDouble("distance", -1);
            if (devDistance >= 0) {
                distanceValue = String.format(Locale.CHINA, "%.2f", devDistance);
                distanceTime = "设备";
            }
        }

        // 心率/血氧/HRV/体温/压力：summary 缺项回退最近一条（明确"最近记录"，不冒充实时值）。
        String heartValue = metricValue(types, "heart_rate", "latest", 0);
        String heartTime = metricTime(types, "heart_rate");
        WearableLatest.Record heartRecent = recent == null ? null : recent.get("heart_rate");
        if ("--".equals(heartValue) && heartRecent != null) {
            heartValue = recentNumber(heartRecent.value, 0);
            heartTime = recentRecordLabel(heartRecent);
            recentCount++;
        }
        String spo2Value = metricValue(types, "spo2", "latest", 0);
        String spo2Time = metricTime(types, "spo2");
        WearableLatest.Record spo2Recent = recent == null ? null : recent.get("spo2");
        if ("--".equals(spo2Value) && spo2Recent != null) {
            spo2Value = recentNumber(spo2Recent.value, 0);
            spo2Time = recentRecordLabel(spo2Recent);
            recentCount++;
        }
        String hrvValue = metricValue(types, "hrv", "latest", 0);
        String hrvTime = metricTime(types, "hrv");
        WearableLatest.Record hrvRecent = recent == null ? null : recent.get("hrv");
        if ("--".equals(hrvValue) && hrvRecent != null) {
            hrvValue = recentNumber(hrvRecent.value, 0);
            hrvTime = recentRecordLabel(hrvRecent);
            recentCount++;
        }
        String temperatureValue = metricValue(types, "temperature", "latest", 1);
        String temperatureTime = metricTime(types, "temperature");
        WearableLatest.Record temperatureRecent = recent == null ? null : recent.get("temperature");
        if ("--".equals(temperatureValue) && temperatureRecent != null) {
            temperatureValue = recentNumber(temperatureRecent.value, 1);
            temperatureTime = recentRecordLabel(temperatureRecent);
            recentCount++;
        }
        String stressValue = metricValue(types, "stress", "latest", 0);
        String stressTime = metricTime(types, "stress");
        WearableLatest.Record stressRecent = recent == null ? null : recent.get("stress");
        if ("--".equals(stressValue) && stressRecent != null) {
            stressValue = recentNumber(stressRecent.value, 0);
            stressTime = recentRecordLabel(stressRecent);
            recentCount++;
        }

        // 血压：summary 的 value_text 优先；缺失回退最近一条记录，仍走个人校准展示。
        String bpValue = bpText(bp);
        String bpTime = bp == null ? "" : WearableFreshness.formatIso(bp.optString("at", ""));
        WearableLatest.Record bpRecent = recent == null ? null : recent.get("blood_pressure");
        if (bpValue.isEmpty() && bpRecent != null) {
            bpValue = bpRecent.valueText.isEmpty()
                    ? recentNumber(bpRecent.value, 0) : bpRecent.valueText;
            bpTime = recentRecordLabel(bpRecent);
            recentCount++;
        }
        if (!bpValue.isEmpty()) bpValue = new BpCalibrationStore(requireContext()).applyToText(bpValue);
        if (bpValue.isEmpty()) bpValue = "--";

        // 手环：心率/血氧用设备最近一次实测快照（比后端缓存更新），体温仅在实际有值时才展示。
        if (band && deviceLast != null) {
            int devHeart = deviceLast.optInt("heartRate", -1);
            if (devHeart > 0) {
                heartValue = String.valueOf(devHeart);
                heartTime = "设备";
            }
            int devSpo2 = deviceLast.optInt("spo2", -1);
            if (devSpo2 > 0) {
                spo2Value = String.valueOf(devSpo2);
                spo2Time = "设备";
            }
            double devTemp = deviceLast.optDouble("temperature", -1);
            if (devTemp > 0) {
                temperatureValue = String.format(Locale.CHINA, "%.1f", devTemp);
                temperatureTime = "设备";
            }
        }

        java.util.List<Metric> metrics = new java.util.ArrayList<>();
        metrics.add(new Metric("心率", heartValue, "bpm",
                R.drawable.ic_heart, R.color.care_sos, R.color.care_peach, heartTime));
        if (capsBp) {
            metrics.add(new Metric("血压", bpValue, "mmHg",
                    R.drawable.ic_shield, R.color.care_sos, R.color.care_peach, bpTime));
        }
        metrics.add(new Metric("血氧", spo2Value, "%",
                R.drawable.ic_sparkle, R.color.care_purple, R.color.care_lavender, spo2Time));
        if (capsHrv) {
            metrics.add(new Metric("HRV", hrvValue, "ms",
                    R.drawable.ic_settings, R.color.care_purple, R.color.care_lavender, hrvTime));
        }
        if (capsTemp) {
            metrics.add(new Metric("体温", temperatureValue, "℃",
                    R.drawable.ic_heart, R.color.care_orange, R.color.care_peach, temperatureTime));
        }
        if (capsStress) {
            metrics.add(new Metric("压力", stressValue, "分",
                    R.drawable.ic_shield, R.color.care_orange, R.color.care_peach, stressTime));
        }
        metrics.add(new Metric("睡眠", sleep, "", R.drawable.ic_folder_heart,
                R.color.care_purple, R.color.care_lavender, sleepTime, sleepExtra));
        metrics.add(new Metric("步数", steps, "步", R.drawable.ic_watch,
                R.color.care_green, R.color.care_mint, stepsTime));
        metrics.add(new Metric("卡路里", kcalValue, "kcal",
                R.drawable.ic_sparkle, R.color.care_orange, R.color.care_peach, kcalTime));
        metrics.add(new Metric("距离", distanceValue, "km",
                R.drawable.ic_watch, R.color.care_green, R.color.care_mint, distanceTime));

        java.util.List<AnomalyNotifier.Anomaly> anomalies = AnomalyNotifier.fromSummary(data);
        java.util.Set<String> abnormalMetrics = new java.util.HashSet<>();
        for (AnomalyNotifier.Anomaly a : anomalies) abnormalMetrics.add(a.metric);
        grid.removeAllViews();
        int any = 0;
        for (Metric m : metrics) if (!"--".equals(m.value)) any++;
        // 2026-12-11：标准模式改 4 列紧凑网格（参考 B2B 运营后台的信息密度），
        // 单格高度从 ~110dp 降到 ~62dp，首屏能多露出两个栏目；
        // 长辈模式保持 2 列大字号不变（ElderMode 的可读性优先于密度）。
        // 窄屏（<380dp）降为 3 列：360dp 机器上 4 列每格仅 ~58dp，"116/84 mmHg" 会放不下。
        boolean compact = !ElderMode.isEnabled(requireContext());
        int widthDp = getResources().getConfiguration().screenWidthDp;
        int columns = compact ? (widthDp >= 380 ? 4 : 3) : 2;
        int rows = (metrics.size() + columns - 1) / columns;
        for (int r = 0; r < rows; r++) {
            LinearLayout rowView = NativeUi.row(requireContext());
            LinearLayout.LayoutParams rowLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            if (r > 0) rowLp.topMargin = NativeUi.dp(requireContext(), compact ? 6 : 8);
            for (int c = 0; c < columns; c++) {
                int idx = r * columns + c;
                boolean abnormal = idx < metrics.size()
                        && abnormalMetrics.contains(metricKeyForLabel(metrics.get(idx).label));
                View cell = idx < metrics.size()
                        ? (compact ? buildCompactMetricCell(metrics.get(idx), abnormal)
                        : buildMetricCell(metrics.get(idx), abnormal))
                        : new View(requireContext());
                LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                        0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
                if (c > 0) lp.leftMargin = NativeUi.dp(requireContext(), compact ? 6 : 8);
                rowView.addView(cell, lp);
            }
            grid.addView(rowView, rowLp);
        }
        renderMetricsStatusChips(root, data);
        renderMetricAnomalyRows(root, anomalies);
        renderBaselineEntry(root, data);
        renderWearableStaleBanner(root);
        if (updated != null) {
            if (recentCount > 0) {
                updated.setText(getString(R.string.fb_partial_recent_hint));
            } else {
                updated.setText(any > 0 ? WearableFreshness.updatedLabel(requireContext(), data)
                        : getString(R.string.home_waiting_sync));
            }
        }
        updateRingBattery(root);
        if (hint != null) {
            hint.setText(getString(R.string.home_metrics_hint));
            hint.setVisibility(any > 0 ? View.GONE : View.VISIBLE);
        }
        // 光电估算口径说明（只加一次）：避免把智能穿戴设备趋势值当成临床测量值。
        ViewGroup gridParent = (ViewGroup) grid.getParent();
        if (gridParent != null && gridParent.findViewWithTag("home_metrics_caveat") == null) {
            boolean elderCaveat = ElderMode.isEnabled(requireContext());
            TextView caveat = NativeUi.text(requireContext(),
                    elderCaveat ? "设备数据仅供参考，临床测量优先。"
                            : (band ? "手环数据为光电估算，血氧仅作趋势参考，临床测量优先。"
                            : "智能穿戴设备/手环为光电估算，血压、血氧、HRV 仅作趋势参考，临床测量优先。"), 9, NativeUi.color(requireContext(), R.color.care_muted), false);
            caveat.setTag("home_metrics_caveat");
            LinearLayout.LayoutParams caveatLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            caveatLp.topMargin = NativeUi.dp(requireContext(), 8);
            gridParent.addView(caveat, caveatLp);
        }
        renderExtraMetrics(data, gridParent);
    }

    /**
     * 把额外指标（MET/心电图/生理期等）直接填进主指标网格最后一行的空位，
     * 不再显示「更多健康指标数据」折叠头。
     */
    private void renderExtraMetrics(JSONObject data, ViewGroup parent) {
        try {
            if (parent == null) return;
            View old = parent.findViewWithTag("home_extra_metrics");
            if (old != null) parent.removeView(old);
            JSONObject types = data == null ? null : data.optJSONObject("types");
            boolean band = WearableProfiles.isBandDevice(requireContext());
            java.util.Set<String> known = new java.util.HashSet<>(java.util.Arrays.asList(
                    "heart_rate", "blood_pressure", "spo2", "hrv", "temperature",
                    "stress", "sleep", "steps", "active_energy", "distance"));
            java.util.List<String[]> cards = new java.util.ArrayList<>();
            if (types != null) {
                java.util.Iterator<String> keys = types.keys();
                while (keys.hasNext()) {
                    String type = keys.next();
                    if (known.contains(type)) continue;
                    if (band && !WearableProfiles.supports(requireContext(), type)) continue;
                    JSONObject item = types.optJSONObject(type);
                    if (item == null) continue;
                    double value = item.optDouble("value", item.optDouble("latest", 0));
                    if (value == 0) continue;
                    cards.add(new String[]{type, extraLabel(type),
                            formatExtraValue(type, value), extraUnit(type),
                            metricTime(types, type)});
                }
            }
            if (!band && WearableProfiles.supports(requireContext(), "ecg")) {
                cards.add(new String[]{"ecg_button", "心电图", "可测量", "", "点击去测试"});
            }
            if (RingCapabilities.hasFunction("women")) {
                cards.add(new String[]{"women_button", "生理期", "查看", "", "记录周期"});
            }
            if (cards.isEmpty()) return;

            View gridView = parent.findViewById(R.id.homeMetricsGrid);
            if (!(gridView instanceof LinearLayout)) return;
            LinearLayout grid = (LinearLayout) gridView;
            int cardIndex = 0;
            for (int r = 0; r < grid.getChildCount() && cardIndex < cards.size(); r++) {
                View rowView = grid.getChildAt(r);
                if (!(rowView instanceof LinearLayout)) continue;
                LinearLayout row = (LinearLayout) rowView;
                for (int c = 0; c < row.getChildCount() && cardIndex < cards.size(); c++) {
                    View child = row.getChildAt(c);
                    if (child == null || child.getClass() != View.class) continue;
                    LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                            0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
                    if (c > 0) lp.leftMargin = NativeUi.dp(requireContext(), 6);
                    row.removeViewAt(c);
                    row.addView(buildExtraCard(cards.get(cardIndex)), c, lp);
                    cardIndex++;
                }
            }
        } catch (Throwable ignored) {
        }
    }

    /** 额外指标卡：与相邻 4 列紧凑指标卡同尺寸/同字号，避免竖排换行。 */
    private View buildExtraCard(String[] card) {
        Context ctx = requireContext();
        String type = card[0];
        LinearLayout cell = NativeUi.column(ctx);
        cell.setBackgroundResource(R.drawable.bg_metric);
        cell.setClickable(true);
        cell.setOnClickListener(v -> openExtraCard(type, card[1], card[3]));
        int pad = NativeUi.dp(ctx, 9);
        cell.setPadding(pad, NativeUi.dp(ctx, 8), pad, NativeUi.dp(ctx, 8));

        LinearLayout head = NativeUi.row(ctx);
        head.setGravity(android.view.Gravity.CENTER_VERTICAL);
        View dot = new View(ctx);
        dot.setBackground(NativeUi.rounded(ctx, NativeUi.color(ctx, R.color.care_green), 3));
        head.addView(dot, new LinearLayout.LayoutParams(NativeUi.dp(ctx, 6), NativeUi.dp(ctx, 6)));
        TextView label = NativeUi.text(ctx, card[1], 10,
                NativeUi.color(ctx, R.color.care_sub), false);
        label.setSingleLine(true);
        label.setEllipsize(android.text.TextUtils.TruncateAt.END);
        LinearLayout.LayoutParams labelLp = new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        labelLp.leftMargin = NativeUi.dp(ctx, 4);
        head.addView(label, labelLp);
        cell.addView(head);

        LinearLayout valueRow = NativeUi.row(ctx);
        valueRow.setGravity(android.view.Gravity.BOTTOM);
        TextView value = NativeUi.text(ctx, card[2], 16,
                NativeUi.color(ctx, R.color.care_ink), true);
        value.setSingleLine(true);
        value.setEllipsize(android.text.TextUtils.TruncateAt.END);
        valueRow.addView(value, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        if (card[3] != null && !card[3].isEmpty()) {
            LinearLayout.LayoutParams unitLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            unitLp.leftMargin = NativeUi.dp(ctx, 2);
            valueRow.addView(NativeUi.text(ctx, card[3], 9,
                    NativeUi.color(ctx, R.color.care_muted), false), unitLp);
        }
        LinearLayout.LayoutParams valueLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        valueLp.topMargin = NativeUi.dp(ctx, 4);
        cell.addView(valueRow, valueLp);
        return cell;
    }

    private void openExtraCard(String type, String label, String unit) {
        if ("ecg_button".equals(type)) {
            startActivity(new android.content.Intent(requireContext(), EcgMeasureActivity.class));
            return;
        }
        if ("women_button".equals(type)) {
            startActivity(new android.content.Intent(requireContext(), WomenHealthActivity.class));
            return;
        }
        android.content.Intent intent = new android.content.Intent(requireContext(), ExtraMetricDetailActivity.class);
        intent.putExtra(ExtraMetricDetailActivity.EXTRA_TYPE, type);
        intent.putExtra(ExtraMetricDetailActivity.EXTRA_LABEL, label);
        intent.putExtra(ExtraMetricDetailActivity.EXTRA_UNIT, unit);
        startActivity(intent);
    }

    private int extraIcon(String type) {
        switch (type) {
            case "ecg_button": return R.drawable.ic_heart;
            case "women_button": return R.drawable.ic_moon;
            case "glucose": return R.drawable.ic_leaf_small;
            case "met": return R.drawable.ic_sparkle;
            default: return R.drawable.ic_watch;
        }
    }

    private String extraLabel(String type) {
        switch (type) {
            case "met": return "梅脱 MET";
            case "glucose": return "血糖";
            case "eda": return "皮电 EDA";
            case "body_fat": return "体脂率";
            case "muscle_mass": return "肌肉量";
            case "body_water": return "体水分";
            case "bone_mass": return "骨量";
            case "protein": return "蛋白质";
            case "respiratory_rate": return "呼吸率";
            case "sleep_apnea": return "睡眠呼吸暂停";
            case "ecg": return "心电记录";
            default: return type;
        }
    }

    private String extraUnit(String type) {
        switch (type) {
            case "met": return "MET";
            case "glucose": return "mmol/L";
            case "eda": return "µS";
            case "body_fat": case "body_water": return "%";
            case "muscle_mass": case "bone_mass": case "protein": return "kg";
            case "respiratory_rate": return "次/分";
            case "sleep_apnea": return "次";
            default: return "";
        }
    }

    private String formatExtraValue(String type, double value) {
        if ("body_fat".equals(type) || "body_water".equals(type)
                || "muscle_mass".equals(type) || "bone_mass".equals(type)
                || "protein".equals(type) || "glucose".equals(type) || "eda".equals(type)) {
            return String.format(Locale.CHINA, "%.1f", value);
        }
        if ("met".equals(type)) return String.format(Locale.CHINA, "%.1f", value);
        return String.format(Locale.CHINA, "%.0f", value);
    }

    /** 按本地"今天"汇总明细里的累计型指标；没有明细返回 ""。 */
    private static String localDaySumText(JSONObject metrics, String type, int decimals) {
        JSONArray items = metrics == null ? null : metrics.optJSONArray("items");
        if (items == null) return "";
        java.time.LocalDate today = java.time.LocalDate.now();
        double sum = 0;
        boolean any = false;
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null || !type.equals(item.optString("metric_type", ""))) continue;
            long millis = WearableFreshness.toMillis(item.optString("start_at", ""));
            if (millis <= 0) continue;
            java.time.LocalDate date = java.time.Instant.ofEpochMilli(millis)
                    .atZone(java.time.ZoneId.systemDefault()).toLocalDate();
            if (!today.equals(date)) continue;
            sum += item.optDouble("value", 0);
            any = true;
        }
        if (!any) return "";
        return decimals <= 0
                ? String.format(Locale.CHINA, "%,.0f", sum)
                : String.format(Locale.CHINA, "%." + decimals + "f", sum);
    }

    private static final class Metric {
        final String label;
        final String value;
        final String unit;
        final int icon;
        final int tint;
        final int bg;
        final String time;
        /** 附加说明（如睡眠的"深睡/浅睡"value_text）；可空。 */
        final String extra;

        Metric(String label, String value, String unit, int icon, int tint, int bg) {
            this(label, value, unit, icon, tint, bg, "", "");
        }

        Metric(String label, String value, String unit, int icon, int tint, int bg, String time) {
            this(label, value, unit, icon, tint, bg, time, "");
        }

        Metric(String label, String value, String unit, int icon, int tint, int bg,
               String time, String extra) {
            this.label = label;
            this.value = value;
            this.unit = unit;
            this.icon = icon;
            this.tint = tint;
            this.bg = bg;
            this.time = time;
            this.extra = extra;
        }
    }

    /** 取后端 types[type].latest_at 并格式化为本地时间。 */
    private static String metricTime(JSONObject types, String type) {
        if (types == null) return "";
        JSONObject item = types.optJSONObject(type);
        return item == null ? "" : WearableFreshness.formatIso(item.optString("latest_at", ""));
    }

    /** 服务端 UTC naive/带时区时间 → epoch ms（失败返回 0）。 */
    private static long parseServerUtcMs(String raw) {
        if (raw == null || raw.trim().isEmpty()) return 0;
        String value = raw.trim();
        try {
            return java.time.OffsetDateTime.parse(value).toInstant().toEpochMilli();
        } catch (Throwable ignored) {
        }
        try {
            return java.time.LocalDateTime.parse(value)
                    .toInstant(java.time.ZoneOffset.UTC).toEpochMilli();
        } catch (Throwable ignored) {
        }
        return 0;
    }

    private View buildMetricCell(Metric m) {
        return buildMetricCell(m, false);
    }

    private View buildMetricCell(Metric m, boolean abnormal) {
        Context ctx = requireContext();
        LinearLayout cell = new LinearLayout(ctx);
        cell.setOrientation(LinearLayout.VERTICAL);
        cell.setBackgroundResource(R.drawable.bg_metric);
        String metricKey = metricKeyForLabel(m.label);
        if (!metricKey.isEmpty()) {
            cell.setClickable(true);
            cell.setOnClickListener(v -> {
                Intent intent = new Intent(requireContext(), MetricDetailActivity.class);
                intent.putExtra(MetricDetailActivity.EXTRA_METRIC, metricKey);
                startActivity(intent);
            });
        }
        int pad = NativeUi.dp(ctx, 12);
        cell.setPadding(pad, pad, pad, pad);
        LinearLayout head = NativeUi.row(ctx);
        head.addView(NativeUi.iconCircle(ctx, m.icon, m.tint, m.bg),
                new LinearLayout.LayoutParams(NativeUi.dp(ctx, 28), NativeUi.dp(ctx, 28)));
        LinearLayout.LayoutParams labelLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        labelLp.leftMargin = NativeUi.dp(ctx, 8);
        head.addView(NativeUi.text(ctx, m.label, 10,
                NativeUi.color(ctx, R.color.care_sub), false), labelLp);
        cell.addView(head);
        LinearLayout valueRow = NativeUi.row(ctx);
        LinearLayout.LayoutParams valueLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        valueLp.topMargin = NativeUi.dp(ctx, 8);
        valueRow.addView(NativeUi.text(ctx, m.value, 18,
                NativeUi.color(ctx, abnormal ? R.color.care_hermes_orange : R.color.care_ink), true));
        if (m.unit != null && !m.unit.isEmpty()) {
            LinearLayout.LayoutParams unitLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            unitLp.leftMargin = NativeUi.dp(ctx, 3);
            valueRow.addView(NativeUi.text(ctx, m.unit, 9,
                    NativeUi.color(ctx, R.color.care_muted), false), unitLp);
        }
        cell.addView(valueRow, valueLp);
        if (m.extra != null && !m.extra.isEmpty()) {
            LinearLayout.LayoutParams extraLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            extraLp.topMargin = NativeUi.dp(ctx, 2);
            cell.addView(NativeUi.text(ctx, m.extra, 9, NativeUi.color(ctx, R.color.care_muted), false), extraLp);
        }
        if (m.time != null && !m.time.isEmpty()) {
            LinearLayout.LayoutParams timeLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            timeLp.topMargin = NativeUi.dp(ctx, 3);
            cell.addView(NativeUi.text(ctx, m.time, 9, NativeUi.color(ctx, R.color.care_muted), false), timeLp);
        }
        return cell;
    }

    /**
     * 首页健康数据卡的「状态 chip 行」：连接 / 同步新鲜度 / 数据性质。
     *
     * <p>对应参考设计顶部那排「App 同步 · 小程序 · WiFi 网关」——让用户一眼知道数据从哪来、
     * 新不新。原先电量和更新时间挤在标题右侧，长辈模式放大字号后会把标题挤没
     * （见 524-533 行的历史补丁），拆成独立一行后两个问题一起解决。
     * 长辈模式不插入 chip 行，保持原有标题布局。
     */
    private void renderMetricsStatusChips(View root, JSONObject data) {
        try {
            LinearLayout grid = root.findViewById(R.id.homeMetricsGrid);
            if (grid == null || !(grid.getParent() instanceof LinearLayout)) return;
            LinearLayout parent = (LinearLayout) grid.getParent();
            View old = parent.findViewWithTag("home_metrics_chips");
            if (old != null) parent.removeView(old);
            if (ElderMode.isEnabled(requireContext())) return;

            RingDeviceStore store = new RingDeviceStore(requireContext());
            boolean bound = store.isBound();
            boolean connected = bound && RingConnectionState.isConnected();

            LinearLayout chips = NativeUi.row(requireContext());
            chips.setGravity(android.view.Gravity.CENTER_VERTICAL);
            // 注意：tag 必须挂在直接子 View（scroller）上；挂在 chips 上会导致
            // parent.findViewWithTag 找不到直接子节点，每次刷新重复叠加一排状态胶囊。
            chips.addView(metricsChip(connected ? getString(R.string.home_chip_connected)
                            : (bound ? getString(R.string.home_chip_disconnected)
                            : getString(R.string.home_chip_unbound)),
                    connected ? NativeUi.color(requireContext(), R.color.care_green)
                            : NativeUi.color(requireContext(), R.color.care_muted)));

            // 设备本地没有同步记录时，用后端 summary 的 latest_at 兜底，避免永远显示"未同步"。
            long at = store.lastSyncAt();
            if (at <= 0 && data != null) {
                JSONObject types = data.optJSONObject("types");
                if (types != null) {
                    java.util.Iterator<String> keys = types.keys();
                    while (keys.hasNext()) {
                        JSONObject item = types.optJSONObject(keys.next());
                        if (item == null) continue;
                        at = Math.max(at, parseServerUtcMs(item.optString("latest_at", "")));
                    }
                }
            }
            String syncText = at > 0
                    ? getString(R.string.home_chip_sync, WearableFreshness.updatedLabel(at))
                    : getString(R.string.home_chip_sync, getString(R.string.home_chip_never));
            // 硬规则：前端穿戴数据不得超过 5 分钟。超过就必须显式标为过期，
            // 不能让「同步 更新于 19:06」在 23:53 看起来像正常（2026-12-12 用户反馈）。
            int syncColor = NativeUi.color(requireContext(),
                    at > 0 ? R.color.care_purple : R.color.care_muted);
            if (WearableFreshness.isStale(at)) {
                long ageMin = WearableFreshness.ageMinutes(at);
                syncText = getString(R.string.home_chip_stale, ageMin / 60 > 0
                        ? (ageMin / 60) + "h" + (ageMin % 60) + "m"
                        : ageMin + "m");
                syncColor = NativeUi.color(requireContext(), R.color.care_hermes_orange);
            } else if (at > 0 && !WearableFreshness.isFresh(at)) {
                syncColor = NativeUi.color(requireContext(), R.color.care_hermes_orange);
            }
            addChipWithGap(chips, metricsChip(syncText, syncColor));
            addChipWithGap(chips, metricsChip(getString(R.string.home_chip_optical),
                    NativeUi.color(requireContext(), R.color.care_muted)));

            // 小屏可能放不下三个 chip：套一层横向滚动，避免被裁掉。
            android.widget.HorizontalScrollView scroller =
                    new android.widget.HorizontalScrollView(requireContext());
            scroller.setHorizontalScrollBarEnabled(false);
            scroller.setTag("home_metrics_chips");
            scroller.addView(chips);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = NativeUi.dp(requireContext(), 8);
            parent.addView(scroller, parent.indexOfChild(grid), lp);

            // 标准模式下新鲜度由 chips 承担，隐藏标题行里的旧「更新于 xx」，
            // 否则同一张卡会同时显示两个时间（实测：更新于 08:35 与 同步 更新于 09:03）。
            TextView legacyUpdated = root.findViewById(R.id.tvMetricsUpdated);
            if (legacyUpdated != null) legacyUpdated.setVisibility(View.GONE);
        } catch (Throwable ignored) {
        }
    }

    /**
     * 穿戴数据过期横幅（2026-12-12 用户强制要求）。
     *
     * <p>事故现场：23:53 首页仍显示「同步 更新于 19:06」与「电量 81%」，
     * 而设备从 16:43 起就没有任何上报。用户看不到任何异常提示，以为一切正常。
     *
     * <p>硬规则是「前端数据不得超过 5 分钟」，所以只要超过阈值就必须在卡片里
     * 明确告诉用户「数据已过期 + 设备可能没电/断开」，不能只留一行旧时间。
     */
    private void renderWearableStaleBanner(View root) {
        try {
            LinearLayout grid = root.findViewById(R.id.homeMetricsGrid);
            if (grid == null || !(grid.getParent() instanceof LinearLayout)) return;
            LinearLayout parent = (LinearLayout) grid.getParent();
            View old = parent.findViewWithTag("home_wearable_stale");
            if (old != null) parent.removeView(old);

            RingDeviceStore store = new RingDeviceStore(requireContext());
            if (!store.isBound()) return;
            long at = store.lastSyncAt();
            // 5 分钟内视为正常，不打扰用户。
            if (at > 0 && WearableFreshness.isFresh(at)) return;

            long ageMin = WearableFreshness.ageMinutes(at);
            String text;
            if (at <= 0) {
                text = getString(R.string.wearable_stale_never);
            } else if (ageMin >= 60) {
                text = getString(R.string.wearable_stale_hours, ageMin / 60);
            } else {
                text = getString(R.string.wearable_stale_minutes, Math.max(1, ageMin));
            }
            // 若最近确实在反复失败，把原因也带上，避免用户以为是 App 卡了。
            long failAt = store.lastFailAt();
            if (failAt > 0 && WearableFreshness.ageMinutes(failAt) < 60) {
                String why = store.lastFailWhy();
                if (why != null && !why.isEmpty()) {
                    text = text + "\n" + why;
                }
            }

            LinearLayout box = NativeUi.row(requireContext());
            box.setGravity(android.view.Gravity.CENTER_VERTICAL);
            box.setTag("home_wearable_stale");
            box.setBackground(NativeUi.rounded(requireContext(),
                    NativeUi.color(requireContext(), R.color.care_peach), 12));
            box.setPadding(NativeUi.dp(requireContext(), 10), NativeUi.dp(requireContext(), 8),
                    NativeUi.dp(requireContext(), 10), NativeUi.dp(requireContext(), 8));
            TextView tv = NativeUi.text(requireContext(), "⚠ " + text, 10,
                    NativeUi.color(requireContext(), R.color.care_hermes_orange), false);
            box.addView(tv, new LinearLayout.LayoutParams(0,
                    ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
            TextView action = NativeUi.text(requireContext(),
                    getString(R.string.wearable_stale_action), 10,
                    NativeUi.color(requireContext(), R.color.care_purple_deep), true);
            box.addView(action);
            box.setClickable(true);
            box.setOnClickListener(v -> {
                // 立即强制同步一次，不做 5 分钟门控（用户主动点就是要最新）。
                // 2026-12-12：点完必须有反馈——旧实现点下去可能只打一条日志，
                // 用户以为按钮坏了。这里先改文案为「同步中…」再触发。
                if (action.getText() != null
                        && !getString(R.string.wearable_stale_action).contentEquals(action.getText())) {
                    return;
                }
                action.setText(R.string.wearable_sync_running);
                tv.setText("⏳ " + getString(R.string.wearable_sync_running));
                // 用户主动点「立即同步」= 明确的唤醒意图，清掉失败退避再重连
                // （WEAR-008：设备休眠时第一次必然 code=-1，不清退避会被自己挡住）。
                RingAutoSync.resetBackoffForWake();
                RingAutoSync.maybeSync(requireContext(), true);
                // 15 秒内没收到成功广播，就把按钮恢复到可再点的状态并提示可能的原因。
                pollHandler.postDelayed(() -> {
                    View current = getView();
                    if (current != null) renderWearableStaleBanner(current);
                }, 15_000L);
            });

            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = NativeUi.dp(requireContext(), 8);
            // 插到 chip 行下方（chip 行是 grid 的前一个兄弟），再退一格保证顺序稳定。
            int index = parent.indexOfChild(grid);
            parent.addView(box, Math.max(0, index), lp);
        } catch (Throwable ignored) {
        }
    }

    private void addChipWithGap(LinearLayout row, View chip) {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.leftMargin = NativeUi.dp(requireContext(), 6);
        row.addView(chip, lp);
    }

    /** 圆角小胶囊：左侧状态点 + 9sp 文本。 */
    private View metricsChip(String text, int dotColor) {
        Context ctx = requireContext();
        LinearLayout chip = NativeUi.row(ctx);
        chip.setGravity(android.view.Gravity.CENTER_VERTICAL);
        chip.setBackground(NativeUi.rounded(ctx, NativeUi.color(ctx, R.color.care_lavender), 10));
        chip.setPadding(NativeUi.dp(ctx, 8), NativeUi.dp(ctx, 3),
                NativeUi.dp(ctx, 8), NativeUi.dp(ctx, 3));
        View dot = new View(ctx);
        dot.setBackground(NativeUi.rounded(ctx, dotColor, 3));
        chip.addView(dot, new LinearLayout.LayoutParams(NativeUi.dp(ctx, 5), NativeUi.dp(ctx, 5)));
        TextView label = NativeUi.text(ctx, text, 9, NativeUi.color(ctx, R.color.care_sub), false);
        label.setSingleLine(true);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.leftMargin = NativeUi.dp(ctx, 4);
        chip.addView(label, lp);
        return chip;
    }

    /**
     * 异常汇总行：把 {@link AnomalyNotifier} 已算出的异常内联到卡片底部（最多 2 条）。
     *
     * <p>对应参考设计的「指标待复核 / 数据中断」。有异常才出现，无异常不占位。
     * 点击进入对应指标详情页；只做展示与跳转，不做任何自动干预（合规边界）。
     */
    private void renderMetricAnomalyRows(View root, java.util.List<AnomalyNotifier.Anomaly> anomalies) {
        try {
            LinearLayout grid = root.findViewById(R.id.homeMetricsGrid);
            if (grid == null || !(grid.getParent() instanceof LinearLayout)) return;
            LinearLayout parent = (LinearLayout) grid.getParent();
            View old = parent.findViewWithTag("home_metrics_anomaly");
            if (old != null) parent.removeView(old);
            if (anomalies == null || anomalies.isEmpty()) return;

            LinearLayout box = NativeUi.column(requireContext());
            box.setTag("home_metrics_anomaly");
            int shown = Math.min(2, anomalies.size());
            for (int i = 0; i < shown; i++) {
                AnomalyNotifier.Anomaly a = anomalies.get(i);
                // AnomalyNotifier 的 label 是中文硬编码（它同时用于通知栏），
                // 展示到首页前先过一遍运行期词典，避免外语界面里冒中文。
                String label = UiTranslator.tr(requireContext(),
                        a.label == null ? "" : a.label);
                box.addView(anomalyRow(
                        getString(R.string.home_anomaly_line, label,
                                a.valueText == null ? "" : a.valueText), a.metric),
                        i == 0 ? marginLp(0) : marginLp(6));
            }
            if (anomalies.size() > shown) {
                box.addView(NativeUi.text(requireContext(),
                        getString(R.string.home_anomaly_more, anomalies.size() - shown), 9,
                        NativeUi.color(requireContext(), R.color.care_muted), false), marginLp(4));
            }
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = NativeUi.dp(requireContext(), 8);
            parent.addView(box, parent.indexOfChild(grid) + 1, lp);
        } catch (Throwable ignored) {
        }
    }

    /**
     * 个人基线趋势卡（P1，2026-12-11）：默认展开，可点标题行收起。
     *
     * <p>指标选择：优先取 {@link AnomalyNotifier} 已判出的异常项（血压 / 心率）；
     * 没有异常时取设备支持的首选指标（血压优先，其次心率）。
     * 只在标准模式展示，长辈模式保持原有布局。
     *
     * <p>日序列请求做了内存缓存（{@code baselineCache}）：默认展开后首次渲染拉一次，
     * 之后的 5 分钟轮询、回前台重渲染都复用缓存；只有收起再展开且指标变化时才重新请求，
     * 避免把日序列接口打成高频接口。
     */
    private void renderBaselineEntry(View root, JSONObject data) {
        try {
            LinearLayout grid = root.findViewById(R.id.homeMetricsGrid);
            if (grid == null || !(grid.getParent() instanceof LinearLayout)) return;
            LinearLayout parent = (LinearLayout) grid.getParent();
            View old = parent.findViewWithTag("home_baseline_entry");
            if (old != null) parent.removeView(old);
            if (ElderMode.isEnabled(requireContext())) return;

            final String metric = pickBaselineMetric(data);
            if (metric == null) return;
            final String metricLabel = UiTranslator.tr(requireContext(),
                    "blood_pressure".equals(metric) ? "血压" : "心率");

            LinearLayout box = NativeUi.column(requireContext());
            box.setTag("home_baseline_entry");

            final LinearLayout body = NativeUi.column(requireContext());
            final TextView toggle = NativeUi.text(requireContext(),
                    baselineExpanded ? getString(R.string.home_baseline_collapse)
                            : getString(R.string.home_baseline_expand),
                    10, NativeUi.color(requireContext(), R.color.care_purple_deep), true);

            LinearLayout header = NativeUi.row(requireContext());
            header.setGravity(android.view.Gravity.CENTER_VERTICAL);
            header.setBackground(NativeUi.rounded(requireContext(),
                    NativeUi.color(requireContext(), R.color.care_lavender), 14));
            header.setPadding(dp(12), dp(9), dp(10), dp(9));
            TextView title = NativeUi.text(requireContext(),
                    getString(R.string.home_baseline_title, metricLabel), 11,
                    NativeUi.color(requireContext(), R.color.care_ink), true);
            header.addView(title, new LinearLayout.LayoutParams(0,
                    ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
            header.addView(toggle);
            box.addView(header);
            box.addView(body, marginLp(0));
            body.setVisibility(baselineExpanded ? View.VISIBLE : View.GONE);
            if (baselineExpanded) ensureBaselineBody(body, metric);

            header.setOnClickListener(v -> {
                baselineExpanded = !baselineExpanded;
                body.setVisibility(baselineExpanded ? View.VISIBLE : View.GONE);
                toggle.setText(baselineExpanded
                        ? getString(R.string.home_baseline_collapse)
                        : getString(R.string.home_baseline_expand));
                if (baselineExpanded) ensureBaselineBody(body, metric);
            });

            int index = parent.indexOfChild(grid) + 1;
            View anomalyBox = parent.findViewWithTag("home_metrics_anomaly");
            if (anomalyBox != null && anomalyBox.getParent() == parent) {
                index = parent.indexOfChild(anomalyBox) + 1;
            }
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = dp(8);
            parent.addView(box, index, lp);
        } catch (Throwable ignored) {
        }
    }

    /** 基线卡要画哪个指标：先看异常，再看设备能力。 */
    private String pickBaselineMetric(JSONObject data) {
        for (AnomalyNotifier.Anomaly a : AnomalyNotifier.fromSummary(data)) {
            if ("blood_pressure".equals(a.metric) || "heart_rate".equals(a.metric)) {
                return a.metric;
            }
        }
        return WearableProfiles.supports(requireContext(), "blood_pressure")
                ? "blood_pressure" : "heart_rate";
    }

    /** 有缓存就直接画，否则先占位再拉日序列。 */
    private void ensureBaselineBody(final LinearLayout body, final String metric) {
        if (metric.equals(baselineCacheMetric) && baselineCache != null) {
            renderBaselineBody(body, baselineCache, metric);
            return;
        }
        body.removeAllViews();
        body.addView(NativeUi.text(requireContext(), getString(R.string.home_baseline_loading), 9,
                NativeUi.color(requireContext(), R.color.care_muted), false), marginLp(8));
        String memberId = new SessionStore(requireContext()).memberId();
        if (memberId == null || memberId.isEmpty()) {
            body.removeAllViews();
            return;
        }
        String url = "/api/v1/members/" + memberId + "/wearables/daily?metric_type="
                + android.net.Uri.encode(metric) + "&days=14";
        new ApiClient(requireContext()).get(url, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                baselineCache = data;
                baselineCacheMetric = metric;
                renderBaselineBody(body, data, metric);
            }

            @Override
            public void onError(String message) {
                body.removeAllViews();
                body.addView(NativeUi.text(requireContext(),
                        getString(R.string.home_baseline_empty), 9,
                        NativeUi.color(requireContext(), R.color.care_muted), false), marginLp(8));
            }
        });
    }

    private void renderBaselineBody(LinearLayout body, JSONObject data, String metric) {
        body.removeAllViews();
        JSONArray series = data == null ? null : data.optJSONArray("series");
        java.util.List<Float> values = new java.util.ArrayList<>();
        java.util.List<String> dates = new java.util.ArrayList<>();
        if (series != null) {
            for (int i = 0; i < series.length(); i++) {
                JSONObject item = series.optJSONObject(i);
                if (item == null) continue;
                double v = item.optDouble("value", Double.NaN);
                if (!Double.isNaN(v) && v > 0) {
                    values.add((float) v);
                    // 后端 series 每项带 date（yyyy-MM-dd），折线横轴需要它。
                    dates.add(item.optString("date", ""));
                }
            }
        }
        // 少于 3 个点画不出趋势，直接提示，不画"假基线"。
        if (values.size() < 3) {
            body.addView(NativeUi.text(requireContext(), getString(R.string.home_baseline_empty), 9,
                    NativeUi.color(requireContext(), R.color.care_muted), false), marginLp(8));
            return;
        }
        float[] arr = new float[values.size()];
        for (int i = 0; i < arr.length; i++) arr[i] = values.get(i);
        // 血压基线图与上方指标卡必须同一校准口径，不能一张校准一张原始。
        if ("blood_pressure".equals(metric)) {
            BpCalibrationStore calibration = new BpCalibrationStore(requireContext());
            if (calibration.hasCalibration()) {
                for (int i = 0; i < arr.length; i++) {
                    arr[i] = calibration.calibratedSys(Math.round(arr[i]));
                }
            }
        }
        float baseline = median(arr);
        float threshold = "blood_pressure".equals(metric) ? 140f : 110f;

        BaselineSparkView spark = new BaselineSparkView(requireContext());
        spark.setColors(NativeUi.color(requireContext(), R.color.care_purple),
                NativeUi.color(requireContext(), R.color.care_lavender),
                NativeUi.color(requireContext(), R.color.care_hermes_orange),
                NativeUi.color(requireContext(), R.color.care_purple_deep));
        // 传阈值文案：阈值离数据太远时控件会贴顶画并标注 "140"
        spark.setData(arr, baseline, threshold, whole(threshold));
        spark.setDates(dates.toArray(new String[0]));
        spark.setDateColor(NativeUi.color(requireContext(), R.color.care_muted));
        LinearLayout.LayoutParams sparkLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(110));
        sparkLp.topMargin = dp(8);
        body.addView(spark, sparkLp);

        LinearLayout stats = NativeUi.row(requireContext());
        stats.setGravity(android.view.Gravity.CENTER_VERTICAL);
        stats.addView(NativeUi.text(requireContext(),
                getString(R.string.home_baseline_stat_baseline, whole(baseline)), 9,
                NativeUi.color(requireContext(), R.color.care_purple_deep), true));
        LinearLayout.LayoutParams gap = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        gap.leftMargin = dp(10);
        stats.addView(NativeUi.text(requireContext(),
                getString(R.string.home_baseline_stat_latest, whole(arr[arr.length - 1])), 9,
                NativeUi.color(requireContext(), R.color.care_ink), false), gap);
        LinearLayout.LayoutParams gap2 = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        gap2.leftMargin = dp(10);
        stats.addView(NativeUi.text(requireContext(),
                getString(R.string.home_baseline_stat_threshold, whole(threshold)), 9,
                NativeUi.color(requireContext(), R.color.care_hermes_orange), false), gap2);
        LinearLayout.LayoutParams statsLp = marginLp(6);
        body.addView(stats, statsLp);

        body.addView(NativeUi.text(requireContext(), getString(R.string.home_baseline_caveat), 9,
                NativeUi.color(requireContext(), R.color.care_muted), false), marginLp(3));
    }

    private static String whole(float value) {
        return String.format(java.util.Locale.CHINA, "%.0f", value);
    }

    /** 中位数（先拷贝再排序，不改调用方数组）。 */
    private static float median(float[] source) {
        float[] copy = source.clone();
        java.util.Arrays.sort(copy);
        int n = copy.length;
        if (n == 0) return 0f;
        return n % 2 == 1 ? copy[n / 2] : (copy[n / 2 - 1] + copy[n / 2]) / 2f;
    }

    private LinearLayout.LayoutParams marginLp(int topDp) {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(requireContext(), topDp);
        return lp;
    }

    private View anomalyRow(String text, String metricKey) {
        Context ctx = requireContext();
        LinearLayout row = NativeUi.row(ctx);
        row.setGravity(android.view.Gravity.CENTER_VERTICAL);
        row.setBackground(NativeUi.rounded(ctx, NativeUi.color(ctx, R.color.care_peach), 12));
        row.setPadding(NativeUi.dp(ctx, 10), NativeUi.dp(ctx, 7),
                NativeUi.dp(ctx, 10), NativeUi.dp(ctx, 7));
        TextView tv = NativeUi.text(ctx, "⚠ " + text, 10,
                NativeUi.color(ctx, R.color.care_ink), false);
        tv.setSingleLine(true);
        tv.setEllipsize(android.text.TextUtils.TruncateAt.END);
        row.addView(tv, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        row.addView(NativeUi.text(ctx, "›", 14,
                NativeUi.color(ctx, R.color.care_hermes_orange), false));
        if (metricKey != null && !metricKey.isEmpty()) {
            row.setClickable(true);
            row.setOnClickListener(v -> {
                Intent intent = new Intent(requireContext(), MetricDetailActivity.class);
                intent.putExtra(MetricDetailActivity.EXTRA_METRIC, metricKey);
                startActivity(intent);
            });
        }
        return row;
    }

    /**
     * 标准模式（非长辈模式）的紧凑指标格：4 列用。
     *
     * <p>相比 {@link #buildMetricCell}：去掉 28dp 图标圈（信息量为 0），改用左上角 3dp 状态点；
     * 单位从"数值下一行"挪到"数值右侧小字"，省一行高度，单格 ~110dp → ~62dp。
     *
     * <p>状态点：绿=正常、橙=异常、灰=无数据。每格时间不再单独显示——
     * 顶部 {@link #renderMetricsStatusChips} 的「同步 xx」chip 统一承担新鲜度说明，
     * 单格时间在指标详情页仍完整可见。
     */
    private View buildCompactMetricCell(Metric m, boolean abnormal) {
        Context ctx = requireContext();
        LinearLayout cell = NativeUi.column(ctx);
        cell.setBackgroundResource(R.drawable.bg_metric);
        String metricKey = metricKeyForLabel(m.label);
        if (!metricKey.isEmpty()) {
            cell.setClickable(true);
            cell.setOnClickListener(v -> {
                Intent intent = new Intent(requireContext(), MetricDetailActivity.class);
                intent.putExtra(MetricDetailActivity.EXTRA_METRIC, metricKey);
                startActivity(intent);
            });
        }
        int pad = NativeUi.dp(ctx, 9);
        cell.setPadding(pad, NativeUi.dp(ctx, 8), pad, NativeUi.dp(ctx, 8));

        boolean empty = m.value == null || "--".equals(m.value.trim()) || m.value.trim().isEmpty();
        int dotColor = abnormal
                ? NativeUi.color(ctx, R.color.care_hermes_orange)
                : (empty ? NativeUi.color(ctx, R.color.care_muted)
                : NativeUi.color(ctx, R.color.care_green));

        LinearLayout head = NativeUi.row(ctx);
        head.setGravity(android.view.Gravity.CENTER_VERTICAL);
        View dot = new View(ctx);
        dot.setBackground(NativeUi.rounded(ctx, dotColor, 3));
        head.addView(dot, new LinearLayout.LayoutParams(NativeUi.dp(ctx, 6), NativeUi.dp(ctx, 6)));
        TextView labelView = NativeUi.text(ctx, m.label, 10,
                NativeUi.color(ctx, R.color.care_sub), false);
        labelView.setSingleLine(true);
        labelView.setEllipsize(android.text.TextUtils.TruncateAt.END);
        LinearLayout.LayoutParams labelLp = new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        labelLp.leftMargin = NativeUi.dp(ctx, 4);
        head.addView(labelView, labelLp);
        cell.addView(head);

        LinearLayout valueRow = NativeUi.row(ctx);
        valueRow.setGravity(android.view.Gravity.BOTTOM);
        // 长值（如血压 "152/102"）在 4 列窄格里放不下"数值+单位"：
        // 按长度分档降字号，并隐藏单位（单位在指标详情页仍完整显示）。
        // 真机实测（411dp / 4 列，格内可用 ~52dp）：17sp 只够 4 字、15sp 只够 6 字，
        // 所以 7 字以上必须降到 13sp，否则会被裁成 "152/10"。
        boolean longValue = m.value != null && m.value.trim().length() >= 6;
        int len = m.value == null ? 0 : m.value.trim().length();
        int valueSize = len >= 7 ? 13 : (longValue ? 15 : 17);
        TextView valueView = NativeUi.text(ctx, m.value, valueSize,
                NativeUi.color(ctx, abnormal ? R.color.care_hermes_orange : R.color.care_ink), true);
        valueView.setMaxLines(1);
        valueRow.addView(valueView, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        if (!longValue && m.unit != null && !m.unit.isEmpty()) {
            LinearLayout.LayoutParams unitLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            unitLp.leftMargin = NativeUi.dp(ctx, 2);
            unitLp.bottomMargin = NativeUi.dp(ctx, 2);
            valueRow.addView(NativeUi.text(ctx, m.unit, 9,
                    NativeUi.color(ctx, R.color.care_muted), false), unitLp);
        }
        LinearLayout.LayoutParams valueLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        valueLp.topMargin = NativeUi.dp(ctx, 3);
        cell.addView(valueRow, valueLp);
        return cell;
    }

    /** 首页指标卡 label → 后端 metric_type（点击进入对应详情页）。 */
    private static String metricKeyForLabel(String label) {
        if (label == null) return "";
        switch (label) {
            case "心率": return "heart_rate";
            case "血压": return "blood_pressure";
            case "血氧": return "spo2";
            case "HRV": return "hrv";
            case "体温": return "temperature";
            case "压力": return "stress";
            case "睡眠": return "sleep";
            case "步数": return "steps";
            case "卡路里": return "active_energy";
            case "距离": return "distance";
            default: return "";
        }
    }

    private String metricValue(JSONObject types, String type, String field, int decimals) {
        if (types == null) return "--";
        JSONObject item = types.optJSONObject(type);
        if (item == null) return "--";
        double value = item.optDouble(field, Double.NaN);
        if (Double.isNaN(value) || value == 0) return "--";
        if (decimals <= 0) return String.format(Locale.CHINA, "%.0f", value);
        return String.format(Locale.CHINA, "%." + decimals + "f", value);
    }

    private void openChat() {
        if (getActivity() instanceof MainActivity) {
            ((MainActivity) getActivity()).openChat();
        }
    }

    private void openCare() {
        if (getActivity() instanceof MainActivity) {
            ((MainActivity) getActivity()).openCare();
        } else if (isAdded()) {
            startActivity(new Intent(requireContext(), HealthArchiveActivity.class));
        }
    }

    private static String formatSleep(double hours) {
        int totalMinutes = (int) Math.round(hours * 60);
        return (totalMinutes / 60) + "h " + (totalMinutes % 60) + "m";
    }

    private String greeting() {
        int hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY);
        if (hour < 6) return getString(R.string.greeting_night);
        if (hour < 11) return getString(R.string.greeting_morning);
        if (hour < 14) return getString(R.string.greeting_noon);
        if (hour < 18) return getString(R.string.greeting_afternoon);
        return getString(R.string.greeting_evening);
    }

    private static android.content.SharedPreferences storePrefs(android.content.Context context) {
        return context.getApplicationContext().getSharedPreferences("home_metrics_fetch", android.content.Context.MODE_PRIVATE);
    }

    private static final int REQ_WEATHER_LOCATION = 5103;

    private void requestWeatherLocationIfNeeded() {
        if (ContextCompat.checkSelfPermission(requireContext(),
                Manifest.permission.ACCESS_COARSE_LOCATION) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(new String[]{Manifest.permission.ACCESS_COARSE_LOCATION},
                    REQ_WEATHER_LOCATION);
        }
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, @NonNull String[] permissions,
                                           @NonNull int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode == REQ_WEATHER_LOCATION && grantResults.length > 0
                && grantResults[0] == PackageManager.PERMISSION_GRANTED
                && getView() != null) {
            HomeWeather.refreshIfDue(requireContext(), getView(), true);
        }
    }
}
