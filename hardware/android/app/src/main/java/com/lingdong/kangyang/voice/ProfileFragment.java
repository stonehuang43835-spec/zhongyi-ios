package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.BitmapShader;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.Shader;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.activity.result.ActivityResultLauncher;
import androidx.activity.result.contract.ActivityResultContracts;
import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatDelegate;
import androidx.core.content.ContextCompat;
import androidx.core.os.LocaleListCompat;
import androidx.fragment.app.Fragment;

import org.json.JSONObject;

/** 我的 - 账号、家庭、服务与退出。 */
public class ProfileFragment extends Fragment {
    private final Handler main = new Handler(Looper.getMainLooper());
    private android.content.BroadcastReceiver ringSyncReceiver;
    private final ActivityResultLauncher<String> avatarPicker =
            registerForActivityResult(new ActivityResultContracts.GetContent(), this::onAvatarPicked);
    private final ActivityResultLauncher<Intent> avatarCropLauncher =
            registerForActivityResult(new ActivityResultContracts.StartActivityForResult(), result -> {
                if (result.getResultCode() == android.app.Activity.RESULT_OK
                        && result.getData() != null) {
                    onCroppedAvatar(result.getData().getData());
                }
            });

    @Nullable
    @Override
    public View onCreateView(@NonNull LayoutInflater inflater, @Nullable ViewGroup container,
                             @Nullable Bundle savedInstanceState) {
        return inflater.inflate(R.layout.fragment_profile, container, false);
    }

    @Override
    public void onViewCreated(@NonNull View view, @Nullable Bundle savedInstanceState) {
        super.onViewCreated(view, savedInstanceState);
        SessionStore store = new SessionStore(requireContext());
        String name = store.displayName();
        String account = store.email();

        ((TextView) view.findViewById(R.id.tvProfileName)).setText(name);
        ((TextView) view.findViewById(R.id.tvProfilePhone)).setText(
                account.contains("@") ? account : "手机号 " + account);
        ((TextView) view.findViewById(R.id.tvProfileAvatar)).setText(name.isEmpty() ? "灵" : name.substring(0, 1));
        View avatarContainer = view.findViewById(R.id.avatarContainer);
        avatarContainer.setOnClickListener(v -> avatarPicker.launch("image/*"));
        view.findViewById(R.id.tvProfileAvatar).setOnClickListener(v -> avatarPicker.launch("image/*"));
        loadAvatar(view);

        String versionName = appVersionName();
        ((android.widget.TextView) view.findViewById(R.id.tvAppVersion)).setText("v" + versionName);
        ((TextView) view.findViewById(R.id.tvLanguageValue)).setText(languageLabel(store.language()));
        view.findViewById(R.id.menuLanguage).setOnClickListener(v -> showLanguageDialog(store));
        view.findViewById(R.id.btnAllServices).setOnClickListener(v ->
                startActivity(new Intent(requireContext(), ServiceHubActivity.class)));
        view.findViewById(R.id.btnEditProfile).setOnClickListener(v ->
                startActivity(new Intent(requireContext(), OnboardingActivity.class)));
        view.findViewById(R.id.btnProfileFamily).setOnClickListener(v ->
                startActivity(new Intent(requireContext(), RecordsCenterActivity.class)));
        view.findViewById(R.id.menuMembership).setOnClickListener(v ->
                startActivity(new Intent(requireContext(), MembershipActivity.class)));
        android.widget.TextView morningVoice = view.findViewById(R.id.tvMorningVoice);
        if (morningVoice != null) {
            morningVoice.setText(MorningGreeting.voiceEnabled(requireContext()) ? "语音开" : "语音关");
        }
        view.findViewById(R.id.menuVoiceRobot).setOnClickListener(v ->
                startActivity(new android.content.Intent(requireContext(), VoiceRobotActivity.class)));
        android.widget.TextView robotValue = view.findViewById(R.id.tvVoiceRobotValue);
        if (robotValue != null) robotValue.setText(VoiceRobotStore.label(requireContext(),
                VoiceRobotStore.voiceId(requireContext())));
        view.findViewById(R.id.menuMorningGreeting).setOnClickListener(v -> showMorningGreetingSettings());
        android.widget.TextView menuReferral = view.findViewById(R.id.tvMenuReferral);
        if (menuReferral != null) menuReferral.setText(UiTranslator.tr(requireContext(), "推荐有礼"));
        android.widget.TextView menuReferralSub = view.findViewById(R.id.tvMenuReferralSub);
        if (menuReferralSub != null) menuReferralSub.setText(UiTranslator.tr(requireContext(), "分享得积分"));
        view.findViewById(R.id.menuReferral).setOnClickListener(v ->
                startActivity(new Intent(requireContext(), ReferralActivity.class)));
        view.findViewById(R.id.menuRecords).setOnClickListener(v -> {
            if (getActivity() instanceof MainActivity) ((MainActivity) getActivity()).openCare();
        });
        view.findViewById(R.id.menuArchive).setOnClickListener(v ->
                startActivity(new Intent(requireContext(), HealthArchiveActivity.class)));
        android.view.View comm = view.findViewById(R.id.menuCommunication);
        if (comm != null) comm.setOnClickListener(v ->
                startActivity(new Intent(requireContext(), CommunicationRecordsActivity.class)));
        addDiseaseStrategyEntry(view);
        addPrivateKbEntry(view);
        view.findViewById(R.id.menuFollowUpPlan).setOnClickListener(v ->
                startActivity(new Intent(requireContext(), FollowUpPlanActivity.class)));
        view.findViewById(R.id.menuWakePhrase).setOnClickListener(v ->
                startActivity(new Intent(requireContext(), WakePhraseActivity.class)));
        view.findViewById(R.id.menuConsent).setOnClickListener(v ->
                startActivity(new Intent(requireContext(), ConsentPrivacyActivity.class)));
        View menuSafety = view.findViewById(R.id.menuSafety);
        if (menuSafety != null) {
            View safetyLabel = view.findViewById(R.id.tvMenuSafety);
            if (safetyLabel instanceof android.widget.TextView) {
                ((android.widget.TextView) safetyLabel).setText(
                        UiTranslator.tr(requireContext(), "安全边界与能力说明"));
            }
            menuSafety.setOnClickListener(v -> showSafetyBoundaryDialog());
        }
        view.findViewById(R.id.menuDevice).setOnClickListener(v ->
                startActivity(new Intent(requireContext(), DevicesActivity.class)));
        addRobotEntry(view);
        view.findViewById(R.id.menuYuchengRing).setOnClickListener(v ->
                startActivity(new Intent(requireContext(), YuchengRingActivity.class)));
        updateRingStatus(view);
        addViralRows(view);
        hideDuplicateFamilyArchiveRow(view);
        regroupHealthRows(view);
        regroupVoiceDeviceRows(view);
        regroupSafetyRows(view);
        regroupSettingsRows(view);
        reorganizeProfileMenu(view);
        installProfileSearch(view);
        loadMembershipUsage(view);
        view.findViewById(R.id.menuAbout).setOnClickListener(v -> new AlertDialog.Builder(requireContext())
                .setTitle(R.string.ujx_396c4b7ade31)
                .setMessage(R.string.ujx_393e769d23a1 + appVersionName() + " · 原生 Android\n\n用问询与记录，把日常照顾好。\n内容用于日常康养参考，不替代专业判断。")
                .setNegativeButton(R.string.ujx_cb63c62e50f8, null)
                .setNeutralButton("后台监测设置",
                        (d, w) -> startActivity(new Intent(requireContext(), BackgroundSettingsActivity.class)))
                .setPositiveButton(R.string.ujx_a6df38586d84, (dialog, which) -> UpdateManager.check(requireActivity(), true))
                .show());
        view.findViewById(R.id.menuLogout).setOnClickListener(v -> confirmLogout());
    }

