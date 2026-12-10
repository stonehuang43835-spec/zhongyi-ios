package com.lingdong.kangyang.voice;

import android.app.DatePickerDialog;
import android.content.Intent;
import android.content.res.ColorStateList;
import android.net.Uri;
import android.os.Bundle;
import android.provider.OpenableColumns;
import android.text.TextUtils;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;

import androidx.appcompat.app.AppCompatActivity;
import androidx.core.widget.NestedScrollView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.BufferedReader;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Calendar;
import java.util.List;
import java.util.Locale;

/**
 * 健康档案完善向导：先读取 /api/v1/onboarding/status，再分四步填写并提交
 * /api/v1/onboarding/complete；体检文件可选上传到成员文档接口。
 * 全部界面使用原生 View 构建，不包含 WebView。
 */
public class OnboardingActivity extends BaseActivity {
    private static final int STEP_COUNT = 4;
    private static final int REQ_DOCUMENT = 7311;
    private static final String[] HEALTH_STATUS = {"稳定", "恢复中", "长期关注", "已康复"};

    private ApiClient api;
    private SessionStore session;

    private LinearLayout contentHost;
    private LinearLayout bannerHost;
    private LinearLayout stepHost;
    private LinearLayout bottomBar;
    private MaterialButton prevButton;
    private MaterialButton nextButton;
    private TextView stepLabel;
    private NestedScrollView scrollView;

    private int step = 0;
    private boolean formReady = false;
    private boolean busy = false;
    private boolean completed = false;
    private String memberId = "";
    private String mode = "personal";
    private String gender = "";
    private String prefillName = "";
    private String prefillGender = "";
    private String prefillBirth = "";
    private String prefillPhone = "";
    private String prefillHeight = "";
    private String prefillWeight = "";
    private String prefillCity = "";
    private String familyName = "";
    private String statusFamilyId = "";
    private int prefillFamilySeat = 0;

    private EditText nameInput;
    private EditText birthInput;
    private EditText phoneInput;
    private EditText heightInput;
    private EditText weightInput;
    private EditText cityInput;
    private EditText familyNameInput;
    private EditText familySizeInput;
    private LinearLayout familyFields;
    private MaterialButton modePersonal;
    private MaterialButton modeFamily;
    private MaterialButton genderMale;
    private MaterialButton genderFemale;
    private MaterialButton genderOther;

    private LinearLayout stepPersonal;
    private LinearLayout stepHealth;
    private LinearLayout stepCases;
    private LinearLayout stepCheckup;

    private LinearLayout healthHost;
    private LinearLayout caseHost;
    private LinearLayout checkupHost;

    private final List<HealthRow> healthRows = new ArrayList<>();
    private final List<CaseRow> caseRows = new ArrayList<>();
    private final List<CheckupRow> checkupRows = new ArrayList<>();

    private static class HealthRow {
        LinearLayout root;
        EditText condition;
        EditText year;
        EditText notes;
        TextView statusView;
        String status = HEALTH_STATUS[0];
    }

    private static class CaseRow {
        LinearLayout root;
        EditText date;
        EditText title;
        EditText description;
        EditText outcome;
    }

    private static class CheckupRow {
        LinearLayout root;
        EditText date;
        EditText institution;
        EditText summary;
        EditText abnormal;
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        api = new ApiClient(this);
        session = new SessionStore(this);

        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(color(R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), 0);
        root.addView(buildHeader());

        contentHost = NativeUi.column(this);
        contentHost.setPadding(0, dp(12), 0, dp(16));
        scrollView = NativeUi.scroll(this, contentHost);
        root.addView(scrollView, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));

        bottomBar = buildBottomBar();
        root.addView(bottomBar);

