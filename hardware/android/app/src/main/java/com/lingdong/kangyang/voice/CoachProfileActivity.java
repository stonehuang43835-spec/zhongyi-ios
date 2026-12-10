package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.os.Bundle;
import android.text.InputType;
import android.text.TextUtils;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;

import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.appcompat.widget.SwitchCompat;
import androidx.core.widget.NestedScrollView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * 康养师资料（原生）：GET/PUT /api/v1/professional/profile、POST /profile/submit。
 * 支持姓名、擅长领域、简介、认证状态以及从业经历/荣誉/案例等认证材料的编辑。
 */
public class CoachProfileActivity extends BaseActivity {
    private static final String PROFILE_PATH = "/api/v1/professional/profile";

    private ApiClient api;
    private SessionStore store;

    private LinearLayout stateContainer;
    private LinearLayout formContainer;
    private TextView tvAvatar;
    private TextView tvName;
    private TextView tvBadge;
    private TextView tvStatusDesc;
    private TextView tvMeta;
    private TextView tvFormError;

    private android.widget.EditText etName;
    private android.widget.EditText etPhone;
    private android.widget.EditText etCity;
    private android.widget.EditText etYears;
    private android.widget.EditText etSpecialties;
    private android.widget.EditText etIntro;
    private android.widget.EditText etExperience;
    private android.widget.EditText etAwards;
    private android.widget.EditText etCases;
    private SwitchCompat onlineSwitch;

