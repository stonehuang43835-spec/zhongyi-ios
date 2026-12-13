package com.lingdong.kangyang.voice;

import android.app.DatePickerDialog;
import android.content.Intent;
import android.graphics.Bitmap;
import android.content.res.ColorStateList;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.provider.OpenableColumns;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.ScrollView;
import android.widget.TextView;

import androidx.appcompat.app.AlertDialog;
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
 * 健康档案中心：家庭、成员、体检与文件。
 * 数据接口：/api/v1/records/families、/families/{id}/members、
 * /members/{id}/checkups、/members/{id}/documents（文件上传为 multipart）。
 * 全部界面使用原生 View 构建，不包含 WebView。
 */
public class RecordsCenterActivity extends BaseActivity {
    private static final int REQ_DOCUMENT = 7321;
    private static final String[] RELATION_VALUES = {"self", "spouse", "child", "parent", "other"};
    private static final String[] RELATION_LABELS = {"本人", "配偶", "子女", "父母", "其他"};
    private static final String[] GENDER_VALUES = {"male", "female", "other", "unknown"};
    private static final String[] GENDER_LABELS = {"男", "女", "其他", "未知"};

    private ApiClient api;
    private SessionStore session;

    private LinearLayout contentHost;
    private NestedScrollView scrollView;
    private TextView headerTitle;

    private final List<FamilyInfo> families = new ArrayList<>();
    private FamilyInfo selectedFamily;
    private JSONObject selectedMember;
    private JSONArray checkupsData = new JSONArray();
    private JSONArray documentsData = new JSONArray();

    private boolean detailMode = false;
    private boolean uploading = false;
    private UploadProgressDialog uploadProgressDialog;
    private int uploadTotalCount = 0;
    private int uploadDoneCount = 0;
    private int uploadFailCount = 0;
    private String pendingDocType = "exam";
    private String parsingDocumentId = "";
    private AnalysisProgress parseProgress;
    private AnalysisProgress backgroundParseProgress;
    private JSONObject profileData = new JSONObject();
    private final Handler uiHandler = new Handler(Looper.getMainLooper());
    private String selectedMemberId = "";
    private String selectedMemberName = "";

    private static class FamilyInfo {
        String id = "";
        String name = "";
        int memberCount = 0;
        int seatLimit = 20;
        int remainingSlots = 0;
        String defaultMemberId = "";
        String defaultMemberName = "";
        /** 家庭创建者（owner）的账号 id；用于区分「创建者 / 家庭成员」（task-14）。 */
        String ownerAccountId = "";
        List<JSONObject> members = new ArrayList<>();

        /** 成员是否是家庭创建者：优先后端 role 字段（backend-records 就绪后），否则用 owner_account_id 比较。 */
        boolean isCreator(JSONObject member) {
            if (member == null) return false;
            String role = member.optString("role", "");
            if ("creator".equalsIgnoreCase(role) || "owner".equalsIgnoreCase(role)) return true;
            if ("member".equalsIgnoreCase(role)) return false;
            String account = member.optString("account_id", "");
            return !account.isEmpty() && !ownerAccountId.isEmpty() && account.equals(ownerAccountId);
        }

        String creatorName() {
            for (JSONObject member : members) {
                if (!isCreator(member)) continue;
                String memberName = member.optString("name", "");
                if (!memberName.trim().isEmpty()) return memberName.trim();
            }
            return "";
        }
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
        contentHost.setPadding(0, dp(12), 0, dp(24));
        scrollView = NativeUi.scroll(this, contentHost);
        root.addView(scrollView, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));