        setContentView(root);
        load();
    }

    // ------------------------------------------------------------------
    // 外壳
    // ------------------------------------------------------------------

    private LinearLayout buildHeader() {
        LinearLayout header = NativeUi.row(this);
        FrameLayout back = new FrameLayout(this);
        back.setBackground(NativeUi.rounded(this, color(R.color.care_surface), 21));
        back.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(dp(20), dp(20), Gravity.CENTER));
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(dp(42), dp(42)));

        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(12), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "HEALTH PROFILE"));
        TextView title = NativeUi.title(this, "完善健康档案");
        title.setPadding(0, dp(3), 0, 0);
        titles.addView(title);
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        return header;
    }

    private LinearLayout buildBottomBar() {
        LinearLayout bar = NativeUi.row(this);
        bar.setPadding(0, dp(10), 0, dp(18));
        bar.setVisibility(View.GONE);

        prevButton = NativeUi.ghostButton(this, "上一步");
        LinearLayout.LayoutParams prevLp = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        prevLp.rightMargin = dp(10);
        bar.addView(prevButton, prevLp);

        nextButton = NativeUi.primaryButton(this, "下一步");
        bar.addView(nextButton, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1.7f));

        prevButton.setOnClickListener(v -> {
            if (step > 0) setStep(step - 1);
        });
        nextButton.setOnClickListener(v -> {
            if (busy) return;
            if (!formReady) {
                load();
                return;
            }
            if (step < STEP_COUNT - 1) {
                if (validateStep(step)) setStep(step + 1);
            } else {
                submit();
            }
        });
        return bar;
    }

    // ------------------------------------------------------------------
    // 数据加载
    // ------------------------------------------------------------------

    private void load() {
        renderLoading();
        api.get("/api/v1/onboarding/status", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                applyStatus(data);
                loadSavedBasicInfo(() -> {
                    if (statusFamilyId.isEmpty()) {
                        renderForm();
                    } else {
                        loadFamilySeatThenRender();
                    }
                });
            }

            @Override
            public void onError(String message) {
                renderError(NativeUi.prettyError(message));
            }
        });
    }

    /** 编辑档案时先回填已保存的 basic_info，避免移动端显示为空。 */
    private void loadSavedBasicInfo(Runnable next) {
        prefillName = "";
        prefillBirth = "";
        prefillPhone = "";
        prefillHeight = "";
        prefillWeight = "";
        prefillCity = "";
        prefillGender = "";
        if (memberId.isEmpty()) {
            next.run();
            return;
        }
        api.get("/api/v1/records/members/" + memberId, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject dossier) {
                JSONObject member = dossier.optJSONObject("member");
                JSONObject profile = dossier.optJSONObject("profile");
                JSONObject basic = profile == null ? null : profile.optJSONObject("basic_info");
                if (member != null) {
                    prefillName = str(member, "name");
                    prefillBirth = str(member, "birth_date");
                    String g = str(member, "gender");
                    if (!g.isEmpty() && !"unknown".equalsIgnoreCase(g)) prefillGender = g;
                }
                if (basic != null) {
                    if (prefillName.isEmpty()) prefillName = str(basic, "name");
                    if (prefillBirth.isEmpty()) prefillBirth = str(basic, "birth_date");
                    if (prefillPhone.isEmpty()) prefillPhone = str(basic, "phone");
                    prefillHeight = str(basic, "height_cm");
                    prefillWeight = str(basic, "weight_kg");
                    prefillCity = str(basic, "city");
                    String g = str(basic, "gender");
                    if ("女".equals(g)) prefillGender = "female";
                    else if ("男".equals(g)) prefillGender = "male";
                    else if (!g.isEmpty() && prefillGender.isEmpty()) prefillGender = g;
                }
                if (!prefillGender.isEmpty()) gender = prefillGender;
                next.run();
            }

            @Override
            public void onError(String message) {
                next.run();
            }
        });
    }

    /** 已有家庭时先取真实人数上限，避免重新提交把家庭名额改小。 */
    private void loadFamilySeatThenRender() {
        api.get("/api/v1/records/families", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                String defaultFamilyId = str(data, "default_family_id");
                JSONArray items = data.optJSONArray("items");
                if (items != null) {
                    for (int i = 0; i < items.length(); i++) {
                        JSONObject family = items.optJSONObject(i);
                        if (family == null) continue;
                        String id = str(family, "id");
                        if ((!statusFamilyId.isEmpty() && statusFamilyId.equals(id))
                                || (statusFamilyId.isEmpty() && id.equals(defaultFamilyId))) {
                            prefillFamilySeat = family.optInt("seat_limit", 0);
                            String name = str(family, "name");
                            if (!name.isEmpty()) familyName = name;
                            break;
                        }
                    }
                }
                renderForm();
            }

            @Override
            public void onError(String message) {
                renderForm();
            }
        });
    }

    private void applyStatus(JSONObject data) {
        memberId = str(data, "member_id");
        completed = data.optBoolean("completed", false);
        String creationMode = str(data, "creation_mode");
        mode = "family".equals(creationMode) ? "family" : "personal";
        familyName = str(data, "family_name");
        statusFamilyId = str(data, "family_id");
        prefillFamilySeat = 0;
        gender = "";
        step = 0;
    }

    private void renderLoading() {
        formReady = false;
        if (bottomBar != null) bottomBar.setVisibility(View.GONE);
        contentHost.removeAllViews();
        LinearLayout box = NativeUi.column(this);
        box.setGravity(Gravity.CENTER_HORIZONTAL);
        box.setPadding(0, dp(60), 0, 0);
        box.addView(new ProgressBar(this));
        TextView label = NativeUi.body(this, "正在读取档案状态…");
        label.setPadding(0, dp(12), 0, 0);
        box.addView(label);
        contentHost.addView(box);
    }

    private void renderError(String message) {
        formReady = false;
        if (bottomBar != null) bottomBar.setVisibility(View.GONE);
        contentHost.removeAllViews();
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(18), dp(20), dp(18), dp(20));
        body.addView(NativeUi.iconCircle(this, R.drawable.ic_shield, R.color.care_purple, R.color.care_lavender));
        TextView title = NativeUi.text(this, "档案状态读取失败", 16, color(R.color.care_ink), true);
        title.setPadding(0, dp(12), 0, 0);
        body.addView(title);
        TextView detail = NativeUi.body(this, message);
        detail.setPadding(0, dp(6), 0, 0);
        body.addView(detail);
        MaterialButton retry = NativeUi.primaryButton(this, "重新加载");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(14);
        retry.setLayoutParams(lp);
        retry.setOnClickListener(v -> load());
        body.addView(retry);
        card.addView(body);
        contentHost.addView(card);
    }

    // ------------------------------------------------------------------
    // 表单主体
    // ------------------------------------------------------------------

    private void renderForm() {
        formReady = false;
        contentHost.removeAllViews();
        healthRows.clear();
        caseRows.clear();
        checkupRows.clear();

        bannerHost = NativeUi.column(this);
        contentHost.addView(bannerHost);
        refreshBanner();

        stepLabel = NativeUi.text(this, "", 11, color(R.color.care_purple), true);
        stepLabel.setLetterSpacing(0.08f);
        stepLabel.setPadding(dp(4), dp(10), 0, dp(6));
        contentHost.addView(stepLabel);

        stepHost = NativeUi.column(this);
        contentHost.addView(stepHost);

        stepPersonal = buildPersonalStep();
        stepHealth = buildHealthStep();
        stepCases = buildCaseStep();
        stepCheckup = buildCheckupStep();
        stepHost.addView(stepPersonal);
        stepHost.addView(stepHealth);
        stepHost.addView(stepCases);
        stepHost.addView(stepCheckup);

        setStep(Math.min(step, STEP_COUNT - 1));
        bottomBar.setVisibility(View.VISIBLE);
        formReady = true;
    }

    private void refreshBanner() {
        if (bannerHost == null) return;
        bannerHost.removeAllViews();
        MaterialCardView card = NativeUi.card(this);
        LinearLayout row = NativeUi.row(this);
        row.setPadding(dp(14), dp(12), dp(14), dp(12));
        row.addView(NativeUi.iconCircle(this,
                completed ? R.drawable.ic_check : R.drawable.ic_sparkle,
                completed ? R.color.care_green : R.color.care_purple,
                completed ? R.color.care_mint : R.color.care_lavender));
        LinearLayout texts = NativeUi.column(this);
        texts.setPadding(dp(12), 0, 0, 0);
        texts.addView(NativeUi.text(this,
                completed ? "档案已完善" : "完善档案，让康养问询更贴合你",
                13, color(R.color.care_ink), true));
        TextView sub = NativeUi.body(this, completed
                ? bannerSummary()
                : "分 4 步补齐个人、健康情况、病例与体检信息。");
        sub.setPadding(0, dp(3), 0, 0);
        texts.addView(sub);
        row.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        card.addView(row);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = dp(4);
        card.setLayoutParams(lp);
        bannerHost.addView(card);
    }

    private String bannerSummary() {
        String text = "family".equals(mode) ? "家庭模式" : "个人模式";
        if (!familyName.isEmpty()) text += " · " + familyName;
        return text + "，可随时回来补充。";
    }

    private void setStep(int index) {
        step = Math.max(0, Math.min(STEP_COUNT - 1, index));
        LinearLayout[] panes = {stepPersonal, stepHealth, stepCases, stepCheckup};
        for (int i = 0; i < panes.length; i++) {
            if (panes[i] != null) {
                panes[i].setVisibility(i == step ? View.VISIBLE : View.GONE);
            }
        }
        if (stepLabel != null) {
            String[] names = {"基本信息", "健康情况", "病例记录", "体检记录"};
            stepLabel.setText(R.string.ujx_f495347d6acf + (step + 1) + " / " + STEP_COUNT + " 步 · " + names[step]);
        }
        if (prevButton != null) {
            prevButton.setEnabled(!busy && step > 0);
            prevButton.setAlpha(step > 0 ? 1f : 0.45f);
        }
        updateNextLabel();
        if (scrollView != null) scrollView.smoothScrollTo(0, 0);
    }

    private void updateNextLabel() {
        if (nextButton == null) return;
        if (busy) {
            nextButton.setText(R.string.ujx_9ca32f988d16);
        } else {
            nextButton.setText(step == STEP_COUNT - 1 ? "完成并保存" : "下一步");
        }
    }

    private LinearLayout.LayoutParams cardLp() {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = dp(12);
        return lp;
    }

    private LinearLayout cardBody(int paddingDp) {
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(paddingDp), dp(paddingDp), dp(paddingDp), dp(paddingDp));
        return body;
    }

    private LinearLayout buildPersonalStep() {
        LinearLayout wrapper = NativeUi.column(this);
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);

        body.addView(NativeUi.eyebrow(this, "STEP 01"));
        TextView heading = NativeUi.text(this, "基本信息与家庭", 17, color(R.color.care_ink), true);
        heading.setPadding(0, dp(4), 0, 0);
        body.addView(heading);
        TextView hint = NativeUi.body(this, "姓名必填，其余可稍后补充。");
        hint.setPadding(0, dp(4), 0, 0);
        body.addView(hint);

        body.addView(NativeUi.sectionTitle(this, "使用方式"));
        modePersonal = chipButton("个人使用");
        modeFamily = chipButton("家庭共享");
        styleChip(modePersonal, "personal".equals(mode));
        styleChip(modeFamily, "family".equals(mode));
        modePersonal.setOnClickListener(v -> setMode("personal"));
        modeFamily.setOnClickListener(v -> setMode("family"));
        addChipRow(body, modePersonal, modeFamily);

        familyFields = NativeUi.column(this);
        familyNameInput = NativeUi.input(this, "家庭名称（默认 我的家庭）", false);
        familyNameInput.setText(familyName);
        familySizeInput = NativeUi.input(this, "家庭人数（2–20）", false);
        familySizeInput.setInputType(android.text.InputType.TYPE_CLASS_NUMBER);
        familySizeInput.setText(prefillFamilySeat >= 2 ? String.valueOf(prefillFamilySeat) : "3");
        familyFields.addView(familyNameInput);
        familyFields.addView(familySizeInput);
        familyFields.setVisibility("family".equals(mode) ? View.VISIBLE : View.GONE);
        body.addView(familyFields);

        nameInput = NativeUi.input(this, "姓名", false);
        body.addView(nameInput);

        body.addView(NativeUi.sectionTitle(this, "性别"));
        genderMale = chipButton("男");
        genderFemale = chipButton("女");
        genderOther = chipButton("不便说明");
        styleChip(genderMale, "male".equals(gender));
        styleChip(genderFemale, "female".equals(gender));
        styleChip(genderOther, "other".equals(gender));
        genderMale.setOnClickListener(v -> setGender("male"));
        genderFemale.setOnClickListener(v -> setGender("female"));
        genderOther.setOnClickListener(v -> setGender("other"));
        addChipRow(body, genderMale, genderFemale, genderOther);

        birthInput = NativeUi.input(this, "生日（点击选择日期）", false);
        birthInput.setFocusable(false);
        birthInput.setClickable(true);
        birthInput.setOnClickListener(v -> showDatePicker(birthInput));
        body.addView(birthInput);

        phoneInput = NativeUi.input(this, "手机号", false);
        phoneInput.setInputType(android.text.InputType.TYPE_CLASS_PHONE);
        body.addView(phoneInput);

        body.addView(NativeUi.sectionTitle(this, "身高体重"));
        LinearLayout metricsRow = NativeUi.row(this);
        heightInput = NativeUi.input(this, "身高 cm", false);
        widthInput(heightInput, true);
        weightInput = NativeUi.input(this, "体重 kg", false);
        widthInput(weightInput, false);
        metricsRow.addView(heightInput);
        metricsRow.addView(weightInput);
        body.addView(metricsRow);

        cityInput = NativeUi.input(this, "所在城市", false);
        body.addView(cityInput);

        if (!prefillName.isEmpty()) nameInput.setText(prefillName);
        if (!prefillBirth.isEmpty()) birthInput.setText(prefillBirth);
        if (!prefillPhone.isEmpty()) phoneInput.setText(prefillPhone);
        if (!prefillHeight.isEmpty()) heightInput.setText(prefillHeight);
        if (!prefillWeight.isEmpty()) weightInput.setText(prefillWeight);
        if (!prefillCity.isEmpty()) cityInput.setText(prefillCity);

        card.addView(body);
        wrapper.addView(card, cardLp());
        return wrapper;
    }

    private void widthInput(EditText input, boolean left) {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        lp.topMargin = dp(8);
        if (left) lp.rightMargin = dp(8);
        input.setLayoutParams(lp);
        input.setInputType(android.text.InputType.TYPE_CLASS_NUMBER
                | android.text.InputType.TYPE_NUMBER_FLAG_DECIMAL);
    }

    private LinearLayout buildHealthStep() {
        LinearLayout wrapper = NativeUi.column(this);
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);

        body.addView(NativeUi.eyebrow(this, "STEP 02"));
        TextView heading = NativeUi.text(this, "健康情况", 17, color(R.color.care_ink), true);
        heading.setPadding(0, dp(4), 0, 0);
        body.addView(heading);
        TextView hint = NativeUi.body(this, "记录长期关注的情况、过敏或日常用药，可留空。");
        hint.setPadding(0, dp(4), 0, dp(8));
        body.addView(hint);

        healthHost = NativeUi.column(this);
        body.addView(healthHost);

        MaterialButton add = NativeUi.ghostButton(this, "＋ 添加一条健康情况");
        LinearLayout.LayoutParams alp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        alp.topMargin = dp(10);
        add.setLayoutParams(alp);
        add.setOnClickListener(v -> addHealthRow());
        body.addView(add);

        card.addView(body);
        wrapper.addView(card, cardLp());
        addHealthRow();
        return wrapper;
    }

    private void addHealthRow() {
        if (healthHost == null) return;
        final HealthRow row = new HealthRow();
        LinearLayout box = NativeUi.column(this);
        box.setBackground(NativeUi.rounded(this, color(R.color.care_soft), 16));
        box.setPadding(dp(12), dp(10), dp(12), dp(12));

        LinearLayout header = NativeUi.row(this);
        header.addView(NativeUi.text(this, "健康情况", 12, color(R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        TextView remove = NativeUi.text(this, "删除", 11, color(R.color.care_sos), true);
        remove.setPadding(dp(10), dp(6), 0, dp(6));
        header.addView(remove);
        box.addView(header);

        row.condition = NativeUi.input(this, "情况名称（如 高血压、过敏）", false);
        box.addView(row.condition);
        row.year = NativeUi.input(this, "年份（可留空）", false);
        box.addView(row.year);

        row.statusView = NativeUi.text(this, "状态：" + row.status, 11, color(R.color.care_purple_deep), true);
        row.statusView.setBackground(NativeUi.rounded(this, color(R.color.care_lavender), 10));
        row.statusView.setPadding(dp(10), dp(6), dp(10), dp(6));
        LinearLayout.LayoutParams slp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        slp.topMargin = dp(8);
        row.statusView.setLayoutParams(slp);
        row.statusView.setOnClickListener(v -> {
            int index = 0;
            for (int i = 0; i < HEALTH_STATUS.length; i++) {
                if (HEALTH_STATUS[i].equals(row.status)) index = i;
            }
            row.status = HEALTH_STATUS[(index + 1) % HEALTH_STATUS.length];
            row.statusView.setText(R.string.ujx_bf0ac89783e1 + row.status);
        });
        box.addView(row.statusView);

        row.notes = NativeUi.input(this, "备注（可留空）", true);
        box.addView(row.notes);

        row.root = box;
        remove.setOnClickListener(v -> {
            healthRows.remove(row);
            healthHost.removeView(box);
        });
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = dp(10);
        healthRows.add(row);
        healthHost.addView(box, lp);
    }

    private LinearLayout buildCaseStep() {
        LinearLayout wrapper = NativeUi.column(this);
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);

        body.addView(NativeUi.eyebrow(this, "STEP 03"));
        TextView heading = NativeUi.text(this, "病例记录", 17, color(R.color.care_ink), true);
        heading.setPadding(0, dp(4), 0, 0);
        body.addView(heading);
        TextView hint = NativeUi.body(this, "记录值得留档的就诊经历与结果，可留空。");
        hint.setPadding(0, dp(4), 0, dp(8));
        body.addView(hint);

        caseHost = NativeUi.column(this);
        body.addView(caseHost);

        MaterialButton add = NativeUi.ghostButton(this, "＋ 添加一条病例");
        LinearLayout.LayoutParams alp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        alp.topMargin = dp(10);
        add.setLayoutParams(alp);
        add.setOnClickListener(v -> addCaseRow());
        body.addView(add);

        card.addView(body);
        wrapper.addView(card, cardLp());
        addCaseRow();
        return wrapper;
    }

    private void addCaseRow() {
        if (caseHost == null) return;
        final CaseRow row = new CaseRow();
        LinearLayout box = NativeUi.column(this);
        box.setBackground(NativeUi.rounded(this, color(R.color.care_soft), 16));
        box.setPadding(dp(12), dp(10), dp(12), dp(12));

        LinearLayout header = NativeUi.row(this);
        header.addView(NativeUi.text(this, "病例", 12, color(R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        TextView remove = NativeUi.text(this, "删除", 11, color(R.color.care_sos), true);
        remove.setPadding(dp(10), dp(6), 0, dp(6));
        header.addView(remove);
        box.addView(header);

        row.date = NativeUi.input(this, "日期（如 2024-05-01，可留空）", false);
        box.addView(row.date);
        row.title = NativeUi.input(this, "病例名称", false);
        box.addView(row.title);
        row.description = NativeUi.input(this, "经过与描述（可留空）", true);
        box.addView(row.description);
        row.outcome = NativeUi.input(this, "结果与后续（可留空）", false);
        box.addView(row.outcome);

        row.root = box;
        remove.setOnClickListener(v -> {
            caseRows.remove(row);
            caseHost.removeView(box);
        });
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = dp(10);
        caseRows.add(row);
        caseHost.addView(box, lp);
    }

    private LinearLayout buildCheckupStep() {
        LinearLayout wrapper = NativeUi.column(this);

        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);
        body.addView(NativeUi.eyebrow(this, "STEP 04"));
        TextView heading = NativeUi.text(this, "体检记录", 17, color(R.color.care_ink), true);
        heading.setPadding(0, dp(4), 0, 0);
        body.addView(heading);
        TextView hint = NativeUi.body(this, "填写最近一次体检的日期、机构与小结，异常项可逐行填写。");
        hint.setPadding(0, dp(4), 0, dp(8));
        body.addView(hint);

        checkupHost = NativeUi.column(this);
        body.addView(checkupHost);

        MaterialButton add = NativeUi.ghostButton(this, "＋ 添加一条体检记录");
        LinearLayout.LayoutParams alp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        alp.topMargin = dp(10);
        add.setLayoutParams(alp);
        add.setOnClickListener(v -> addCheckupRow());
        body.addView(add);

        card.addView(body);
        wrapper.addView(card, cardLp());
        addCheckupRow();

        MaterialCardView fileCard = NativeUi.card(this);
        LinearLayout fileBody = cardBody(16);
        LinearLayout fileHeader = NativeUi.row(this);
        fileHeader.addView(NativeUi.iconCircle(this, R.drawable.ic_file,
                R.color.care_purple, R.color.care_lavender));
        LinearLayout fileTexts = NativeUi.column(this);
        fileTexts.setPadding(dp(12), 0, 0, 0);
        fileTexts.addView(NativeUi.text(this, "体检文件（可选）", 14, color(R.color.care_ink), true));
        TextView fileHint = NativeUi.body(this, "支持文本、图片等档案文件，单个不超过 20MB；上传后会在后台解析。");
        fileHint.setPadding(0, dp(3), 0, 0);
        fileTexts.addView(fileHint);
        fileHeader.addView(fileTexts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        fileBody.addView(fileHeader);

        MaterialButton upload = NativeUi.primaryButton(this, "选择文件上传");
        LinearLayout.LayoutParams ulp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        ulp.topMargin = dp(14);
        upload.setLayoutParams(ulp);
        upload.setOnClickListener(v -> chooseCheckupFile());
        fileBody.addView(upload);

        fileCard.addView(fileBody);
        wrapper.addView(fileCard, cardLp());
        return wrapper;
    }

    private void addCheckupRow() {
        if (checkupHost == null) return;
        final CheckupRow row = new CheckupRow();
        LinearLayout box = NativeUi.column(this);
        box.setBackground(NativeUi.rounded(this, color(R.color.care_soft), 16));
        box.setPadding(dp(12), dp(10), dp(12), dp(12));

        LinearLayout header = NativeUi.row(this);
        header.addView(NativeUi.text(this, "体检记录", 12, color(R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        TextView remove = NativeUi.text(this, "删除", 11, color(R.color.care_sos), true);
        remove.setPadding(dp(10), dp(6), 0, dp(6));
        header.addView(remove);
        box.addView(header);

        row.date = NativeUi.input(this, "体检日期（如 2024-05-01，可留空）", false);
        box.addView(row.date);
        row.institution = NativeUi.input(this, "体检机构（可留空）", false);
        box.addView(row.institution);
        row.summary = NativeUi.input(this, "体检小结（可留空）", true);
        box.addView(row.summary);
        row.abnormal = NativeUi.input(this, "异常项（每行一项，可留空）", true);
        box.addView(row.abnormal);

        row.root = box;
        remove.setOnClickListener(v -> {
            checkupRows.remove(row);
            checkupHost.removeView(box);
        });
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = dp(10);
        checkupRows.add(row);
        checkupHost.addView(box, lp);
    }

    // ------------------------------------------------------------------
    // 选择项
    // ------------------------------------------------------------------

    private MaterialButton chipButton(String label) {
        MaterialButton button = NativeUi.ghostButton(this, label);
        button.setTextSize(11);
        button.setCornerRadius(dp(18));
        return button;
    }

    private void styleChip(MaterialButton button, boolean selected) {
        if (button == null) return;
        button.setBackgroundTintList(ColorStateList.valueOf(
                color(selected ? R.color.care_purple : R.color.care_lavender)));
        button.setTextColor(color(selected ? R.color.care_white : R.color.care_purple_deep));
    }

    private void addChipRow(LinearLayout parent, MaterialButton... buttons) {
        LinearLayout row = NativeUi.row(this);
        row.setPadding(0, dp(8), 0, 0);
        for (int i = 0; i < buttons.length; i++) {
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
            if (i > 0) lp.leftMargin = dp(8);
            row.addView(buttons[i], lp);
        }
        parent.addView(row);
    }

    private void setMode(String value) {
        mode = value;
        styleChip(modePersonal, "personal".equals(value));
        styleChip(modeFamily, "family".equals(value));
        if (familyFields != null) {
            familyFields.setVisibility("family".equals(value) ? View.VISIBLE : View.GONE);
        }
    }

    private void setGender(String value) {
        gender = value;
        styleChip(genderMale, "male".equals(value));
        styleChip(genderFemale, "female".equals(value));
        styleChip(genderOther, "other".equals(value));
    }

    private void showDatePicker(EditText input) {
        String raw = text(input);
        if (!raw.matches("\\d{4}-\\d{2}-\\d{2}")) {
            raw = (Calendar.getInstance().get(Calendar.YEAR) - 30) + "-01-01";
        }
        DatePickerHelper.show(this, raw, value -> input.setText(value));
    }

    // ------------------------------------------------------------------
    // 校验与提交
    // ------------------------------------------------------------------

    private boolean validateStep(int index) {
        if (index == 0) return validatePersonal();
        if (index == 1) return validateHealthRows();
        if (index == 2) return validateCaseRows();
        return validateCheckupRows();
    }

    private boolean validatePersonal() {
        if (text(nameInput).isEmpty()) {
            setStep(0);
            NativeUi.toast(this, "请填写姓名");
            nameInput.requestFocus();
            return false;
        }
        if ("family".equals(mode)) {
            String size = text(familySizeInput);
            int value = -1;
            try {
                value = Integer.parseInt(size);
            } catch (NumberFormatException ignored) {
            }
            if (value < 2 || value > 20) {
                setStep(0);
                NativeUi.toast(this, "家庭人数需在 2–20 人之间");
                familySizeInput.requestFocus();
                return false;
            }
        }
        String phone = text(phoneInput);
        if (!phone.isEmpty() && (phone.length() < 6 || phone.length() > 20)) {
            setStep(0);
            NativeUi.toast(this, "手机号格式不正确");
            phoneInput.requestFocus();
            return false;
        }
        if (!validDecimal(heightInput, "身高", 30, 250)) {
            setStep(0);
            return false;
        }
        if (!validDecimal(weightInput, "体重", 10, 300)) {
            setStep(0);
            return false;
        }
        return true;
    }

    private boolean validDecimal(EditText input, String label, double min, double max) {
        String raw = text(input);
        if (raw.isEmpty()) return true;
        try {
            double value = Double.parseDouble(raw);
            if (value >= min && value <= max) return true;
        } catch (NumberFormatException ignored) {
        }
        NativeUi.toast(this, label + "请填写 " + (int) min + "–" + (int) max + " 之间的数字");
        input.requestFocus();
        return false;
    }

    private boolean validateHealthRows() {
        for (HealthRow row : healthRows) {
            if (text(row.condition).isEmpty()
                    && (!text(row.year).isEmpty() || !text(row.notes).isEmpty())) {
                setStep(1);
                NativeUi.toast(this, "请填写健康情况名称，或删除空行");
                row.condition.requestFocus();
                return false;
            }
        }
        return true;
    }

    private boolean validateCaseRows() {
        for (CaseRow row : caseRows) {
            if (text(row.title).isEmpty()
                    && (!text(row.date).isEmpty()
                    || !text(row.description).isEmpty()
                    || !text(row.outcome).isEmpty())) {
                setStep(2);
                NativeUi.toast(this, "请填写病例名称，或删除空行");
                row.title.requestFocus();
                return false;
            }
        }
        return true;
    }

    private boolean validateCheckupRows() {
        for (CheckupRow row : checkupRows) {
            boolean lacksCore = text(row.institution).isEmpty() && text(row.summary).isEmpty();
            boolean hasOther = !text(row.date).isEmpty() || !text(row.abnormal).isEmpty();
            if (lacksCore && hasOther) {
                setStep(3);
                NativeUi.toast(this, "请填写体检机构或体检小结");
                row.summary.requestFocus();
                return false;
            }
        }
        return true;
    }

    private boolean validateAll() {
        return validatePersonal()
                && validateHealthRows()
                && validateCaseRows()
                && validateCheckupRows();
    }

    private void submit() {
        if (busy) return;
        if (!validateAll()) return;
        JSONObject payload = buildPayload();
        setBusy(true);
        api.post("/api/v1/onboarding/complete", payload, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                setBusy(false);
                completed = true;
                String newMember = str(data, "member_id");
                if (!newMember.isEmpty()) memberId = newMember;
                String newFamily = str(data, "family_name");
                if (!newFamily.isEmpty()) familyName = newFamily;
                String newMode = str(data, "creation_mode");
                if (!newMode.isEmpty()) mode = "family".equals(newMode) ? "family" : "personal";
                refreshBanner();
                NativeUi.toast(OnboardingActivity.this, "健康档案已保存");
                if (scrollView != null) scrollView.smoothScrollTo(0, 0);
                new android.os.Handler(android.os.Looper.getMainLooper()).postDelayed(() -> {
                    if (isFinishing() || isDestroyed()) return;
                    Intent home = new Intent(OnboardingActivity.this, MainActivity.class);
                    home.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
                    startActivity(home);
                    finish();
                }, 700);
            }

            @Override
            public void onError(String message) {
                setBusy(false);
                NativeUi.toast(OnboardingActivity.this, NativeUi.prettyError(message));
            }
        });
    }

    private JSONObject buildPayload() {
        JSONObject body = new JSONObject();
        JSONObject personal = new JSONObject();
        put(personal, "name", text(nameInput));
        if (!gender.isEmpty()) put(personal, "gender", gender);
        put(personal, "birth_date", text(birthInput));
        put(personal, "phone", text(phoneInput));
        put(personal, "height_cm", decimal(heightInput));
        put(personal, "weight_kg", decimal(weightInput));
        put(personal, "city", text(cityInput));

        put(body, "creation_mode", mode);
        if ("family".equals(mode)) {
            String name = text(familyNameInput);
            put(body, "family_name", name.isEmpty() ? "我的家庭" : name);
            int size = 3;
            try {
                size = Integer.parseInt(text(familySizeInput));
            } catch (NumberFormatException ignored) {
            }
            put(body, "family_size", size);
        }

        JSONArray history = new JSONArray();
        for (HealthRow row : healthRows) {
            String condition = text(row.condition);
            if (condition.isEmpty()) continue;
            JSONObject item = new JSONObject();
            put(item, "condition", condition);
            put(item, "year", text(row.year));
            put(item, "status", row.status);
            put(item, "notes", text(row.notes));
            history.put(item);
        }

        JSONArray cases = new JSONArray();
        for (CaseRow row : caseRows) {
            String title = text(row.title);
            if (title.isEmpty()) continue;
            JSONObject item = new JSONObject();
            put(item, "date", text(row.date));
            put(item, "title", title);
            put(item, "description", text(row.description));
            put(item, "outcome", text(row.outcome));
            cases.put(item);
        }

        JSONArray checkups = new JSONArray();
        for (CheckupRow row : checkupRows) {
            String date = text(row.date);
            String institution = text(row.institution);
            String summary = text(row.summary);
            if (date.isEmpty() && institution.isEmpty() && summary.isEmpty()) continue;
            JSONObject item = new JSONObject();
            put(item, "date", date);
            put(item, "institution", institution);
            put(item, "summary", summary);
            JSONArray abnormal = new JSONArray();
            for (String line : text(row.abnormal).split("[\\n,，、;；]+")) {
                String value = line.trim();
                if (!value.isEmpty()) abnormal.put(value);
            }
            put(item, "items", abnormal);
            checkups.put(item);
        }

        put(body, "personal", personal);
        put(body, "medical_history", history);
        put(body, "checkups", checkups);
        put(body, "cases", cases);
        return body;
    }

    private void setBusy(boolean value) {
        busy = value;
        if (nextButton != null) nextButton.setEnabled(!value);
        if (prevButton != null) prevButton.setEnabled(!value && step > 0);
        updateNextLabel();
    }

    // ------------------------------------------------------------------
    // 体检文件上传
    // ------------------------------------------------------------------

    private void chooseCheckupFile() {
        if (TextUtils.isEmpty(memberId)) {
            resolveMemberThenPick();
            return;
        }
        launchDocumentPicker();
    }

    private void resolveMemberThenPick() {
        api.get("/api/v1/records/families", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                String id = str(data, "default_member_id");
                if (id.isEmpty()) {
                    NativeUi.toast(OnboardingActivity.this, "请先保存档案，再上传体检文件");
                    return;
                }
                memberId = id;
                launchDocumentPicker();
            }

            @Override
            public void onError(String message) {
                NativeUi.toast(OnboardingActivity.this, NativeUi.prettyError(message));
            }
        });
    }

    private void launchDocumentPicker() {
        Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        intent.setType("*/*");
        try {
            startActivityForResult(intent, REQ_DOCUMENT);
        } catch (Exception e) {
            NativeUi.toast(this, "没有找到可用的文件选择器");
        }
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode == REQ_DOCUMENT && resultCode == RESULT_OK
                && data != null && data.getData() != null) {
            uploadCheckupFile(data.getData());
        }
    }

    private void uploadCheckupFile(final Uri uri) {
        final String fileName = displayName(uri);
        final String targetMember = memberId;
        final String token = session.token();
        final String base = session.server().replaceAll("/+$", "");
        NativeUi.toast(this, "正在上传 " + fileName);
        new Thread(() -> {
            HttpURLConnection conn = null;
            try {
                String mime = getContentResolver().getType(uri);
                if (mime == null || mime.isEmpty()) mime = "application/octet-stream";
                InputStream in = getContentResolver().openInputStream(uri);
                if (in == null) throw new IOException("无法读取所选文件");
                ByteArrayOutputStream buffer = new ByteArrayOutputStream();
                byte[] chunk = new byte[8192];
                int read;
                while ((read = in.read(chunk)) != -1) {
                    buffer.write(chunk, 0, read);
                    if (buffer.size() > 20 * 1024 * 1024) {
                        in.close();
                        throw new IOException("文件超过 20MB，请压缩后再上传");
                    }
                }
                in.close();

                String boundary = "----lingdong" + System.currentTimeMillis();
                ByteArrayOutputStream body = new ByteArrayOutputStream();
                writeTextPart(body, boundary, "doc_type", "exam");
                writeTextPart(body, boundary, "title", fileName);
                body.write(("--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\""
                        + escapeName(fileName) + "\"\r\nContent-Type: " + mime + "\r\n\r\n")
                        .getBytes(StandardCharsets.UTF_8));
                body.write(buffer.toByteArray());
                body.write("\r\n".getBytes(StandardCharsets.UTF_8));
                body.write(("--" + boundary + "--\r\n").getBytes(StandardCharsets.UTF_8));

                URL url = new URL(base + "/api/v1/records/members/" + targetMember + "/documents");
                conn = (HttpURLConnection) url.openConnection();
                conn.setRequestMethod("POST");
                conn.setConnectTimeout(15000);
                conn.setReadTimeout(60000);
                conn.setDoOutput(true);
                conn.setRequestProperty("Authorization", "Bearer " + token);
                conn.setRequestProperty("Accept", "application/json");
                conn.setRequestProperty("Content-Type", "multipart/form-data; boundary=" + boundary);
                conn.setFixedLengthStreamingMode(body.size());
                try (OutputStream out = conn.getOutputStream()) {
                    out.write(body.toByteArray());
                }
                int code = conn.getResponseCode();
                InputStream response = code >= 200 && code < 300
                        ? conn.getInputStream() : conn.getErrorStream();
                String text = readAll(response);
                if (code < 200 || code >= 300) throw new IOException(errorText(code, text));
                runOnUiThread(() -> {
                    if (!isFinishing()) {
                        NativeUi.toast(OnboardingActivity.this, "体检文件已上传，正在后台解析");
                    }
                });
            } catch (Exception e) {
                final String message = e.getMessage() == null ? "上传失败，请稍后重试" : e.getMessage();
                runOnUiThread(() -> {
                    if (!isFinishing()) NativeUi.toast(OnboardingActivity.this, message);
                });
            } finally {
                if (conn != null) conn.disconnect();
            }
        }).start();
    }

    private String displayName(Uri uri) {
        try (android.database.Cursor cursor = getContentResolver().query(uri, null, null, null, null)) {
            if (cursor != null && cursor.moveToFirst()) {
                int index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME);
                if (index >= 0) {
                    String value = cursor.getString(index);
                    if (value != null && !value.trim().isEmpty()) return value.trim();
                }
            }
        } catch (Exception ignored) {
        }
        return "体检文件";
    }

    private static void writeTextPart(ByteArrayOutputStream out, String boundary,
                                      String name, String value) throws IOException {
        String part = "--" + boundary + "\r\nContent-Disposition: form-data; name=\"" + name
                + "\"\r\n\r\n" + value + "\r\n";
        out.write(part.getBytes(StandardCharsets.UTF_8));
    }

    private static String escapeName(String name) {
        return name.replace("\"", "_").replace("\r", "").replace("\n", "");
    }

    private static String readAll(InputStream stream) throws IOException {
        if (stream == null) return "";
        BufferedReader reader = new BufferedReader(new InputStreamReader(stream, StandardCharsets.UTF_8));
        StringBuilder builder = new StringBuilder();
        String line;
        while ((line = reader.readLine()) != null) builder.append(line);
        return builder.toString();
    }

    private static String errorText(int code, String text) {
        try {
            JSONObject object = new JSONObject(text);
            String message = object.optString("Message", object.optString("message", ""));
            if (!message.isEmpty()) return "上传失败：" + message;
        } catch (Exception ignored) {
        }
        return "上传失败（HTTP " + code + "）";
    }

    // ------------------------------------------------------------------
    // 小工具
    // ------------------------------------------------------------------

    private int dp(float value) {
        return NativeUi.dp(this, value);
    }

    private int color(int id) {
        return NativeUi.color(this, id);
    }

    private String text(EditText input) {
        if (input == null || input.getText() == null) return "";
        return input.getText().toString().trim();
    }

    private Double decimal(EditText input) {
        String raw = text(input);
        if (raw.isEmpty()) return null;
        try {
            return Double.parseDouble(raw);
        } catch (NumberFormatException e) {
            return null;
        }
    }

    private static String str(JSONObject data, String key) {
        if (data == null || data.isNull(key)) return "";
        String value = data.optString(key, "");
        return "null".equals(value) ? "" : value.trim();
    }

    private static void put(JSONObject target, String key, Object value) {
        if (value == null) return;
        try {
            target.put(key, value);
        } catch (Exception ignored) {
        }
    }
}