    private MaterialButton btnSave;
    private MaterialButton btnSubmit;
    private JSONObject profile;
    private int requestSeq = 0;
    private boolean saving = false;
    private boolean submitting = false;
    private boolean redirected = false;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        store = new SessionStore(this);
        api = new ApiClient(this);
        if (store.token() == null || store.token().trim().isEmpty()) {
            goLogin();
            return;
        }
        setContentView(buildRoot());
        loadProfile();
    }

    private View buildRoot() {
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setFitsSystemWindows(true);

        LinearLayout content = NativeUi.column(this);
        content.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 14),
                NativeUi.dp(this, 18), NativeUi.dp(this, 24));
        content.addView(buildHeader());
        content.addView(buildHero());

        stateContainer = NativeUi.column(this);
        formContainer = NativeUi.column(this);
        formContainer.setVisibility(View.GONE);
        content.addView(stateContainer);
        content.addView(formContainer);

        NestedScrollView scroll = new NestedScrollView(this);
        scroll.setFillViewport(true);
        scroll.setOverScrollMode(View.OVER_SCROLL_NEVER);
        scroll.addView(content, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        root.addView(scroll, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        return root;
    }

    private View buildHeader() {
        LinearLayout header = NativeUi.row(this);
        FrameLayout back = new FrameLayout(this);
        back.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 21));
        back.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(NativeUi.dp(this, 20), NativeUi.dp(this, 20), Gravity.CENTER));
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(NativeUi.dp(this, 42), NativeUi.dp(this, 42)));

        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(NativeUi.dp(this, 12), 0, NativeUi.dp(this, 8), 0);
        titles.addView(NativeUi.eyebrow(this, "COACH PROFILE"));
        TextView title = NativeUi.title(this, "我的资料");
        title.setPadding(0, NativeUi.dp(this, 3), 0, 0);
        titles.addView(title);
        TextView subtitle = NativeUi.body(this, "完善擅长方向与认证材料");
        subtitle.setPadding(0, NativeUi.dp(this, 3), 0, 0);
        titles.addView(subtitle);
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));

        TextView refresh = NativeUi.text(this, "刷新", 10,
                NativeUi.color(this, R.color.care_purple_deep), true);
        refresh.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_lavender), 12));
        refresh.setPadding(NativeUi.dp(this, 11), NativeUi.dp(this, 6),
                NativeUi.dp(this, 11), NativeUi.dp(this, 6));
        refresh.setOnClickListener(v -> loadProfile());
        header.addView(refresh);
        return header;
    }

    private View buildHero() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setPadding(NativeUi.dp(this, 16), NativeUi.dp(this, 14),
                NativeUi.dp(this, 16), NativeUi.dp(this, 14));

        LinearLayout top = NativeUi.row(this);
        tvAvatar = NativeUi.text(this, firstChar(displayName()), 20,
                NativeUi.color(this, R.color.care_purple_deep), true);
        tvAvatar.setGravity(Gravity.CENTER);
        tvAvatar.setBackgroundResource(R.drawable.bg_avatar);
        top.addView(tvAvatar, new LinearLayout.LayoutParams(
                NativeUi.dp(this, 52), NativeUi.dp(this, 52)));

        LinearLayout identity = NativeUi.column(this);
        identity.setPadding(NativeUi.dp(this, 12), 0, 0, 0);
        tvName = NativeUi.text(this, displayName(), 18,
                NativeUi.color(this, R.color.care_ink), true);
        tvName.setSingleLine(true);
        tvName.setEllipsize(TextUtils.TruncateAt.END);
        identity.addView(tvName);
        tvBadge = NativeUi.text(this, getString(R.string.lk_loading, 5), 9,
                NativeUi.color(this, R.color.care_purple_deep), true);
        tvBadge.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_lavender), 10));
        tvBadge.setPadding(NativeUi.dp(this, 8), NativeUi.dp(this, 3),
                NativeUi.dp(this, 8), NativeUi.dp(this, 3));
        LinearLayout.LayoutParams badgeLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        badgeLp.topMargin = NativeUi.dp(this, 5);
        tvBadge.setLayoutParams(badgeLp);
        identity.addView(tvBadge);
        top.addView(identity, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        box.addView(top);

        tvStatusDesc = NativeUi.body(this, "正在读取认证状态…");
        tvStatusDesc.setBackground(NativeUi.rounded(this,
                NativeUi.color(this, R.color.care_soft), 12));
        tvStatusDesc.setPadding(NativeUi.dp(this, 10), NativeUi.dp(this, 8),
                NativeUi.dp(this, 10), NativeUi.dp(this, 8));
        LinearLayout.LayoutParams descLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        descLp.topMargin = NativeUi.dp(this, 12);
        tvStatusDesc.setLayoutParams(descLp);
        box.addView(tvStatusDesc);

        tvMeta = NativeUi.text(this, getString(R.string.lk_loading, 5), 9,
                NativeUi.color(this, R.color.care_muted), false);
        tvMeta.setPadding(0, NativeUi.dp(this, 9), 0, 0);
        box.addView(tvMeta);

        card.addView(box);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(this, 12);
        card.setLayoutParams(lp);
        return card;
    }

    private void buildForm() {
        formContainer.removeAllViews();
        formContainer.addView(NativeUi.sectionTitle(this, "基本资料"));

        etName = field(formContainer, "姓名", "康养师姓名", false);
        etName.setInputType(InputType.TYPE_CLASS_TEXT);

        etPhone = field(formContainer, "手机号（认证必填）", "11 位手机号", false);
        etPhone.setInputType(InputType.TYPE_CLASS_PHONE);

        etCity = field(formContainer, "城市", "所在城市（可选）", false);
        etCity.setInputType(InputType.TYPE_CLASS_TEXT);

        etYears = field(formContainer, "从业年限", "例如 5", false);
        etYears.setInputType(InputType.TYPE_CLASS_NUMBER);

        etSpecialties = field(formContainer, "擅长领域", "例如：睡眠调理、产后恢复", false);
        etSpecialties.setInputType(InputType.TYPE_CLASS_TEXT);
        TextView specialtiesHint = NativeUi.text(this, "多个领域用顿号或逗号分隔",
                9, NativeUi.color(this, R.color.care_muted), false);
        specialtiesHint.setPadding(0, NativeUi.dp(this, 4), 0, 0);
        formContainer.addView(specialtiesHint);

        etIntro = field(formContainer, "个人简介", "介绍你的康养理念与服务方式", true);
        etIntro.setMinLines(4);

        formContainer.addView(NativeUi.sectionTitle(this, "认证材料"));
        TextView materialHint = NativeUi.body(this,
                "提交认证需要资料完整。以下材料每行一条，字段用「|」分隔，空项可留白。");
        materialHint.setPadding(0, 0, 0, NativeUi.dp(this, 2));
        formContainer.addView(materialHint);

        etExperience = field(formContainer, "从业经历",
                "机构|职位|开始|结束|说明", true);
        etAwards = field(formContainer, "荣誉",
                "名称|颁发机构|年份|说明", true);
        etCases = field(formContainer, "服务案例",
                "标题|摘要|结果", true);

        MaterialCardView onlineCard = NativeUi.card(this);
        LinearLayout onlineRow = NativeUi.row(this);
        onlineRow.setPadding(NativeUi.dp(this, 14), NativeUi.dp(this, 12),
                NativeUi.dp(this, 12), NativeUi.dp(this, 12));
        LinearLayout onlineText = NativeUi.column(this);
        onlineText.addView(NativeUi.text(this, "在线接单", 12,
                NativeUi.color(this, R.color.care_ink), true));
        TextView onlineHint = NativeUi.text(this, "开启后会在工作台显示在线状态", 9,
                NativeUi.color(this, R.color.care_muted), false);
        onlineHint.setPadding(0, NativeUi.dp(this, 3), 0, 0);
        onlineText.addView(onlineHint);
        onlineRow.addView(onlineText, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        onlineSwitch = new SwitchCompat(this);
        onlineRow.addView(onlineSwitch);
        onlineCard.addView(onlineRow);
        LinearLayout.LayoutParams onlineLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        onlineLp.topMargin = NativeUi.dp(this, 12);
        onlineCard.setLayoutParams(onlineLp);
        formContainer.addView(onlineCard);

        tvFormError = NativeUi.text(this, "", 10,
                NativeUi.color(this, R.color.care_sos), false);
        tvFormError.setBackground(NativeUi.rounded(this,
                NativeUi.color(this, R.color.care_peach), 12));
        tvFormError.setPadding(NativeUi.dp(this, 10), NativeUi.dp(this, 8),
                NativeUi.dp(this, 10), NativeUi.dp(this, 8));
        tvFormError.setVisibility(View.GONE);
        LinearLayout.LayoutParams errorLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        errorLp.topMargin = NativeUi.dp(this, 12);
        tvFormError.setLayoutParams(errorLp);
        formContainer.addView(tvFormError);

        btnSave = NativeUi.primaryButton(this, "保存资料");
        LinearLayout.LayoutParams saveLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        saveLp.topMargin = NativeUi.dp(this, 14);
        btnSave.setLayoutParams(saveLp);
        btnSave.setOnClickListener(v -> saveProfile());
        formContainer.addView(btnSave);

        btnSubmit = NativeUi.ghostButton(this, "提交认证");
        LinearLayout.LayoutParams submitLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        submitLp.topMargin = NativeUi.dp(this, 8);
        btnSubmit.setLayoutParams(submitLp);
        btnSubmit.setOnClickListener(v -> confirmSubmit());
        formContainer.addView(btnSubmit);

        TextView note = NativeUi.text(this,
                "提交后资料进入认证审核；审核通过后，用户可在康养师列表看到你。",
                9, NativeUi.color(this, R.color.care_muted), false);
        note.setPadding(0, NativeUi.dp(this, 10), 0, 0);
        formContainer.addView(note);
    }

    private android.widget.EditText field(LinearLayout parent, String label, String hint, boolean multiline) {
        TextView labelView = NativeUi.text(this, label, 11,
                NativeUi.color(this, R.color.care_ink), true);
        labelView.setPadding(0, NativeUi.dp(this, 12), 0, 0);
        parent.addView(labelView);
        android.widget.EditText input = NativeUi.input(this, hint, multiline);
        parent.addView(input);
        return input;
    }

    private void loadProfile() {
        if (api == null) return;
        final int seq = ++requestSeq;
        redirected = false;
        showLoading();
        api.get(PROFILE_PATH, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (seq != requestSeq) return;
                JSONObject value = data.optJSONObject("profile");
                if (value == null) value = data;
                profile = value;
                if (formContainer.getChildCount() == 0) buildForm();
                fillForm();
                updateHero();
                updateButtons();
                stateContainer.setVisibility(View.GONE);
                formContainer.setVisibility(View.VISIBLE);
            }

            @Override
            public void onError(String message) {
                if (seq != requestSeq) return;
                if (handleAuthError(message)) return;
                showError(sanitize(message));
            }
        });
    }

    private void showLoading() {
        stateContainer.removeAllViews();
        stateContainer.setVisibility(View.VISIBLE);
        formContainer.setVisibility(View.GONE);
        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setGravity(Gravity.CENTER_HORIZONTAL);
        box.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 28),
                NativeUi.dp(this, 18), NativeUi.dp(this, 28));
        ProgressBar progress = new ProgressBar(this);
        progress.setIndeterminateTintList(android.content.res.ColorStateList.valueOf(
                NativeUi.color(this, R.color.care_purple)));
        box.addView(progress, new LinearLayout.LayoutParams(
                NativeUi.dp(this, 30), NativeUi.dp(this, 30)));
        TextView label = NativeUi.body(this, "正在加载康养师资料…");
        label.setPadding(0, NativeUi.dp(this, 10), 0, 0);
        box.addView(label);
        card.addView(box);
        stateContainer.addView(card);
    }

    private void showError(String message) {
        stateContainer.removeAllViews();
        stateContainer.setVisibility(View.VISIBLE);
        formContainer.setVisibility(View.GONE);
        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setGravity(Gravity.CENTER_HORIZONTAL);
        box.setPadding(NativeUi.dp(this, 20), NativeUi.dp(this, 26),
                NativeUi.dp(this, 20), NativeUi.dp(this, 22));
        LinearLayout iconRow = NativeUi.row(this);
        iconRow.setGravity(Gravity.CENTER);
        iconRow.addView(NativeUi.iconCircle(this, R.drawable.ic_user,
                R.color.care_purple, R.color.care_lavender));
        box.addView(iconRow);
        TextView title = NativeUi.text(this, "资料加载失败", 15,
                NativeUi.color(this, R.color.care_ink), true);
        title.setGravity(Gravity.CENTER);
        title.setPadding(0, NativeUi.dp(this, 12), 0, 0);
        box.addView(title);
        TextView messageView = NativeUi.body(this, message);
        messageView.setGravity(Gravity.CENTER);
        messageView.setPadding(0, NativeUi.dp(this, 6), 0, 0);
        box.addView(messageView);
        MaterialButton retry = NativeUi.ghostButton(this, "重试");
        LinearLayout.LayoutParams retryLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        retryLp.gravity = Gravity.CENTER_HORIZONTAL;
        retryLp.topMargin = NativeUi.dp(this, 14);
        retry.setLayoutParams(retryLp);
        retry.setOnClickListener(v -> loadProfile());
        box.addView(retry);
        card.addView(box);
        stateContainer.addView(card);
    }

    private void fillForm() {
        if (profile == null) return;
        etName.setText(profile.optString("real_name", ""));
        etPhone.setText(profile.optString("phone", ""));
        etCity.setText(profile.optString("city", ""));
        etYears.setText(String.valueOf(profile.optInt("years_experience", 0)));
        etSpecialties.setText(joinSpecialties(profile.optJSONArray("specialties")));
        etIntro.setText(profile.optString("introduction", ""));
        etExperience.setText(joinExperience(profile.optJSONArray("experience")));
        etAwards.setText(joinAwards(profile.optJSONArray("awards")));
        etCases.setText(joinCases(profile.optJSONArray("cases")));
        onlineSwitch.setChecked(profile.optBoolean("is_online", false));
        hideFormError();
    }

    private void updateHero() {
        if (profile == null) return;
        String name = profile.optString("real_name", "").trim();
        if (name.isEmpty()) name = displayName();
        if ("康养用户".equals(name)) name = "康养师";
        tvName.setText(name);
        tvAvatar.setText(firstChar(name));

        String status = profile.optString("status", "draft");
        String reason = profile.optString("rejection_reason", "").trim();
        if ("approved".equals(status)) {
            styleBadge("已认证", R.color.care_green, R.color.care_mint);
            tvStatusDesc.setText(R.string.ujx_843a096898a5);
        } else if ("pending".equals(status)) {
            styleBadge("认证审核中", R.color.care_warning, R.color.care_peach);
            tvStatusDesc.setText(R.string.ujx_d733d6454359);
        } else if ("rejected".equals(status)) {
            styleBadge("认证未通过", R.color.care_sos, R.color.care_peach);
            tvStatusDesc.setText(reason.isEmpty()
                    ? "认证未通过，请完善资料后重新提交。"
                    : "认证未通过：" + sanitize(reason));
        } else {
            styleBadge("待认证", R.color.care_sub, R.color.care_soft);
            tvStatusDesc.setText(R.string.ujx_d32594fcd279);
        }

        double rating = profile.optDouble("rating", 5.0);
        if (Double.isNaN(rating)) rating = 5.0;
        int count = profile.optInt("consultation_count", 0);
        String meta = "评分 " + String.format(Locale.CHINA, "%.1f", rating)
                + (count > 0 ? " · 已完成 " + count + " 次咨询" : " · 暂无已完成咨询");
        tvMeta.setText(meta);
    }

    private void styleBadge(String label, int textColorRes, int bgColorRes) {
        tvBadge.setText(label);
        tvBadge.setTextColor(NativeUi.color(this, textColorRes));
        tvBadge.setBackground(NativeUi.rounded(this, NativeUi.color(this, bgColorRes), 10));
    }

    private void updateButtons() {
        if (btnSave == null || btnSubmit == null) return;
        String status = profile == null ? "draft" : profile.optString("status", "draft");
        boolean canSubmit = "draft".equals(status) || "rejected".equals(status);
        btnSave.setEnabled(!saving && !submitting);
        btnSave.setText(saving ? "保存中…" : "保存资料");
        btnSubmit.setEnabled(!saving && !submitting && canSubmit);
        if ("pending".equals(status)) {
            btnSubmit.setText(R.string.ujx_c29a6953ba54);
        } else if ("approved".equals(status)) {
            btnSubmit.setText(R.string.ujx_16210fcf8bd4);
        } else if (submitting) {
            btnSubmit.setText(R.string.ujx_17e519c5a6bd);
        } else if ("rejected".equals(status)) {
            btnSubmit.setText(R.string.ujx_dce98e168bdb);
        } else {
            btnSubmit.setText(R.string.ujx_a09e51c41dea);
        }
    }

    private void saveProfile() {
        if (saving || submitting) return;
        String validation = validateForSave();
        if (validation != null) {
            showFormError(validation);
            return;
        }
        JSONObject body;
        try {
            body = buildPayload();
        } catch (IllegalArgumentException e) {
            showFormError(e.getMessage());
            return;
        } catch (Exception e) {
            showFormError("资料格式有误，请检查后重试");
            return;
        }
        hideFormError();
        saving = true;
        updateButtons();
        putProfile(body, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                saving = false;
                JSONObject value = data.optJSONObject("profile");
                if (value == null) value = data;
                profile = value;
                fillForm();
                updateHero();
                updateButtons();
                NativeUi.toast(CoachProfileActivity.this, "资料已保存");
            }

            @Override
            public void onError(String message) {
                saving = false;
                updateButtons();
                if (handleAuthError(message)) return;
                showFormError(sanitize(message));
            }
        });
    }

    private void confirmSubmit() {
        if (saving || submitting) return;
        String validation = validateForSubmit();
        if (validation != null) {
            showFormError(validation);
            NativeUi.toast(this, validation);
            return;
        }
        new AlertDialog.Builder(this)
                .setTitle(R.string.ujx_a09e51c41dea)
                .setMessage(R.string.ujx_8e5745df3e10)
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .setPositiveButton(R.string.ujx_09cbc97ae2ac, (dialog, which) -> submitProfile())
                .show();
    }

    private void submitProfile() {
        if (saving || submitting) return;
        submitting = true;
        hideFormError();
        updateButtons();
        api.post(PROFILE_PATH + "/submit", new JSONObject(), new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                submitting = false;
                updateButtons();
                JSONObject value = data.optJSONObject("profile");
                String status = data.optString("status", "");
                String message;
                if ("approved".equals(status)) {
                    message = "认证已通过";
                } else if ("pending".equals(status)) {
                    message = "认证资料已提交，正在审核中";
                } else {
                    message = "认证资料已提交";
                }
                if (value != null) {
                    profile = value;
                    fillForm();
                    updateHero();
                }
                NativeUi.toast(CoachProfileActivity.this, message);
                loadProfile();
            }

            @Override
            public void onError(String message) {
                submitting = false;
                updateButtons();
                if (handleAuthError(message)) return;
                String friendly = friendlySubmitError(message);
                showFormError(friendly);
                NativeUi.toast(CoachProfileActivity.this, friendly);
            }
        });
    }

    private String validateForSave() {
        String name = text(etName);
        if (name.length() < 2) return "请填写康养师姓名（至少 2 个字符）";
        if (name.length() > 50) return "姓名不能超过 50 个字符";
        String phone = text(etPhone);
        if (!phone.isEmpty() && !phone.matches("^1[3-9]\\d{9}$")) {
            return "手机号格式不正确，请填写 11 位手机号";
        }
        String years = text(etYears);
        if (!years.isEmpty()) {
            try {
                int value = Integer.parseInt(years);
                if (value < 0 || value > 80) return "从业年限需为 0–80 之间的整数";
            } catch (NumberFormatException e) {
                return "从业年限需填写整数";
            }
        }
        return null;
    }

    private String validateForSubmit() {
        String base = validateForSave();
        if (base != null) return base;
        if (text(etPhone).isEmpty()) return "提交认证前请填写手机号";
        if (parseYears() <= 0) return "提交认证前请填写从业年限（至少 1 年）";
        if (splitSpecialties(text(etSpecialties)).isEmpty()) return "提交认证前请填写擅长领域";
        if (text(etIntro).isEmpty()) return "提交认证前请填写个人简介";
        if (lines(etExperience).isEmpty()) return "提交认证前请至少填写一条从业经历";
        if (lines(etAwards).isEmpty()) return "提交认证前请至少填写一条荣誉";
        if (lines(etCases).isEmpty()) return "提交认证前请至少填写一个服务案例";
        return null;
    }

    private JSONObject buildPayload() throws Exception {
        JSONObject body = new JSONObject();
        body.put("real_name", text(etName));
        putNullable(body, "phone", text(etPhone));
        putNullable(body, "gender", profile == null ? "" : profile.optString("gender", ""));
        putNullable(body, "city", text(etCity));
        putNullable(body, "avatar_url", profile == null ? "" : profile.optString("avatar_url", ""));
        body.put("years_experience", parseYears());

        JSONArray specialties = new JSONArray();
        for (String item : splitSpecialties(text(etSpecialties))) specialties.put(item);
        body.put("specialties", specialties);
        putNullable(body, "introduction", text(etIntro));
        body.put("experience", parseExperience(lines(etExperience)));
        body.put("awards", parseAwards(lines(etAwards)));
        body.put("cases", parseCases(lines(etCases)));
        JSONArray certifications = profile == null ? null : profile.optJSONArray("certifications");
        body.put("certifications", certifications == null ? new JSONArray() : certifications);
        body.put("is_online", onlineSwitch != null && onlineSwitch.isChecked());
        return body;
    }

    private void putNullable(JSONObject body, String key, String value) throws Exception {
        String text = value == null ? "" : value.trim();
        body.put(key, text.isEmpty() ? JSONObject.NULL : text);
    }

    private int parseYears() {
        String value = text(etYears);
        if (value.isEmpty()) return 0;
        try {
            return Math.max(0, Math.min(80, Integer.parseInt(value)));
        } catch (NumberFormatException e) {
            return 0;
        }
    }

    private JSONArray parseExperience(List<String> rows) throws Exception {
        JSONArray array = new JSONArray();
        for (String row : rows) {
            String[] parts = row.split("\\|", -1);
            JSONObject item = new JSONObject();
            item.put("org", part(parts, 0));
            item.put("title", part(parts, 1));
            item.put("start", part(parts, 2));
            item.put("end", part(parts, 3));
            item.put("description", part(parts, 4));
            if (item.optString("org").isEmpty() && item.optString("title").isEmpty()
                    && item.optString("description").isEmpty()) {
                continue;
            }
            array.put(item);
        }
        return array;
    }

    private JSONArray parseAwards(List<String> rows) throws Exception {
        JSONArray array = new JSONArray();
        for (String row : rows) {
            String[] parts = row.split("\\|", -1);
            JSONObject item = new JSONObject();
            item.put("name", part(parts, 0));
            item.put("org", part(parts, 1));
            item.put("year", part(parts, 2));
            item.put("description", part(parts, 3));
            if (item.optString("name").isEmpty() && item.optString("org").isEmpty()) {
                continue;
            }
            array.put(item);
        }
        return array;
    }

    private JSONArray parseCases(List<String> rows) throws Exception {
        JSONArray array = new JSONArray();
        for (String row : rows) {
            String[] parts = row.split("\\|", -1);
            JSONObject item = new JSONObject();
            item.put("title", part(parts, 0));
            item.put("summary", part(parts, 1));
            item.put("outcome", part(parts, 2));
            if (item.optString("title").isEmpty() && item.optString("summary").isEmpty()) {
                continue;
            }
            array.put(item);
        }
        return array;
    }

    private String part(String[] parts, int index) {
        if (index >= parts.length) return "";
        return parts[index] == null ? "" : parts[index].trim();
    }

    private List<String> splitSpecialties(String raw) {
        List<String> values = new ArrayList<>();
        if (raw == null) return values;
        for (String item : raw.split("[、,，;；\\n]+")) {
            String value = item.trim();
            if (!value.isEmpty() && !values.contains(value)) values.add(value);
        }
        return values;
    }

    private List<String> lines(android.widget.EditText input) {
        return lines(input == null || input.getText() == null ? "" : input.getText().toString());
    }

    private List<String> lines(String raw) {
        List<String> values = new ArrayList<>();
        if (raw == null) return values;
        for (String line : raw.split("\\r?\\n")) {
            String value = line.trim();
            if (!value.isEmpty()) values.add(value);
        }
        return values;
    }

    private String joinSpecialties(JSONArray array) {
        if (array == null || array.length() == 0) return "";
        List<String> values = new ArrayList<>();
        for (int i = 0; i < array.length(); i++) {
            String value = array.optString(i, "").trim();
            if (!value.isEmpty()) values.add(value);
        }
        return TextUtils.join("、", values);
    }

    private String joinExperience(JSONArray array) {
        if (array == null) return "";
        List<String> rows = new ArrayList<>();
        for (int i = 0; i < array.length(); i++) {
            JSONObject item = array.optJSONObject(i);
            if (item == null) continue;
            rows.add(joinLine(item.optString("org", ""), item.optString("title", ""),
                    item.optString("start", ""), item.optString("end", ""),
                    item.optString("description", "")));
        }
        return TextUtils.join("\n", rows);
    }

    private String joinAwards(JSONArray array) {
        if (array == null) return "";
        List<String> rows = new ArrayList<>();
        for (int i = 0; i < array.length(); i++) {
            JSONObject item = array.optJSONObject(i);
            if (item == null) continue;
            rows.add(joinLine(item.optString("name", ""), item.optString("org", ""),
                    item.optString("year", ""), item.optString("description", "")));
        }
        return TextUtils.join("\n", rows);
    }

    private String joinCases(JSONArray array) {
        if (array == null) return "";
        List<String> rows = new ArrayList<>();
        for (int i = 0; i < array.length(); i++) {
            JSONObject item = array.optJSONObject(i);
            if (item == null) continue;
            rows.add(joinLine(item.optString("title", ""), item.optString("summary", ""),
                    item.optString("outcome", "")));
        }
        return TextUtils.join("\n", rows);
    }

    private String joinLine(String... parts) {
        StringBuilder builder = new StringBuilder();
        for (int i = 0; i < parts.length; i++) {
            if (i > 0) builder.append('|');
            builder.append(cleanPart(parts[i]));
        }
        return builder.toString();
    }

    private String cleanPart(String value) {
        if (value == null) return "";
        return value.replace("|", "／").replace("\n", " ").trim();
    }

    private String text(android.widget.EditText input) {
        if (input == null || input.getText() == null) return "";
        return input.getText().toString().trim();
    }

    private String firstChar(String value) {
        if (value == null || value.trim().isEmpty()) return "康";
        return value.trim().substring(0, 1);
    }

    private String displayName() {
        String name = store.displayName();
        if (name == null || name.trim().isEmpty() || "康养用户".equals(name.trim())) {
            return "康养师";
        }
        return name.trim();
    }

    private void showFormError(String message) {
        if (tvFormError == null) return;
        tvFormError.setText(message);
        tvFormError.setVisibility(View.VISIBLE);
    }

    private void hideFormError() {
        if (tvFormError == null) return;
        tvFormError.setVisibility(View.GONE);
    }

    private String friendlySubmitError(String message) {
        String text = sanitize(message);
        if (text.contains("资料未完成") || text.contains("缺少")) {
            text = text.replace("real_name", "姓名")
                    .replace("phone", "手机号")
                    .replace("years_experience", "从业年限")
                    .replace("specialties", "擅长领域")
                    .replace("introduction", "个人简介")
                    .replace("experience", "从业经历")
                    .replace("awards", "荣誉")
                    .replace("cases", "服务案例")
                    .replace("certifications", "资质证书");
            return text + "。请补齐后再提交认证。";
        }
        return text;
    }

    private String sanitize(String message) {
        String text = NativeUi.prettyError(message);
        if (text == null) return "网络请求失败";
        // 后端历史文案中的旧称在展示前统一替换为当前口径。
        String[][] legacy = {
                {"\u533b\u751f", "康养师"},
                {"\u60a3\u8005", "用户"},
                {"\u95ee\u8bca", "咨询"},
                {"\u8bca\u7597", "咨询"},
                {"\u533b\u7597", "康养"},
                {"\u6cbb\u7597", "调理"}
        };
        for (String[] pair : legacy) text = text.replace(pair[0], pair[1]);
        return text;
    }

    private boolean handleAuthError(String message) {
        if (message == null) return false;
        if (redirected) return true;
        if (message.contains("HTTP 401")) {
            redirected = true;
            goLogin();
            return true;
        }
        return false;
    }

    private void goLogin() {
        Intent intent = new Intent(this, LoginActivity.class);
        intent.putExtra("role", "coach");
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
        startActivity(intent);
        finish();
    }

    /**
     * ApiClient 未暴露 PUT 方法，且共享文件不允许修改；这里用原生 HttpURLConnection
     * 完成 PUT /api/v1/professional/profile，自动携带 SessionStore 中的 token，
     * 回调切回主线程，保持与 ApiClient 一致的行为。
     */
    private void putProfile(JSONObject body, ApiClient.JsonCallback callback) {
        new Thread(() -> {
            HttpURLConnection conn = null;
            try {
                String base = store.server().replaceAll("/+$", "");
                conn = (HttpURLConnection) new URL(base + PROFILE_PATH).openConnection();
                conn.setRequestMethod("PUT");
                conn.setConnectTimeout(15000);
                conn.setReadTimeout(45000);
                conn.setRequestProperty("Accept", "application/json");
                conn.setRequestProperty("Content-Type", "application/json; charset=utf-8");
                String token = store.token();
                if (token != null && !token.isEmpty()) {
                    conn.setRequestProperty("Authorization", "Bearer " + token);
                }
                conn.setDoOutput(true);
                try (OutputStream os = conn.getOutputStream()) {
                    os.write(body.toString().getBytes(StandardCharsets.UTF_8));
                }
                int code = conn.getResponseCode();
                InputStream stream = code >= 200 && code < 300
                        ? conn.getInputStream() : conn.getErrorStream();
                String text = readAll(stream);
                if (code < 200 || code >= 300) {
                    throw new IOException(readError(code, text));
                }
                JSONObject envelope = text == null || text.trim().isEmpty()
                        ? new JSONObject() : new JSONObject(text);
                JSONObject data = envelope.optJSONObject("data");
                if (data == null) data = envelope.optJSONObject("Data");
                if (data == null) data = envelope;
                final JSONObject result = data;
                runOnUiThread(() -> {
                    if (!isFinishing() && !isDestroyed()) callback.onSuccess(result);
                });
            } catch (Exception e) {
                String message = e.getMessage() == null ? "网络请求失败" : e.getMessage();
                runOnUiThread(() -> {
                    if (!isFinishing() && !isDestroyed()) callback.onError(message);
                });
            } finally {
                if (conn != null) conn.disconnect();
            }
        }).start();
    }

    private String readAll(InputStream stream) throws IOException {
        if (stream == null) return "";
        BufferedReader reader = new BufferedReader(new InputStreamReader(stream, StandardCharsets.UTF_8));
        StringBuilder builder = new StringBuilder();
        String line;
        while ((line = reader.readLine()) != null) builder.append(line);
        return builder.toString();
    }

    private String readError(int code, String text) {
        try {
            JSONObject object = new JSONObject(text);
            String message = object.optString("message", object.optString("Message", ""));
            if (!message.isEmpty()) return "HTTP " + code + ": " + message;
        } catch (Exception ignored) {
        }
        return "HTTP " + code;
    }
}