    /** 「我的」直接放“灵动机器人”，不必再进全部服务里找。 */
    /** 「我的家庭」卡已直达家庭健康档案，删除重复的“家庭健康档案”行。 */
    private void hideDuplicateFamilyArchiveRow(View root) {
        View row = root.findViewById(R.id.menuRecords);
        if (row == null || !(row.getParent() instanceof ViewGroup)) return;
        ViewGroup parent = (ViewGroup) row.getParent();
        int index = parent.indexOfChild(row);
        if (index >= 0 && index + 1 < parent.getChildCount()
                && parent.getChildAt(index + 1).getClass().equals(View.class)) {
            parent.removeViewAt(index + 1);
        }
        parent.removeView(row);
    }

    /**
     * 2026-12-10 菜单重排：
     * 常用工具（长辈模式/外出定位/今日首检）→ 健康档案与计划 → 语音与设备 →
     * 其他（二级菜单）→ 康养服务 → 关于（语言/关于/退出）。
     */
    private void reorganizeProfileMenu(View root) {
        if (root == null || root.findViewWithTag("common_tools_card") != null) return;
        View membership = root.findViewById(R.id.menuMembership);
        if (membership == null || !(membership.getParent() instanceof LinearLayout)) return;
        LinearLayout menuCard = (LinearLayout) membership.getParent();
        if (!(menuCard.getParent() instanceof LinearLayout)) return;
        LinearLayout contentRoot = (LinearLayout) menuCard.getParent();

        View healthCard = root.findViewWithTag("health_group_card");
        View voiceCard = root.findViewWithTag("voice_device_group_card");
        View safetyCard = root.findViewWithTag("safety_group_card");
        View settingsCard = root.findViewWithTag("settings_group_card");
        View shareRow = root.findViewWithTag("viral_share_row");
        View oldOtherCard = shareRow != null && shareRow.getParent() instanceof LinearLayout
                ? (View) shareRow.getParent() : null;
        // “全部服务”是原有总入口，不能随旧卡片一起消失。
        View allServices = root.findViewById(R.id.btnAllServices);

        com.google.android.material.card.MaterialCardView commonCard =
                NativeUi.card(requireContext());
        commonCard.setTag("common_tools_card");
        LinearLayout commonBody = NativeUi.column(requireContext());
        commonBody.setPadding(dp(16), dp(14), dp(16), dp(14));
        commonBody.addView(NativeUi.sectionTitle(requireContext(), "常用工具"));
        int commonCount = 0;
        commonCount = moveRowToGroup(root.findViewWithTag("viral_elder_row"), commonBody, commonCount);
        commonCount = moveRowToGroup(root.findViewWithTag("elder_location_row"), commonBody, commonCount);
        commonCount = moveRowToGroup(root.findViewWithTag("first_check_row"), commonBody, commonCount);
        if (commonCount > 0) commonCard.addView(commonBody);

        com.google.android.material.card.MaterialCardView serviceCard =
                NativeUi.card(requireContext());
        serviceCard.setTag("service_group_card");
        LinearLayout serviceBody = NativeUi.column(requireContext());
        serviceBody.setPadding(dp(16), dp(14), dp(16), dp(14));
        serviceBody.addView(NativeUi.sectionTitle(requireContext(), "康养服务"));
        int serviceCount = 0;
        serviceCount = moveRowToGroup(membership, serviceBody, serviceCount);
        serviceCount = moveRowToGroup(root.findViewById(R.id.menuReferral), serviceBody, serviceCount);
        if (serviceCount > 0) serviceCard.addView(serviceBody);

        com.google.android.material.card.MaterialCardView aboutCard =
                NativeUi.card(requireContext());
        aboutCard.setTag("about_group_card");
        LinearLayout aboutBody = NativeUi.column(requireContext());
        aboutBody.setPadding(dp(16), dp(14), dp(16), dp(14));
        aboutBody.addView(NativeUi.sectionTitle(requireContext(), "关于"));
        int aboutCount = 0;
        aboutCount = moveRowToGroup(root.findViewById(R.id.menuLanguage), aboutBody, aboutCount);
        aboutCount = moveRowToGroup(root.findViewById(R.id.menuAbout), aboutBody, aboutCount);
        aboutCount = moveRowToGroup(root.findViewById(R.id.menuLogout), aboutBody, aboutCount);
        if (aboutCount > 0) aboutCard.addView(aboutBody);

        LinearLayout otherRow = menuRow(R.drawable.ic_sparkle, R.color.care_purple,
                "其他", "照护 / 隐私 / 本周小结 / 语音与方言 / 儿童模式",
                v -> startActivity(new Intent(requireContext(), OtherServicesActivity.class)));
        otherRow.setTag("other_services_row");
        com.google.android.material.card.MaterialCardView otherCard = NativeUi.card(requireContext());
        otherCard.setTag("other_services_card");
        otherCard.addView(otherRow);

        // 旧分组卡和旧标题整体移除，避免重复入口。
        removeFromParent(healthCard);
        removeFromParent(voiceCard);
        removeFromParent(safetyCard);
        removeFromParent(settingsCard);
        removeFromParent(oldOtherCard);
        if (allServices != null) removeFromParent(allServices);
        removeFromParent(menuCard);
        for (int i = contentRoot.getChildCount() - 1; i >= 0; i--) {
            android.view.View child = contentRoot.getChildAt(i);
            if (child instanceof TextView) {
                String value = ((TextView) child).getText().toString();
                if ("康养服务".equals(value) || "其他".equals(value)) {
                    contentRoot.removeViewAt(i);
                }
            }
        }

        int insertAt = contentRoot.getChildCount();
        android.view.View last = contentRoot.getChildAt(insertAt - 1);
        if (last instanceof TextView && last != healthCard && last != voiceCard) {
            insertAt--;
        }
        addMenuHeading(contentRoot, "常用工具", insertAt++);
        contentRoot.addView(commonCard, insertAt++, groupLp());
        if (healthCard != null) contentRoot.addView(healthCard, insertAt++, groupLp());
        if (voiceCard != null) contentRoot.addView(voiceCard, insertAt++, groupLp());
        addMenuHeading(contentRoot, "其他", insertAt++);
        contentRoot.addView(otherCard, insertAt++, groupLp());
        if (allServices != null) {
            // 保持原布局：52dp 高、淡紫底、左右 16dp，不要套用分组卡的 wrap_content。
            LinearLayout.LayoutParams allLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, dp(52));
            allLp.topMargin = dp(10);
            contentRoot.addView(allServices, insertAt++, allLp);
        }
        addMenuHeading(contentRoot, "康养服务", insertAt++);
        contentRoot.addView(serviceCard, insertAt++, groupLp());
        addMenuHeading(contentRoot, "关于", insertAt++);
        contentRoot.addView(aboutCard, insertAt, groupLp());
    }

    private LinearLayout.LayoutParams groupLp() {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        return lp;
    }

    private void addMenuHeading(LinearLayout content, String text, int index) {
        TextView label = NativeUi.text(requireContext(), text, 11,
                NativeUi.color(requireContext(), R.color.care_muted), true);
        label.setLetterSpacing(0.12f);
        label.setPadding(0, dp(18), 0, dp(8));
        content.addView(label, index);
    }

    private void removeFromParent(View view) {
        if (view == null || !(view.getParent() instanceof ViewGroup)) return;
        ((ViewGroup) view.getParent()).removeView(view);
    }

    /** 健康档案/计划收成独立卡，排在“康养服务”之后。 */
    private void regroupHealthRows(View root) {
        if (root == null || root.findViewWithTag("health_group_card") != null) return;
        View membership = root.findViewById(R.id.menuMembership);
        if (membership == null || !(membership.getParent() instanceof LinearLayout)) return;
        ViewGroup menuCard = (ViewGroup) membership.getParent();
        if (!(menuCard.getParent() instanceof LinearLayout)) return;
        // 注意：menuCard 的父级是页面唯一的 LinearLayout 内容容器，再往上才是
        // NestedScrollView。不能把新卡加到 NestedScrollView（只能有一个直接子 View）。
        LinearLayout contentRoot = (LinearLayout) menuCard.getParent();
        com.google.android.material.card.MaterialCardView card = NativeUi.card(requireContext());
        card.setTag("health_group_card");
        LinearLayout content = NativeUi.column(requireContext());
        content.setPadding(dp(16), dp(14), dp(16), dp(14));
        content.addView(NativeUi.sectionTitle(requireContext(), "健康档案与计划"));
        int added = 0;
        int[] ids = {R.id.menuArchive, R.id.menuCommunication, R.id.menuFollowUpPlan};
        for (int id : ids) {
            added = moveRowToGroup(root.findViewById(id), content, added);
        }
        String[] tags = {"disease_strategy_row", "private_kb_row"};
        for (String tag : tags) {
            added = moveRowToGroup(root.findViewWithTag(tag), content, added);
        }
        if (added == 0) return;
        card.addView(content);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        contentRoot.addView(card, contentRoot.indexOfChild(menuCard) + 1, lp);
    }

    /** 语音/设备收成独立卡，排在健康卡之后。 */
    private void regroupVoiceDeviceRows(View root) {
        if (root == null || root.findViewWithTag("voice_device_group_card") != null) return;
        View voice = root.findViewById(R.id.menuVoiceRobot);
        if (voice == null || !(voice.getParent() instanceof LinearLayout)) return;
        ViewGroup menuCard = (ViewGroup) voice.getParent();
        if (!(menuCard.getParent() instanceof LinearLayout)) return;
        LinearLayout contentRoot = (LinearLayout) menuCard.getParent();
        com.google.android.material.card.MaterialCardView card = NativeUi.card(requireContext());
        card.setTag("voice_device_group_card");
        LinearLayout content = NativeUi.column(requireContext());
        content.setPadding(dp(16), dp(14), dp(16), dp(14));
        content.addView(NativeUi.sectionTitle(requireContext(), "语音与设备"));
        int added = 0;
        int[] ids = {R.id.menuMorningGreeting, R.id.menuWakePhrase, R.id.menuVoiceRobot,
                R.id.menuDevice, R.id.menuYuchengRing};
        for (int id : ids) {
            added = moveRowToGroup(root.findViewById(id), content, added);
        }
        added = moveRowToGroup(root.findViewWithTag("robot_bind_row"), content, added);
        if (added == 0) return;
        card.addView(content);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        View healthCard = root.findViewWithTag("health_group_card");
        int index = healthCard == null ? contentRoot.indexOfChild(menuCard) + 1
                : contentRoot.indexOfChild(healthCard) + 1;
        contentRoot.addView(card, index, lp);
    }

    /** 设置与授权收成独立卡，语言/关于/退出不再散在“其他”。 */
    private void regroupSettingsRows(View root) {
        if (root == null || root.findViewWithTag("settings_group_card") != null) return;
        View language = root.findViewById(R.id.menuLanguage);
        if (language == null || !(language.getParent() instanceof LinearLayout)) return;
        ViewGroup inner = (ViewGroup) language.getParent();
        View otherCard = (View) inner.getParent();
        if (!(otherCard.getParent() instanceof LinearLayout)) return;
        LinearLayout contentRoot = (LinearLayout) otherCard.getParent();
        com.google.android.material.card.MaterialCardView card = NativeUi.card(requireContext());
        card.setTag("settings_group_card");
        LinearLayout content = NativeUi.column(requireContext());
        content.setPadding(dp(16), dp(14), dp(16), dp(14));
        content.addView(NativeUi.sectionTitle(requireContext(), "设置与帮助"));
        int added = 0;
        added = moveRowToGroup(root.findViewById(R.id.menuSafety), content, added);
        added = moveRowToGroup(root.findViewById(R.id.menuConsent), content, added);
        added = moveRowToGroup(root.findViewById(R.id.menuLanguage), content, added);
        added = moveRowToGroup(root.findViewById(R.id.menuAbout), content, added);
        LinearLayout background = NativeUi.row(requireContext());
        background.setGravity(android.view.Gravity.CENTER_VERTICAL);
        background.setPadding(0, dp(8), 0, dp(8));
        background.addView(NativeUi.iconCircle(requireContext(), R.drawable.ic_settings,
                R.color.care_purple, R.color.care_lavender));
        LinearLayout bgTexts = NativeUi.column(requireContext());
        bgTexts.setPadding(dp(12), 0, 0, 0);
        bgTexts.addView(NativeUi.text(requireContext(), "后台监测设置", 13,
                NativeUi.color(requireContext(), R.color.care_ink), false));
        bgTexts.addView(NativeUi.text(requireContext(), "保活 / 监测 / 同步", 10,
                NativeUi.color(requireContext(), R.color.care_sub), false));
        background.addView(bgTexts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        background.addView(NativeUi.text(requireContext(), "›", 20,
                NativeUi.color(requireContext(), R.color.care_muted), false));
        background.setOnClickListener(v ->
                startActivity(new Intent(requireContext(), BackgroundSettingsActivity.class)));
        if (added > 0) content.addView(NativeUi.divider(requireContext()));
        content.addView(background);
        added++;
        added = moveRowToGroup(root.findViewById(R.id.menuLogout), content, added);
        if (added == 0) return;
        card.addView(content);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        contentRoot.addView(card, contentRoot.indexOfChild(otherCard), lp);
    }

    /** 把一行从原父容器移到分组卡；顺带移除紧随其后的分隔线。 */
    private int moveRowToGroup(View row, LinearLayout content, int added) {
        if (row == null || !(row.getParent() instanceof ViewGroup)) return added;
        ViewGroup oldParent = (ViewGroup) row.getParent();
        int index = oldParent.indexOfChild(row);
        if (index >= 0 && index + 1 < oldParent.getChildCount()
                && oldParent.getChildAt(index + 1).getClass().equals(View.class)) {
            oldParent.removeViewAt(index + 1);
        }
        oldParent.removeView(row);
        if (added > 0) content.addView(NativeUi.divider(requireContext()));
        content.addView(row);
        return added + 1;
    }

    /** 把散在“其他”里的家人/安全入口收成独立卡片，避免急症入口被埋。 */
    private void regroupSafetyRows(View root) {
        if (root == null || root.findViewWithTag("safety_group_card") != null) return;
        View language = root.findViewById(R.id.menuLanguage);
        if (language == null || !(language.getParent() instanceof LinearLayout)) return;
        ViewGroup inner = (ViewGroup) language.getParent();
        if (!(inner.getParent() instanceof View)) return;
        View otherCard = (View) inner.getParent();
        if (!(otherCard.getParent() instanceof LinearLayout)) return;
        LinearLayout contentRoot = (LinearLayout) otherCard.getParent();

        com.google.android.material.card.MaterialCardView card = NativeUi.card(requireContext());
        card.setTag("safety_group_card");
        LinearLayout content = NativeUi.column(requireContext());
        content.setPadding(dp(16), dp(14), dp(16), dp(14));
        content.addView(NativeUi.sectionTitle(requireContext(), "家人与安全"));
        String[] tags = {"emergency_row", "elder_location_row", "family_care_row",
                "check_in_row", "caregiver_scripts_row", "burnout_row"};
        int added = 0;
        for (String tag : tags) {
            View row = root.findViewWithTag(tag);
            if (row == null || !(row.getParent() instanceof ViewGroup)) continue;
            ViewGroup oldParent = (ViewGroup) row.getParent();
            int index = oldParent.indexOfChild(row);
            if (index >= 0 && index + 1 < oldParent.getChildCount()
                    && oldParent.getChildAt(index + 1).getClass().equals(View.class)) {
                oldParent.removeViewAt(index + 1);
            }
            oldParent.removeView(row);
            if (added > 0) content.addView(NativeUi.divider(requireContext()));
            content.addView(row);
            added++;
        }
        if (added == 0) return;
        card.addView(content);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        contentRoot.addView(card, contentRoot.indexOfChild(otherCard), lp);
    }

    /** 我的顶部搜索：直接筛选当前所有可点击行，点结果等价于点原入口。 */
    private void installProfileSearch(View view) {
        if (!(view instanceof androidx.core.widget.NestedScrollView)) return;
        View child = ((androidx.core.widget.NestedScrollView) view).getChildAt(0);
        if (!(child instanceof LinearLayout)) return;
        final LinearLayout content = (LinearLayout) child;
        if (content.findViewWithTag("profile_search_entry") != null) return;
        LinearLayout row = NativeUi.row(requireContext());
        row.setTag("profile_search_entry");
        row.setGravity(android.view.Gravity.CENTER_VERTICAL);
        row.setPadding(dp(14), dp(10), dp(14), dp(10));
        row.setBackgroundResource(R.drawable.bg_card);
        row.addView(NativeUi.iconCircle(requireContext(), R.drawable.ic_search,
                R.color.care_purple, R.color.care_lavender));
        LinearLayout texts = NativeUi.column(requireContext());
        texts.setPadding(dp(12), 0, 0, 0);
        texts.addView(NativeUi.text(requireContext(), "搜索功能", 13,
                NativeUi.color(requireContext(), R.color.care_ink), true));
        texts.addView(NativeUi.text(requireContext(), "档案 / 报告 / 设备 / 设置", 10,
                NativeUi.color(requireContext(), R.color.care_sub), false));
        row.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        row.addView(NativeUi.text(requireContext(), "›", 20,
                NativeUi.color(requireContext(), R.color.care_muted), false));
        row.setOnClickListener(v -> showProfileSearch(content));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        content.addView(row, Math.min(2, content.getChildCount()), lp);
    }

    private void showProfileSearch(LinearLayout content) {
        LinearLayout box = NativeUi.column(requireContext());
        box.setPadding(dp(18), dp(6), dp(18), dp(6));
        final android.widget.EditText input = new android.widget.EditText(requireContext());
        input.setHint(UiTranslator.tr(requireContext(), "输入功能名，如 报告、设备、SOS"));
        input.setSingleLine(true);
        input.setTextSize(14);
        box.addView(input);
        final LinearLayout results = NativeUi.column(requireContext());
        box.addView(results, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        final androidx.appcompat.app.AlertDialog dialog = new AlertDialog.Builder(requireContext())
                .setTitle("搜索功能")
                .setView(box)
                .setNegativeButton("取消", null)
                .create();
        final java.util.List<View> rows = new java.util.ArrayList<>();
        collectSearchRows(content, rows);
        input.addTextChangedListener(new android.text.TextWatcher() {
            @Override public void beforeTextChanged(CharSequence s, int start, int count, int after) {}
            @Override public void onTextChanged(CharSequence s, int start, int before, int count) {
                renderSearchResults(results, rows, s.toString().trim(), dialog);
            }
            @Override public void afterTextChanged(android.text.Editable s) {}
        });
        renderSearchResults(results, rows, "", dialog);
        dialog.show();
    }

    private void collectSearchRows(View view, java.util.List<View> out) {
        if (view instanceof LinearLayout && view.hasOnClickListeners()
                && !"profile_search_entry".equals(view.getTag())) {
            out.add(view);
        }
        if (view instanceof ViewGroup) {
            ViewGroup group = (ViewGroup) view;
            for (int i = 0; i < group.getChildCount(); i++) {
                collectSearchRows(group.getChildAt(i), out);
            }
        }
    }

    private void renderSearchResults(LinearLayout results, java.util.List<View> rows,
                                     String query, androidx.appcompat.app.AlertDialog dialog) {
        results.removeAllViews();
        if (query.isEmpty()) {
            java.util.List<String> recent = recentSearches();
            if (recent.isEmpty()) {
                results.addView(NativeUi.text(requireContext(), "输入关键词后显示匹配功能", 12,
                        NativeUi.color(requireContext(), R.color.care_muted), false));
                return;
            }
            results.addView(NativeUi.text(requireContext(), "最近使用", 11,
                    NativeUi.color(requireContext(), R.color.care_muted), false));
            for (final String label : recent) {
                TextView item = NativeUi.text(requireContext(), label, 13,
                        NativeUi.color(requireContext(), R.color.care_ink), false);
                item.setPadding(dp(10), dp(12), dp(10), dp(12));
                item.setOnClickListener(v -> {
                    dialog.dismiss();
                    View row = findRowByText(rows, label);
                    if (row != null) row.performClick();
                    else inputForRetry(label);
                });
                results.addView(item);
            }
            return;
        }
        int shown = 0;
        for (final View row : rows) {
            String text = rowText(row);
            if (!text.toLowerCase().contains(query.toLowerCase())) continue;
            TextView item = NativeUi.text(requireContext(), text, 13,
                    NativeUi.color(requireContext(), R.color.care_ink), false);
            item.setPadding(dp(10), dp(12), dp(10), dp(12));
            item.setOnClickListener(v -> {
                dialog.dismiss();
                recordSearch(text);
                row.performClick();
            });
            results.addView(item);
            if (++shown >= 10) break;
        }
        if (shown == 0) {
            results.addView(NativeUi.text(requireContext(), "没有找到，换个关键词试试", 12,
                    NativeUi.color(requireContext(), R.color.care_sub), false));
        }
    }

    private void inputForRetry(String label) {
        NativeUi.toast(requireContext(), label + " 入口已变化，请重新搜索");
    }

    private View findRowByText(java.util.List<View> rows, String label) {
        for (View row : rows) {
            if (rowText(row).contains(label)) return row;
        }
        return null;
    }

    private java.util.List<String> recentSearches() {
        String raw = requireContext().getSharedPreferences("profile_search", 0)
                .getString("recent", "");
        java.util.List<String> out = new java.util.ArrayList<>();
        if (raw == null || raw.isEmpty()) return out;
        for (String part : raw.split("\\n")) {
            if (!part.trim().isEmpty()) out.add(part.trim());
        }
        return out;
    }

    private void recordSearch(String text) {
        String label = text.length() > 40 ? text.substring(0, 40) : text;
        java.util.List<String> out = recentSearches();
        out.remove(label);
        out.add(0, label);
        while (out.size() > 5) out.remove(out.size() - 1);
        requireContext().getSharedPreferences("profile_search", 0).edit()
                .putString("recent", android.text.TextUtils.join("\n", out)).apply();
    }

    private String rowText(View view) {
        StringBuilder sb = new StringBuilder();
        if (view instanceof TextView) {
            CharSequence text = ((TextView) view).getText();
            if (text != null) sb.append(text).append(' ');
        }
        if (view instanceof ViewGroup) {
            ViewGroup group = (ViewGroup) view;
            for (int i = 0; i < group.getChildCount(); i++) {
                sb.append(rowText(group.getChildAt(i)));
            }
        }
        return sb.toString();
    }

    private void addRobotEntry(View root) {
        View anchor = root.findViewById(R.id.menuDevice);
        if (anchor == null || root.findViewWithTag("robot_bind_row") != null) return;
        if (!(anchor.getParent() instanceof LinearLayout)) return;
        LinearLayout parent = (LinearLayout) anchor.getParent();
        LinearLayout row = NativeUi.row(requireContext());
        row.setTag("robot_bind_row");
        row.setPadding(NativeUi.dp(requireContext(), 0), NativeUi.dp(requireContext(), 5),
                NativeUi.dp(requireContext(), 0), NativeUi.dp(requireContext(), 5));
        row.addView(NativeUi.iconCircle(requireContext(), R.drawable.ic_chat,
                R.color.care_purple, R.color.care_lavender));
        LinearLayout texts = NativeUi.column(requireContext());
        texts.setPadding(NativeUi.dp(requireContext(), 12), 0, 0, 0);
        texts.addView(NativeUi.text(requireContext(), "灵动机器人", 14,
                NativeUi.color(requireContext(), R.color.care_ink), true));
        texts.addView(NativeUi.text(requireContext(), "扫码绑定、家庭语音设备", 9,
                NativeUi.color(requireContext(), R.color.care_sub), false));
        row.addView(texts, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        row.addView(NativeUi.icon(requireContext(), R.drawable.ic_chevron,
                R.color.care_muted), new LinearLayout.LayoutParams(
                NativeUi.dp(requireContext(), 15), NativeUi.dp(requireContext(), 15)));
        row.setClickable(true);
        row.setOnClickListener(v -> startActivity(new Intent(requireContext(), RobotBindActivity.class)));
        parent.addView(row);
    }

    /** 「我的」新增独立「复检计划」入口；不再把趋势内容塞在档案概览里。 */
    private void addFollowUpPlanEntry(View root) {
        View archive = root.findViewById(R.id.menuArchive);
        if (archive == null || !(archive.getParent() instanceof LinearLayout)) return;
        LinearLayout parent = (LinearLayout) archive.getParent();
        if (root.findViewWithTag("followup_plan_row") != null) return;
        LinearLayout row = NativeUi.row(requireContext());
        row.setTag("followup_plan_row");
        row.setPadding(NativeUi.dp(requireContext(), 0), NativeUi.dp(requireContext(), 5),
                NativeUi.dp(requireContext(), 0), NativeUi.dp(requireContext(), 5));
        row.addView(NativeUi.iconCircle(requireContext(), R.drawable.ic_bell,
                R.color.care_orange, R.color.care_peach));
        LinearLayout texts = NativeUi.column(requireContext());
        texts.setPadding(NativeUi.dp(requireContext(), 12), 0, 0, 0);
        texts.addView(NativeUi.text(requireContext(), "复检计划", 14,
                NativeUi.color(requireContext(), R.color.care_ink), true));
        texts.addView(NativeUi.text(requireContext(),
                "检验趋势 · 下次复查 · 提前一天提醒", 9,
                NativeUi.color(requireContext(), R.color.care_sub), false));
        row.addView(texts, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        row.addView(NativeUi.icon(requireContext(), R.drawable.ic_chevron,
                R.color.care_muted), new LinearLayout.LayoutParams(
                NativeUi.dp(requireContext(), 14), NativeUi.dp(requireContext(), 14)));
        row.setOnClickListener(v -> startActivity(new Intent(requireContext(), FollowUpPlanActivity.class)));
        int index = parent.indexOfChild(archive);
        parent.addView(row, index < 0 ? parent.getChildCount() : index + 1);
    }

    /** 我的知识库：个人私库上传 + RAG-Wiki。 */
    private void addPrivateKbEntry(View root) {
        if (root == null) return;
        View archive = root.findViewById(R.id.menuArchive);
        if (archive == null || !(archive.getParent() instanceof LinearLayout)) return;
        final LinearLayout parent = (LinearLayout) archive.getParent();
        if (parent.findViewWithTag("private_kb_row") != null) return;
        LinearLayout row = NativeUi.row(requireContext());
        row.setTag("private_kb_row");
        row.setGravity(android.view.Gravity.CENTER_VERTICAL);
        row.setPadding(0, dp(14), 0, dp(14));
        row.setClickable(true);
        row.addView(NativeUi.iconCircle(requireContext(), R.drawable.ic_lock,
                R.color.care_purple, R.color.care_lavender));
        LinearLayout texts = NativeUi.column(requireContext());
        texts.setPadding(dp(12), 0, 0, 0);
        texts.addView(NativeUi.text(requireContext(), "我的知识库", 12,
                NativeUi.color(requireContext(), R.color.care_ink), true));
        texts.addView(NativeUi.text(requireContext(),
                "上传自己的资料 · 私有 RAG-Wiki · 只自己可见", 9,
                NativeUi.color(requireContext(), R.color.care_sub), false));
        row.addView(texts, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        row.addView(NativeUi.text(requireContext(), "›", 18,
                NativeUi.color(requireContext(), R.color.care_muted), false));
        row.setOnClickListener(v -> startActivity(
                new Intent(requireContext(), PrivateKbActivity.class)));
        int index = parent.indexOfChild(archive) + 1;
        parent.addView(row, index);
    }

    /** 我的慢病策略：把《慢病与大病全域康养策略矩阵 V1.0》做成可查页面。 */
    private void addDiseaseStrategyEntry(View root) {
        if (root == null) return;
        View archive = root.findViewById(R.id.menuArchive);
        if (archive == null || !(archive.getParent() instanceof LinearLayout)) return;
        final LinearLayout parent = (LinearLayout) archive.getParent();
        if (parent.findViewWithTag("disease_strategy_row") != null) return;
        LinearLayout row = NativeUi.row(requireContext());
        row.setTag("disease_strategy_row");
        row.setGravity(android.view.Gravity.CENTER_VERTICAL);
        row.setPadding(0, dp(14), 0, dp(14));
        row.setClickable(true);
        LinearLayout texts = NativeUi.column(requireContext());
        texts.addView(NativeUi.text(requireContext(), "我的慢病策略", 12,
                NativeUi.color(requireContext(), R.color.care_ink), true));
        texts.addView(NativeUi.text(requireContext(),
                "按疾病原型看关键指标、复查节奏、恶化信号与边界", 9,
                NativeUi.color(requireContext(), R.color.care_sub), false));
        row.addView(texts, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        row.addView(NativeUi.text(requireContext(), "›", 18,
                NativeUi.color(requireContext(), R.color.care_muted), false));
        row.setOnClickListener(v -> startActivity(
                new Intent(requireContext(), DiseaseStrategyActivity.class)));
        int index = parent.indexOfChild(archive) + 1;
        parent.addView(row, index);
    }

    /** 每日问候设置：语音开关 + 预览。 */
    private void showMorningGreetingSettings() {
        boolean enabled = MorningGreeting.voiceEnabled(requireContext());
        boolean greeted = MorningGreeting.hasGreetedToday(requireContext());
        new AlertDialog.Builder(requireContext())
                .setTitle("每日问候语")
                .setMessage("今日问候：" + (greeted ? "已问候" : "待问候")
                        + "。\n\n这不是简单寒暄：每天 05:00–11:00 首次打开 App 时，AI 康养师会结合最近睡眠、心率/血氧、近期复查安排，"
                        + "给出一句今天的专业重点和建议；默认语音播报，可在此关闭。")
                .setNeutralButton(enabled ? "关闭语音播报" : "开启语音播报", (d, w) -> {
                    boolean next = !MorningGreeting.voiceEnabled(requireContext());
                    MorningGreeting.setVoiceEnabled(requireContext(), next);
                    android.widget.TextView tv = requireView().findViewById(R.id.tvMorningVoice);
                    if (tv != null) tv.setText(next ? "语音开" : "语音关");
                    Toast.makeText(requireContext(), next ? "已开启语音播报" : "已关闭语音播报",
                            Toast.LENGTH_SHORT).show();
                })
                .setPositiveButton("预览今日问候", (d, w) ->
                        MorningGreeting.maybeShow(requireActivity(), true))
                .setNegativeButton("取消", null)
                .show();
    }

    private String memberId = "";

    @Override
    public void onResume() {
        super.onResume();
        View root = getView();
        if (root != null) updateRingStatus(root);
        if (ringSyncReceiver == null) {
            ringSyncReceiver = new android.content.BroadcastReceiver() {
                @Override public void onReceive(android.content.Context context, Intent intent) {
                    View current = getView();
                    if (current != null && isAdded()) updateRingStatus(current);
                }
            };
            ContextCompat.registerReceiver(requireContext(), ringSyncReceiver,
                    new android.content.IntentFilter(RingAutoSync.ACTION_RING_SYNCED),
                    ContextCompat.RECEIVER_NOT_EXPORTED);
        }
    }

    @Override
    public void onPause() {
        if (ringSyncReceiver != null) {
            try {
                requireContext().unregisterReceiver(ringSyncReceiver);
            } catch (Throwable ignored) {
            }
            ringSyncReceiver = null;
        }
        super.onPause();
    }

    /** task-81：分享成果卡 / 长辈模式入口；2026-12-06 外出定位入口 + 统一“箭头 + 分隔线”。 */
    private void addViralRows(View root) {
        if (root == null) return;
        View languageRow = root.findViewById(R.id.menuLanguage);
        if (languageRow == null || !(languageRow.getParent() instanceof LinearLayout)) return;
        LinearLayout parent = (LinearLayout) languageRow.getParent();
        if (root.findViewWithTag("viral_share_row") != null) return;

        int index = parent.indexOfChild(languageRow);

        LinearLayout shareRow = menuRow(R.drawable.ic_sparkle, R.color.care_orange,
                getString(R.string.share_entry_title), getString(R.string.share_entry_desc),
                v -> startActivity(new Intent(requireContext(), ShareCardActivity.class)));
        shareRow.setTag("viral_share_row");
        parent.addView(shareRow, index++);
        parent.addView(NativeUi.divider(requireContext()), index++);

        final TextView elderTitle = menuTitle(getString(R.string.elder_mode_title));
        final TextView elderDesc = menuDesc(getString(R.string.elder_mode_desc));
        LinearLayout elderRow = menuRow(R.drawable.ic_moon, R.color.care_purple,
                elderTitle, elderDesc, v -> {
                    boolean enabled = !ElderMode.isEnabled(requireContext());
                    ElderMode.setEnabled(requireContext(), enabled);
                    updateElderRow(elderTitle, elderDesc);
                    NativeUi.toast(requireContext(), getString(enabled
                            ? R.string.elder_mode_on : R.string.elder_mode_off));
                    if (getActivity() != null) getActivity().recreate();
                });
        elderRow.setTag("viral_elder_row");
        updateElderRow(elderTitle, elderDesc);
        parent.addView(elderRow, index++);
        parent.addView(NativeUi.divider(requireContext()), index++);

        LinearLayout locationRow = menuRow(R.drawable.ic_location_pin, R.color.care_green,
                "外出定位", "外出设置 · 外出记录 · 轨迹地图",
                v -> startActivity(new Intent(requireContext(), ElderLocationHomeActivity.class)));
        locationRow.setTag("elder_location_row");
        parent.addView(locationRow, index++);
        parent.addView(NativeUi.divider(requireContext()), index++);

        LinearLayout firstCheckRow = menuRow(R.drawable.ic_leaf, R.color.care_purple,
                "今日首检", "拍正面照和舌照，给出今天要注意的事",
                v -> startActivity(new Intent(requireContext(), FirstCheckActivity.class)));
        firstCheckRow.setTag("first_check_row");
        parent.addView(firstCheckRow, index++);
        parent.addView(NativeUi.divider(requireContext()), index++);

        LinearLayout scriptsRow = menuRow(R.drawable.ic_heart, R.color.care_hermes_orange,
                "照护话术卡", "不肯吃药 / 反复问 / 情绪激动 / 不肯就医，照着说",
                v -> startActivity(new Intent(requireContext(), CaregiverScriptsActivity.class)));
        scriptsRow.setTag("caregiver_scripts_row");
        parent.addView(scriptsRow, index++);
        parent.addView(NativeUi.divider(requireContext()), index++);

        LinearLayout burnoutRow = menuRow(R.drawable.ic_shield, R.color.care_purple,
                "照护者状态", "6 道题，看看自己累到什么程度",
                v -> startActivity(new Intent(requireContext(), BurnoutActivity.class)));
        burnoutRow.setTag("burnout_row");
        parent.addView(burnoutRow, index++);
        parent.addView(NativeUi.divider(requireContext()), index++);

        LinearLayout referralRow = menuRow(R.drawable.ic_file, R.color.care_hermes_orange,
                "就医转介单", "慢病 / 用药 / 指标 / 检查整理成一页，给医生看",
                v -> startActivity(new Intent(requireContext(), ReferralActivity.class)));
        referralRow.setTag("referral_row");
        parent.addView(referralRow, index++);
        parent.addView(NativeUi.divider(requireContext()), index++);

        LinearLayout familyCareRow = menuRow(R.drawable.ic_family, R.color.care_green,
                "家人留言与节日", "给家人留句话；提前知道生日和节日",
                v -> startActivity(new Intent(requireContext(), FamilyCareActivity.class)));
        familyCareRow.setTag("family_care_row");
        parent.addView(familyCareRow, index++);
        parent.addView(NativeUi.divider(requireContext()), index++);

        LinearLayout emergencyRow = menuRow(R.drawable.ic_heart, R.color.care_hermes_orange,
                "紧急求助", "通知家人并共享位置，或一键拨打 120",
                v -> EmergencyActions.show(requireContext()));
        emergencyRow.setTag("emergency_row");
        parent.addView(emergencyRow, index++);
        parent.addView(NativeUi.divider(requireContext()), index++);

        LinearLayout privacyRow = menuRow(R.drawable.ic_lock, R.color.care_muted,
                "隐私与授权", "看哪些数据在采集，随时撤回",
                v -> startActivity(new Intent(requireContext(), PrivacyActivity.class)));
        privacyRow.setTag("privacy_row");
        parent.addView(privacyRow, index++);
        parent.addView(NativeUi.divider(requireContext()), index++);

        LinearLayout weeklyRow = menuRow(R.drawable.ic_sparkle, R.color.care_purple,
                "本周小结", "一句话结论 + 这周过得怎么样",
                v -> startActivity(new Intent(requireContext(), WeeklyStoryActivity.class)));
        weeklyRow.setTag("weekly_story_row");
        parent.addView(weeklyRow, index++);
        parent.addView(NativeUi.divider(requireContext()), index++);

        LinearLayout checkInRow = menuRow(R.drawable.ic_check, R.color.care_green,
                "报个平安", "起床了 / 出门了 / 回来了，一点就告诉家人",
                v -> startActivity(new Intent(requireContext(), CheckInActivity.class)));
        checkInRow.setTag("check_in_row");
        parent.addView(checkInRow, index++);
        parent.addView(NativeUi.divider(requireContext()), index++);

        LinearLayout dialectRow = menuRow(R.drawable.ic_chat, R.color.care_purple,
                "语音与方言", "普通话 / 粤语 / 四川话",
                v -> startActivity(new Intent(requireContext(), DialectActivity.class)));
        dialectRow.setTag("dialect_row");
        parent.addView(dialectRow, index++);
        parent.addView(NativeUi.divider(requireContext()), index++);

        // S9 儿童模式（轻量版）：点一下开关，回首页生效；行内副标题即时更新。
        boolean childOn = ChildModeStore.isEnabled(requireContext());
        LinearLayout childRow = menuRow(R.drawable.ic_user, R.color.care_hermes_orange,
                "儿童模式", childOn ? "已开启 · 首页用小朋友的称呼" : "给家里小朋友用（轻量版）",
                v -> {
                    boolean next = !ChildModeStore.isEnabled(requireContext());
                    ChildModeStore.setEnabled(requireContext(), next);
                    setMenuDesc((LinearLayout) v,
                            next ? "已开启 · 首页用小朋友的称呼" : "给家里小朋友用（轻量版）");
                    NativeUi.toast(requireContext(), next ? "儿童模式已开启，回首页生效" : "儿童模式已关闭");
                });
        childRow.setTag("child_mode_row");
        parent.addView(childRow, index++);
        parent.addView(NativeUi.divider(requireContext()), index++);
    }

    /** 更新菜单行的副标题（S9 儿童模式开关后状态即时可见）。 */
    private void setMenuDesc(LinearLayout row, String text) {
        if (row == null || text == null) return;
        for (int i = 0; i < row.getChildCount(); i++) {
            android.view.View child = row.getChildAt(i);
            if (!(child instanceof LinearLayout)) continue;
            LinearLayout texts = (LinearLayout) child;
            if (texts.getChildCount() >= 2 && texts.getChildAt(1) instanceof android.widget.TextView) {
                ((android.widget.TextView) texts.getChildAt(1)).setText(text);
                return;
            }
        }
    }

    private LinearLayout menuRow(int iconRes, int tintRes, String title, String desc,
                                 View.OnClickListener onClick) {
        return menuRow(iconRes, tintRes, menuTitle(title), menuDesc(desc), onClick);
    }

    private LinearLayout menuRow(int iconRes, int tintRes, TextView title, TextView desc,
                                 View.OnClickListener onClick) {
        LinearLayout row = NativeUi.row(requireContext());
        row.setGravity(android.view.Gravity.CENTER_VERTICAL);
        row.setPadding(0, dp(12), 0, dp(12));
        row.setOnClickListener(onClick);
        row.addView(NativeUi.icon(requireContext(), iconRes, tintRes),
                new LinearLayout.LayoutParams(dp(18), dp(18)));
        LinearLayout texts = NativeUi.column(requireContext());
        texts.setPadding(dp(12), 0, 0, 0);
        texts.addView(title);
        texts.addView(desc);
        row.addView(texts, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        row.addView(NativeUi.icon(requireContext(), R.drawable.ic_chevron, R.color.care_muted),
                new LinearLayout.LayoutParams(dp(14), dp(14)));
        return row;
    }

    private TextView menuTitle(String value) {
        return NativeUi.text(requireContext(), value, 12,
                NativeUi.color(requireContext(), R.color.care_ink), true);
    }

    private TextView menuDesc(String value) {
        return NativeUi.text(requireContext(), value, 9,
                NativeUi.color(requireContext(), R.color.care_sub), false);
    }

    private void updateElderRow(TextView title, TextView desc) {
        if (title == null) return;
        boolean enabled = ElderMode.isEnabled(requireContext());
        title.setText(getString(R.string.elder_mode_title)
                + (enabled ? " · 已开启" : " · 已关闭"));
        if (desc != null) desc.setText(getString(R.string.elder_mode_desc));
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }

    private void updateRingStatus(View root) {
        TextView tv = root.findViewById(R.id.tvRingStatus);
        if (tv == null) return;
        // task-68：显示「<设备名> 已连接 · 电量 XX%」；离线显示上次连接时间/电量未知。
        RingDeviceStore deviceStore = new RingDeviceStore(requireContext());
        android.util.Log.i("WearableUX", "ring status bound=" + deviceStore.isBound()
                + " connected=" + RingConnectionState.isConnected()
                + " name=" + deviceStore.displayName() + " battery=" + deviceStore.battery());
        String deviceName = deviceStore.displayName();
        if (deviceName.isEmpty()) deviceName = getString(R.string.wearable_connected_generic);
        // 2026-12-12（WEAR-006 补漏）：原来直接 deviceStore.battery() 判低电/显示，
        // 绕过可信度判定——档位误读（3 格→3%）会被当成"电量低"误报，
        // 一周前的旧高值会被当成"当前电量"。
        WearableBattery.Verdict batteryVerdict = WearableBattery.evaluate(requireContext());
        int battery = batteryVerdict.percent;
        boolean bound = deviceStore.isBound();
        if (RingConnectionState.isConnected()) {
            if (WearableBattery.shouldWarnLow(batteryVerdict)) {
                tv.setText(getString(R.string.wearable_low_battery, deviceName, battery));
                tv.setTextColor(ContextCompat.getColor(requireContext(), R.color.care_hermes_orange));
            } else if (batteryVerdict.level == WearableBattery.Level.FRESH
                    || batteryVerdict.level == WearableBattery.Level.AGING) {
                tv.setText(getString(R.string.wearable_connected_battery, deviceName, battery));
                tv.setTextColor(ContextCompat.getColor(requireContext(), R.color.care_green));
            } else if (batteryVerdict.level == WearableBattery.Level.SUSPECT
                    || batteryVerdict.level == WearableBattery.Level.STALE) {
                // 不可信/旧值：如实展示判定文案，不得再当成"当前电量"。
                tv.setText(WearableBattery.describe(requireContext(), batteryVerdict, null));
                tv.setTextColor(ContextCompat.getColor(requireContext(), R.color.care_hermes_orange));
            } else {
                tv.setText(getString(R.string.wearable_connected_battery_unknown, deviceName));
                tv.setTextColor(ContextCompat.getColor(requireContext(), R.color.care_green));
            }
        } else if (bound) {
            long lastSync = deviceStore.lastSyncAt();
            String time = lastSync > 0 ? WearableFreshness.format(lastSync) : "--";
            tv.setText(getString(R.string.wearable_offline_battery, deviceName, time));
            tv.setTextColor(ContextCompat.getColor(requireContext(), R.color.care_sub));
        } else {
            tv.setText(R.string.care_device_disconnected);
            tv.setTextColor(ContextCompat.getColor(requireContext(), R.color.care_muted));
        }
    }

    private void loadAvatar(View root) {
        ApiClient api = new ApiClient(requireContext());
        api.get("/api/v1/onboarding/status", new ApiClient.JsonCallback() {
            @Override public void onSuccess(org.json.JSONObject data) {
                memberId = data.optString("member_id", "");
                if (memberId.isEmpty()) return;
                api.get("/api/v1/records/members/" + memberId, new ApiClient.JsonCallback() {
                    @Override public void onSuccess(org.json.JSONObject dossier) {
                        org.json.JSONObject member = dossier.optJSONObject("member");
                        if (member == null) return;
                        showAvatar(member.optString("avatar_url", ""));
                    }
                    @Override public void onError(String message) { }
                });
            }
            @Override public void onError(String message) { }
        });
    }

    private void onAvatarPicked(Uri uri) {
        if (uri == null) return;
        if (memberId.isEmpty()) {
            Toast.makeText(requireContext(), getString(R.string.avatar_reading), Toast.LENGTH_SHORT).show();
            return;
        }
        try {
            Intent crop = new Intent(requireContext(), AvatarCropActivity.class);
            crop.setData(uri);
            avatarCropLauncher.launch(crop);
        } catch (Throwable e) {
            Toast.makeText(requireContext(), "打开裁剪失败：" + e.getMessage(), Toast.LENGTH_SHORT).show();
        }
    }

    private void onCroppedAvatar(Uri uri) {
        if (uri == null || memberId.isEmpty()) return;
        AvatarUploader.upload(requireContext(), memberId, uri, (ok, avatarUrl, error) -> {
            if (!isAdded()) return;
            if (ok) {
                showAvatar(avatarUrl);
                Toast.makeText(requireContext(), getString(R.string.avatar_updated), Toast.LENGTH_SHORT).show();
            } else {
                Toast.makeText(requireContext(), getString(R.string.avatar_upload_failed) + error, Toast.LENGTH_LONG).show();
            }
        });
    }

    private void showAvatar(String avatarUrl) {
        if (avatarUrl == null || avatarUrl.isEmpty() || getView() == null) return;
        String base = new SessionStore(requireContext()).server().replaceAll("/+$", "");
        String url = avatarUrl.startsWith("http") ? avatarUrl : base + avatarUrl;
        ImageView image = requireView().findViewById(R.id.ivProfileAvatar);
        TextView fallback = requireView().findViewById(R.id.tvProfileAvatar);
        new Thread(() -> {
            try {
                java.io.InputStream in = new java.net.URL(url).openStream();
                Bitmap source = BitmapFactory.decodeStream(in);
                in.close();
                final Bitmap bitmap = source == null ? null : circleCrop(source);
                main.post(() -> {
                    if (!isAdded() || bitmap == null) return;
                    image.setImageBitmap(bitmap);
                    image.setVisibility(View.VISIBLE);
                    fallback.setVisibility(View.GONE);
                });
            } catch (Exception ignored) { }
        }).start();
    }

    /** 头像显示为圆形（透明角），避免方形照片破坏卡片视觉。 */
    private Bitmap circleCrop(Bitmap source) {
        try {
            int size = Math.min(source.getWidth(), source.getHeight());
            Bitmap output = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888);
            Canvas canvas = new Canvas(output);
            Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
            paint.setShader(new BitmapShader(source, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP));
            float radius = size / 2f;
            canvas.drawCircle(radius, radius, radius, paint);
            return output;
        } catch (Throwable e) {
            return source;
        }
    }

    private void confirmLogout() {
        new AlertDialog.Builder(requireContext())
                .setTitle(R.string.ujx_4836f60681fb)
                .setMessage(R.string.ujx_829d3bf2cd63)
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .setPositiveButton(R.string.ujx_feecb1e6adec, (dialog, which) -> {
                    RealtimeNotifyService.stop(requireContext());
                    RingSessionGuard.onLogout(requireContext());
                        new SessionStore(requireContext()).clear();
                    Intent intent = new Intent(requireContext(), LoginActivity.class);
                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
                    startActivity(intent);
                    requireActivity().finish();
                })
                .show();
    }


    /** 规范 V2.0 第 4.2 节：把"不处方、不终诊、不依赖"的边界做成可见说明，而不是隐藏限制。 */
    private void showSafetyBoundaryDialog() {
        String message = UiTranslator.tr(requireContext(), "AI 康养师能做什么")
                + "\n" + UiTranslator.tr(requireContext(),
                "看得懂检查报告、判断身体不适的轻重、给居家养护与体质调理建议、陪你说说话。")
                + "\n\n" + UiTranslator.tr(requireContext(), "AI 康养师不做什么")
                + "\n" + UiTranslator.tr(requireContext(),
                "不开药、不改医嘱、不下诊断结论、不推销保健品；出现急症请立即拨打 120。")
                + "\n\n" + UiTranslator.tr(requireContext(), "隐私与来源")
                + "\n" + UiTranslator.tr(requireContext(),
                "健康数据默认不共享，授权可随时撤回；关键建议标注参考来源与更新时间。");
        new androidx.appcompat.app.AlertDialog.Builder(requireContext())
                .setTitle(UiTranslator.tr(requireContext(), "安全边界与能力说明"))
                .setMessage(message)
                .setPositiveButton(UiTranslator.tr(requireContext(), "知道了"), null)
                .setNegativeButton(UiTranslator.tr(requireContext(), "隐私设置"), (d, w) ->
                        startActivity(new Intent(requireContext(), ConsentPrivacyActivity.class)))
                .show();
    }

    private static final String[] LANGUAGE_CODES = {
            "zh-CN", "en", "th-TH", "vi-VN", "id-ID", "ms-MY", "fil-PH", "km-KH", "lo-LA", "my-MM"
    };
    private static final String[] LANGUAGE_LABELS = {
            "简体中文", "English", "ภาษาไทย", "Tiếng Việt",
            "Bahasa Indonesia", "Bahasa Melayu", "Filipino", "ភាសាខ្មែរ", "ພາສາລາວ", "မြန်မာ"
    };

    private String languageLabel(String code) {
        for (int i = 0; i < LANGUAGE_CODES.length; i++) {
            if (LANGUAGE_CODES[i].equals(code)) return LANGUAGE_LABELS[i];
        }
        return LANGUAGE_LABELS[0];
    }

    private void showLanguageDialog(SessionStore store) {
        new AlertDialog.Builder(requireContext())
                .setTitle(R.string.ujx_8d6bc0a28fa1)
                .setItems(LANGUAGE_LABELS, (dialog, which) -> {
                    String code = LANGUAGE_CODES[which];
                    store.saveLanguage(code);
                    ((TextView) requireView().findViewById(R.id.tvLanguageValue))
                            .setText(LANGUAGE_LABELS[which]);
                    VoiceRobotClient client = new VoiceRobotClient();
                    client.setBaseUrl(store.server());
                    client.setToken(store.token());
                    client.setRefreshToken(store.refreshToken());
                    client.updatePreferences(code, new VoiceRobotClient.JsonCallback() {
                        @Override public void onSuccess(org.json.JSONObject data) { }
                        @Override public void onError(String message) { }
                    });
                    AppLanguage.apply(requireContext(), code);
                })
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .show();
    }

    private String appVersionName() {
        try {
            return requireContext().getPackageManager()
                    .getPackageInfo(requireContext().getPackageName(), 0).versionName;
        } catch (Exception e) {
            return "1.0";
        }
    }

    private void loadMembershipUsage(View view) {
        TextView usage = view.findViewById(R.id.tvMembershipUsage);
        if (usage == null) return;
        new ApiClient(requireContext()).get("/api/v1/membership/status", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                if (!isAdded() || data == null) return;
                JSONObject quota = data.optJSONObject("quota");
                if (quota == null) {
                    String plan = data.optString("plan_type", "");
                    if ("trial".equals(plan)) usage.setText("7 天试用中 · 开通后查看年度额度");
                    else usage.setText("查看会员套餐与剩余额度");
                    return;
                }
                int tier = quota.optInt("tier_yuan", data.optInt("tier_yuan", 0));
                JSONObject features = quota.optJSONObject("features");
                String chat = features == null ? "" : featureUsage(features.optJSONObject("ai_chat"));
                String parse = features == null ? "" : featureUsage(features.optJSONObject("report_parse"));
                String analysis = features == null ? "" : featureUsage(features.optJSONObject("health_analysis"));
                usage.setText(tier + " 元档 · AI 对话 " + chat + " · 解析 " + parse + " · 分析 " + analysis);
            }

            @Override public void onError(String message) {
                if (isAdded()) usage.setText("查看会员套餐与剩余额度");
            }
        });
    }

    private String featureUsage(JSONObject feature) {
        if (feature == null) return "—";
        return "余 " + feature.optInt("remaining", 0) + "/" + feature.optInt("limit", 0)
                + "（已用 " + feature.optInt("used", 0) + "）";
    }

    /** 姣忔棩闂€欒缃細璇煶寮€鍏?+ 棰勮銆?*/
}