        setContentView(root);
        loadFamilies();
    }

    @Override
    protected void handleBackNavigation() {
        handleBack();
    }

    private void handleBack() {
        if (detailMode) {
            detailMode = false;
            selectedMember = null;
            selectedFamily = null;
            loadFamilies();
        } else {
            finish();
        }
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
        back.setOnClickListener(v -> handleBack());
        header.addView(back, new LinearLayout.LayoutParams(dp(42), dp(42)));

        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(12), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "FAMILY RECORDS"));
        headerTitle = NativeUi.title(this, "家庭健康档案");
        headerTitle.setPadding(0, dp(3), 0, 0);
        titles.addView(headerTitle);
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        TextView location = NativeUi.text(this, "外出定位", 11, color(R.color.care_purple_deep), true);
        location.setPadding(dp(10), dp(10), dp(6), dp(10));
        location.setOnClickListener(v -> startActivity(
                new android.content.Intent(this, ElderLocationHomeActivity.class)));
        header.addView(location);
        TextView share = NativeUi.text(this, "分享", 12, color(R.color.care_purple_deep), true);
        share.setPadding(dp(12), dp(10), dp(6), dp(10));
        share.setOnClickListener(v -> shareArchive());
        share.setTag("records_share_button");
        header.addView(share);
        return header;
    }

    private LinearLayout cardBody(int paddingDp) {
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(paddingDp), dp(paddingDp), dp(paddingDp), dp(paddingDp));
        return body;
    }

    private LinearLayout.LayoutParams cardLp() {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = dp(12);
        return lp;
    }

    // ------------------------------------------------------------------
    // 家庭与成员加载
    // ------------------------------------------------------------------

    private void loadFamilies() {
        detailMode = false;
        if (headerTitle != null) headerTitle.setText(R.string.ujx_cd9193d8b0d2);
        renderLoading(R.string.lk_loading_archive);
        api.get("/api/v1/records/families", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                families.clear();
                JSONArray items = data.optJSONArray("items");
                if (items != null) {
                    for (int i = 0; i < items.length(); i++) {
                        JSONObject raw = items.optJSONObject(i);
                        if (raw == null) continue;
                        FamilyInfo family = new FamilyInfo();
                        family.id = str(raw, "id");
                        family.name = str(raw, "name");
                        if (family.name.isEmpty()) family.name = "我的家庭";
                        family.memberCount = raw.optInt("member_count", 0);
                        family.seatLimit = raw.optInt("seat_limit", 20);
                        family.remainingSlots = raw.optInt("remaining_slots",
                                Math.max(0, family.seatLimit - family.memberCount));
                        family.defaultMemberId = str(raw, "default_member_id");
                        family.defaultMemberName = str(raw, "default_member_name");
                        family.ownerAccountId = str(raw, "owner_account_id");
                        if (!family.id.isEmpty()) families.add(family);
                    }
                }
                if (families.isEmpty()) {
                    renderEmptyFamilies();
                    return;
                }
                loadMembers();
            }

            @Override
            public void onError(String message) {
                renderError(NativeUi.prettyError(message), false);
            }
        });
    }

    private void loadMembers() {
        final int[] pending = {families.size()};
        final String[] failure = {""};
        for (FamilyInfo family : families) {
            final FamilyInfo target = family;
            api.get("/api/v1/records/families/" + target.id + "/members", new ApiClient.JsonCallback() {
                @Override
                public void onSuccess(JSONObject data) {
                    JSONArray items = data.optJSONArray("items");
                    if (items != null) {
                        for (int i = 0; i < items.length(); i++) {
                            JSONObject member = items.optJSONObject(i);
                            if (member != null) target.members.add(member);
                        }
                    }
                    target.memberCount = target.members.size();
                    if (target.remainingSlots <= 0 && target.seatLimit > target.memberCount) {
                        target.remainingSlots = target.seatLimit - target.memberCount;
                    }
                    completeMemberLoad(pending, failure);
                }

                @Override
                public void onError(String message) {
                    if (failure[0].isEmpty()) failure[0] = message;
                    completeMemberLoad(pending, failure);
                }
            });
        }
    }

    private void completeMemberLoad(int[] pending, String[] failure) {
        pending[0]--;
        if (pending[0] > 0) return;
        if (!failure[0].isEmpty()) {
            renderError(NativeUi.prettyError(failure[0]), false);
            return;
        }
        renderFamilies();
    }

    private void renderLoading(int templateRes) {
        contentHost.removeAllViews();
        LinearLayout box = NativeUi.column(this);
        box.setGravity(Gravity.CENTER_HORIZONTAL);
        box.setPadding(0, dp(60), 0, 0);
        ProgressBar bar = new ProgressBar(this);
        AnalysisProgress.tint(bar);
        box.addView(bar);
        // task-25：加载提示统一爱马仕橙 + 动态百分比。
        TextView text = NativeUi.body(this, getString(templateRes, 5));
        text.setPadding(0, dp(12), 0, 0);
        box.addView(text);
        contentHost.addView(box);
        AnalysisProgress.start(text, getString(templateRes));
    }

    private void renderError(String message, boolean memberScope) {
        if (headerTitle != null) {
            headerTitle.setText(memberScope ? (selectedMemberName.isEmpty() ? "成员档案" : selectedMemberName) : "家庭健康档案");
        }
        contentHost.removeAllViews();
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(18);
        body.addView(NativeUi.iconCircle(this, R.drawable.ic_shield, R.color.care_purple, R.color.care_lavender));
        TextView title = NativeUi.text(this, memberScope ? "成员档案读取失败" : "档案读取失败", 16, color(R.color.care_ink), true);
        title.setPadding(0, dp(12), 0, 0);
        body.addView(title);
        TextView detail = NativeUi.body(this, message);
        detail.setPadding(0, dp(6), 0, 0);
        body.addView(detail);

        MaterialButton retry = NativeUi.primaryButton(this, "重试");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(14);
        retry.setLayoutParams(lp);
        retry.setOnClickListener(v -> {
            if (memberScope && !selectedMemberId.isEmpty()) {
                loadMemberDetail();
            } else {
                loadFamilies();
            }
        });
        body.addView(retry);

        if (memberScope) {
            MaterialButton shareArchive = NativeUi.ghostButton(this, "分享这份健康档案");
        shareArchive.setOnClickListener(v -> shareArchive());
        LinearLayout.LayoutParams shareLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        shareLp.topMargin = dp(6);
        shareArchive.setLayoutParams(shareLp);
        contentHost.addView(shareArchive);

        MaterialButton back = NativeUi.ghostButton(this, "返回家庭列表");
            LinearLayout.LayoutParams blp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            blp.topMargin = dp(10);
            back.setLayoutParams(blp);
            back.setOnClickListener(v -> {
                detailMode = false;
                loadFamilies();
            });
            body.addView(back);
        }
        card.addView(body);
        contentHost.addView(card);
    }

    private void renderEmptyFamilies() {
        contentHost.removeAllViews();
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(20);
        body.addView(NativeUi.iconCircle(this, R.drawable.ic_family, R.color.care_green, R.color.care_mint));
        TextView title = NativeUi.text(this, "还没有家庭档案", 16, color(R.color.care_ink), true);
        title.setPadding(0, dp(12), 0, 0);
        body.addView(title);
        TextView detail = NativeUi.body(this, "完善资料后会自动创建家庭与本人档案，也可以先在这里重新加载。");
        detail.setPadding(0, dp(6), 0, 0);
        body.addView(detail);

        MaterialButton onboarding = NativeUi.primaryButton(this, "去完善资料");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(14);
        onboarding.setLayoutParams(lp);
        onboarding.setOnClickListener(v -> startActivity(new Intent(this, OnboardingActivity.class)));
        body.addView(onboarding);

        MaterialButton retry = NativeUi.ghostButton(this, "重新加载");
        LinearLayout.LayoutParams rlp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        rlp.topMargin = dp(10);
        retry.setLayoutParams(rlp);
        retry.setOnClickListener(v -> loadFamilies());
        body.addView(retry);

        card.addView(body);
        contentHost.addView(card);
    }

    // ------------------------------------------------------------------
    // 家庭列表
    // ------------------------------------------------------------------

    private void renderFamilies() {
        detailMode = false;
        if (headerTitle != null) headerTitle.setText(R.string.ujx_cd9193d8b0d2);
        contentHost.removeAllViews();

        TextView intro = NativeUi.body(this, "家庭、成员与体检文件都集中在这里。");
        intro.setPadding(dp(4), 0, dp(4), dp(10));
        contentHost.addView(intro);

        for (FamilyInfo family : families) {
            contentHost.addView(buildFamilyCard(family), cardLp());
        }

        MaterialButton reload = NativeUi.ghostButton(this, "刷新档案");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(4);
        reload.setLayoutParams(lp);
        reload.setOnClickListener(v -> loadFamilies());
        contentHost.addView(reload);
    }

    private MaterialCardView buildFamilyCard(final FamilyInfo family) {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);

        LinearLayout head = NativeUi.row(this);
        head.addView(NativeUi.iconCircle(this, R.drawable.ic_family, R.color.care_green, R.color.care_mint));
        LinearLayout texts = NativeUi.column(this);
        texts.setPadding(dp(12), 0, 0, 0);
        texts.addView(NativeUi.text(this, family.name, 15, color(R.color.care_ink), true));
        String creatorName = family.creatorName();
        TextView meta = NativeUi.body(this, creatorName.isEmpty()
                ? getString(R.string.fb_family_meta, family.memberCount, family.seatLimit)
                : getString(R.string.fb_family_meta_creator, family.memberCount, family.seatLimit, creatorName));
        meta.setPadding(0, dp(3), 0, 0);
        texts.addView(meta);
        head.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        body.addView(head);

        body.addView(NativeUi.divider(this));

        if (family.members.isEmpty()) {
            TextView empty = NativeUi.body(this, "还没有成员记录。");
            empty.setPadding(0, dp(2), 0, dp(8));
            body.addView(empty);
        } else {
            for (int i = 0; i < family.members.size(); i++) {
                JSONObject member = family.members.get(i);
                body.addView(buildMemberRow(family, member));
                if (i < family.members.size() - 1) body.addView(NativeUi.divider(this));
            }
        }

        MaterialButton add = NativeUi.ghostButton(this, family.remainingSlots > 0
                ? "＋ 添加家庭成员" : "家庭名额已满");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        add.setLayoutParams(lp);
        add.setEnabled(family.remainingSlots > 0);
        add.setAlpha(family.remainingSlots > 0 ? 1f : 0.5f);
        add.setOnClickListener(v -> showAddMemberDialog(family));
        body.addView(add);

        card.addView(body);
        return card;
    }

    private LinearLayout buildMemberRow(final FamilyInfo family, final JSONObject member) {
        LinearLayout row = NativeUi.row(this);
        row.setPadding(0, dp(8), 0, dp(8));

        String name = str(member, "name");
        String initial = name.isEmpty() ? "家" : name.substring(0, 1);
        TextView avatar = NativeUi.text(this, initial, 13, color(R.color.care_purple_deep), true);
        avatar.setGravity(Gravity.CENTER);
        avatar.setBackground(NativeUi.rounded(this, color(R.color.care_lavender), 18));
        row.addView(avatar, new LinearLayout.LayoutParams(dp(36), dp(36)));

        LinearLayout texts = NativeUi.column(this);
        texts.setPadding(dp(12), 0, dp(6), 0);
        LinearLayout nameRow = NativeUi.row(this);
        nameRow.addView(NativeUi.text(this, name.isEmpty() ? "未命名成员" : name,
                13, color(R.color.care_ink), true));
        // task-14：创建者/家庭成员角色标签（替代原「默认」措辞）。
        boolean creator = family.isCreator(member);
        TextView roleChip = creator
                ? chip(getString(R.string.fb_role_creator), R.color.care_white, R.color.care_purple)
                : chip(getString(R.string.fb_role_member), R.color.care_purple_deep, R.color.care_lavender);
        LinearLayout.LayoutParams clp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        clp.leftMargin = dp(6);
        nameRow.addView(roleChip, clp);
        texts.addView(nameRow);

        StringBuilder meta = new StringBuilder(relationLabel(str(member, "relation")));
        String gender = genderLabel(str(member, "gender"));
        if (!gender.isEmpty()) meta.append(" · ").append(gender);
        String age = ageText(str(member, "birth_date"));
        if (!age.isEmpty()) meta.append(" · ").append(age);
        TextView metaView = NativeUi.text(this, meta.toString(), 10, color(R.color.care_sub), false);
        metaView.setPadding(0, dp(2), 0, 0);
        texts.addView(metaView);
        row.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        row.addView(NativeUi.icon(this, R.drawable.ic_chevron, R.color.care_muted),
                new LinearLayout.LayoutParams(dp(15), dp(15)));

        row.setOnClickListener(v -> openMember(family, member));
        return row;
    }

    // ------------------------------------------------------------------
    // 添加成员
    // ------------------------------------------------------------------

    private void showAddMemberDialog(final FamilyInfo family) {
        if (family.remainingSlots <= 0) {
            NativeUi.toast(this, "家庭名额已满，可先调整家庭人数");
            return;
        }
        LinearLayout form = NativeUi.column(this);
        form.setPadding(dp(20), dp(4), dp(20), dp(4));

        final EditText nameInput = NativeUi.input(this, "成员姓名（必填）", false);
        form.addView(nameInput);

        form.addView(NativeUi.sectionTitle(this, "与我的关系"));
        final String[] relation = {"other"};
        MaterialButton[] relationButtons = new MaterialButton[RELATION_LABELS.length];
        for (int i = 0; i < RELATION_LABELS.length; i++) {
            final int index = i;
            relationButtons[i] = chipButton(RELATION_LABELS[i]);
            styleChip(relationButtons[i], RELATION_VALUES[i].equals(relation[0]));
            relationButtons[i].setOnClickListener(v -> {
                relation[0] = RELATION_VALUES[index];
                for (int j = 0; j < relationButtons.length; j++) {
                    styleChip(relationButtons[j], RELATION_VALUES[j].equals(relation[0]));
                }
            });
        }
        addChipRow(form, relationButtons[0], relationButtons[1], relationButtons[2]);
        addChipRow(form, relationButtons[3], relationButtons[4]);

        form.addView(NativeUi.sectionTitle(this, "性别"));
        final String[] gender = {"unknown"};
        MaterialButton[] genderButtons = new MaterialButton[GENDER_LABELS.length];
        for (int i = 0; i < GENDER_LABELS.length; i++) {
            final int index = i;
            genderButtons[i] = chipButton(GENDER_LABELS[i]);
            styleChip(genderButtons[i], GENDER_VALUES[i].equals(gender[0]));
            genderButtons[i].setOnClickListener(v -> {
                gender[0] = GENDER_VALUES[index];
                for (int j = 0; j < genderButtons.length; j++) {
                    styleChip(genderButtons[j], GENDER_VALUES[j].equals(gender[0]));
                }
            });
        }
        addChipRow(form, genderButtons);

        final EditText birthInput = NativeUi.input(this, "生日（点击选择，可留空）", false);
        birthInput.setFocusable(false);
        birthInput.setClickable(true);
        birthInput.setOnClickListener(v -> showDatePicker(birthInput));
        form.addView(birthInput);

        final EditText phoneInput = NativeUi.input(this, "手机号（可留空）", false);
        phoneInput.setInputType(android.text.InputType.TYPE_CLASS_PHONE);
        form.addView(phoneInput);

        ScrollView wrap = new ScrollView(this);
        wrap.addView(form);

        final AlertDialog dialog = new AlertDialog.Builder(this)
                .setTitle(R.string.ujx_4a69e379c5fa)
                .setView(wrap)
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .setPositiveButton(R.string.ujx_fadf24dbc5a9, null)
                .create();
        dialog.show();
        dialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v -> {
            String memberName = text(nameInput);
            if (memberName.isEmpty()) {
                NativeUi.toast(this, "请填写成员姓名");
                nameInput.requestFocus();
                return;
            }
            JSONObject body = new JSONObject();
            put(body, "name", memberName);
            put(body, "relation", relation[0]);
            put(body, "gender", gender[0]);
            String birth = text(birthInput);
            if (!birth.isEmpty()) put(body, "birth_date", birth);
            String phone = text(phoneInput);
            if (!phone.isEmpty()) put(body, "phone", phone);
            put(body, "link_self", false);

            dialog.getButton(AlertDialog.BUTTON_POSITIVE).setEnabled(false);
            api.post("/api/v1/records/families/" + family.id + "/members", body,
                    new ApiClient.JsonCallback() {
                        @Override
                        public void onSuccess(JSONObject data) {
                            dialog.dismiss();
                            NativeUi.toast(RecordsCenterActivity.this, "成员已添加");
                            loadFamilies();
                        }

                        @Override
                        public void onError(String message) {
                            dialog.getButton(AlertDialog.BUTTON_POSITIVE).setEnabled(true);
                            NativeUi.toast(RecordsCenterActivity.this,
                                    NativeUi.prettyError(message));
                        }
                    });
        });
    }

    // ------------------------------------------------------------------
    // 成员详情
    // ------------------------------------------------------------------

    private void openMember(FamilyInfo family, JSONObject member) {
        selectedFamily = family;
        selectedMember = member;
        selectedMemberId = str(member, "id");
        selectedMemberName = str(member, "name");
        detailMode = true;
        if (headerTitle != null) {
            headerTitle.setText(selectedMemberName.isEmpty() ? "成员档案" : selectedMemberName);
        }
        loadMemberDetail();
    }

    /** 体检报告出现中/高风险时广播给家庭全体成员（含本人）。 */
    private void publishCheckupAlerts(JSONArray checkups) {
        if (checkups == null || selectedMemberId.isEmpty()) return;
        for (int i = 0; i < checkups.length(); i++) {
            JSONObject checkup = checkups.optJSONObject(i);
            if (checkup == null) continue;
            JSONObject analysis = checkup.optJSONObject("analysis");
            if (analysis == null) continue;
            String risk = analysis.optString("risk_level", "");
            if (!"medium".equals(risk) && !"high".equals(risk)) continue;
            String checkupId = str(checkup, "id");
            if (checkupId.isEmpty()) checkupId = str(checkup, "checkup_date") + str(checkup, "institution");
            String title = selectedMemberName + "的体检报告风险" + ("high".equals(risk) ? "高" : "中");
            String body = analysis.optString("risk_summary", "");
            FamilyAlertNotifier.publish(this, selectedMemberId, "report", risk, title, body,
                    "checkup:" + checkupId + ":" + risk);
        }
    }

    private void loadMemberDetail() {
        if (!detailMode) return;
        if (selectedMemberId.isEmpty()) {
            renderError("成员信息不完整，请返回后重试", true);
            return;
        }
        final String memberId = selectedMemberId;
        final String cacheKey = LastKnownStore.key("member_detail", memberId);
        JSONObject cached = LastKnownStore.get(this, cacheKey);
        checkupsData = new JSONArray();
        documentsData = new JSONArray();
        if (cached != null) {
            // task-25：打开成员档案先显示最近一次报告/文档，再后台刷新；解析中也不空白。
            JSONArray cachedCheckups = cached.optJSONArray("checkups");
            JSONArray cachedDocs = cached.optJSONArray("documents");
            JSONObject cachedProfile = cached.optJSONObject("profile");
            if (cachedCheckups != null) checkupsData = cachedCheckups;
            if (cachedDocs != null) documentsData = cachedDocs;
            if (cachedProfile != null) profileData = cachedProfile;
            renderMemberDetail();
            TextView stale = NativeUi.text(this, getString(R.string.lk_cached_at,
                            WearableFreshness.format(LastKnownStore.savedAt(this, cacheKey))), 9, NativeUi.color(this, R.color.care_muted), false);
            stale.setPadding(0, 0, 0, dp(6));
            contentHost.addView(stale, 0);
        } else {
            renderLoading(R.string.lk_loading_records);
        }
        final int[] pending = {3};
        final String[] failure = {""};

        api.get("/api/v1/records/members/" + memberId, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (!detailMode || !memberId.equals(selectedMemberId)) return;
                JSONObject profile = data.optJSONObject("profile");
                if (profile != null) {
                    profileData = profile;
                } else if (data.has("allergies") || data.has("basic_info")) {
                    profileData = data;
                }
                detailPartDone(pending, failure);
            }

            @Override
            public void onError(String message) {
                if (!detailMode || !memberId.equals(selectedMemberId)) return;
                detailPartDone(pending, failure);
            }
        });

        api.get("/api/v1/records/members/" + memberId + "/checkups?limit=50", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (!detailMode || !memberId.equals(selectedMemberId)) return;
                JSONArray items = data.optJSONArray("items");
                if (items != null) checkupsData = items;
                publishCheckupAlerts(checkupsData);
                detailPartDone(pending, failure);
            }

            @Override
            public void onError(String message) {
                if (!detailMode || !memberId.equals(selectedMemberId)) return;
                if (failure[0].isEmpty()) failure[0] = message;
                detailPartDone(pending, failure);
            }
        });

        api.get("/api/v1/records/members/" + memberId + "/documents?limit=50", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (!detailMode || !memberId.equals(selectedMemberId)) return;
                JSONArray items = data.optJSONArray("items");
                if (items != null) documentsData = items;
                detailPartDone(pending, failure);
            }

            @Override
            public void onError(String message) {
                if (!detailMode || !memberId.equals(selectedMemberId)) return;
                if (failure[0].isEmpty()) failure[0] = message;
                detailPartDone(pending, failure);
            }
        });
    }

    private void detailPartDone(int[] pending, String[] failure) {
        pending[0]--;
        if (pending[0] > 0) return;
        if (!detailMode) return;
        if (!failure[0].isEmpty()) {
            // task-25：刷新失败但已有最近一次报告快照时，保留旧数据不白屏。
            boolean hasCache = !selectedMemberId.isEmpty()
                    && LastKnownStore.get(this, LastKnownStore.key("member_detail", selectedMemberId)) != null;
            if (hasCache) {
                NativeUi.toast(this, getString(R.string.lk_refresh_failed_keep));
                return;
            }
            renderError(NativeUi.prettyError(failure[0]), true);
            return;
        }
        saveMemberDetailSnapshot();
        renderMemberDetail();
    }

    /** task-25：保存成员档案最近一次成功响应，供下次打开先渲染历史记录。 */
    private void saveMemberDetailSnapshot() {
        if (selectedMemberId == null || selectedMemberId.isEmpty()) return;
        try {
            JSONObject snapshot = new JSONObject();
            if (profileData != null) snapshot.put("profile", profileData);
            snapshot.put("checkups", checkupsData == null ? new JSONArray() : checkupsData);
            snapshot.put("documents", documentsData == null ? new JSONArray() : documentsData);
            LastKnownStore.put(this, LastKnownStore.key("member_detail", selectedMemberId), snapshot);
        } catch (Exception ignored) {
        }
    }

    private void renderMemberDetail() {
        if (!detailMode || selectedMember == null) return;
        contentHost.removeAllViews();

        contentHost.addView(buildMemberSummaryCard(), cardLp());
        contentHost.addView(buildCompletenessCard(), cardLp());
        contentHost.addView(buildAllCheckupsCard(), cardLp());
        contentHost.addView(buildDocumentsCard(), cardLp());

        MaterialButton uploadArchive = NativeUi.primaryButton(this, getString(R.string.records_upload_archive));
        uploadArchive.setOnClickListener(v -> showDocTypeDialog());
        contentHost.addView(uploadArchive, cardLp());

        MaterialButton back = NativeUi.ghostButton(this, "返回家庭列表");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(4);
        back.setLayoutParams(lp);
        back.setOnClickListener(v -> {
            detailMode = false;
            loadFamilies();
        });
        contentHost.addView(back);
    }

    /** 分享健康档案：家庭列表页分享家庭摘要；成员详情分享该成员档案摘要。 */
    private void shareArchive() {
        if (detailMode && selectedMember != null) {
            shareMemberArchive();
        } else {
            if (selectedFamily == null && !families.isEmpty()) selectedFamily = families.get(0);
            shareFamilyArchive();
        }
    }

    private void shareFamilyArchive() {
        if (selectedFamily == null) {
            shareAppDownloadCard("家庭健康档案");
            return;
        }
        JSONObject body = new JSONObject();
        try {
            body.put("invite_type", "family");
            body.put("family_id", selectedFamily.id);
            body.put("role", "user");
            body.put("max_uses", 1);
            body.put("expires_days", 7);
        } catch (Exception ignored) {
        }
        NativeUi.toast(this, "正在生成家庭邀请二维码…");
        api.post("/api/v1/invites", body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                String code = data.optString("code", "");
                String base = session.server().replaceAll("/+$", "");
                String link = base + "/downloads/join.html?code=" + code;
                StringBuilder text = new StringBuilder();
                text.append("邀请你加入灵动康养云家庭「").append(selectedFamily.name).append("」\n");
                text.append("邀请码：").append(code).append("\n");
                text.append("打开链接会自动匹配你手机该装的版本（鸿蒙 5.0 及以上装鸿蒙版，鸿蒙 4.x 和安卓装安卓版）：\n")
                        .append(link).append("\n");
                text.append("\n【重要】在微信里点开会拦下载，请点右上角「···」→「在浏览器打开」再下载。\n");
                text.append("\n（家庭健康档案摘要分享，不构成医疗诊断）");
                Bitmap card = QrShareCard.create(RecordsCenterActivity.this,
                        "邀请加入家庭", selectedFamily.name, code, link);
                if (card != null) {
                    QrShareCard.share(RecordsCenterActivity.this, card, text.toString(), "分享家庭邀请");
                } else {
                    sendShareText(text.toString());
                }
            }

            @Override public void onError(String message) {
                shareAppDownloadCard("家庭健康档案");
            }
        });
    }

    private void shareAppDownloadCard(String title) {
        String base = session.server().replaceAll("/+$", "");
        String link = base + "/downloads/";
        StringBuilder text = new StringBuilder();
        text.append("灵动康养云 · ").append(title).append("\n");
        text.append("下载 App：").append(link).append("\n");
        text.append("家庭、成员与体检文件都集中在健康档案中，注册登录后即可查看。\n");
        text.append("\n本摘要用于家庭内部健康管理参考，不构成医疗诊断。");
        Bitmap card = QrShareCard.create(this, title, "扫码下载灵动康养云 App", "", link);
        if (card != null) {
            QrShareCard.share(this, card, text.toString(), "分享健康档案");
        } else {
            sendShareText(text.toString());
        }
    }

    private void shareMemberArchive() {
        final String memberId = selectedMemberId;
        final StringBuilder sb = new StringBuilder();
        String name = str(selectedMember, "name");
        sb.append("灵动康养云 · 健康档案摘要\n");
        sb.append("成员：").append(name.isEmpty() ? "未命名" : name);
        String relation = relationLabel(str(selectedMember, "relation"));
        if (!relation.isEmpty()) sb.append("（").append(relation).append("）");
        String gender = genderLabel(str(selectedMember, "gender"));
        if (!gender.isEmpty()) sb.append(" · ").append(gender);
        String birth = str(selectedMember, "birth_date");
        if (!birth.isEmpty()) sb.append(" · ").append(birth);
        sb.append("\n");
        if (selectedFamily != null) sb.append("家庭：").append(selectedFamily.name).append("\n");
        sb.append("体检记录：").append(checkupsData == null ? 0 : checkupsData.length()).append(" 份");
        sb.append(" · 健康文档：").append(documentsData == null ? 0 : documentsData.length()).append(" 份\n");

        final int[] pending = {2};
        final boolean[] done = {false};
        final Runnable finish = () -> {
            pending[0]--;
            if (pending[0] > 0 || done[0]) return;
            done[0] = true;
            sb.append("\n本摘要由灵动康养云自动生成，用于家庭健康管理与就医沟通参考，不构成医疗诊断，不替代医生判断。\n");
            sb.append("—— 灵动康养云");
            sendShareText(sb.toString());
        };

        api.get("/api/v1/records/members/" + memberId + "/health-overview",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        try {
                            int score = data.optInt("score", 0);
                            if (score > 0) {
                                String scoreLabel = ScoreLabels.label(RecordsCenterActivity.this,
                                        data.optString("score_label", data.optString("label", "")));
                                sb.append("\n综合健康分：").append(score)
                                        .append(" 分（").append(scoreLabel).append("）");
                                String summary = DisplayText.clean(data.optString("summary", ""));
                                if (!summary.isEmpty()) sb.append("\n").append(summary);
                                JSONArray weakness = data.optJSONArray("weaknesses");
                                if (weakness != null && weakness.length() > 0) {
                                    sb.append("\n关注：");
                                    for (int i = 0; i < Math.min(3, weakness.length()); i++) {
                                        if (i > 0) sb.append("；");
                                        sb.append(weakness.optString(i, ""));
                                    }
                                }
                                sb.append("\n");
                            }
                        } catch (Exception ignored) {
                        }
                        finish.run();
                    }

                    @Override public void onError(String message) {
                        finish.run();
                    }
                });
        api.get("/api/v1/members/" + memberId + "/wearables/summary?days=1",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        try {
                            JSONObject types = data.optJSONObject("types");
                            StringBuilder metrics = new StringBuilder();
                            appendMetric(metrics, types, "heart_rate", "心率", " bpm");
                            JSONObject bp = data.optJSONObject("blood_pressure_latest");
                            if (bp != null) {
                                String bpText = BpDisplay.calibrated(RecordsCenterActivity.this, bp.optString("value_text", ""));
                                if (!bpText.isEmpty()) metrics.append("血压 ").append(bpText).append(" mmHg · ");
                            }
                            appendMetric(metrics, types, "spo2", "血氧", "%");
                            appendMetric(metrics, types, "hrv", "HRV", " ms");
                            appendMetric(metrics, types, "sleep", "睡眠", " h");
                            appendMetric(metrics, types, "steps", "步数", " 步");
                            if (metrics.length() > 0) {
                                sb.append("\n最近指标：").append(metrics.toString());
                                if (metrics.toString().endsWith(" · ")) {
                                    sb.setLength(sb.length() - 3);
                                }
                                sb.append("\n");
                            }
                        } catch (Exception ignored) {
                        }
                        finish.run();
                    }

                    @Override public void onError(String message) {
                        finish.run();
                    }
                });
    }

    private void appendMetric(StringBuilder sb, JSONObject types, String type,
                              String label, String unit) {
        if (types == null) return;
        JSONObject item = types.optJSONObject(type);
        if (item == null) return;
        double value = item.optDouble("value", item.optDouble("latest", 0));
        if (value == 0) return;
        sb.append(label).append(" ")
                .append(value == Math.rint(value)
                        ? String.format(Locale.CHINA, "%.0f", value)
                        : String.format(Locale.CHINA, "%.1f", value))
                .append(unit).append(" · ");
    }

    private void sendShareText(String text) {
        try {
            Intent share = new Intent(Intent.ACTION_SEND);
            share.setType("text/plain");
            share.putExtra(Intent.EXTRA_SUBJECT, "灵动康养云 · 健康档案摘要");
            share.putExtra(Intent.EXTRA_TEXT, text);
            startActivity(Intent.createChooser(share, "分享健康档案"));
        } catch (Exception e) {
            NativeUi.toast(this, "分享失败：" + e.getMessage());
        }
    }

    private MaterialCardView buildMemberSummaryCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);
        LinearLayout row = NativeUi.row(this);

        String name = str(selectedMember, "name");
        String initial = name.isEmpty() ? "家" : name.substring(0, 1);
        TextView avatar = NativeUi.text(this, initial, 18, color(R.color.care_purple_deep), true);
        avatar.setGravity(Gravity.CENTER);
        avatar.setBackground(NativeUi.rounded(this, color(R.color.care_lavender), 24));
        row.addView(avatar, new LinearLayout.LayoutParams(dp(48), dp(48)));

        LinearLayout texts = NativeUi.column(this);
        texts.setPadding(dp(12), 0, 0, 0);
        LinearLayout nameRow = NativeUi.row(this);
        nameRow.addView(NativeUi.text(this, name.isEmpty() ? "未命名成员" : name,
                16, color(R.color.care_ink), true));
        // task-14：创建者/家庭成员角色标签（替代原「默认成员」）。
        boolean creator = selectedFamily != null && selectedFamily.isCreator(selectedMember);
        TextView roleChip = creator
                ? chip(getString(R.string.fb_role_creator), R.color.care_white, R.color.care_purple)
                : chip(getString(R.string.fb_role_member), R.color.care_purple_deep, R.color.care_lavender);
        LinearLayout.LayoutParams clp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        clp.leftMargin = dp(6);
        nameRow.addView(roleChip, clp);
        texts.addView(nameRow);

        StringBuilder meta = new StringBuilder();
        meta.append(relationLabel(str(selectedMember, "relation")));
        String gender = genderLabel(str(selectedMember, "gender"));
        if (!gender.isEmpty()) meta.append(" · ").append(gender);
        String birth = formatDate(str(selectedMember, "birth_date"));
        if (!birth.isEmpty()) meta.append(" · ").append(birth);
        String age = ageText(birth);
        if (!age.isEmpty()) meta.append("（").append(age).append("）");
        String phone = str(selectedMember, "phone");
        TextView metaView = NativeUi.body(this, meta.toString());
        metaView.setPadding(0, dp(3), 0, 0);
        texts.addView(metaView);
        if (!phone.isEmpty()) {
            TextView phoneView = NativeUi.text(this, "手机号 " + phone, 10, color(R.color.care_sub), false);
            phoneView.setPadding(0, dp(2), 0, 0);
            texts.addView(phoneView);
        }
        row.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        body.addView(row);

        if (selectedFamily != null) {
            body.addView(NativeUi.divider(this));
            TextView familyLine = NativeUi.body(this, "家庭 · " + selectedFamily.name
                    + "（成员 " + selectedFamily.memberCount + " / " + selectedFamily.seatLimit + "）");
            body.addView(familyLine);
        }
        card.addView(body);
        return card;
    }

    private MaterialCardView buildCompletenessCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);
        LinearLayout head = NativeUi.row(this);
        head.addView(NativeUi.text(this, "档案完整度", 15, color(R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        int percent = completenessPercent();
        head.addView(NativeUi.text(this, percent + "%", 20, color(R.color.care_ink), true));
        body.addView(head);

        ProgressBar bar = new ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal);
        bar.setMax(100);
        bar.setProgress(percent);
        LinearLayout.LayoutParams barLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(8));
        barLp.topMargin = dp(8);
        body.addView(bar, barLp);

        List<String> missingLabels = new ArrayList<>();
        List<String> missingHints = new ArrayList<>();
        collectMissingCompleteness(missingLabels, missingHints);
        if (missingLabels.isEmpty()) {
            TextView done = NativeUi.body(this, "档案已完善，继续保持。");
            done.setPadding(0, dp(10), 0, 0);
            body.addView(done);
        } else {
            TextView lead = NativeUi.body(this, "还差 " + missingLabels.size() + " 项，点击查看怎么补：");
            lead.setPadding(0, dp(10), 0, 0);
            body.addView(lead);
            LinearLayout chips = new LinearLayout(this);
            chips.setOrientation(LinearLayout.HORIZONTAL);
            chips.setLayoutParams(new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
            chips.setMinimumHeight(dp(64));
            // 用可换行的纵向容器承载，避免小屏横向溢出
            LinearLayout wrap = NativeUi.column(this);
            wrap.setPadding(0, dp(6), 0, 0);
            for (int i = 0; i < missingLabels.size(); i += 2) {
                LinearLayout row = NativeUi.row(this);
                row.setPadding(0, 0, 0, dp(6));
                for (int j = i; j < Math.min(i + 2, missingLabels.size()); j++) {
                    final String label = missingLabels.get(j);
                    final String hint = missingHints.get(j);
                    TextView item = chip("+ " + label, R.color.care_purple_deep, R.color.care_lavender);
                    item.setTextSize(10);
                    LinearLayout.LayoutParams chipLp = new LinearLayout.LayoutParams(
                            0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
                    chipLp.rightMargin = dp(6);
                    item.setLayoutParams(chipLp);
                    item.setOnClickListener(v -> new AlertDialog.Builder(RecordsCenterActivity.this)
                            .setTitle(label)
                            .setMessage(hint + "\n\n可点下方按钮进入资料完善。")
                            .setPositiveButton(R.string.ujx_b85bf7309b0b, (dialog, which) ->
                                    startActivity(new Intent(RecordsCenterActivity.this, OnboardingActivity.class)))
                            .setNegativeButton(R.string.ujx_cb63c62e50f8, null)
                            .show());
                    row.addView(item);
                }
                wrap.addView(row);
            }
            body.addView(wrap);
        }
        card.addView(body);
        return card;
    }

    private boolean hasProfileList(String key) {
        JSONArray values = profileData.optJSONArray(key);
        return values != null && values.length() > 0;
    }

    private boolean hasProfileText(String key) {
        String value = profileData.optString(key, "").trim();
        return !value.isEmpty() && !"null".equalsIgnoreCase(value);
    }

    private int completenessPercent() {
        List<String> labels = new ArrayList<>();
        List<String> hints = new ArrayList<>();
        collectMissingCompleteness(labels, hints);
        return Math.round(((13 - labels.size()) / 13f) * 100);
    }

    private void collectMissingCompleteness(List<String> labels, List<String> hints) {
        String name = selectedMember == null ? "" : str(selectedMember, "name");
        String gender = selectedMember == null ? "" : str(selectedMember, "gender");
        String birth = selectedMember == null ? "" : str(selectedMember, "birth_date");
        JSONObject basic = profileData.optJSONObject("basic_info");
        if (basic == null) basic = new JSONObject();
        boolean hasBasic = !name.isEmpty() && (!gender.isEmpty() || !birth.isEmpty())
                && (basic.optString("height_cm").length() > 0
                    || basic.optString("weight_kg").length() > 0
                    || basic.optString("address").length() > 0);
        addMissing(labels, hints, hasBasic, "基本信息", "出生日期、性别、身高体重、地址");
        addMissing(labels, hints, hasProfileText("constitution"), "康养体质", "完成体质评估或填写体质类型");
        addMissing(labels, hints, hasProfileList("allergies"), "过敏史", "填写药物、食物等过敏原；无过敏可填“无”");
        addMissing(labels, hints, hasProfileList("medications"), "用药情况", "填写正在服用的药物和剂量");
        addMissing(labels, hints, hasProfileList("past_history"), "既往史", "填写既往疾病、手术史");
        addMissing(labels, hints, hasProfileList("family_history"), "家族史", "填写直系亲属重大疾病史");
        addMissing(labels, hints, hasProfileList("surgeries"), "手术史", "填写手术名称和时间");
        addMissing(labels, hints, hasProfileList("vaccinations"), "疫苗接种", "填写疫苗名称和接种时间");
        JSONObject lifestyle = profileData.optJSONObject("lifestyle");
        addMissing(labels, hints, lifestyle != null && lifestyle.length() > 0, "生活方式", "饮食、睡眠、运动、烟酒等");
        addMissing(labels, hints, hasProfileList("supplements"), "补充剂", "填写保健品、营养补充剂");
        addMissing(labels, hints, hasProfileText("notes"), "档案备注", "补充需要关注的情况");
        addMissing(labels, hints, checkupsData.length() > 0, "体检报告", "上传体检报告或手工录入体检");
        addMissing(labels, hints, documentsData.length() > 0, "健康文档", "上传病历、检查单、报告等");
    }

    private void addMissing(List<String> labels, List<String> hints, boolean filled, String label, String hint) {
        if (!filled) {
            labels.add(label);
            hints.add(hint);
        }
    }


    /**
     * 2026-12-11：体检记录/检查报告不再分卡片，全部混合按日期倒序（最新在上）。
     * 任何类型（体检/化验/影像/超声）都在同一张卡里排。
     */
    private MaterialCardView buildAllCheckupsCard() {
        List<JSONObject> all = new ArrayList<>();
        for (int i = 0; i < checkupsData.length(); i++) {
            JSONObject item = checkupsData.optJSONObject(i);
            if (item == null) continue;
            all.add(item);
        }
        all.sort((a, b) -> {
            String da = checkupSortDate(a);
            String db = checkupSortDate(b);
            boolean ea = da.isEmpty();
            boolean eb = db.isEmpty();
            if (ea != eb) return ea ? 1 : -1;
            int byDate = db.compareTo(da);
            if (byDate != 0) return byDate;
            return checkupSortTime(b).compareTo(checkupSortTime(a));
        });
        return buildCheckupCategoryCard("检查记录", all,
                "还没有体检或检查报告；上传时选择「体检报告」或「检查报告」会自动归档到这里。");
    }

    /** 同一天内按导入时间倒序。 */
    private String checkupSortTime(JSONObject checkup) {
        String created = str(checkup, "created_at");
        return created == null ? "" : created;
    }

    private MaterialCardView buildCheckupsCard() {
        return buildCheckupCategoryCard("体检记录", filterCheckups("exam"),
                "还没有体检报告；上传时选择「体检报告」会自动归档到这里。");
    }

    private MaterialCardView buildReportsCard() {
        return buildCheckupCategoryCard("检查报告", filterCheckups("report"),
                "还没有检查报告；上传时选择「检查报告」会自动归档到这里。");
    }

    private List<JSONObject> filterCheckups(String category) {
        List<JSONObject> result = new ArrayList<>();
        for (int i = 0; i < checkupsData.length(); i++) {
            JSONObject item = checkupsData.optJSONObject(i);
            if (item == null) continue;
            if (category.equals(checkupCategory(item))) result.add(item);
        }
        // 体检/化验必须按报告日期新→旧，最新报告放最上面；未标日期放最后，
        // 同日再按导入时间新→旧。不能依赖接口旧顺序。
        result.sort((a, b) -> {
            String da = checkupSortDate(a);
            String db = checkupSortDate(b);
            boolean ea = da.isEmpty();
            boolean eb = db.isEmpty();
            if (ea != eb) return ea ? 1 : -1;
            int byDate = db.compareTo(da);
            if (byDate != 0) return byDate;
            return str(b, "created_at").compareTo(str(a, "created_at"));
        });
        return result;
    }

    private String checkupSortDate(JSONObject checkup) {
        String date = str(checkup, "checkup_date");
        if (!date.isEmpty()) return date.length() >= 10 ? date.substring(0, 10) : date;
        String created = str(checkup, "created_at");
        return created.length() >= 10 ? created.substring(0, 10) : created;
    }

    /**
     * 2026-11-30：归档类型以用户上传时选择的类型为准（doc_type）。
     * 旧数据没有 doc_type 时按 checkup_type + 报告标题/正文兜底，避免检查报告进体检记录。
     */
    private String checkupCategory(JSONObject checkup) {
        String docType = str(checkup, "doc_type");
        if (docType.isEmpty()) {
            // 旧接口 checkups 不返回 doc_type 时，用 documents 列表按 document_id 关联用户上传时选的类型。
            docType = documentDocType(str(checkup, "document_id"));
        }
        if ("exam".equals(docType)) return "exam";
        if ("report".equals(docType)) return "report";
        if (!docType.isEmpty()) return "other";
        StringBuilder text = new StringBuilder();
        text.append(str(checkup, "summary")).append(' ').append(str(checkup, "institution"));
        JSONObject raw = checkup.optJSONObject("raw");
        if (raw != null) {
            text.append(' ').append(raw.optString("report_text", ""));
            JSONObject meta = raw.optJSONObject("document_meta");
            if (meta != null) text.append(' ').append(meta.optString("report_title", ""));
        }
        // OCR 文本常把中文按字拆开（"超 声 检 查 报 告"），匹配前先去掉空白。
        String haystack = text.toString().replaceAll("\\s+", "");
        if (haystack.contains("体检报告") || haystack.contains("体检中心") || haystack.contains("健康体检")) {
            return "exam";
        }
        if (haystack.contains("检查报告") || haystack.contains("检验报告") || haystack.contains("超声")
                || haystack.contains("CT") || haystack.contains("MRI") || haystack.contains("影像")) {
            return "report";
        }
        String type = str(checkup, "checkup_type");
        if ("lab".equals(type) || "imaging".equals(type)) return "report";
        return "physical".equals(type) ? "exam" : "report";
    }

    /** 从文档列表里取用户上传时选择的类型（接口兼容，后端未升级也能正确分栏）。 */
    private String documentDocType(String documentId) {
        if (documentId == null || documentId.isEmpty()) return "";
        for (int i = 0; i < documentsData.length(); i++) {
            JSONObject document = documentsData.optJSONObject(i);
            if (document == null) continue;
            if (documentId.equals(str(document, "id"))) return str(document, "doc_type");
        }
        return "";
    }

    private MaterialCardView buildCheckupCategoryCard(String title, List<JSONObject> items, String emptyText) {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);
        LinearLayout head = NativeUi.row(this);
        head.addView(NativeUi.text(this, title, 15, color(R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        head.addView(chip(items.size() + " 条", R.color.care_purple_deep, R.color.care_lavender));
        body.addView(head);

        if (items.isEmpty()) {
            TextView empty = NativeUi.body(this, emptyText);
            empty.setPadding(0, dp(10), 0, 0);
            body.addView(empty);
            card.addView(body);
            return card;
        }

        for (JSONObject checkup : items) {
            if (checkup == null) continue;
            body.addView(NativeUi.divider(this));
            LinearLayout item = NativeUi.column(this);
            String date = formatDate(str(checkup, "checkup_date"));
            String institution = str(checkup, "institution");
            String titleText;
            if (!date.isEmpty() && !institution.isEmpty()) {
                titleText = date + " · " + institution;
            } else if (!date.isEmpty()) {
                titleText = date;
            } else if (!institution.isEmpty()) {
                titleText = institution;
            } else {
                titleText = "未标注日期的" + title;
            }
            final JSONObject analysis = checkup.optJSONObject("analysis");
            JSONArray checkupItems = checkup.optJSONArray("items");
            boolean noItems = checkupItems == null || checkupItems.length() == 0;
            LinearLayout header = NativeUi.row(this);
            header.setGravity(android.view.Gravity.CENTER_VERTICAL);
            TextView titleView = NativeUi.text(this, titleText, 13, color(R.color.care_ink), true);
            header.addView(titleView, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
            String listRisk = analysis != null ? analysis.optString("risk_level", "") : "";
            if (listRisk.isEmpty()) listRisk = str(checkup, "risk_level");
            String listRiskLabel = analysis != null ? analysis.optString("risk_label", "") : "";
            if (listRiskLabel.isEmpty()) listRiskLabel = str(checkup, "risk_label");
            boolean imagingOnly = hasImagingItems(checkupItems);
            boolean unknownRisk = listRisk.isEmpty() || "unknown".equals(listRisk)
                    || listRiskLabel.isEmpty() || "待解读".equals(listRiskLabel)
                    || "待复核".equals(listRiskLabel);
            if (imagingOnly && !noItems) {
                // 影像/超声：已有「检查项目/影像诊断/影像所见」，不是"未识别"
                header.addView(chip("影像描述", R.color.care_green, R.color.care_mint));
            } else if (noItems && unknownRisk) {
                header.addView(chip("无量化指标", R.color.care_sub, R.color.care_border));
            } else if (!unknownRisk) {
                header.addView(riskChip(listRisk, listRiskLabel));
            }
            item.addView(header);

            String summary = str(checkup, "summary");
            if (!summary.isEmpty() && !noItems) {
                TextView summaryView = NativeUi.body(this, summary);
                summaryView.setPadding(0, dp(4), 0, 0);
                item.addView(summaryView);
            }

            if (noItems) {
                TextView tip = NativeUi.body(this,
                        "这份报告没有可量化的数值指标（影像/超声类通常以描述为主）。"
                                + "可查看完整报告原文，或点「重新解析」再试一次。");
                tip.setTextColor(color(R.color.care_ink));
                tip.setPadding(0, dp(6), 0, 0);
                item.addView(tip);
                String documentId = str(checkup, "document_id");
                if (!documentId.isEmpty()) {
                    MaterialButton reparse = NativeUi.ghostButton(this, "重新解析这份报告");
                    reparse.setTextSize(10);
                    LinearLayout.LayoutParams reparseLp = new LinearLayout.LayoutParams(
                            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                    reparseLp.topMargin = dp(6);
                    reparse.setLayoutParams(reparseLp);
                    reparse.setOnClickListener(v -> reparseCheckup(documentId));
                    item.addView(reparse);
                }
            } else if (analysis != null) {
                String riskSummary = analysis.optString("risk_detail", "");
                if (riskSummary.isEmpty()) riskSummary = analysis.optString("risk_summary", "");
                if (riskSummary.isEmpty()) riskSummary = str(checkup, "risk_summary");
                if (!riskSummary.isEmpty()) {
                    TextView riskSummaryView = NativeUi.body(this, riskSummary);
                    riskSummaryView.setTextColor(color(R.color.care_ink));
                    riskSummaryView.setPadding(0, dp(5), 0, 0);
                    item.addView(riskSummaryView);
                }
                JSONArray advice = analysis.optJSONArray("care_advice");
                if (advice != null) {
                    for (int a = 0; a < Math.min(advice.length(), 2); a++) {
                        String line = advice.optString(a, "").trim();
                        if (line.isEmpty()) continue;
                        TextView adviceView = NativeUi.text(this, "· " + line, 11,
                                color(R.color.care_purple_deep), false);
                        adviceView.setLineSpacing(dp(2), 1f);
                        adviceView.setPadding(0, dp(3), 0, 0);
                        item.addView(adviceView);
                    }
                }
                MaterialButton detail = NativeUi.ghostButton(this, "查看完整医学解读与康养建议");
                detail.setTextSize(10);
                LinearLayout.LayoutParams detailLp = new LinearLayout.LayoutParams(
                        ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                detailLp.topMargin = dp(6);
                detail.setLayoutParams(detailLp);
                final String dialogTitle = titleText;
                final JSONObject dialogAnalysis = analysis;
                detail.setOnClickListener(v -> showCheckupAnalysisDialog(dialogTitle, dialogAnalysis));
                item.addView(detail);
            } else {
                String abnormal = abnormalSummary(checkup);
                if (abnormal.isEmpty()) abnormal = "医学解读暂不可用，请点击重新解析或查看报告原文";
                TextView abnormalView = NativeUi.text(this, abnormal, 11,
                        color(R.color.care_warning), false);
                abnormalView.setPadding(0, dp(4), 0, 0);
                item.addView(abnormalView);
            }

            // 2026-12-11：指标明细必须直接展示（按检查分类分组），不能只给摘要。
            if (!noItems) {
                item.addView(buildCheckupItemsView(checkupItems));
            }

            String reportText = "";
            JSONObject raw = checkup.optJSONObject("raw");
            if (raw != null) reportText = raw.optString("report_text", "");
            if (!reportText.isEmpty()) {
                MaterialButton original = NativeUi.ghostButton(this, "查看完整报告原文（已随档案保存）");
                original.setTextSize(10);
                LinearLayout.LayoutParams originalLp = new LinearLayout.LayoutParams(
                        ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                originalLp.topMargin = dp(6);
                original.setLayoutParams(originalLp);
                final String dialogTitle = titleText;
                final String dialogText = reportText;
                original.setOnClickListener(v -> showReportTextDialog(dialogTitle, dialogText));
                item.addView(original);
            }
            body.addView(item);
        }
        card.addView(body);
        return card;
    }


    /**
     * 检查指标明细：按分类（血常规/肝功能/血脂…）分组，每条显示
     * 「指标名 值 单位（参考范围）」并给异常值着色。
     */
    private View buildCheckupItemsView(JSONArray items) {
        LinearLayout box = NativeUi.column(this);
        box.setPadding(0, dp(6), 0, 0);
        // 按分类聚合，保持服务端返回顺序
        java.util.LinkedHashMap<String, java.util.List<JSONObject>> groups =
                new java.util.LinkedHashMap<>();
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            String category = str(item, "category");
            if (category.isEmpty()) category = "其他";
            groups.computeIfAbsent(category, k -> new java.util.ArrayList<>()).add(item);
        }
        for (java.util.Map.Entry<String, java.util.List<JSONObject>> entry : groups.entrySet()) {
            TextView head = NativeUi.text(this, entry.getKey(), 11,
                    color(R.color.care_purple_deep), true);
            head.setPadding(0, dp(8), 0, dp(2));
            box.addView(head);
            for (JSONObject item : entry.getValue()) {
                box.addView(buildCheckupItemRow(item));
            }
        }
        return box;
    }

    private View buildCheckupItemRow(JSONObject item) {
        LinearLayout row = NativeUi.row(this);
        row.setGravity(android.view.Gravity.CENTER_VERTICAL);
        row.setPadding(0, dp(3), 0, dp(3));

        String name = str(item, "item_name");
        if (name.isEmpty()) name = "指标";
        TextView nameView = NativeUi.text(this, name, 11, color(R.color.care_ink), false);
        // 长指标名允许两行，不要省略成"细胞角蛋白…"
        nameView.setMaxLines(2);
        nameView.setEllipsize(android.text.TextUtils.TruncateAt.END);
        row.addView(nameView, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1.4f));

        String value = str(item, "value_text");
        if (value.isEmpty()) {
            double number = item.optDouble("value_num", Double.NaN);
            if (!Double.isNaN(number)) {
                value = number == Math.floor(number) && Math.abs(number) < 1e6
                        ? String.valueOf((long) number) : String.valueOf(number);
            }
        }
        String unit = str(item, "unit");
        String flag = str(item, "flag");
        boolean abnormal = item.optBoolean("abnormal", false)
                || "high".equals(flag) || "low".equals(flag) || "positive".equals(flag);
        int valueColor = abnormal ? color(R.color.care_hermes_orange) : color(R.color.care_ink);
        boolean longText = value.length() > 18;
        TextView valueView = NativeUi.text(this,
                value + (unit.isEmpty() ? "" : " " + unit), 11, valueColor, true);
        if (longText) {
            // 影像诊断这类长文本单独占一行，避免被压缩成省略号
            row.setOrientation(LinearLayout.VERTICAL);
            row.addView(valueView, new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        } else {
            valueView.setSingleLine(true);
            row.addView(valueView, new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        }

        String ref = str(item, "ref_text");
        if (ref.isEmpty()) {
            double low = item.optDouble("ref_low", Double.NaN);
            double high = item.optDouble("ref_high", Double.NaN);
            if (!Double.isNaN(low) && !Double.isNaN(high)) ref = trimNumber(low) + "-" + trimNumber(high);
            else if (!Double.isNaN(high)) ref = "≤" + trimNumber(high);
            else if (!Double.isNaN(low)) ref = "≥" + trimNumber(low);
        }
        if (!ref.isEmpty()) {
            TextView refView = NativeUi.text(this, ref, 9, color(R.color.care_muted), false);
            refView.setSingleLine(true);
            row.addView(refView);
        }
        String arrow = "high".equals(flag) ? " ↑" : ("low".equals(flag) ? " ↓" : "");
        if (!arrow.isEmpty()) {
            row.addView(NativeUi.text(this, arrow, 11,
                    color(R.color.care_hermes_orange), true));
        }
        return row;
    }

    private static String trimNumber(double value) {
        if (value == Math.floor(value) && Math.abs(value) < 1e6) {
            return String.valueOf((long) value);
        }
        return String.valueOf(value);
    }

    /** 重新解析已归档的报告：用于"未识别指标"或需要复核的报告。 */
    private void reparseCheckup(String documentId) {
        if (documentId == null || documentId.isEmpty()) return;
        NativeUi.toast(this, "正在重新解析，请稍候…");
        new ApiClient(this).post("/api/v1/records/documents/" + documentId + "/parse",
                new JSONObject(), new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        NativeUi.toast(RecordsCenterActivity.this, "报告已重新解析，正在刷新");
                        loadMemberDetail();
                    }

                    @Override public void onError(String message) {
                        NativeUi.toast(RecordsCenterActivity.this,
                                "重新解析失败：" + (message == null || message.isEmpty() ? "请稍后重试" : message));
                    }
                });
    }

    /** 已解析的报告类文档在上方体检/检查栏目展示；解析失败/上传中的报告仍留在文档栏目便于重试。 */
    private List<JSONObject> visibleDocuments() {
        List<JSONObject> result = new ArrayList<>();
        for (int i = 0; i < documentsData.length(); i++) {
            JSONObject document = documentsData.optJSONObject(i);
            if (document == null) continue;
            String type = str(document, "doc_type");
            String status = str(document, "status");
            boolean reportType = "exam".equals(type) || "report".equals(type);
            if (reportType && "parsed".equals(status)) continue;
            result.add(document);
        }
        return result;
    }

    private MaterialCardView buildDocumentsCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);

        LinearLayout head = NativeUi.row(this);
        head.addView(NativeUi.text(this, "健康文档", 15, color(R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        List<JSONObject> visibleDocs = visibleDocuments();
        head.addView(chip(visibleDocs.size() + " 个", R.color.care_purple_deep, R.color.care_lavender));
        body.addView(head);

        if (!parsingDocumentId.isEmpty()) {
            TextView progressLabel = NativeUi.text(this,
                    getString(R.string.analysis_records_parsing, 5),
                    11, color(R.color.care_purple_deep), false);
            progressLabel.setPadding(0, dp(8), 0, 0);
            body.addView(progressLabel);
            ProgressBar parseBar = new ProgressBar(this);
            AnalysisProgress.tint(parseBar);
            LinearLayout.LayoutParams parseLp = new LinearLayout.LayoutParams(dp(22), dp(22));
            parseLp.topMargin = dp(6);
            body.addView(parseBar, parseLp);
            if (parseProgress != null) parseProgress.cancel();
            parseProgress = AnalysisProgress.start(progressLabel, getString(R.string.analysis_records_parsing));
        }

        if (visibleDocs.isEmpty()) {
            TextView empty = NativeUi.body(this, "这里放就诊记录、处方、用药记录等其他健康文档；体检/检查报告已按类型归档到上方栏目。支持 PDF、Word、Excel、PPT、HTML、图片和文本，单个不超过 20MB。");
            empty.setPadding(0, dp(10), 0, 0);
            body.addView(empty);
        } else {
            for (JSONObject document : visibleDocs) {
                if (document == null) continue;
                body.addView(NativeUi.divider(this));
                LinearLayout row = NativeUi.row(this);
                row.addView(NativeUi.iconCircle(this, R.drawable.ic_file,
                        R.color.care_purple, R.color.care_lavender));
                LinearLayout texts = NativeUi.column(this);
                texts.setPadding(dp(12), 0, dp(8), 0);
                String title = str(document, "title");
                if (title.isEmpty()) title = str(document, "file_name");
                texts.addView(NativeUi.text(this, title.isEmpty() ? "未命名文件" : title,
                        12, color(R.color.care_ink), true));
                String size = sizeText(document.optLong("size_bytes", 0));
                String meta = docTypeLabel(str(document, "doc_type"))
                        + " · " + formatDateTime(str(document, "created_at"))
                        + (size.isEmpty() ? "" : " · " + size);
                TextView metaView = NativeUi.text(this, meta, 10, color(R.color.care_sub), false);
                metaView.setPadding(0, dp(3), 0, 0);
                texts.addView(metaView);
                row.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
                String status = str(document, "status");
                row.addView(statusChip(status));
                body.addView(row);
            }
        }

        MaterialButton upload = NativeUi.primaryButton(this, uploading ? "正在上传…" : "上传报告 / 病历");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(14);
        upload.setLayoutParams(lp);
        upload.setEnabled(!uploading);
        upload.setOnClickListener(v -> {
            if (uploading) return;
            showDocTypeDialog();
        });
        body.addView(upload);

        TextView hint = NativeUi.body(this, "上传时选择的类型决定归档栏目：体检报告/检查报告进上方对应栏目，就诊记录/处方/用药记录等其他文件留在这里。上传后自动解析，系统会从正文识别真实日期、机构和指标。");
        hint.setPadding(0, dp(8), 0, 0);
        body.addView(hint);

        card.addView(body);
        return card;
    }


    /** 该报告的 items 是否全是影像检查类（检查项目/影像诊断/影像所见）。 */
    private static boolean hasImagingItems(JSONArray items) {
        if (items == null || items.length() == 0) return false;
        int imaging = 0;
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            String category = str(item, "category");
            String name = str(item, "item_name");
            if ("影像检查".equals(category) || "检查项目".equals(name)
                    || "影像诊断".equals(name) || "影像所见".equals(name)) {
                imaging++;
            }
        }
        return imaging > 0 && imaging == items.length();
    }

    private TextView riskChip(String risk, String label) {
        // task-14：分级配色——高风险实心深红/白字，中风险橙，低风险灰绿。
        TextView chip = RiskStyle.badge(this,
                label == null || label.isEmpty() ? "待复核" : label, RiskStyle.normalize(risk));
        chip.setTextSize(9);
        return chip;
    }

    /** 单份检查/检验报告的医学解读：风险、逐项含义、康养建议、复查建议。 */
    private void showCheckupAnalysisDialog(String title, JSONObject analysis) {
        ScrollView scroll = new ScrollView(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(18), dp(12), dp(18), dp(16));
        body.addView(NativeUi.eyebrow(this, "MEDICAL REPORT INTERPRETATION"));
        TextView head = NativeUi.title(this, title);
        head.setTextSize(18);
        body.addView(head);
        String riskLabel = analysis.optString("risk_label", "待复核");
        String riskLevel = analysis.optString("risk_level", "unknown");
        TextView risk = NativeUi.text(this, "整体评估：" + riskLabel, 14,
                RiskStyle.textColor(this, riskLevel), true);
        risk.setPadding(0, dp(8), 0, 0);
        body.addView(risk);
        addAnalysisText(body, analysis.optString("risk_summary", ""), R.color.care_ink, 12);
        // task-22：顶层同类案例对照（cohort_summary/cohort_disclaimer）；字段缺失整段不显示，向后兼容。
        String cohortSummary = analysis.optString("cohort_summary", "").trim();
        if (!cohortSummary.isEmpty()) {
            addAnalysisSection(body, getString(R.string.fb_cohort_summary));
            addAnalysisText(body, cohortSummary, R.color.care_ink, 11);
        }
        String cohortDisclaimerTop = analysis.optString("cohort_disclaimer", "").trim();
        if (!cohortDisclaimerTop.isEmpty()) {
            addAnalysisText(body, getString(R.string.fb_cohort_disclaimer) + "：" + cohortDisclaimerTop,
                    R.color.care_muted, 9);
        }
        // task-17：优先逐项展示 risk_detail_items（含 evidence/verified）；risk_detail 文本仅作兜底。
        JSONArray riskItems = analysis.optJSONArray("risk_detail_items");
        if (riskItems != null && riskItems.length() > 0) {
            addAnalysisSection(body, getString(R.string.fb_risk_detail_items));
            for (int i = 0; i < Math.min(riskItems.length(), 12); i++) {
                addRiskDetailItem(body, riskItems.optJSONObject(i));
            }
        } else {
            String riskDetailText = analysis.optString("risk_detail", "");
            addAnalysisText(body, riskDetailText, R.color.care_ink, 11);
            JSONArray items = analysis.optJSONArray("item_analyses");
            if (items != null && items.length() > 0 && riskDetailText.trim().isEmpty()) {
                addAnalysisSection(body, "各项指标解读");
                for (int i = 0; i < items.length(); i++) {
                    JSONObject item = items.optJSONObject(i);
                    if (item == null) continue;
                    String name = item.optString("name", "指标");
                    String value = item.optString("value", "");
                    String unit = item.optString("unit", "");
                    String status = item.optString("status", "");
                    String itemRisk = item.optString("risk_level", item.optString("risk", ""));
                    String line = name + "：" + value + (unit.isEmpty() ? "" : " " + unit)
                            + (status.isEmpty() ? "" : " · " + status);
                    TextView itemHead = NativeUi.text(this, line, 12,
                            RiskStyle.textColor(this, itemRisk), true);
                    itemHead.setPadding(0, dp(8), 0, 0);
                    body.addView(itemHead);
                    addAnalysisText(body, "参考范围：" + item.optString("reference", "见报告"), R.color.care_sub, 10);
                    addAnalysisText(body, item.optString("meaning", ""), R.color.care_ink, 11);
                    String advice = item.optString("advice", "");
                    if (!advice.isEmpty()) addAnalysisText(body, "建议：" + advice, R.color.care_purple_deep, 11);
                    // task-22：旧 item_analyses 契约也兼容同类案例对比/趋势/控制字段（缺失不显示）。
                    addCohortFields(body, item);
                }
            }
        }
        JSONArray advice = analysis.optJSONArray("care_advice");
        if (advice != null && advice.length() > 0) {
            addAnalysisSection(body, "康养与复查建议");
            for (int i = 0; i < advice.length(); i++) {
                String line = advice.optString(i, "").trim();
                if (!line.isEmpty()) addAnalysisText(body, (i + 1) + ". " + line, R.color.care_ink, 11);
            }
        }
        JSONArray notes = analysis.optJSONArray("report_notes");
        if (notes != null && notes.length() > 0) {
            StringBuilder note = new StringBuilder("报告结论还提及：");
            for (int i = 0; i < notes.length(); i++) {
                if (i > 0) note.append("、");
                note.append(notes.optString(i, ""));
            }
            addAnalysisText(body, note.toString(), R.color.care_sub, 10);
        }
        addAnalysisText(body, analysis.optString("follow_up", ""), R.color.care_warning, 11);
        addAnalysisText(body, analysis.optString("disclaimer", ""), R.color.care_muted, 9);
        scroll.addView(body);
        new AlertDialog.Builder(this)
                .setTitle("检查报告医学解读")
                .setView(scroll)
                .setPositiveButton(R.string.ujx_6c14bd7f6f9e, null)
                .show();
    }

    /**
     * task-17：risk_detail_items 单张卡片（name/value/unit/reference/status/risk_label/
     * meaning/advice/evidence/verified）。未 verified 的项标「待核对」，evidence 用原文行小字。
     */
    private void addRiskDetailItem(LinearLayout parent, JSONObject item) {
        if (item == null || parent == null) return;
        LinearLayout card = NativeUi.column(this);
        card.setPadding(dp(12), dp(10), dp(12), dp(10));
        card.setBackground(NativeUi.rounded(this, color(R.color.care_soft), 14));
        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.topMargin = dp(8);

        String risk = item.optString("risk", item.optString("risk_level", ""));
        String riskLabelText = item.optString("risk_label", "");
        boolean verified = item.optBoolean("verified", true);

        LinearLayout head = NativeUi.row(this);
        head.setGravity(android.view.Gravity.CENTER_VERTICAL);
        head.addView(NativeUi.text(this, item.optString("name", "指标"), 12,
                        color(R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        if (!riskLabelText.isEmpty() || !risk.isEmpty()) {
            head.addView(RiskStyle.badge(this,
                    riskLabelText.isEmpty() ? risk : riskLabelText, risk));
        }
        if (!verified) {
            TextView pending = NativeUi.text(this, getString(R.string.fb_unverified), 9,
                    color(R.color.care_warning), true);
            pending.setBackground(NativeUi.rounded(this, color(R.color.care_peach), 8));
            pending.setPadding(dp(6), dp(2), dp(6), dp(2));
            LinearLayout.LayoutParams pendingLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            pendingLp.leftMargin = dp(6);
            head.addView(pending, pendingLp);
        }
        card.addView(head);

        String value = item.optString("value", "");
        String unit = item.optString("unit", "");
        if (!value.isEmpty()) {
            TextView valueView = NativeUi.text(this, value + (unit.isEmpty() ? "" : " " + unit),
                    13, RiskStyle.textColor(this, risk), true);
            valueView.setPadding(0, dp(3), 0, 0);
            card.addView(valueView);
        }

        StringBuilder meta = new StringBuilder();
        String reference = item.optString("reference", "");
        if (!reference.isEmpty()) {
            meta.append(getString(R.string.fb_reference)).append("：").append(reference);
        }
        String status = item.optString("status", "");
        if (!status.isEmpty()) {
            if (meta.length() > 0) meta.append(" · ");
            meta.append(status);
        }
        if (meta.length() > 0) {
            TextView metaView = NativeUi.text(this, meta.toString(), 9,
                    color(R.color.care_sub), false);
            metaView.setPadding(0, dp(2), 0, 0);
            card.addView(metaView);
        }

        String meaning = item.optString("meaning", "").trim();
        if (!meaning.isEmpty()) {
            TextView meaningView = NativeUi.text(this,
                    getString(R.string.fb_medical_meaning) + "：" + meaning, 11,
                    color(R.color.care_ink), false);
            meaningView.setTextIsSelectable(true);
            meaningView.setPadding(0, dp(3), 0, 0);
            card.addView(meaningView);
        }
        String advice = item.optString("advice", "").trim();
        if (!advice.isEmpty()) {
            TextView adviceView = NativeUi.text(this,
                    getString(R.string.fb_advice) + "：" + advice, 10,
                    color(R.color.care_purple_deep), false);
            adviceView.setTextIsSelectable(true);
            adviceView.setPadding(0, dp(2), 0, 0);
            card.addView(adviceView);
        }
        String evidence = item.optString("evidence", "").trim();
        if (!evidence.isEmpty()) {
            TextView evidenceView = NativeUi.text(this,
                    getString(R.string.fb_report_evidence) + "：" + evidence, 9,
                    color(R.color.care_muted), false);
            evidenceView.setPadding(0, dp(3), 0, 0);
            evidenceView.setMaxLines(3);
            evidenceView.setEllipsize(android.text.TextUtils.TruncateAt.END);
            card.addView(evidenceView);
        }
        // task-22：同类案例对比 / 趋势参考 / 如何控制 + 灰色参考声明（字段缺失整段不显示）。
        addCohortFields(card, item);
        parent.addView(card, cardLp);
    }

    /** task-22：逐项追加「同类案例对比 / 趋势参考 / 如何控制」三段 + 灰色参考声明；字段缺失跳过。 */
    private void addCohortFields(LinearLayout container, JSONObject item) {
        if (container == null || item == null) return;
        addCohortBlock(container, R.string.fb_cohort_comparison,
                item.optString("population_comparison", ""));
        addCohortBlock(container, R.string.fb_cohort_trend, item.optString("trend_outlook", ""));
        addCohortBlock(container, R.string.fb_cohort_control,
                item.optString("control_guidance", ""));
        String disclaimer = item.optString("cohort_disclaimer", "").trim();
        if (!disclaimer.isEmpty()) {
            TextView view = NativeUi.text(this,
                    getString(R.string.fb_cohort_disclaimer) + "：" + disclaimer, 9,
                    color(R.color.care_muted), false);
            view.setPadding(0, dp(4), 0, 0);
            container.addView(view);
        }
    }

    /** task-22：单个小标题段落（标题 + 正文）；正文为空则整段不显示。 */
    private void addCohortBlock(LinearLayout container, int labelRes, String text) {
        if (container == null || text == null) return;
        String value = text.trim();
        if (value.isEmpty()) return;
        TextView head = NativeUi.text(this, getString(labelRes), 10,
                color(R.color.care_purple_deep), true);
        head.setPadding(0, dp(5), 0, 0);
        container.addView(head);
        TextView body = NativeUi.text(this, value, 11, color(R.color.care_ink), false);
        body.setTextIsSelectable(true);
        body.setLineSpacing(dp(2), 1f);
        body.setPadding(0, dp(1), 0, 0);
        container.addView(body);
    }

    private void addAnalysisSection(LinearLayout body, String title) {
        TextView section = NativeUi.sectionTitle(this, title);
        section.setPadding(0, dp(14), 0, dp(2));
        body.addView(section);
    }

    private void addAnalysisText(LinearLayout body, String text, int colorRes, int size) {
        if (text == null || text.trim().isEmpty()) return;
        TextView view = NativeUi.text(this, text.trim(), size, color(colorRes), false);
        view.setLineSpacing(dp(3), 1f);
        view.setPadding(0, dp(3), 0, dp(2));
        body.addView(view);
    }

    private void showReportTextDialog(String title, String rawText) {
        ScrollView scroll = new ScrollView(this);
        TextView text = NativeUi.body(this, rawText);
        text.setTextIsSelectable(true);
        text.setPadding(dp(18), dp(12), dp(18), dp(16));
        scroll.addView(text);
        new AlertDialog.Builder(this)
                .setTitle(title.isEmpty() ? "报告原文" : title)
                .setView(scroll)
                .setPositiveButton(R.string.ujx_6c14bd7f6f9e, null)
                .show();
    }

    private TextView statusChip(String status) {
        String label;
        int fg;
        int bg;
        if ("parsed".equals(status) || "confirmed".equals(status)) {
            label = "已解析";
            fg = R.color.care_green;
            bg = R.color.care_mint;
        } else if ("failed".equals(status)) {
            label = "解析失败";
            fg = R.color.care_sos;
            bg = R.color.care_peach;
        } else if ("parsing".equals(status)) {
            // task-25：解析状态也带橙色动态百分比文案（弹窗/进度卡同步展示）。
            label = getString(R.string.lk_parsing_report, 5);
            fg = R.color.care_hermes_orange;
            bg = R.color.care_peach;
        } else {
            label = "待解析";
            fg = R.color.care_warning;
            bg = R.color.care_peach;
        }
        return chip(label, fg, bg);
    }

    private boolean isMetadataReportName(String name) {
        if (name == null) return true;
        String text = name.trim();
        if (text.isEmpty()) return true;
        String[] words = {"采集时间", "接收时间", "报告时间", "采样时间", "检验时间",
                "审核时间", "打印时间", "送检时间", "标本类型", "标本状态"};
        for (String word : words) {
            if (text.contains(word)) return true;
        }
        return false;
    }

    private String abnormalSummary(JSONObject checkup) {
        JSONArray items = checkup.optJSONArray("items");
        if (items == null || items.length() == 0) return "";
        List<String> parts = new ArrayList<>();
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            String flag = str(item, "flag");
            boolean abnormal = item.optBoolean("abnormal", false)
                    || "high".equals(flag) || "low".equals(flag) || "positive".equals(flag);
            if (!abnormal) continue;
            String name = str(item, "item_name");
            if (isMetadataReportName(name)) continue;
            String value = str(item, "value_text");
            if (value.isEmpty()) {
                double number = item.optDouble("value_num", Double.NaN);
                if (!Double.isNaN(number)) value = String.valueOf(number);
            }
            String unit = str(item, "unit");
            parts.add((name.isEmpty() ? "指标" : name) + " " + value + (unit.isEmpty() ? "" : " " + unit));
        }
        if (parts.isEmpty()) return "";
        StringBuilder builder = new StringBuilder("异常项：");
        for (int i = 0; i < parts.size(); i++) {
            if (i > 0) builder.append("、");
            builder.append(parts.get(i).trim());
        }
        return builder.toString();
    }

    // ------------------------------------------------------------------
    // 文件上传
    // ------------------------------------------------------------------

    private void showDocTypeDialog() {
        final String[] labels = {"体检报告", "检查报告", "就诊记录", "用药记录", "其他"};
        final String[] types = {"exam", "report", "record", "medication", "other"};
        new AlertDialog.Builder(this)
                .setTitle(R.string.ujx_bc4249b2cfce)
                .setItems(labels, (dialog, which) -> {
                    pendingDocType = types[which];
                    launchDocumentPicker();
                })
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .show();
    }

    private void launchDocumentPicker() {
        Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        intent.setType("*/*");
        intent.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true);
        try {
            startActivityForResult(intent, REQ_DOCUMENT);
        } catch (Exception e) {
            NativeUi.toast(this, "没有找到可用的文件选择器");
        }
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode != REQ_DOCUMENT || resultCode != RESULT_OK || data == null) return;
        List<Uri> uris = new ArrayList<>();
        if (data.getClipData() != null) {
            for (int i = 0; i < data.getClipData().getItemCount(); i++) {
                Uri uri = data.getClipData().getItemAt(i).getUri();
                if (uri != null) uris.add(uri);
            }
        } else if (data.getData() != null) {
            uris.add(data.getData());
        }
        if (uris.isEmpty()) {
            NativeUi.toast(this, "没有选择文件");
            return;
        }
        uploadDocumentsSequentially(uris);
    }

    /** 家庭成员详情的批量上传：逐个个上传，避免并发。 */
    private void uploadDocumentsSequentially(List<Uri> uris) {
        if (selectedMemberId.isEmpty()) {
            NativeUi.toast(this, "请先选择成员");
            return;
        }
        uploading = true;
        renderMemberDetail();
        uploadTotalCount = uris.size();
        uploadDoneCount = 0;
        uploadFailCount = 0;
        uploadProgressDialog = new UploadProgressDialog(this);
        uploadProgressDialog.show(getString(R.string.lk_uploading, 5));
        // task-25：上传阶段弹窗统一橙色动态百分比；解析阶段再切到「正在解析报告…」。
        if (backgroundParseProgress != null) backgroundParseProgress.cancel();
        backgroundParseProgress = AnalysisProgress.start(uploadProgressDialog.labelView(),
                getString(R.string.lk_uploading));
        uploadNextDocument(uris, 0, 0, 0, "");
    }

    private void uploadNextDocument(List<Uri> uris, int index, int success, int failed, String lastDocId) {
        if (index >= uris.size()) {
            uploading = false;
            if (uploadProgressDialog != null) {
                if (backgroundParseProgress != null) backgroundParseProgress.cancel();
                uploadProgressDialog.update(getString(R.string.analysis_records_parsing, 5));
                backgroundParseProgress = AnalysisProgress.start(uploadProgressDialog.labelView(),
                        getString(R.string.analysis_records_parsing));
            }
            NativeUi.toast(this, "上传完成：成功 " + success + " 个，失败 " + failed + " 个");
            if (uploadProgressDialog != null) {
                final UploadProgressDialog dialog = uploadProgressDialog;
                uiHandler.postDelayed(() -> {
                    dialog.dismiss();
                    if (uploadProgressDialog == dialog) uploadProgressDialog = null;
                }, 1500);
            }
            if (!lastDocId.isEmpty()) {
                // 批量上传后跟踪最后一个文件的解析进度（爱马仕橙 + 动态百分比）。
                parsingDocumentId = lastDocId;
                renderMemberDetail();
                pollDocumentParse(lastDocId, selectedMemberId, 0);
            } else {
                renderMemberDetail();
            }
            return;
        }
        final int current = index;
        final int okCount = success;
        final int failCount = failed;
        final String keepDocId = lastDocId;
        DocumentUploader.upload(this, selectedMemberId, uris.get(index), pendingDocType, (ok, message, documentId) -> {
            if (!isFinishing()) {
                if (!ok) {
                    NativeUi.toast(this, "第 " + (current + 1) + " 个失败：" + message);
                }
            }
            uploadDoneCount = current + 1;
            if (!ok) uploadFailCount++;
            String nextDocId = ok && documentId != null && !documentId.isEmpty() ? documentId : keepDocId;
            uploadNextDocument(uris, current + 1, okCount + (ok ? 1 : 0), failCount + (ok ? 0 : 1), nextDocId);
        });
    }

    private void uploadDocument(final Uri uri) {
        if (selectedMemberId.isEmpty()) {
            NativeUi.toast(this, "请先选择成员");
            return;
        }
        final String fileName = displayName(uri);
        final String memberId = selectedMemberId;
        final String docType = pendingDocType;
        final String token = session.token();
        final String base = session.server().replaceAll("/+$", "");
        uploading = true;
        NativeUi.toast(this, "正在上传 " + fileName);
        renderMemberDetail();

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
                writeTextPart(body, boundary, "doc_type", docType);
                writeTextPart(body, boundary, "title", fileName);
                body.write(("--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\""
                        + escapeName(fileName) + "\"\r\nContent-Type: " + mime + "\r\n\r\n")
                        .getBytes(StandardCharsets.UTF_8));
                body.write(buffer.toByteArray());
                body.write("\r\n".getBytes(StandardCharsets.UTF_8));
                body.write(("--" + boundary + "--\r\n").getBytes(StandardCharsets.UTF_8));

                URL url = new URL(base + "/api/v1/records/members/" + memberId + "/documents");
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
                String createdId = "";
                try {
                    JSONObject envelope = new JSONObject(text);
                    JSONObject data = envelope.optJSONObject("Data");
                    if (data == null) data = envelope.optJSONObject("data");
                    if (data != null) createdId = data.optString("id", "");
                } catch (Exception ignored) {
                }
                final String docId = createdId;
                runOnUiThread(() -> {
                    if (isFinishing()) return;
                    uploading = false;
                    parsingDocumentId = docId;
                    NativeUi.toast(RecordsCenterActivity.this, "文件已上传，程序已自动进入解析任务");
                    if (detailMode && memberId.equals(selectedMemberId)) {
                        renderMemberDetail();
                    }
                    if (!docId.isEmpty()) pollDocumentParse(docId, memberId, 0);
                });
            } catch (Exception e) {
                final String message = e.getMessage() == null ? "上传失败，请稍后重试" : e.getMessage();
                runOnUiThread(() -> {
                    if (isFinishing()) return;
                    uploading = false;
                    NativeUi.toast(RecordsCenterActivity.this, message);
                    if (detailMode) renderMemberDetail();
                });
            } finally {
                if (conn != null) conn.disconnect();
            }
        }).start();
    }

    private void pollDocumentParse(String docId, String memberId, int attempt) {
        if (attempt > 30) {
            if (docId.equals(parsingDocumentId)) {
                parsingDocumentId = "";
                if (parseProgress != null) {
                    parseProgress.fail(getString(R.string.analysis_failed));
                    parseProgress = null;
                }
                if (detailMode) renderMemberDetail();
                NativeUi.toast(this, "解析时间较长，请稍后在文档列表查看");
            }
            return;
        }
        uiHandler.postDelayed(() -> api.get("/api/v1/records/documents/" + docId, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (!docId.equals(parsingDocumentId)) return;
                String status = data.optString("status", "");
                if ("parsed".equals(status) || "failed".equals(status)) {
                    parsingDocumentId = "";
                    if (parseProgress != null) {
                        if ("parsed".equals(status)) {
                            parseProgress.succeed();
                        } else {
                            parseProgress.fail(getString(R.string.analysis_failed));
                        }
                        parseProgress = null;
                    }
                    if (detailMode && memberId.equals(selectedMemberId)) {
                        loadMemberDetail();
                    }
                    NativeUi.toast(RecordsCenterActivity.this,
                            "parsed".equals(status) ? "报告解析完成，体检表和真实体检日期已更新" : "报告解析失败，请检查文件格式");
                } else {
                    pollDocumentParse(docId, memberId, attempt + 1);
                }
            }

            @Override
            public void onError(String message) {
                if (docId.equals(parsingDocumentId)) pollDocumentParse(docId, memberId, attempt + 1);
            }
        }), 2000);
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
        return "档案文件";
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
            if (i > 0) lp.leftMargin = dp(6);
            row.addView(buttons[i], lp);
        }
        parent.addView(row);
    }

    private TextView chip(String label, int fg, int bg) {
        TextView view = NativeUi.text(this, label, 9, color(fg), true);
        view.setBackground(NativeUi.rounded(this, color(bg), 10));
        view.setPadding(dp(8), dp(3), dp(8), dp(3));
        return view;
    }

    private void showDatePicker(EditText input) {
        String raw = text(input);
        if (!raw.matches("\\d{4}-\\d{2}-\\d{2}")) {
            raw = new java.text.SimpleDateFormat("yyyy-MM-dd", Locale.CHINA).format(new java.util.Date());
        }
        DatePickerHelper.show(this, raw, value -> input.setText(value));
    }

    private static String relationLabel(String relation) {
        for (int i = 0; i < RELATION_VALUES.length; i++) {
            if (RELATION_VALUES[i].equals(relation)) return RELATION_LABELS[i];
        }
        return relation == null || relation.isEmpty() ? "家人" : relation;
    }

    private static String genderLabel(String gender) {
        for (int i = 0; i < GENDER_VALUES.length; i++) {
            if (GENDER_VALUES[i].equals(gender)) return GENDER_LABELS[i];
        }
        return gender == null ? "" : gender;
    }

    private static String docTypeLabel(String type) {
        if ("exam".equals(type)) return "体检报告";
        if ("report".equals(type)) return "检查报告";
        if ("record".equals(type)) return "就诊记录";
        if ("prescription".equals(type)) return "处方单";
        if ("medication".equals(type)) return "用药记录";
        if ("discharge".equals(type)) return "出院小结";
        if ("vaccine".equals(type)) return "接种记录";
        return "其他文件";
    }

    private static String formatDate(String iso) {
        if (iso == null) return "";
        String value = iso.trim();
        if (value.length() >= 10) return value.substring(0, 10);
        return value;
    }

    private static String formatDateTime(String iso) {
        if (iso == null) return "";
        String value = iso.trim().replace('T', ' ');
        if (value.length() >= 16) return value.substring(0, 16);
        return value;
    }

    private static String sizeText(long bytes) {
        if (bytes <= 0) return "";
        if (bytes < 1024) return bytes + " B";
        if (bytes < 1024 * 1024) return String.format(Locale.CHINA, "%.1f KB", bytes / 1024.0);
        return String.format(Locale.CHINA, "%.1f MB", bytes / (1024.0 * 1024.0));
    }

    private static String ageText(String birthDate) {
        if (birthDate == null || birthDate.length() < 10) return "";
        try {
            java.text.SimpleDateFormat format = new java.text.SimpleDateFormat("yyyy-MM-dd", Locale.CHINA);
            java.util.Date birth = format.parse(birthDate.substring(0, 10));
            if (birth == null) return "";
            Calendar birthCalendar = Calendar.getInstance();
            birthCalendar.setTime(birth);
            Calendar now = Calendar.getInstance();
            int age = now.get(Calendar.YEAR) - birthCalendar.get(Calendar.YEAR);
            if (now.get(Calendar.DAY_OF_YEAR) < birthCalendar.get(Calendar.DAY_OF_YEAR)) age--;
            if (age < 0 || age > 130) return "";
            return age + " 岁";
        } catch (Exception e) {
            return "";
        }
    }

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

    @Override
    protected void onDestroy() {
        if (parseProgress != null) {
            parseProgress.cancel();
            parseProgress = null;
        }
        if (backgroundParseProgress != null) {
            backgroundParseProgress.cancel();
            backgroundParseProgress = null;
        }
        uiHandler.removeCallbacksAndMessages(null);
        super.onDestroy();
    }
}
