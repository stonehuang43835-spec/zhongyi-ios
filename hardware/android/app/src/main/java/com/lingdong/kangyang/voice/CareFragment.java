package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.util.Log;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.List;
import java.util.Calendar;
import java.util.Date;
import java.util.Locale;

import androidx.activity.result.ActivityResultLauncher;
import androidx.activity.result.contract.ActivityResultContracts;
import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.fragment.app.Fragment;

/** 健康档案页（原生）。 */
public class CareFragment extends Fragment {
    private String careMemberId = "";
    private String pendingDocType = "exam";
    private UploadProgressDialog uploadProgress;
    /** task-25：上传/后台解析统一用爱马仕橙动态百分比。 */
    private AnalysisProgress uploadAnalysis;
    /** task-25：可穿戴数据区历史优先/加载中提示。 */
    private AnalysisProgress careProgress;
    private boolean aiOverviewLoading;
    private ServerTts overviewTts;
    private boolean overviewVoicePlaying;
    private String lastAiInterpretation = "";
    private int uploadTotal;
    private int uploadTerminal;
    private int uploadFailed;
    private final android.os.Handler progressHandler = new android.os.Handler(android.os.Looper.getMainLooper());
    private android.content.BroadcastReceiver ringSyncReceiver;
    /** 统一刷新总线接收器（2026-12-12，与首页同一机制）。 */
    private android.content.BroadcastReceiver refreshBusReceiver;
    private long lastBusRefreshAt;
    /** 「正在分析」类提示统一组件（爱马仕橙 + 动态百分比）。 */
    private AnalysisProgress overviewProgress;
    private AnalysisProgress aiOverviewProgress;
    /** 规范 V2.0：最小健康档案 / 隐私授权 / 随访复评卡片的动态视图。 */
    private TextView specValueBasic;
    private TextView specValueHistory;
    private TextView specValueMeds;
    private TextView specValueAllergy;
    private TextView specValueMetrics;
    private TextView specValuePrefs;
    private TextView specProfileCompleteness;
    /** 检验趋势与复查计划（2026-11-30）。 */
    private MaterialCardView trendCard;
    private LinearLayout trendBody;
    private TextView trendReminderStatus;
    private boolean trendLoading;

    @Override
    public void onStart() {
        super.onStart();
        // 后台智能穿戴设备同步完成后刷新档案页数据与更新时间。
        ringSyncReceiver = new android.content.BroadcastReceiver() {
            @Override public void onReceive(android.content.Context context, android.content.Intent intent) {
                if (getView() != null && !careMemberId.isEmpty()) loadHealthOverview(getView());
                loadCareWearable();
            }
        };
        androidx.core.content.ContextCompat.registerReceiver(requireContext(), ringSyncReceiver,
                new android.content.IntentFilter(RingAutoSync.ACTION_RING_SYNCED),
                androidx.core.content.ContextCompat.RECEIVER_NOT_EXPORTED);
        // 2026-12-12：档案页同样接入统一刷新总线（手动同步/后台同步都走同一入口）。
        refreshBusReceiver = new android.content.BroadcastReceiver() {
            @Override public void onReceive(android.content.Context context, android.content.Intent intent) {
                if (WearableRefreshBus.shouldSkip(lastBusRefreshAt)) return;
                lastBusRefreshAt = System.currentTimeMillis();
                if (getView() != null && !careMemberId.isEmpty()) loadHealthOverview(getView());
                loadCareWearable();
            }
        };
        androidx.core.content.ContextCompat.registerReceiver(requireContext(), refreshBusReceiver,
                new android.content.IntentFilter(WearableRefreshBus.ACTION_WEARABLE_DATA),
                androidx.core.content.ContextCompat.RECEIVER_NOT_EXPORTED);
    }

    @Override
    public void onStop() {
        if (ringSyncReceiver != null) {
            try {
                requireContext().unregisterReceiver(ringSyncReceiver);
            } catch (Throwable ignored) {
            }
            ringSyncReceiver = null;
        }
        if (refreshBusReceiver != null) {
            try {
                requireContext().unregisterReceiver(refreshBusReceiver);
            } catch (Throwable ignored) {
            }
            refreshBusReceiver = null;
        }
        super.onStop();
    }
    private final ActivityResultLauncher<String> documentPicker =
            registerForActivityResult(new ActivityResultContracts.GetMultipleContents(), this::onDocumentsPicked);

    @Nullable
    @Override
    public View onCreateView(@NonNull LayoutInflater inflater, @Nullable ViewGroup container,
                             @Nullable Bundle savedInstanceState) {
        return inflater.inflate(R.layout.fragment_care, container, false);
    }

    @Override
    public void onViewCreated(@NonNull View view, @Nullable Bundle savedInstanceState) {
        super.onViewCreated(view, savedInstanceState);
        insertSpecCards(view);
        SessionStore store = new SessionStore(requireContext());
        String name = store.displayName();
        TextView tvName = view.findViewById(R.id.tvCareName);
        TextView tvAvatar = view.findViewById(R.id.tvCareAvatar);
        tvName.setText((name.isEmpty() ? "我" : name) + "的康养档案");
        tvAvatar.setText(name.isEmpty() ? "灵" : name.substring(0, 1));

        TextView tvMeta = view.findViewById(R.id.tvCareMeta);
        TextView tvCompleteness = view.findViewById(R.id.tvCareCompleteness);
        TextView tvPressure = view.findViewById(R.id.tvPressure);
        TextView tvSleep = view.findViewById(R.id.tvCareSleep);
        TextView tvSteps = view.findViewById(R.id.tvCareSteps);
        // 档案页三张指标卡不再只是文本：血压/睡眠/步数卡片可点进详情，避免“看得到点不开”。
        if (tvPressure != null && tvPressure.getParent() instanceof View) {
            ((View) tvPressure.getParent()).setOnClickListener(v -> {
                Intent detail = new Intent(requireContext(), MetricDetailActivity.class);
                detail.putExtra(MetricDetailActivity.EXTRA_METRIC, "blood_pressure");
                startActivity(detail);
            });
        }
        if (tvSleep != null && tvSleep.getParent() instanceof View) {
            ((View) tvSleep.getParent()).setOnClickListener(v -> {
                Intent detail = new Intent(requireContext(), MetricDetailActivity.class);
                detail.putExtra(MetricDetailActivity.EXTRA_METRIC, "sleep");
                startActivity(detail);
            });
        }
        if (tvSteps != null && tvSteps.getParent() instanceof View) {
            ((View) tvSteps.getParent()).setOnClickListener(v -> {
                Intent detail = new Intent(requireContext(), MetricDetailActivity.class);
                detail.putExtra(MetricDetailActivity.EXTRA_METRIC, "steps");
                startActivity(detail);
            });
        }
        TextView tvCheckupTitle = view.findViewById(R.id.tvCareCheckupTitle);
        TextView tvCheckupDate = view.findViewById(R.id.tvCareCheckupDate);
        TextView tvFamily = view.findViewById(R.id.tvCareFamily);
        TextView tvDevice = view.findViewById(R.id.tvCareDevice);
        TextView tvCheckupStatus = view.findViewById(R.id.tvCareCheckupStatus);
        TextView tvDataUpdated = view.findViewById(R.id.tvCareDataUpdated);
        View progressFill = view.findViewById(R.id.careProgressFill);
        tvMeta.setText(R.string.ujx_2a279feab641);
        tvCompleteness.setText("--%");
        tvPressure.setText("--/--");
        tvSleep.setText("--");
        tvSteps.setText("--");
        tvCheckupTitle.setText(R.string.ujx_87026265e0ff);
        tvCheckupDate.setText(R.string.ujx_ba1215d1dcb6);
        tvCheckupStatus.setText(R.string.ujx_75abcd6fe8f7);
        tvFamily.setText(R.string.ujx_03870b7d32c8);
        tvDevice.setText(R.string.ujx_98d3c14a88d5);
        if (tvDataUpdated != null) {
            // task-25：先展示最近一次可穿戴快照，再后台刷新；没有快照时显示橙色动态百分比。
            String cacheMember = new SessionStore(requireContext()).memberId();
            String cacheKey = LastKnownStore.key("care_wearable", cacheMember);
            JSONObject cachedWearable = LastKnownStore.get(requireContext(), cacheKey);
            if (cachedWearable != null) {
                tvDataUpdated.setText(getString(R.string.lk_cached_at,
                        WearableFreshness.format(LastKnownStore.savedAt(requireContext(), cacheKey))));
            } else {
                careProgress = AnalysisProgress.start(tvDataUpdated, getString(R.string.lk_loading));
            }
        }

        NativePersonalData.load(requireContext(), new NativePersonalData.Listener() {
            @Override
            public void onLoaded(JSONObject data) {
                if (!isAdded() || getView() == null) return;
                if (careProgress != null) {
                    careProgress.cancel();
                    careProgress = null;
                }
                JSONObject member = data.optJSONObject("member");
                JSONObject profile = data.optJSONObject("profile");
                JSONObject family = data.optJSONObject("family");
                JSONObject wearable = data.optJSONObject("wearable");
                JSONArray checkups = data.optJSONArray("checkups");
                JSONArray documents = data.optJSONArray("documents");
                careMemberId = NativePersonalData.clean(data.optString("member_id", ""));
                loadHealthOverview(getView());
                String memberName = NativePersonalData.clean(member == null ? "" : member.optString("name", ""));
                if (memberName.isEmpty()) memberName = NativePersonalData.clean(data.optString("account_name", ""));
                if (memberName.isEmpty()) memberName = new SessionStore(requireContext()).displayName();
                if (!memberName.isEmpty()) {
                    tvName.setText(getString(R.string.care_profile_suffix, memberName));
                    tvAvatar.setText(memberName.substring(0, 1));
                }
                String relation = member == null ? "" : NativePersonalData.clean(member.optString("relation", ""));
                String relationLabel = "self".equals(relation) ? getString(R.string.care_relation_self)
                        : "spouse".equals(relation) ? getString(R.string.care_relation_spouse)
                        : "child".equals(relation) ? getString(R.string.care_relation_child)
                        : "parent".equals(relation) ? getString(R.string.care_relation_parent)
                        : relation.isEmpty() ? getString(R.string.care_relation_member) : relation;
                JSONObject basic = profile == null ? null : profile.optJSONObject("basic_info");
                String genderRaw = member == null ? "" : NativePersonalData.clean(member.optString("gender", ""));
                if (genderRaw.isEmpty() || "unknown".equalsIgnoreCase(genderRaw)) {
                    genderRaw = basic == null ? "" : NativePersonalData.clean(basic.optString("gender", ""));
                }
                String genderLabel = "female".equalsIgnoreCase(genderRaw) || "女".equals(genderRaw) ? getString(R.string.care_gender_female)
                        : "male".equalsIgnoreCase(genderRaw) || "男".equals(genderRaw) ? getString(R.string.care_gender_male)
                        : "其他".equals(genderRaw) ? getString(R.string.care_gender_other) : getString(R.string.care_gender_unknown);
                String birth = member == null ? "" : NativePersonalData.clean(member.optString("birth_date", ""));
                if (birth.isEmpty() && basic != null) birth = NativePersonalData.clean(basic.optString("birth_date", ""));
                String age = "";
                if (birth.length() >= 10) {
                    try {
                        Date date = new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA).parse(birth.substring(0, 10));
                        if (date != null) {
                            Calendar birthCal = Calendar.getInstance();
                            birthCal.setTime(date);
                            Calendar now = Calendar.getInstance();
                            int years = now.get(Calendar.YEAR) - birthCal.get(Calendar.YEAR);
                            if (now.get(Calendar.DAY_OF_YEAR) < birthCal.get(Calendar.DAY_OF_YEAR)) years--;
                            if (years >= 0 && years <= 130) age = getString(R.string.care_age_years, years);
                        }
                    } catch (Exception ignored) {
                    }
                }
                String constitution = profile == null ? "" : NativePersonalData.clean(profile.optString("constitution", ""));
                tvMeta.setText(relationLabel + " · " + genderLabel + " · " + (age.isEmpty() ? getString(R.string.care_age_unknown) : age)
                        + " · " + (constitution.isEmpty() ? getString(R.string.care_constitution_unassessed) : constitution));

                int completeness = completeness(profile, member, checkups == null ? 0 : checkups.length(),
                        documents == null ? 0 : documents.length());
                tvCompleteness.setText(completeness + "%");
                if (progressFill != null) {
                    LinearLayout.LayoutParams lp = (LinearLayout.LayoutParams) progressFill.getLayoutParams();
                    lp.weight = Math.max(1, completeness);
                    progressFill.setLayoutParams(lp);
                }
                if (wearable != null) {
                    LastKnownStore.put(requireContext(), LastKnownStore.key("care_wearable",
                            careMemberId.isEmpty() ? new SessionStore(requireContext()).memberId() : careMemberId),
                            wearable);
                    // blood_pressure_latest 是对象，不能直接 optString（会显示整段 JSON）
                    JSONObject bpObj = wearable.optJSONObject("blood_pressure_latest");
                    if (bpObj != null) {
                        String bp = NativePersonalData.clean(bpObj.optString("value_text", ""));
                        if (bp.isEmpty()) {
                            double systolic = bpObj.optDouble("value", Double.NaN);
                            if (!Double.isNaN(systolic) && systolic > 0) {
                                bp = String.format(Locale.CHINA, "%.0f", systolic);
                            }
                        }
                        if (!bp.isEmpty()) {
                            bp = new BpCalibrationStore(requireContext()).applyToText(bp);
                            tvPressure.setText(bp);
                        }
                    }
                    double sleep = wearable.optDouble("sleep_avg_hours", Double.NaN);
                    double steps = wearable.optDouble("steps_daily_avg", Double.NaN);
                    if (!Double.isNaN(sleep)) tvSleep.setText(formatSleep(sleep));
                    if (!Double.isNaN(steps) && steps > 0) {
                        tvSteps.setText(String.format(Locale.CHINA, "%,.0f", steps));
                    }
                    int types = wearable.optInt("metric_count", 0);
                    tvDevice.setText(types > 0 ? getString(R.string.care_metric_synced, types) : getString(R.string.care_device_disconnected));
                    if (tvDataUpdated != null) {
                        tvDataUpdated.setText("可穿戴数据 " + WearableFreshness.updatedLabel(requireContext(), wearable));
                    }
                } else {
                    tvDevice.setText(R.string.ujx_6ef3d7d25d35);
                    if (tvDataUpdated != null) tvDataUpdated.setText(R.string.lk_no_record);
                }
                applyBandWearableOverrides(view, wearable);
                fillSpecCards(member, profile, wearable);
                        applyCareWearableFallback(view,
                        careMemberId.isEmpty() ? new SessionStore(requireContext()).memberId() : careMemberId);
                if (checkups != null && checkups.length() > 0) {
                    JSONObject checkup = checkups.optJSONObject(0);
                    if (checkup != null) {
                        String date = NativePersonalData.clean(checkup.optString("checkup_date", ""));
                        String institution = NativePersonalData.clean(checkup.optString("institution", ""));
                        String title = !date.isEmpty() && !institution.isEmpty()
                                ? date + " · " + institution
                                : !date.isEmpty() ? date : getString(R.string.care_checkup_record);
                        tvCheckupTitle.setText(title.isEmpty() ? getString(R.string.care_checkup_record) : title);
                        String summary = NativePersonalData.clean(checkup.optString("summary", ""));
                        tvCheckupDate.setText(summary.isEmpty() ? getString(R.string.care_archived) : summary);
                        tvCheckupStatus.setText(R.string.ujx_5cfbea2b764a);
                    }
                }
                if (family != null) {
                    String familyName = NativePersonalData.clean(family.optString("name", getString(R.string.care_family_space)));
                    int count = family.optInt("member_count", 0);
                    tvFamily.setText(familyName + (count > 0 ? " · " + getString(R.string.care_member_count, count) : ""));
                }
            }

            @Override
            public void onError(String message) {
                // 保留已保存的账号名称，不显示演示数据；task-25：加载失败时给明确提示并停止百分比。
                if (careProgress != null) {
                    careProgress.fail(getString(R.string.lk_refresh_failed_keep));
                    careProgress = null;
                }
            }
        });

        view.findViewById(R.id.btnEditArchive).setOnClickListener(v -> startActivity(new Intent(requireContext(), OnboardingActivity.class)));
        View careHeader = (View) view.findViewById(R.id.btnEditArchive).getParent();
        if (careHeader instanceof ViewGroup) {
            VoicePlaybackToggle.attach((ViewGroup) careHeader, requireContext(),
                    () -> {
                        if (overviewTts != null) {
                            overviewTts.stop();
                            overviewVoicePlaying = false;
                        }
                    });
        }
        view.findViewById(R.id.btnAddCheckup).setOnClickListener(v ->
                startActivity(new Intent(requireContext(), RecordsCenterActivity.class)));
        view.findViewById(R.id.btnUploadCareDoc).setOnClickListener(v -> showUploadTypeDialog());
        view.findViewById(R.id.btnOverviewRefresh).setOnClickListener(v -> loadHealthOverview(view));
        view.findViewById(R.id.btnOverviewVoice).setOnClickListener(v -> toggleOverviewVoice(view));
        view.findViewById(R.id.btnCareFamily).setOnClickListener(v -> startActivity(new Intent(requireContext(), RecordsCenterActivity.class)));
        view.findViewById(R.id.btnDevice).setOnClickListener(v ->
                startActivity(new Intent(requireContext(), DevicesActivity.class)));
        // task-35：档案页「今日情况上报」入口。
        View careAnchor = view.findViewById(R.id.btnUploadCareDoc);
        if (careAnchor != null && careAnchor.getParent() instanceof LinearLayout) {
            LinearLayout parent = (LinearLayout) careAnchor.getParent();
            com.google.android.material.button.MaterialButton dailyReport =
                    NativeUi.primaryButton(requireContext(), getString(R.string.dr_home_title));
            dailyReport.setOnClickListener(v ->
                    startActivity(new Intent(requireContext(), DailyReportActivity.class)));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = NativeUi.dp(requireContext(), 10);
            parent.addView(dailyReport, parent.indexOfChild(careAnchor), lp);
        }
    }

    /** 统一渲染健康综合概览；缓存和网络响应共用。 */
    private void renderCareOverview(org.json.JSONObject data, TextView summary, TextView score,
                                    TextView label, TextView dimensions, TextView strengths,
                                    TextView weaknesses, TextView recommendations, TextView disclaimer,
                                    boolean zh) {
        if (data == null) return;
        if (score != null) score.setText(String.valueOf(data.optInt("score", 0)));
        if (label != null) label.setText(ScoreLabels.label(requireContext(),
                data.optString("score_label", data.optString("label", ""))));
        if (summary != null) summary.setText(zh ? buildFriendlyOverview(data) : "");
        StringBuilder dims = new StringBuilder();
        org.json.JSONArray dimensionArray = data.optJSONArray("dimensions");
        if (dimensionArray != null) {
            for (int i = 0; i < dimensionArray.length(); i++) {
                org.json.JSONObject item = dimensionArray.optJSONObject(i);
                if (item == null) continue;
                if (dims.length() > 0) dims.append("\n");
                dims.append(DisplayText.clean(item.optString("label", "维度"))).append("：")
                        .append(item.optInt("score", 0)).append(" · ")
                        .append(DisplayText.report(item.optString("detail", ""), 80));
            }
        }
        if (dimensions != null) dimensions.setText(DisplayText.paragraphs(dims.toString()));
        if (strengths != null) strengths.setText(DisplayText.paragraphs(
                getString(R.string.care_overview_strengths) + "\n" + joinArray(data.optJSONArray("strengths"), "\n")));
        if (weaknesses != null) weaknesses.setText(DisplayText.paragraphs(
                getString(R.string.care_overview_weaknesses) + "\n" + joinArray(data.optJSONArray("weaknesses"), "\n")));
        if (recommendations != null) recommendations.setText(DisplayText.paragraphs(
                getString(R.string.care_overview_advice) + "\n" + joinArray(data.optJSONArray("recommendations"), "\n")));
        if (disclaimer != null) disclaimer.setText(DisplayText.paragraphs(
                DisplayText.clean(data.optString("disclaimer", ""))));
    }

    private void loadHealthOverview(View root) {
        if (root == null || careMemberId.isEmpty()) return;
        TextView summary = root.findViewById(R.id.tvOverviewSummary);
        TextView score = root.findViewById(R.id.tvOverviewScore);
        TextView label = root.findViewById(R.id.tvOverviewLabel);
        TextView dimensions = root.findViewById(R.id.tvOverviewDimensions);
        TextView strengths = root.findViewById(R.id.tvOverviewStrengths);
        TextView aiText = root.findViewById(R.id.tvOverviewAi);
        TextView weaknesses = root.findViewById(R.id.tvOverviewWeaknesses);
        TextView recommendations = root.findViewById(R.id.tvOverviewRecommendations);
        TextView disclaimer = root.findViewById(R.id.tvOverviewDisclaimer);
        boolean zh = new SessionStore(requireContext()).language().toLowerCase().startsWith("zh");
        if (!zh) {
            if (summary != null) summary.setText("");
            if (label != null) label.setVisibility(View.GONE);
            if (dimensions != null) dimensions.setVisibility(View.GONE);
            if (strengths != null) strengths.setVisibility(View.GONE);
            if (weaknesses != null) weaknesses.setVisibility(View.GONE);
            if (recommendations != null) recommendations.setVisibility(View.GONE);
            if (disclaimer != null) disclaimer.setVisibility(View.GONE);
        }
        final String overviewCacheKey = LastKnownStore.key("care_overview", careMemberId);
        org.json.JSONObject cachedOverview = LastKnownStore.get(requireContext(), overviewCacheKey);
        if (cachedOverview != null) {
            renderCareOverview(cachedOverview, summary, score, label, dimensions, strengths,
                    weaknesses, recommendations, disclaimer, zh);
            // 用户强制规则：健康概览按 2 小时时段预取；当前时段已有快照就直接展示，不重复分析。
            if (AiSlotCache.isCurrentSlot(requireContext(), careMemberId,
                    AiSlotCache.KIND_CARE_OVERVIEW)) {
                loadHealthOverviewAi(root, aiText);
                Log.i("CareOverview", "slot prefetch fresh, skip overview refresh");
                return;
            }
        } else if (summary != null) {
            if (overviewProgress != null) overviewProgress.cancel();
            overviewProgress = AnalysisProgress.start(summary, getString(R.string.analysis_percent));
        }
        loadHealthOverviewAi(root, aiText);
        ApiClient api = new ApiClient(requireContext());
        api.get("/api/v1/records/members/" + careMemberId + "/health-overview?refresh=true", new ApiClient.JsonCallback() {
            @Override public void onSuccess(org.json.JSONObject data) {
                if (overviewProgress != null) {
                    overviewProgress.succeed();
                    overviewProgress = null;
                }
                if (!isAdded() || getView() == null) return;
                LastKnownStore.put(requireContext(), overviewCacheKey, data);
                AiSlotCache.markCurrent(requireContext(), careMemberId,
                        AiSlotCache.KIND_CARE_OVERVIEW);
                renderCareOverview(data, summary, score, label, dimensions, strengths,
                        weaknesses, recommendations, disclaimer, zh);
            }
            @Override public void onError(String message) {
                if (overviewProgress != null) {
                    overviewProgress.fail();
                    overviewProgress = null;
                }
                if (LastKnownStore.get(requireContext(), overviewCacheKey) == null && summary != null) {
                    summary.setText(getString(R.string.analysis_failed));
                }
            }
        });
    }

    private void loadHealthOverviewAi(View root, TextView aiText) {
        if (aiText == null || careMemberId.isEmpty() || aiOverviewLoading) return;
        aiOverviewLoading = true;
        String aiLang = new SessionStore(requireContext()).language();
        if (aiLang == null || aiLang.isEmpty()) aiLang = "zh-CN";
        final String aiKind = AiSlotCache.careOverviewAiKind(aiLang);
        final String aiCacheKey = LastKnownStore.key("care_overview_ai", careMemberId, aiLang);
        org.json.JSONObject aiCached = LastKnownStore.get(requireContext(), aiCacheKey);
        String aiCachedText = aiCached == null ? "" : aiCached.optString("text", "");
        if (!aiCachedText.isEmpty()) {
            aiText.setText(aiCachedText);
            // 用户强制规则：AI 解读按 2 小时时段预取；当前时段已有快照就直接展示，不重复分析。
            if (AiSlotCache.isCurrentSlot(requireContext(), careMemberId, aiKind)) {
                aiOverviewLoading = false;
                Log.i("CareOverview", "slot prefetch fresh, skip ai refresh");
                return;
            }
        }
        if (aiOverviewProgress != null) aiOverviewProgress.cancel();
        aiOverviewProgress = AnalysisProgress.create();
        aiOverviewProgress.bind(aiText, getString(R.string.care_overview_ai_title) + "\n"
                + getString(R.string.analysis_ai_overview));
        if (aiCachedText.isEmpty()) aiOverviewProgress.start();
        ApiClient api = new ApiClient(requireContext());
        String lang = java.net.URLEncoder.encode(aiLang);
        api.get("/api/v1/records/members/" + careMemberId + "/health-overview/ai?lang=" + lang, new ApiClient.JsonCallback() {
            @Override public void onSuccess(org.json.JSONObject data) {
                aiOverviewLoading = false;
                if (aiOverviewProgress != null) {
                    aiOverviewProgress.succeed();
                    aiOverviewProgress = null;
                }
                if (!isAdded()) return;
                if (!data.optBoolean("available", false)) {
                    aiText.setText(getString(R.string.care_overview_ai_title) + "\n" + getString(R.string.care_overview_ai_unavailable) + data.optString("error", ""));
                    return;
                }
                StringBuilder text = new StringBuilder(getString(R.string.care_overview_ai_title) + "\n");
                appendLine(text, data.optString("overall", ""));
                appendLabeled(text, getString(R.string.care_overview_ai_body), data.optString("body_quality", ""));
                appendLabeled(text, getString(R.string.care_overview_ai_situation), data.optString("situation", ""));
                String findings = joinArray(data.optJSONArray("key_findings"), "\n");
                if (!findings.isEmpty()) text.append("\n").append(getString(R.string.care_overview_ai_findings)).append("\n").append(findings);
                String watch = joinArray(data.optJSONArray("watch_items"), "\n");
                if (!watch.isEmpty()) text.append("\n").append(getString(R.string.care_overview_ai_watch)).append("\n").append(watch);
                String suggestions = joinArray(data.optJSONArray("suggestions"), "\n");
                if (!suggestions.isEmpty()) text.append("\n").append(getString(R.string.care_overview_ai_advice)).append("\n").append(suggestions);
                String disclaimer = DisplayText.clean(data.optString("disclaimer", ""));
                if (!disclaimer.isEmpty()) text.append("\n").append(disclaimer);
                lastAiInterpretation = text.toString();
                aiText.setText(lastAiInterpretation);
                try {
                    LastKnownStore.put(requireContext(), aiCacheKey,
                            new org.json.JSONObject().put("text", lastAiInterpretation));
                    AiSlotCache.markCurrent(requireContext(), careMemberId, aiKind);
                } catch (Throwable ignored) { }
            }
            @Override public void onError(String message) {
                aiOverviewLoading = false;
                if (aiOverviewProgress != null) {
                    aiOverviewProgress.fail();
                    aiOverviewProgress = null;
                }
                if (aiCachedText.isEmpty()) {
                    aiText.setText(getString(R.string.care_overview_ai_title) + "\n"
                            + getString(R.string.care_overview_ai_failed) + message);
                }
            }
        });
    }

    /** 健康概览摘要改成"一句状态 + 一句原因 + 今天先做什么"，不露扣分公式和重复句。 */
    private String buildFriendlyOverview(org.json.JSONObject data) {
        int score = data.optInt("score", 0);
        String label = ScoreLabels.label(requireContext(),
                data.optString("score_label", data.optString("label", "")));
        org.json.JSONObject risk = data.optJSONObject("risk_cap");
        String reason = risk == null ? "" : DisplayText.clean(risk.optString("reason", ""));
        if (reason.isEmpty()) reason = data.optString("risk_evidence", "");
        boolean insufficient = data.optBoolean("score_insufficient", false);
        String strength = firstArrayText(data.optJSONArray("strengths"));
        String advice = firstArrayText(data.optJSONArray("recommendations"));
        String name = new SessionStore(requireContext()).displayName();
        if (name == null || name.trim().isEmpty()) name = "你";
        return DisplayText.friendlyHealthSummary(name, score, label, reason, insufficient, strength, advice);
    }

    private static String firstArrayText(org.json.JSONArray array) {
        if (array == null) return "";
        for (int i = 0; i < array.length(); i++) {
            String value = DisplayText.clean(array.optString(i, ""));
            if (!value.isEmpty()) return value;
        }
        return "";
    }

    private static void appendLine(StringBuilder builder, String line) {
        String value = DisplayText.clean(line);
        if (!value.isEmpty()) builder.append(value).append("\n");
    }

    private static void appendLabeled(StringBuilder builder, String label, String value) {
        String text = DisplayText.clean(value);
        if (!text.isEmpty()) builder.append("\n").append(label).append("：").append(text).append("\n");
    }

    private void toggleOverviewVoice(View root) {
        TextView button = root.findViewById(R.id.btnOverviewVoice);
        if (overviewVoicePlaying) {
            if (overviewTts != null) overviewTts.stop();
            overviewVoicePlaying = false;
            if (button != null) button.setText(R.string.care_overview_voice);
            return;
        }
        if (lastAiInterpretation == null || lastAiInterpretation.trim().isEmpty()) {
            Toast.makeText(requireContext(), R.string.care_overview_ai_not_ready, Toast.LENGTH_SHORT).show();
            return;
        }
        ensureOverviewTts();
        if (overviewTts == null) {
            Toast.makeText(requireContext(), R.string.care_overview_voice_unavailable, Toast.LENGTH_SHORT).show();
            return;
        }
        String plain = lastAiInterpretation.replace("AI 综合解读", "").trim();
        for (String sentence : splitForSpeech(plain)) {
            if (!sentence.isEmpty()) overviewTts.speak(sentence);
        }
        overviewVoicePlaying = true;
        if (button != null) button.setText(R.string.care_overview_stop_voice);
    }

    private void ensureOverviewTts() {
        if (overviewTts != null) return;
        LocalTts local = new LocalTts();
        local.init(requireContext(), null, null);
        SessionStore store = new SessionStore(requireContext());
        overviewTts = new ServerTts(requireContext(), store.server(), store.token(), local);
    }

    private static java.util.List<String> splitForSpeech(String text) {
        java.util.List<String> result = new java.util.ArrayList<>();
        if (text == null) return result;
        String[] parts = text.split("(?<=[。！？!?；;\n])");
        StringBuilder current = new StringBuilder();
        for (String part : parts) {
            String value = part.trim();
            if (value.isEmpty()) continue;
            if (current.length() + value.length() > 180 && current.length() > 0) {
                result.add(current.toString());
                current.setLength(0);
            }
            current.append(value);
            if (current.length() >= 180) {
                result.add(current.toString());
                current.setLength(0);
            }
        }
        if (current.length() > 0) result.add(current.toString());
        return result;
    }

    private static String joinArray(org.json.JSONArray array, String separator) {
        if (array == null) return "";
        StringBuilder builder = new StringBuilder();
        for (int i = 0; i < array.length(); i++) {
            String value = DisplayText.clean(array.optString(i, ""));
            if (value.isEmpty()) continue;
            if (builder.length() > 0) builder.append(separator);
            builder.append("· ").append(value);
        }
        return builder.toString();
    }

    @Override
    public void onDestroyView() {
        if (overviewProgress != null) {
            overviewProgress.cancel();
            overviewProgress = null;
        }
        if (aiOverviewProgress != null) {
            aiOverviewProgress.cancel();
            aiOverviewProgress = null;
        }
        if (overviewTts != null) {
            overviewTts.stop();
            overviewTts.shutdown();
            overviewTts = null;
        }
        overviewVoicePlaying = false;
        super.onDestroyView();
    }

    @Override
    public void onResume() {
        super.onResume();
        if (getView() != null && !careMemberId.isEmpty()) {
            loadHealthOverview(getView());
        }
        loadCareWearable();
    }

    /** 只刷新可穿戴卡片与"数据更新于"时间：进入页面/从智能穿戴设备页返回时调用。 */
    private void loadCareWearable() {
        if (!isAdded()) return;
        String memberId = new SessionStore(requireContext()).memberId();
        if (memberId.isEmpty()) return;
        new ApiClient(requireContext()).get("/api/v1/members/" + memberId + "/wearables/summary?days=1",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        if (!isAdded() || getView() == null) return;
                        View root = getView();
                        JSONObject bpObj = data.optJSONObject("blood_pressure_latest");
                        TextView tvPressure = root.findViewById(R.id.tvPressure);
                        if (bpObj != null && tvPressure != null) {
                            String bp = NativePersonalData.clean(bpObj.optString("value_text", ""));
                            if (bp.isEmpty()) {
                                double systolic = bpObj.optDouble("value", Double.NaN);
                                if (!Double.isNaN(systolic) && systolic > 0) {
                                    bp = String.format(Locale.CHINA, "%.0f", systolic);
                                }
                            }
                            if (!bp.isEmpty()) {
                                bp = new BpCalibrationStore(requireContext()).applyToText(bp);
                                tvPressure.setText(bp);
                            }
                        }
                        TextView tvSleep = root.findViewById(R.id.tvCareSleep);
                        // task-30：优先 summary 的最新值（latest），缺失才用日均兜底。
                        JSONObject types = data.optJSONObject("types");
                        JSONObject sleepItem = types == null ? null : types.optJSONObject("sleep");
                        double sleep = sleepItem == null ? Double.NaN
                                : sleepItem.optDouble("latest", Double.NaN);
                        if (Double.isNaN(sleep)) sleep = data.optDouble("sleep_avg_hours", Double.NaN);
                        if (tvSleep != null && !Double.isNaN(sleep)) tvSleep.setText(formatSleep(sleep));
                        TextView tvSteps = root.findViewById(R.id.tvCareSteps);
                        JSONObject stepsItem = types == null ? null : types.optJSONObject("steps");
                        double steps = stepsItem == null ? Double.NaN
                                : stepsItem.optDouble("total", Double.NaN);
                        if (Double.isNaN(steps) || steps <= 0) steps = data.optDouble("steps_daily_avg", Double.NaN);
                        if (tvSteps != null && !Double.isNaN(steps) && steps > 0) {
                            tvSteps.setText(String.format(Locale.CHINA, "%,.0f", steps));
                        }
                        TextView updated = root.findViewById(R.id.tvCareDataUpdated);
                        if (updated != null) {
                            updated.setText("可穿戴数据 " + WearableFreshness.updatedLabel(requireContext(), data));
                        }
                        applyBandWearableOverrides(root, data);
                        applyCareWearableFallback(root, memberId);
                    }

                    @Override public void onError(String message) {
                        // 卡片保留上次值，不覆盖成错误文案
                    }
                });
    }

    /**
     * 档案页可穿戴卡兜底（task-14）：summary 缺血压/睡眠/步数时回退最近一条记录，
     * 值 + "最近记录 · 时间"；只有数据库里从未有过该指标才保持 -- / 等待同步。
     */
    private void applyCareWearableFallback(View root, String memberId) {
        if (root == null || memberId == null || memberId.isEmpty()) return;
        // 手环（C16）：血压/HRV/压力/体温无硬件，睡眠有绑定前历史污染——不回落旧记录，保持准确口径。
        // K6 同属 band，但能力位支持 BP/HRV/压力/体温，不能按 isBandDevice 一刀切。
        boolean c16 = isAdded() && "veepoo_c16".equalsIgnoreCase(
                WearableProfiles.current(requireContext()).id);
        if (c16) {
            applyBandWearableOverrides(root, null);
            return;
        }
        TextView tvPressure = root.findViewById(R.id.tvPressure);
        TextView tvSleep = root.findViewById(R.id.tvCareSleep);
        TextView tvSteps = root.findViewById(R.id.tvCareSteps);
        java.util.List<String> missing = new java.util.ArrayList<>();
        if (tvPressure != null && "--/--".equals(tvPressure.getText().toString().trim())) {
            missing.add("blood_pressure");
        }
        if (tvSleep != null && "--".equals(tvSleep.getText().toString().trim())) missing.add("sleep");
        if (tvSteps != null && "--".equals(tvSteps.getText().toString().trim())) missing.add("steps");
        if (missing.isEmpty()) return;
        WearableLatest.fetch(requireContext(), memberId, missing, records -> {
            if (!isAdded() || getView() == null) return;
            long latestAt = 0L;
            TextView pressure = root.findViewById(R.id.tvPressure);
            WearableLatest.Record bp = records.get("blood_pressure");
            if (bp != null && pressure != null
                    && "--/--".equals(pressure.getText().toString().trim())) {
                String text = bp.valueText.isEmpty()
                        ? (Double.isNaN(bp.value) ? "" : String.format(Locale.CHINA, "%.0f", bp.value))
                        : bp.valueText;
                if (!text.isEmpty()) {
                    pressure.setText(new BpCalibrationStore(requireContext()).applyToText(text));
                    latestAt = Math.max(latestAt, bp.atMillis);
                }
            }
            TextView sleep = root.findViewById(R.id.tvCareSleep);
            WearableLatest.Record sleepRecord = records.get("sleep");
            if (sleepRecord != null && sleep != null
                    && "--".equals(sleep.getText().toString().trim()) && sleepRecord.value > 0) {
                sleep.setText(formatSleep(sleepRecord.value));
                latestAt = Math.max(latestAt, sleepRecord.atMillis);
            }
            TextView steps = root.findViewById(R.id.tvCareSteps);
            WearableLatest.Record stepsRecord = records.get("steps");
            if (stepsRecord != null && steps != null
                    && "--".equals(steps.getText().toString().trim()) && stepsRecord.value > 0) {
                steps.setText(String.format(Locale.CHINA, "%,.0f", stepsRecord.value));
                latestAt = Math.max(latestAt, stepsRecord.atMillis);
            }
            TextView updated = root.findViewById(R.id.tvCareDataUpdated);
            if (updated != null && latestAt > 0) {
                updated.setText("可穿戴数据 · " + getString(R.string.fb_recent_record,
                        WearableFreshness.format(latestAt)));
            }
        });
    }

    /**
     * 手环（C16）口径覆盖：血压无硬件 → 不展示旧值；睡眠隐藏绑定前历史；
     * 步数用设备当日累计（绑定日=绑定后增量），不用后端跨设备/历史 sum。
     */
    private void applyBandWearableOverrides(View root, JSONObject summary) {
        if (root == null || !isAdded() || !WearableProfiles.isBandDevice(requireContext())) return;
        RingDeviceStore store = new RingDeviceStore(requireContext());
        TextView pressure = root.findViewById(R.id.tvPressure);
        if (pressure != null) pressure.setText("--/--");
        TextView sleep = root.findViewById(R.id.tvCareSleep);
        if (sleep != null) {
            long boundAt = store.boundAt();
            JSONObject types = summary == null ? null : summary.optJSONObject("types");
            JSONObject sleepItem = types == null ? null : types.optJSONObject("sleep");
            long sleepAt = sleepItem == null ? 0
                    : CareFragment.parseServerUtcMs(sleepItem.optString("latest_at", ""));
            boolean bindDay = boundAt > 0 && CareFragment.isSameLocalDay(boundAt, System.currentTimeMillis());
            boolean hideSleep = sleepItem == null
                    || (sleepAt > 0 ? sleepAt < boundAt : bindDay);
            if (hideSleep) sleep.setText("--");
        }
        TextView steps = root.findViewById(R.id.tvCareSteps);
        if (steps != null) {
            boolean today = java.time.LocalDate.now().toString().equals(store.dayTotalDate());
            int daySteps = store.dayStepsTotal();
            int lastSteps = -1;
            try {
                lastSteps = store.lastRead().optInt("steps", -1);
            } catch (Throwable ignored) {
            }
            if (today && daySteps >= 0) {
                steps.setText(String.format(Locale.CHINA, "%,.0f", (double) daySteps));
            } else if (lastSteps >= 0) {
                steps.setText(String.format(Locale.CHINA, "%,.0f", (double) lastSteps));
            } else {
                steps.setText("--");
            }
        }
    }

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

    private static boolean isSameLocalDay(long aMs, long bMs) {
        try {
            java.time.ZoneId zone = java.time.ZoneId.systemDefault();
            return java.time.Instant.ofEpochMilli(aMs).atZone(zone).toLocalDate()
                    .equals(java.time.Instant.ofEpochMilli(bMs).atZone(zone).toLocalDate());
        } catch (Throwable ignored) {
            return false;
        }
    }

    /**
     * 规范 V2.0 第 4/5 章：档案页补齐"最小健康档案、隐私授权、随访复评"三块，
     * 让用户一眼看到康养师依据什么、数据如何被使用、下一步何时复评。
     */
    private void insertSpecCards(View view) {
        if (!(view instanceof androidx.core.widget.NestedScrollView)) return;
        View child = ((androidx.core.widget.NestedScrollView) view).getChildAt(0);
        if (!(child instanceof LinearLayout)) return;
        LinearLayout root = (LinearLayout) child;

        MaterialCardView profile = NativeUi.card(requireContext());
        LinearLayout profileBody = NativeUi.column(requireContext());
        profileBody.setPadding(dp(18), dp(16), dp(18), dp(16));
        LinearLayout profileHead = NativeUi.row(requireContext());
        profileHead.setGravity(android.view.Gravity.CENTER_VERTICAL);
        LinearLayout profileTitles = NativeUi.column(requireContext());
        profileTitles.addView(NativeUi.text(requireContext(),
                UiTranslator.tr(requireContext(), "我的康养档案"), 15,
                NativeUi.color(requireContext(), R.color.care_ink), true));
        profileTitles.addView(NativeUi.text(requireContext(),
                UiTranslator.tr(requireContext(), "档案越完整，康养建议越贴近你；缺失项可慢慢补。"), 11,
                NativeUi.color(requireContext(), R.color.care_sub), false));
        profileHead.addView(profileTitles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        specProfileCompleteness = NativeUi.text(requireContext(), "--%", 15,
                NativeUi.color(requireContext(), R.color.care_purple_deep), true);
        profileHead.addView(specProfileCompleteness);
        profileBody.addView(profileHead);
        specValueBasic = addSpecRow(profileBody, "基础信息");
        specValueHistory = addSpecRow(profileBody, "慢病与病史");
        specValueMeds = addSpecRow(profileBody, "在服药物");
        specValueAllergy = addSpecRow(profileBody, "过敏与禁忌");
        specValueMetrics = addSpecRow(profileBody, "关键指标");
        specValuePrefs = addSpecRow(profileBody, "生活偏好");
        LinearLayout profileActions = NativeUi.row(requireContext());
        MaterialButton edit = NativeUi.ghostButton(requireContext(),
                UiTranslator.tr(requireContext(), "补充档案"));
        edit.setOnClickListener(v -> startActivity(new Intent(requireContext(), OnboardingActivity.class)));
        MaterialButton archive = NativeUi.ghostButton(requireContext(),
                UiTranslator.tr(requireContext(), "查看完整档案"));
        archive.setOnClickListener(v -> startActivity(new Intent(requireContext(), HealthArchiveActivity.class)));
        LinearLayout.LayoutParams b1 = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        b1.rightMargin = dp(6);
        profileActions.addView(edit, b1);
        profileActions.addView(archive, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        LinearLayout.LayoutParams paLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        paLp.topMargin = dp(10);
        profileBody.addView(profileActions, paLp);
        profile.addView(profileBody);

        MaterialCardView followup = NativeUi.card(requireContext());
        LinearLayout followBody = NativeUi.column(requireContext());
        followBody.setPadding(dp(18), dp(16), dp(18), dp(16));
        followBody.addView(NativeUi.text(requireContext(),
                UiTranslator.tr(requireContext(), "随访与复评"), 15,
                NativeUi.color(requireContext(), R.color.care_ink), true));
        followBody.addView(NativeUi.body(requireContext(),
                UiTranslator.tr(requireContext(),
                        "下次复查与复评由康养师建议；可在提醒中设置时间窗，到点提醒你。出现加重信号请提前就医。")));
        LinearLayout followActions = NativeUi.row(requireContext());
        MaterialButton plan = NativeUi.ghostButton(requireContext(),
                UiTranslator.tr(requireContext(), "查看今日康养方案"));
        plan.setOnClickListener(v -> startActivity(new Intent(requireContext(), DailyGuidanceActivity.class)));
        MaterialButton reminder = NativeUi.ghostButton(requireContext(),
                UiTranslator.tr(requireContext(), "查看提醒"));
        reminder.setOnClickListener(v -> startActivity(new Intent(requireContext(), GoalsTasksActivity.class)));
        LinearLayout.LayoutParams f1 = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        f1.rightMargin = dp(6);
        followActions.addView(plan, f1);
        followActions.addView(reminder, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        LinearLayout.LayoutParams faLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        faLp.topMargin = dp(10);
        followBody.addView(followActions, faLp);
        followup.addView(followBody);

        MaterialCardView privacy = NativeUi.card(requireContext());
        LinearLayout privacyBody = NativeUi.column(requireContext());
        privacyBody.setPadding(dp(18), dp(16), dp(18), dp(16));
        privacyBody.addView(NativeUi.text(requireContext(),
                UiTranslator.tr(requireContext(), "隐私与授权"), 15,
                NativeUi.color(requireContext(), R.color.care_ink), true));
        privacyBody.addView(NativeUi.body(requireContext(),
                UiTranslator.tr(requireContext(),
                        "默认不向家人共享；授权可随时撤回，健康数据仅用于康养服务。")));
        MaterialButton consent = NativeUi.ghostButton(requireContext(),
                UiTranslator.tr(requireContext(), "管理授权"));
        consent.setOnClickListener(v -> startActivity(new Intent(requireContext(), ConsentPrivacyActivity.class)));
        LinearLayout.LayoutParams cLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cLp.topMargin = dp(10);
        privacyBody.addView(consent, cLp);
        privacy.addView(privacyBody);

        int index = Math.min(3, root.getChildCount());
        root.addView(profile, index, specCardLp());
        root.addView(followup, index + 1, specCardLp());
        root.addView(privacy, index + 2, specCardLp());

        trendCard = NativeUi.card(requireContext());
        LinearLayout trendCardBody = NativeUi.column(requireContext());
        trendCardBody.setPadding(dp(18), dp(16), dp(18), dp(16));
        LinearLayout trendHead = NativeUi.row(requireContext());
        trendHead.setGravity(android.view.Gravity.CENTER_VERTICAL);
        trendHead.addView(NativeUi.text(requireContext(),
                UiTranslator.tr(requireContext(), "检验趋势与复查计划"), 15,
                NativeUi.color(requireContext(), R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        trendHead.addView(NativeUi.text(requireContext(), "自动整理", 9,
                NativeUi.color(requireContext(), R.color.care_purple_deep), true));
        trendCardBody.addView(trendHead);
        trendCardBody.addView(NativeUi.text(requireContext(),
                UiTranslator.tr(requireContext(), "把近几次报告的同一项指标连起来看：现在在什么范围、是否控制住、下次何时复查。具体复查时间以医生意见为准。"),
                11, NativeUi.color(requireContext(), R.color.care_sub), false));
        trendBody = NativeUi.column(requireContext());
        trendBody.setPadding(0, dp(8), 0, 0);
        trendCardBody.addView(trendBody);
        trendReminderStatus = NativeUi.text(requireContext(), "", 10,
                NativeUi.color(requireContext(), R.color.care_purple_deep), false);
        trendReminderStatus.setPadding(0, dp(6), 0, 0);
        trendCardBody.addView(trendReminderStatus);
        MaterialButton trendReminder = NativeUi.ghostButton(requireContext(),
                UiTranslator.tr(requireContext(), "查看提醒"));
        trendReminder.setOnClickListener(v -> startActivity(new Intent(requireContext(), GoalsTasksActivity.class)));
        LinearLayout.LayoutParams trendBtnLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        trendBtnLp.topMargin = dp(8);
        trendCardBody.addView(trendReminder, trendBtnLp);
        trendCard.addView(trendCardBody);
        trendCard.setVisibility(View.GONE);
    }

    /** 拉取全量检验报告做趋势分析；不依赖 member detail 里只返回的最近几条。 */
    private void loadTrendPlan(JSONObject wearable) {
        if (careMemberId == null || careMemberId.isEmpty() || trendLoading || !isAdded()) return;
        trendLoading = true;
        new ApiClient(requireContext()).get("/api/v1/records/members/" + careMemberId + "/checkups?limit=50",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        trendLoading = false;
                        if (!isAdded() || getView() == null) return;
                        JSONArray items = data == null ? null : data.optJSONArray("items");
                        renderTrendPlans(items, wearable);
                    }

                    @Override public void onError(String message) {
                        trendLoading = false;
                        if (!isAdded() || trendCard == null) return;
                        trendCard.setVisibility(View.VISIBLE);
                        trendBody.removeAllViews();
                        trendBody.addView(NativeUi.body(requireContext(),
                                "暂时取不到报告趋势，稍后点「刷新分析」再试；已上传的报告不会被删除。"));
                        trendReminderStatus.setText("");
                    }
                });
    }

    private void renderTrendPlans(JSONArray checkups, JSONObject wearable) {
        if (trendCard == null || trendBody == null) return;
        List<CareTrendPlanner.Plan> plans = CareTrendPlanner.analyze(checkups, wearable);
        HealthNarrativeCorrector.remember(requireContext(), plans);
        trendBody.removeAllViews();
        if (plans.isEmpty()) {
            trendCard.setVisibility(View.GONE);
            return;
        }
        trendCard.setVisibility(View.VISIBLE);
        for (CareTrendPlanner.Plan plan : plans) {
            LinearLayout item = NativeUi.column(requireContext());
            item.addView(NativeUi.text(requireContext(), plan.title, 13,
                    NativeUi.color(requireContext(), R.color.care_ink), true));
            TextView summary = NativeUi.body(requireContext(), plan.summary);
            summary.setTextColor(NativeUi.color(requireContext(), R.color.care_ink));
            summary.setTextSize(12);
            summary.setLineSpacing(dp(3), 1f);
            summary.setPadding(0, dp(4), 0, 0);
            item.addView(summary);
            String urgencyLabel = PlanUrgency.stateLabel(plan);
            TextView next = NativeUi.text(requireContext(),
                    urgencyLabel + "：" + plan.nextDateIso + " · 提前一天提醒已计划", 11,
                    NativeUi.color(requireContext(), PlanUrgency.colorRes(plan)), true);
            next.setPadding(0, dp(5), 0, 0);
            item.addView(next);
            trendBody.addView(item);
            trendBody.addView(NativeUi.divider(requireContext()));
        }
        String wearableText = CareTrendPlanner.wearableSummary(wearable);
        if (!wearableText.isEmpty()) {
            TextView device = NativeUi.text(requireContext(), wearableText, 10,
                    NativeUi.color(requireContext(), R.color.care_muted), false);
            device.setLineSpacing(dp(2), 1f);
            trendBody.addView(device);
        }
        trendReminderStatus.setText("正在为你设置提前一天的复查提醒…");
        FollowUpReminder.sync(requireContext(), careMemberId, plans, (created, existing, failed) -> {
            if (!isAdded() || trendReminderStatus == null) return;
            if (created > 0) {
                trendReminderStatus.setText("已自动创建 " + created + " 条复查提醒（提前一天）；可在「查看提醒」中查看。");
            } else if (existing > 0 && failed == 0) {
                trendReminderStatus.setText("复查提醒已在提醒列表中，不会重复创建。");
            } else if (failed > 0) {
                trendReminderStatus.setText("部分提醒设置失败，可到「查看提醒」手动添加；计划仍按上方日期执行。");
            } else {
                trendReminderStatus.setText("可在「查看提醒」中确认复查安排。");
            }
        });
    }

    private TextView addSpecRow(LinearLayout parent, String label) {
        LinearLayout row = NativeUi.row(requireContext());
        row.setGravity(android.view.Gravity.CENTER_VERTICAL);
        row.setPadding(0, dp(6), 0, dp(6));
        row.addView(NativeUi.text(requireContext(), UiTranslator.tr(requireContext(), label), 12,
                NativeUi.color(requireContext(), R.color.care_sub), false),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        TextView value = NativeUi.body(requireContext(),
                UiTranslator.tr(requireContext(), "待补充"));
        value.setTextColor(NativeUi.color(requireContext(), R.color.care_ink));
        value.setPadding(dp(8), 0, 0, 0);
        row.addView(value, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        parent.addView(row);
        return value;
    }

    private LinearLayout.LayoutParams specCardLp() {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(14);
        return lp;
    }

    /** 用已加载的 member/profile/wearable 填最小档案卡；缺失项保持"待补充"，不臆造。 */
    private void fillSpecCards(JSONObject member, JSONObject profile, JSONObject wearable) {
        if (!isAdded()) return;
        int filled = 0;
        if (specValueBasic != null) {
            StringBuilder basic = new StringBuilder();
            JSONObject info = profile == null ? null : profile.optJSONObject("basic_info");
            String gender = member == null ? "" : NativePersonalData.clean(member.optString("gender", ""));
            if (gender.isEmpty() && info != null) gender = NativePersonalData.clean(info.optString("gender", ""));
            if (!gender.isEmpty()) {
                String genderLabel = "男".equals(gender) || "male".equalsIgnoreCase(gender)
                        ? UiTranslator.tr(requireContext(), "男")
                        : UiTranslator.tr(requireContext(), "女");
                basic.append(genderLabel);
            }
            String birth = member == null ? "" : NativePersonalData.clean(member.optString("birth_date", ""));
            if (birth.isEmpty() && info != null) birth = NativePersonalData.clean(info.optString("birth_date", ""));
            if (!birth.isEmpty()) {
                if (basic.length() > 0) basic.append(" · ");
                basic.append(birth.length() >= 4 ? birth.substring(0, 4) + " " + UiTranslator.tr(requireContext(), "年出生") : birth);
            }
            String constitution = profile == null ? "" : NativePersonalData.clean(profile.optString("constitution", ""));
            if (!constitution.isEmpty()) {
                if (basic.length() > 0) basic.append(" · ");
                basic.append(constitution);
            }
            if (basic.length() > 0) {
                specValueBasic.setText(truncateSpec(basic.toString(), 64));
                filled++;
            }
            specValueBasic.setTextColor(NativeUi.color(requireContext(),
                    basic.length() > 0 ? R.color.care_ink : R.color.care_muted));
        }
        if (specValueHistory != null) {
            String history = joinSpecItems(profile, "past_history");
            if (!history.isEmpty()) {
                specValueHistory.setText(truncateSpec(history, 70));
                filled++;
            }
        }
        if (specValueMeds != null) {
            String meds = joinSpecItems(profile, "medications");
            specValueMeds.setText(meds.isEmpty()
                    ? UiTranslator.tr(requireContext(), "待补充（只记录，不改医嘱）")
                    : truncateSpec(meds, 70));
            if (!meds.isEmpty()) filled++;
        }
        if (specValueAllergy != null) {
            String allergy = joinSpecItems(profile, "allergies");
            specValueAllergy.setText(allergy.isEmpty()
                    ? UiTranslator.tr(requireContext(), "待补充") : allergy);
            if (!allergy.isEmpty()) filled++;
        }
        if (specValueMetrics != null) {
            String metrics = "";
            RingDeviceStore ringStore = new RingDeviceStore(requireContext());
            boolean band = WearableProfiles.isBandDevice(requireContext());
            boolean today = java.time.LocalDate.now().toString().equals(ringStore.dayTotalDate());
            if (band && today && ringStore.dayStepsTotal() >= 0) {
                // 手环：只展示设备当日累计，不混入后端历史/无硬件指标。
                metrics = "步数 " + String.format(Locale.CHINA, "%,.0f", (double) ringStore.dayStepsTotal())
                        + " · 热量 " + String.format(Locale.CHINA, "%.0f kcal", ringStore.dayKcalTotal())
                        + " · 距离 " + String.format(Locale.CHINA, "%.2f km", ringStore.dayDistanceTotal());
            } else if (wearable != null && !band) {
                double sleep = wearable.optDouble("sleep_avg_hours", Double.NaN);
                double steps = wearable.optDouble("steps_daily_avg", Double.NaN);
                JSONObject bp = wearable.optJSONObject("blood_pressure_latest");
                StringBuilder sb = new StringBuilder();
                if (!Double.isNaN(steps) && steps > 0) sb.append("步数 ").append(String.format(Locale.CHINA, "%,.0f", steps));
                if (!Double.isNaN(sleep) && sleep > 0) {
                    if (sb.length() > 0) sb.append(" · ");
                    sb.append("睡眠 ").append(String.format(Locale.CHINA, "%.1fh", sleep));
                }
                String bpText = bp == null ? "" : BpDisplay.calibrated(requireContext(),
                        NativePersonalData.clean(bp.optString("value_text", "")));
                if (!bpText.isEmpty()) {
                    if (sb.length() > 0) sb.append(" · ");
                    sb.append("血压 ").append(bpText);
                }
                metrics = sb.toString();
            }
            specValueMetrics.setText(metrics.isEmpty()
                    ? UiTranslator.tr(requireContext(), "待同步") : metrics);
            if (!metrics.isEmpty()) filled++;
        }
        if (specValuePrefs != null) {
            String lifestyle = joinSpecItems(profile, "lifestyle");
            String constitution = profile == null ? "" : NativePersonalData.clean(profile.optString("constitution", ""));
            String prefs = lifestyle;
            if (prefs.isEmpty()) prefs = constitution;
            specValuePrefs.setText(prefs.isEmpty()
                    ? UiTranslator.tr(requireContext(), "待补充") : truncateSpec(prefs, 64));
            if (!prefs.isEmpty()) filled++;
        }
        if (specProfileCompleteness != null) {
            specProfileCompleteness.setText(Math.min(6, filled) + "/6");
        }
    }

    private static String truncateSpec(String text, int maxLen) {
        if (text == null) return "";
        String value = text.trim();
        if (value.length() <= maxLen) return value;
        return value.substring(0, maxLen).trim() + "…";
    }

    private static String joinSpecItems(JSONObject profile, String key) {
        if (profile == null) return "";
        JSONArray array = profile.optJSONArray(key);
        if (array == null) return NativePersonalData.clean(profile.optString(key, ""));
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < array.length() && sb.length() < 120; i++) {
            Object item = array.opt(i);
            String text = item instanceof JSONObject
                    ? firstNonEmptySpec((JSONObject) item) : NativePersonalData.clean(String.valueOf(item));
            if (text.isEmpty()) continue;
            if (sb.length() > 0) sb.append("、");
            sb.append(text);
        }
        return sb.toString();
    }

    private static String firstNonEmptySpec(JSONObject item) {
        for (String key : new String[]{"name", "condition", "title", "label", "text", "allergen", "reaction"}) {
            String value = NativePersonalData.clean(item.optString(key, ""));
            if (!value.isEmpty()) return value;
        }
        return "";
    }

    private int dp(int value) {
        return NativeUi.dp(requireContext(), value);
    }

    private void showUploadTypeDialog() {
        final String[] labels = {getString(R.string.care_upload_type_exam), getString(R.string.care_upload_type_report), getString(R.string.care_upload_type_record), getString(R.string.care_upload_type_medication), getString(R.string.care_upload_type_other)};
        final String[] types = {"exam", "report", "record", "medication", "other"};
        new androidx.appcompat.app.AlertDialog.Builder(requireContext())
                .setTitle(R.string.care_upload_type_title)
                .setItems(labels, (dialog, which) -> {
                    pendingDocType = types[which];
                    try {
                        documentPicker.launch("*/*");
                    } catch (Exception e) {
                        Toast.makeText(requireContext(), "无法打开文件选择器", Toast.LENGTH_SHORT).show();
                    }
                })
                .setNegativeButton(android.R.string.cancel, null)
                .show();
    }

    private void onDocumentsPicked(List<Uri> uris) {
        if (!isAdded() || getContext() == null) return;
        if (uris == null || uris.isEmpty()) return;
        if (careMemberId.isEmpty()) {
            Toast.makeText(requireContext(), "档案尚未加载，请稍后重试", Toast.LENGTH_SHORT).show();
            return;
        }
        uploadTotal = uris.size();
        uploadTerminal = 0;
        uploadFailed = 0;
        uploadProgress = new UploadProgressDialog(requireContext());
        uploadProgress.show(getString(R.string.lk_uploading, 5));
        uploadAnalysis = AnalysisProgress.create();
        uploadAnalysis.bind(uploadProgress.labelView(), getString(R.string.lk_uploading));
        uploadAnalysis.start();
        uploadDocuments(uris, 0, 0, 0);
    }

    /** task-25：解析阶段切到「正在解析报告… %」橙色动态百分比。 */
    private void startParsingProgress() {
        if (uploadProgress == null) return;
        if (uploadAnalysis != null) uploadAnalysis.cancel();
        uploadAnalysis = AnalysisProgress.create();
        uploadAnalysis.bind(uploadProgress.labelView(), getString(R.string.lk_parsing_report));
        uploadAnalysis.start();
    }

    /** 依次上传，避免一次性并发超过后端/网络限制。 */
    private void uploadDocuments(List<Uri> uris, int index, int success, int failed) {
        if (!isAdded() || getContext() == null) return;
        if (index >= uris.size()) {
            startParsingProgress();
            return;
        }
        DocumentUploader.upload(requireContext(), careMemberId, uris.get(index), pendingDocType, (ok, message, documentId) -> {
            if (!isAdded()) return;
            if (ok) {
                pollDocument(documentId);
            } else {
                uploadTerminal++;
                uploadFailed++;
                Toast.makeText(requireContext(), "第 " + (index + 1) + " 个失败：" + message, Toast.LENGTH_LONG).show();
                maybeFinishProgress();
            }
            uploadDocuments(uris, index + 1, success + (ok ? 1 : 0), failed + (ok ? 0 : 1));
        });
    }

    private void pollDocument(String documentId) {
        if (documentId == null || documentId.isEmpty()) {
            uploadTerminal++;
            maybeFinishProgress();
            return;
        }
        ApiClient api = new ApiClient(requireContext());
        api.get("/api/v1/records/documents/" + documentId, new ApiClient.JsonCallback() {
            @Override public void onSuccess(org.json.JSONObject data) {
                if (!isAdded()) return;
                String status = data.optString("status", "");
                String error = data.optString("error", "");
                if ("uploaded".equals(status) || "parsing".equals(status) || status.isEmpty()) {
                    startParsingProgress();
                    progressHandler.postDelayed(() -> pollDocument(documentId), 1500);
                    return;
                }
                uploadTerminal++;
                if (!"parsed".equals(status)) {
                    uploadFailed++;
                    if (!error.isEmpty()) {
                        Toast.makeText(requireContext(), "文档解析失败：" + error, Toast.LENGTH_LONG).show();
                    }
                }
                maybeFinishProgress();
            }
            @Override public void onError(String message) {
                if (!isAdded()) return;
                uploadTerminal++;
                uploadFailed++;
                maybeFinishProgress();
            }
        });
    }

    private void updateProgress(String label) {
        // task-25：弹窗文案统一由 AnalysisProgress 动态百分比接管，计数信息只保留在完成 Toast。
    }

    private void maybeFinishProgress() {
        if (uploadTotal > 0 && uploadTerminal >= uploadTotal) {
            if (uploadProgress != null) {
                String done = "完成：成功 " + (uploadTotal - uploadFailed) + " 个"
                        + (uploadFailed > 0 ? "，失败 " + uploadFailed + " 个" : "");
                if (uploadAnalysis != null) {
                    uploadAnalysis.succeed(done);
                    uploadAnalysis = null;
                } else {
                    uploadProgress.update(done);
                }
                progressHandler.postDelayed(() -> {
                    if (uploadProgress != null) uploadProgress.dismiss();
                    uploadProgress = null;
                    if (isAdded()) {
                        loadHealthOverview(getView());
                        Toast.makeText(requireContext(),
                                "上传完成：成功 " + (uploadTotal - uploadFailed) + " 个"
                                        + (uploadFailed > 0 ? "，失败 " + uploadFailed + " 个" : ""),
                                Toast.LENGTH_LONG).show();
                    }
                }, 1200);
            }
        }
    }

    private static String formatSleep(double hours) {
        int totalMinutes = (int) Math.round(hours * 60);
        return (totalMinutes / 60) + "h " + (totalMinutes % 60) + "m";
    }

    private static int completeness(JSONObject profile, JSONObject member, int checkupCount, int documentCount) {
        if (profile == null) profile = new JSONObject();
        int total = 13;
        int filled = 0;
        String name = member == null ? "" : NativePersonalData.clean(member.optString("name", ""));
        String gender = member == null ? "" : NativePersonalData.clean(member.optString("gender", ""));
        String birth = member == null ? "" : NativePersonalData.clean(member.optString("birth_date", ""));
        JSONObject basic = profile.optJSONObject("basic_info");
        if (basic == null) basic = new JSONObject();
        boolean hasBasic = !name.isEmpty() && (!gender.isEmpty() || !birth.isEmpty())
                && (!NativePersonalData.clean(basic.optString("height_cm", "")).isEmpty()
                    || !NativePersonalData.clean(basic.optString("weight_kg", "")).isEmpty()
                    || !NativePersonalData.clean(basic.optString("address", "")).isEmpty());
        if (hasBasic) filled++;
        if (!NativePersonalData.clean(profile.optString("constitution", "")).isEmpty()) filled++;
        if (hasArray(profile, "allergies")) filled++;
        if (hasArray(profile, "medications")) filled++;
        if (hasArray(profile, "past_history")) filled++;
        if (hasArray(profile, "family_history")) filled++;
        if (hasArray(profile, "surgeries")) filled++;
        if (hasArray(profile, "vaccinations")) filled++;
        JSONObject lifestyle = profile.optJSONObject("lifestyle");
        if (lifestyle != null && lifestyle.length() > 0) filled++;
        if (hasArray(profile, "supplements")) filled++;
        if (!NativePersonalData.clean(profile.optString("notes", "")).isEmpty()) filled++;
        if (checkupCount > 0) filled++;
        if (documentCount > 0) filled++;
        return Math.round((filled / (float) total) * 100);
    }

    private static boolean hasArray(JSONObject object, String key) {
        JSONArray array = object.optJSONArray(key);
        return array != null && array.length() > 0;
    }
}
