package com.lingdong.kangyang.voice;

import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import androidx.activity.result.ActivityResultLauncher;
import androidx.activity.result.contract.ActivityResultContracts;
import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;

/** 用户端功能统一原生页面：档案、完善资料、会员、咨询、工具、历史、隐私、目标、设备、邀请。 */
public class UnifiedUserActivity extends BaseActivity {
    private String feature = "records";
    private ApiClient api;
    private SessionStore store;
    private LinearLayout content;
    private TextView pageStatus;
    private String defaultMemberId = "";
    private String defaultFamilyId = "";
    private ActivityResultLauncher<String> documentPicker;
    private TextView uploadStatus;
    private String uploadMemberId = "";

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        feature = getIntent().getStringExtra("feature");
        if (feature == null) feature = "records";
        api = new ApiClient(this);
        store = new SessionStore(this);
        documentPicker = registerForActivityResult(new ActivityResultContracts.GetContent(), this::onDocumentPicked);
        NativeUi.statusBar(this, true);
        setContentView(buildShell());
        load();
    }

    private LinearLayout buildShell() {
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 12), NativeUi.dp(this, 18), NativeUi.dp(this, 20));
        LinearLayout header = NativeUi.row(this);
        TextView back = NativeUi.text(this, "‹", 34, NativeUi.color(this, R.color.care_ink), true);
        back.setGravity(Gravity.CENTER);
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(NativeUi.dp(this, 40), NativeUi.dp(this, 44)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(NativeUi.dp(this, 8), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "CARE SERVICES"));
        titles.addView(NativeUi.title(this, titleFor(feature)));
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        root.addView(header);
        pageStatus = NativeUi.body(this, "");
        pageStatus.setPadding(0, NativeUi.dp(this, 4), 0, 0);
        root.addView(pageStatus);
        content = NativeUi.column(this);
        content.setPadding(0, NativeUi.dp(this, 10), 0, NativeUi.dp(this, 60));
        ScrollView scroll = new ScrollView(this);
        scroll.setFillViewport(true);
        scroll.addView(content);
        root.addView(scroll, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        return root;
    }

    private String titleFor(String f) {
        switch (f) {
            case "onboarding": return "完善资料";
            case "records": return "健康档案";
            case "membership": return "会员中心";
            case "coaches": return "康养师咨询";
            case "consultations": return "我的咨询";
            case "clinical": return "康养工具";
            case "history": return "历史问询";
            case "consent": case "privacy": return f.equals("privacy") ? "隐私与数据" : "知情同意";
            case "goals": return "计划与任务";
            case "devices": return "设备与数据";
            case "invites": return "邀请家人";
            default: return "康养服务";
        }
    }

    private void load() {
        content.removeAllViews();
        pageStatus.setText("");
        switch (feature) {
            case "onboarding": loadOnboarding(); break;
            case "records": loadFamilies(); break;
            case "membership": loadMembership(); break;
            case "coaches": loadCoaches(); break;
            case "consultations": loadConsultations(); break;
            case "clinical": showClinicalTools(); break;
            case "history": loadHistory(); break;
            case "consent": case "privacy": showConsent(); break;
            case "goals": loadGoalsRoot(); break;
            case "devices": loadDevices(); break;
            case "invites": loadInvites(); break;
            default: content.addView(NativeUi.body(this, "该服务正在接入中"));
        }
    }

    private void status(String text) {
        pageStatus.setText(text == null ? "" : text);
    }

    private void error(String message) {
        content.removeAllViews();
        content.addView(NativeUi.body(this, NativeUi.prettyError(message)));
        com.google.android.material.button.MaterialButton retry = NativeUi.ghostButton(this, "重新加载");
        retry.setOnClickListener(v -> load());
        content.addView(retry);
    }

    private void section(String title) {
        content.addView(NativeUi.sectionTitle(this, title));
    }

    private LinearLayout cardWith(String title, String subtitle) {
        com.google.android.material.card.MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(NativeUi.dp(this, 16), NativeUi.dp(this, 14), NativeUi.dp(this, 16), NativeUi.dp(this, 14));
        body.addView(NativeUi.text(this, title, 14, NativeUi.color(this, R.color.care_ink), true));
        if (subtitle != null && !subtitle.isEmpty()) {
            TextView sub = NativeUi.body(this, subtitle);
            sub.setPadding(0, NativeUi.dp(this, 4), 0, 0);
            body.addView(sub);
        }
        card.addView(body);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = NativeUi.dp(this, 8);
        content.addView(card, lp);
        return body;
    }

    private List<JSONObject> arrayObjects(JSONArray array) {
        List<JSONObject> result = new ArrayList<>();
        if (array == null) return result;
        for (int i = 0; i < array.length(); i++) {
            JSONObject item = array.optJSONObject(i);
            if (item != null) result.add(item);
        }
        return result;
    }

    private String opt(JSONObject object, String... keys) {
        if (object == null) return "";
        for (String key : keys) {
            String value = object.optString(key, "");
            if (value != null && !value.isEmpty() && !"null".equals(value)) return value;
        }
        return "";
    }

    // ---------------- Onboarding ----------------
    private void loadOnboarding() {
        status("正在读取资料状态…");
        api.get("/api/v1/onboarding/status", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                runOnUiThread(() -> {
                    status("");
                    boolean completed = data.optBoolean("completed", data.optBoolean("onboarding_completed", false));
                    if (completed) {
                        cardWith("资料已完善", "可以回到今日，也可以继续补充健康档案。");
                        com.google.android.material.button.MaterialButton back = NativeUi.primaryButton(UnifiedUserActivity.this, "回到康养空间");
                        back.setOnClickListener(v -> {
                            startActivity(new Intent(UnifiedUserActivity.this, MainActivity.class));
                            finish();
                        });
                        content.addView(back);
                        return;
                    }
                    showOnboardingForm(data);
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> {
                    status("");
                    showOnboardingForm(new JSONObject());
                });
            }
        });
    }

    private void showOnboardingForm(JSONObject statusData) {
        section("先认识你");
        EditText name = NativeUi.input(this, "怎么称呼你 *", false);
        EditText gender = NativeUi.input(this, "性别（女 / 男 / 保密）", false);
        EditText birth = NativeUi.input(this, "出生日期，例如 1984-06-12", false);
        EditText phone = NativeUi.input(this, "手机号（档案联系，选填）", false);
        EditText city = NativeUi.input(this, "常居城市", false);
        EditText height = NativeUi.input(this, "身高 cm（选填）", false);
        EditText weight = NativeUi.input(this, "体重 kg（选填）", false);
        EditText familySize = NativeUi.input(this, "家庭人数（家庭模式 2-20，可选）", false);
        EditText notes = NativeUi.input(this, "健康情况 / 病例 / 想补充的照顾信息", true);
        content.addView(name);
        content.addView(gender);
        content.addView(birth);
        content.addView(phone);
        content.addView(city);
        content.addView(height);
        content.addView(weight);
        content.addView(familySize);
        content.addView(notes);
        if (statusData != null) {
            String creation = statusData.optString("creation_mode", "personal");
            TextView hint = NativeUi.body(this, "家庭成员名额与邀请按家庭人数核定。");
            hint.setPadding(0, NativeUi.dp(this, 4), 0, 0);
            content.addView(hint);
        }
        com.google.android.material.button.MaterialButton submit = NativeUi.primaryButton(this, "保存并进入康养空间");
        content.addView(submit);
        com.google.android.material.button.MaterialButton later = NativeUi.ghostButton(this, "稍后完善");
        later.setOnClickListener(v -> {
            startActivity(new Intent(this, MainActivity.class));
            finish();
        });
        content.addView(later);
        submit.setOnClickListener(v -> {
            String n = text(name);
            if (n.length() < 2) {
                NativeUi.toast(this, "请填写称呼");
                return;
            }
            JSONObject body = new JSONObject();
            try {
                body.put("creation_mode", familySize.getText() != null && !text(familySize).isEmpty() ? "family" : "personal");
                JSONObject personal = new JSONObject();
                personal.put("name", n);
                personal.put("gender", text(gender));
                personal.put("birth_date", text(birth));
                personal.put("phone", text(phone));
                personal.put("city", text(city));
                if (!text(height).isEmpty()) personal.put("height_cm", Double.parseDouble(text(height)));
                if (!text(weight).isEmpty()) personal.put("weight_kg", Double.parseDouble(text(weight)));
                body.put("personal", personal);
                if (!text(familySize).isEmpty()) body.put("family_size", Integer.parseInt(text(familySize)));
                if (!text(notes).isEmpty()) body.put("notes", text(notes));
                body.put("medical_history", new JSONArray());
                body.put("checkups", new JSONArray());
                body.put("cases", new JSONArray());
            } catch (Exception e) {
                NativeUi.toast(this, "请检查身高/体重/家庭人数");
                return;
            }
            submit.setEnabled(false);
            status("正在保存资料…");
            api.post("/api/v1/onboarding/complete", body, new ApiClient.JsonCallback() {
                @Override public void onSuccess(JSONObject data) {
                    runOnUiThread(() -> {
                        submit.setEnabled(true);
                        NativeUi.toast(UnifiedUserActivity.this, "资料已保存");
                        startActivity(new Intent(UnifiedUserActivity.this, MainActivity.class));
                        finish();
                    });
                }
                @Override public void onError(String message) {
                    runOnUiThread(() -> {
                        submit.setEnabled(true);
                        status(NativeUi.prettyError(message));
                    });
                }
            });
        });
    }

    // ---------------- Records ----------------
    private void loadFamilies() {
        status("正在读取家庭档案…");
        api.getArray("/api/v1/records/families", new ApiClient.ArrayCallback() {
            @Override public void onSuccess(JSONArray data) {
                runOnUiThread(() -> renderFamilies(data));
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> error(message));
            }
        });
    }

    private void renderFamilies(JSONArray families) {
        status("");
        content.removeAllViews();
        List<JSONObject> list = arrayObjects(families);
        if (list.isEmpty()) {
            cardWith("还没有家庭档案", "可以在这里创建家庭，再邀请家人。");
            return;
        }
        for (JSONObject family : list) {
            String fid = opt(family, "id");
            String name = opt(family, "name");
            if (name.isEmpty()) name = "我的家庭";
            int members = family.optInt("member_count", family.optJSONArray("members") != null ? family.optJSONArray("members").length() : 0);
            int seat = family.optInt("seat_limit", 20);
            LinearLayout body = cardWith(name, "已加入 " + members + " 人 · 名额 " + seat + " 人");
            JSONArray membersArray = family.optJSONArray("members");
            if (membersArray != null) {
                for (JSONObject member : arrayObjects(membersArray)) {
                    String mid = opt(member, "id");
                    String mname = opt(member, "name");
                    // task-14：创建者/家庭成员角色标签（替代「默认」措辞）。
                    String ownerAccount = opt(family, "owner_account_id");
                    String roleLabel = (!ownerAccount.isEmpty()
                            && ownerAccount.equals(opt(member, "account_id")))
                            ? getString(R.string.fb_role_creator)
                            : getString(R.string.fb_role_member);
                    TextView row = NativeUi.text(this, "· " + mname + "（" + roleLabel + "）",
                            11, NativeUi.color(this, R.color.care_sub), false);
                    row.setPadding(0, NativeUi.dp(this, 4), 0, 0);
                    row.setOnClickListener(v -> {
                        defaultMemberId = mid;
                        defaultFamilyId = fid;
                        loadMemberRecords(mid, mname);
                    });
                    body.addView(row);
                    if (defaultMemberId.isEmpty() && member.optBoolean("is_default")) {
                        defaultMemberId = mid;
                        defaultFamilyId = fid;
                    }
                }
            }
            if (!defaultMemberId.isEmpty() && defaultFamilyId.isEmpty()) defaultFamilyId = fid;
            com.google.android.material.button.MaterialButton add = NativeUi.ghostButton(this, "添加家庭成员");
            add.setOnClickListener(v -> addMemberDialog(fid));
            body.addView(add);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = NativeUi.dp(this, 8);
            body.addView(add, lp);
        }
        if (!defaultMemberId.isEmpty()) loadMemberRecords(defaultMemberId, getString(R.string.fb_role_member));
    }

    private void addMemberDialog(String familyId) {
        LinearLayout form = NativeUi.column(this);
        form.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 8), NativeUi.dp(this, 18), 0);
        EditText name = NativeUi.input(this, "成员姓名", false);
        EditText relation = NativeUi.input(this, "关系（如 妈妈 / 爸爸 / 配偶）", false);
        form.addView(name);
        form.addView(relation);
        new AlertDialog.Builder(this).setTitle(R.string.ujx_4a69e379c5fa).setView(form)
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .setPositiveButton(R.string.ujx_94191ce210d3, (dialog, which) -> {
                    String n = text(name);
                    if (n.isEmpty()) return;
                    JSONObject body = new JSONObject();
                    try {
                        body.put("name", n);
                        body.put("relation", text(relation).isEmpty() ? "other" : text(relation));
                        body.put("gender", "unknown");
                    } catch (Exception ignored) {
                    }
                    api.post("/api/v1/records/families/" + familyId + "/members", body, new ApiClient.JsonCallback() {
                        @Override public void onSuccess(JSONObject data) {
                            runOnUiThread(() -> {
                                NativeUi.toast(UnifiedUserActivity.this, "成员已添加");
                                loadFamilies();
                            });
                        }
                        @Override public void onError(String message) {
                            runOnUiThread(() -> NativeUi.toast(UnifiedUserActivity.this, NativeUi.prettyError(message)));
                        }
                    });
                }).show();
    }

    private void loadMemberRecords(String memberId, String memberName) {
        uploadMemberId = memberId;
        section("体检与报告 · " + memberName);
        uploadStatus = NativeUi.body(this, "");
        com.google.android.material.button.MaterialButton upload = NativeUi.ghostButton(this, "上传体检 / 检查报告");
        upload.setOnClickListener(v -> documentPicker.launch("*/*"));
        content.addView(upload);
        content.addView(uploadStatus);
        new ApiClient(this).getArray("/api/v1/records/members/" + memberId + "/checkups", new ApiClient.ArrayCallback() {
            @Override public void onSuccess(JSONArray data) {
                runOnUiThread(() -> renderCheckups(data));
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> uploadStatus.setText(R.string.ujx_b99ad60b5685));
            }
        });
    }

    private void renderCheckups(JSONArray items) {
        if (items == null || items.length() == 0) {
            uploadStatus.setText(R.string.ujx_150d879ec74e);
            return;
        }
        for (JSONObject item : arrayObjects(items)) {
            cardWith(opt(item, "institution").isEmpty() ? "体检记录" : opt(item, "institution"),
                    opt(item, "checkup_date", "date") + "  " + opt(item, "summary"));
        }
    }

    private void onDocumentPicked(Uri uri) {
        if (uri == null || uploadMemberId.isEmpty()) return;
        uploadStatus.setText(R.string.ujx_c5624ed962e2);
        new Thread(() -> {
            try {
                String boundary = "----LDCare" + System.currentTimeMillis();
                HttpURLConnection conn = (HttpURLConnection) new URL(store.server() + "/api/v1/records/members/" + uploadMemberId + "/documents").openConnection();
                conn.setRequestMethod("POST");
                conn.setRequestProperty("Authorization", "Bearer " + store.token());
                conn.setRequestProperty("Content-Type", "multipart/form-data; boundary=" + boundary);
                conn.setDoOutput(true);
                String fileName = "report-" + System.currentTimeMillis();
                String disposition = "--" + boundary + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\"" + fileName + "\"\r\nContent-Type: application/octet-stream\r\n\r\n";
                OutputStream out = conn.getOutputStream();
                out.write(disposition.getBytes(StandardCharsets.UTF_8));
                try (InputStream in = getContentResolver().openInputStream(uri)) {
                    byte[] buffer = new byte[8192];
                    int n;
                    while (in != null && (n = in.read(buffer)) > 0) out.write(buffer, 0, n);
                }
                out.write(("\r\n--" + boundary + "\r\nContent-Disposition: form-data; name=\"doc_type\"\r\n\r\nexam").getBytes(StandardCharsets.UTF_8));
                out.write(("\r\n--" + boundary + "\r\nContent-Disposition: form-data; name=\"title\"\r\n\r\n体检报告").getBytes(StandardCharsets.UTF_8));
                out.write(("\r\n--" + boundary + "--\r\n").getBytes(StandardCharsets.UTF_8));
                out.close();
                int code = conn.getResponseCode();
                conn.disconnect();
                runOnUiThread(() -> {
                    if (code >= 200 && code < 300) {
                        uploadStatus.setText(R.string.ujx_eb40087cf1e7);
                        NativeUi.toast(this, "报告已上传");
                    } else {
                        uploadStatus.setText(R.string.ujx_cc739b60bc4c + code + "）");
                    }
                });
            } catch (Exception e) {
                runOnUiThread(() -> uploadStatus.setText(R.string.ujx_e3f9c342c65d + e.getMessage()));
            }
        }).start();
    }

    // ---------------- Membership ----------------
    private void loadMembership() {
        status("正在读取会员信息…");
        api.getArray("/api/v1/membership/plans", new ApiClient.ArrayCallback() {
            @Override public void onSuccess(JSONArray plans) {
                api.get("/api/v1/membership/status", new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject statusData) {
                        runOnUiThread(() -> {
                            status("");
                            content.removeAllViews();
                            cardWith("当前权益", statusData.optString("status", "trial") + " · " + statusData.optString("plan_type", "trial") + (statusData.optBoolean("has_access", false) ? "（可用）" : ""));
                            section("可选套餐");
                            for (JSONObject plan : arrayObjects(plans)) {
                                String planType = opt(plan, "plan_type", "planType");
                                int cents = plan.optInt("unit_price_cents", 0);
                                LinearLayout body = cardWith(opt(plan, "label", "plan_type"), "¥" + (cents / 100) + (plan.optBoolean("per_person") ? " / 人 / 年" : " / 年"));
                                com.google.android.material.button.MaterialButton buy = NativeUi.primaryButton(UnifiedUserActivity.this, "选择这个套餐");
                                buy.setOnClickListener(v -> createMembershipOrder(planType));
                                body.addView(buy);
                            }
                        });
                    }
                    @Override public void onError(String message) {
                        runOnUiThread(() -> error(message));
                    }
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> error(message));
            }
        });
    }

    private void createMembershipOrder(String planType) {
        JSONObject body = new JSONObject();
        try {
            body.put("plan_type", planType);
            body.put("seats", 1);
        } catch (Exception ignored) {
        }
        status("正在创建订单…");
        api.post("/api/v1/membership/orders", body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject order) {
                String oid = opt(order, "id");
                if (oid.isEmpty()) {
                    runOnUiThread(() -> status("订单创建成功"));
                    return;
                }
                api.post("/api/v1/membership/orders/" + oid + "/pay", new JSONObject(), new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject paid) {
                        runOnUiThread(() -> {
                            status("");
                            NativeUi.toast(UnifiedUserActivity.this, "会员已开通");
                            loadMembership();
                        });
                    }
                    @Override public void onError(String message) {
                        runOnUiThread(() -> status(NativeUi.prettyError(message)));
                    }
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> status(NativeUi.prettyError(message)));
            }
        });
    }

    // ---------------- Coaches / consultations ----------------
    private void loadCoaches() {
        status("正在读取康养师列表…");
        api.getArray("/api/v1/coaches", new ApiClient.ArrayCallback() {
            @Override public void onSuccess(JSONArray data) {
                runOnUiThread(() -> {
                    status("");
                    content.removeAllViews();
                    List<JSONObject> list = arrayObjects(data);
                    if (list.isEmpty()) {
                        cardWith("暂时没有在线康养师", "可以晚些时候再来看看。");
                        return;
                    }
                    for (JSONObject coach : list) {
                        String realName = opt(coach, "real_name", "name", "coach_name");
                        String specialties = "";
                        JSONArray sp = coach.optJSONArray("specialties");
                        if (sp != null) for (int i = 0; i < sp.length(); i++) specialties += (i > 0 ? " · " : "") + sp.optString(i);
                        LinearLayout body = cardWith(realName.isEmpty() ? "康养师" : realName, specialties + (coach.optBoolean("is_online") ? " · 在线" : ""));
                        com.google.android.material.button.MaterialButton ask = NativeUi.primaryButton(UnifiedUserActivity.this, "发起咨询");
                        String coachId = opt(coach, "account_id", "accountId", "id");
                        ask.setOnClickListener(v -> startCoachConsultation(coachId, realName));
                        body.addView(ask);
                    }
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> error(message));
            }
        });
    }

    private void startCoachConsultation(String coachId, String coachName) {
        EditText question = NativeUi.input(this, "想咨询什么？", true);
        new AlertDialog.Builder(this).setTitle(R.string.ujx_6dbcceb7f006 + coachName + "发起咨询").setView(question)
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .setPositiveButton(R.string.ujx_3d391baa4f53, (dialog, which) -> {
                    String text = text(question);
                    if (text.isEmpty()) return;
                    JSONObject body = new JSONObject();
                    try {
                        body.put("coach_account_id", coachId);
                        body.put("title", "康养咨询");
                        body.put("question", text);
                    } catch (Exception ignored) {
                    }
                    api.post("/api/v1/coach-consultations", body, new ApiClient.JsonCallback() {
                        @Override public void onSuccess(JSONObject data) {
                            runOnUiThread(() -> {
                                String id = opt(data, "id");
                                NativeUi.toast(UnifiedUserActivity.this, "咨询已发起");
                                if (!id.isEmpty()) openChat(id, "user");
                            });
                        }
                        @Override public void onError(String message) {
                            runOnUiThread(() -> NativeUi.toast(UnifiedUserActivity.this, NativeUi.prettyError(message)));
                        }
                    });
                }).show();
    }

    private void loadConsultations() {
        status("正在读取咨询记录…");
        api.get("/api/v1/coach-consultations", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                runOnUiThread(() -> {
                    status("");
                    content.removeAllViews();
                    JSONArray items = data.optJSONArray("consultations");
                    if (items == null) items = data.optJSONArray("items");
                    if (items == null) items = new JSONArray();
                    if (items.length() == 0) {
                        cardWith("还没有咨询记录", "可以从「康养师咨询」选择一位康养师。");
                        return;
                    }
                    for (JSONObject c : arrayObjects(items)) {
                        String id = opt(c, "id");
                        LinearLayout body = cardWith(opt(c, "title", "康养咨询"), opt(c, "status", "进行中") + " · " + opt(c, "coach_name", ""));
                        com.google.android.material.button.MaterialButton open = NativeUi.ghostButton(UnifiedUserActivity.this, "进入会话");
                        open.setOnClickListener(v -> openChat(id, "user"));
                        body.addView(open);
                    }
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> error(message));
            }
        });
    }

    private void openChat(String id, String mode) {
        Intent intent = new Intent(this, ConsultationChatActivity.class);
        intent.putExtra("consultation_id", id);
        intent.putExtra("mode", mode);
        startActivity(intent);
    }

    // ---------------- Clinical ----------------
    private void showClinicalTools() {
        section("心理自评");
        LinearLayout body1 = cardWith("PHQ-9 情绪自评", "9 个问题，约 3 分钟；结果仅作日常参考。");
        com.google.android.material.button.MaterialButton phq = NativeUi.ghostButton(this, "开始 PHQ-9");
        phq.setOnClickListener(v -> showQuestionnaire("phq9"));
        body1.addView(phq);
        LinearLayout body2 = cardWith("GAD-7 焦虑自评", "7 个问题，约 2 分钟；结果仅作日常参考。");
        com.google.android.material.button.MaterialButton gad = NativeUi.ghostButton(this, "开始 GAD-7");
        gad.setOnClickListener(v -> showQuestionnaire("gad7"));
        body2.addView(gad);
        section("日常预防");
        com.google.android.material.button.MaterialButton preventive = NativeUi.primaryButton(this, "查看预防保健建议");
        preventive.setOnClickListener(v -> loadPreventive());
        content.addView(preventive);
    }

    private void showQuestionnaire(String type) {
        String[] questions = type.equals("phq9") ? new String[]{
                "做事时提不起劲或没有兴趣", "感到心情低落、沮丧或绝望", "入睡困难、睡不安稳或睡得过多",
                "感觉疲倦或没有活力", "食欲不振或吃得太多", "觉得自己很糟，或让家人失望",
                "注意力不集中，例如看东西、看电视时", "动作或说话缓慢，或烦躁不安、动来动去",
                "有不如死掉或伤害自己的念头"
        } : new String[]{
                "感到紧张、焦虑或急切", "不能停止或控制担忧", "对各种各样的事情担忧过多",
                "很难放松下来", "由于不安而无法静坐", "变得容易烦恼或急躁", "感到害怕，似乎将有可怕的事情发生"
        };
        ScrollView scroll = new ScrollView(this);
        LinearLayout form = NativeUi.column(this);
        form.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 8), NativeUi.dp(this, 18), NativeUi.dp(this, 8));
        List<android.widget.RadioGroup> groups = new ArrayList<>();
        for (int i = 0; i < questions.length; i++) {
            TextView q = NativeUi.text(this, (i + 1) + ". " + questions[i], 12, NativeUi.color(this, R.color.care_ink), false);
            q.setPadding(0, NativeUi.dp(this, 10), 0, NativeUi.dp(this, 4));
            form.addView(q);
            android.widget.RadioGroup group = new android.widget.RadioGroup(this);
            group.setOrientation(android.widget.RadioGroup.HORIZONTAL);
            String[] options = {"没有", "几天", "一半时间", "几乎每天"};
            for (int k = 0; k < options.length; k++) {
                android.widget.RadioButton rb = new android.widget.RadioButton(this);
                rb.setText(options[k]);
                rb.setTextSize(11);
                rb.setId(1000 + k);
                rb.setTag(k);
                group.addView(rb);
            }
            groups.add(group);
            form.addView(group);
        }
        scroll.addView(form);
        new AlertDialog.Builder(this).setTitle(type.equals("phq9") ? "PHQ-9 自评" : "GAD-7 自评").setView(scroll)
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .setPositiveButton(R.string.ujx_09cbc97ae2ac, (dialog, which) -> {
                    JSONArray answers = new JSONArray();
                    int score = 0;
                    for (android.widget.RadioGroup group : groups) {
                        int checked = group.getCheckedRadioButtonId();
                        int value = 0;
                        if (checked != -1) {
                            android.view.View v = group.findViewById(checked);
                            if (v instanceof android.widget.RadioButton) {
                                value = Integer.parseInt(String.valueOf(v.getTag()));
                            }
                        }
                        answers.put(value);
                        score += value;
                    }
                    JSONObject body = new JSONObject();
                    final int finalScore = score;
                    try {
                        body.put("answers", answers);
                    } catch (Exception ignored) {
                    }
                    api.post("/api/v1/clinical/mental/" + type, body, new ApiClient.JsonCallback() {
                        @Override public void onSuccess(JSONObject data) {
                            runOnUiThread(() -> {
                                int total = data.optInt("total_score", data.optInt("score", finalScore));
                                status("自评完成 · 总分 " + total + " · " + opt(data, "level", "risk_level", "severity"));
                                NativeUi.toast(UnifiedUserActivity.this, "自评已记录");
                            });
                        }
                        @Override public void onError(String message) {
                            runOnUiThread(() -> status(NativeUi.prettyError(message)));
                        }
                    });
                }).show();
    }

    private void loadPreventive() {
        status("正在读取预防建议…");
        api.get("/api/v1/clinical/preventive/recommendations", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                runOnUiThread(() -> {
                    status("");
                    content.removeAllViews();
                    JSONArray items = data.optJSONArray("recommendations");
                    if (items == null) items = data.optJSONArray("items");
                    if (items == null || items.length() == 0) {
                        cardWith("日常预防建议", "保持规律作息、适量活动、均衡饮食，按需安排体检。");
                        return;
                    }
                    for (JSONObject item : arrayObjects(items)) {
                        cardWith(opt(item, "title", "预防建议"), opt(item, "summary", "description"));
                    }
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> error(message));
            }
        });
    }

    // ---------------- History ----------------
    private void loadHistory() {
        status("正在读取问询…");
        api.getArray("/api/v1/conversations/me", new ApiClient.ArrayCallback() {
            @Override public void onSuccess(JSONArray data) {
                runOnUiThread(() -> {
                    status("");
                    content.removeAllViews();
                    List<JSONObject> list = arrayObjects(data);
                    if (list.isEmpty()) {
                        cardWith("还没有历史问询", "之后的康养问询记录会出现在这里。");
                        return;
                    }
                    for (JSONObject c : list) {
                        String cid = opt(c, "id", "conversation_id");
                        LinearLayout body = cardWith(opt(c, "title", "问询"), opt(c, "updated_at", "created_at"));
                        com.google.android.material.button.MaterialButton open = NativeUi.ghostButton(UnifiedUserActivity.this, "查看");
                        open.setOnClickListener(v -> {
                            Intent intent = new Intent(UnifiedUserActivity.this, MainActivity.class);
                            intent.putExtra("tab", 1);
                            startActivity(intent);
                        });
                        com.google.android.material.button.MaterialButton delete = NativeUi.ghostButton(UnifiedUserActivity.this, "删除");
                        delete.setOnClickListener(v -> deleteConversation(cid));
                        LinearLayout actions = NativeUi.row(UnifiedUserActivity.this);
                        actions.addView(open);
                        actions.addView(delete);
                        body.addView(actions);
                    }
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> error(message));
            }
        });
    }

    private void deleteConversation(String id) {
        if (id.isEmpty()) return;
        JSONObject body = new JSONObject();
        try {
            body.put("conversation_id", id);
        } catch (Exception ignored) {
        }
        api.post("/api/v1/conversations/delete", body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                runOnUiThread(() -> {
                    NativeUi.toast(UnifiedUserActivity.this, "问询已删除");
                    loadHistory();
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> NativeUi.toast(UnifiedUserActivity.this, NativeUi.prettyError(message)));
            }
        });
    }

    // ---------------- Consent / privacy ----------------
    private void showConsent() {
        content.removeAllViews();
        if ("privacy".equals(feature)) {
            section("我的数据");
            LinearLayout body = cardWith("导出我的数据", "导出一份不含 token 的数据副本。");
            com.google.android.material.button.MaterialButton export = NativeUi.ghostButton(this, "导出");
            export.setOnClickListener(v -> api.get("/api/v1/clinical/privacy/export", new ApiClient.JsonCallback() {
                @Override public void onSuccess(JSONObject data) {
                    runOnUiThread(() -> NativeUi.toast(UnifiedUserActivity.this, "数据已生成，可在服务端下载"));
                }
                @Override public void onError(String message) {
                    runOnUiThread(() -> NativeUi.toast(UnifiedUserActivity.this, NativeUi.prettyError(message)));
                }
            }));
            body.addView(export);
            LinearLayout danger = cardWith("删除我的数据", "仅删除临床业务数据，档案数据请在档案页单独管理。此操作不可撤销。");
            com.google.android.material.button.MaterialButton delete = NativeUi.ghostButton(this, "申请删除");
            delete.setOnClickListener(v -> new AlertDialog.Builder(this).setTitle(R.string.ujx_574e45d30faa)
                    .setMessage(R.string.ujx_1a017fcaca3c)
                    .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                    .setPositiveButton(R.string.ujx_b56d9ac6c5a0, (d, w) -> {
                        JSONObject bodyJson = new JSONObject();
                        try {
                            bodyJson.put("confirm_text", "确认删除");
                        } catch (Exception ignored) {
                        }
                        api.post("/api/v1/clinical/privacy/delete", bodyJson, new ApiClient.JsonCallback() {
                            @Override public void onSuccess(JSONObject data) {
                                runOnUiThread(() -> NativeUi.toast(UnifiedUserActivity.this, "删除申请已处理"));
                            }
                            @Override public void onError(String message) {
                                runOnUiThread(() -> NativeUi.toast(UnifiedUserActivity.this, NativeUi.prettyError(message)));
                            }
                        });
                    }).show());
            danger.addView(delete);
            return;
        }
        status("正在读取同意状态…");
        api.get("/api/v1/clinical/consent/status", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                runOnUiThread(() -> {
                    status("");
                    content.removeAllViews();
                    boolean accepted = data.optBoolean("accepted", false);
                    String version = data.optString("current_version", data.optString("version", "2026-11-v1"));
                    cardWith(accepted ? "已同意健康咨询知情同意书" : "还没有同意知情同意书",
                            "版本 " + version + (data.optString("accepted_at").isEmpty() ? "" : " · " + data.optString("accepted_at")));
                    if (accepted) {
                        com.google.android.material.button.MaterialButton revoke = NativeUi.ghostButton(UnifiedUserActivity.this, "撤回同意");
                        revoke.setOnClickListener(v -> postConsent("/api/v1/clinical/consent/revoke", new JSONObject(), "已撤回"));
                        content.addView(revoke);
                    } else {
                        JSONObject body = new JSONObject();
                        try {
                            body.put("consent_type", "health_consultation");
                            body.put("version", version);
                        } catch (Exception ignored) {
                        }
                        com.google.android.material.button.MaterialButton accept = NativeUi.primaryButton(UnifiedUserActivity.this, "我已阅读并同意");
                        accept.setOnClickListener(v -> postConsent("/api/v1/clinical/consent", body, "已记录同意"));
                        content.addView(accept);
                    }
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> error(message));
            }
        });
    }

    private void postConsent(String path, JSONObject body, String successText) {
        api.post(path, body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                runOnUiThread(() -> {
                    NativeUi.toast(UnifiedUserActivity.this, successText);
                    showConsent();
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> NativeUi.toast(UnifiedUserActivity.this, NativeUi.prettyError(message)));
            }
        });
    }

    // ---------------- Goals / tasks ----------------
    private void loadGoalsRoot() {
        status("正在读取家庭…");
        api.getArray("/api/v1/records/families", new ApiClient.ArrayCallback() {
            @Override public void onSuccess(JSONArray data) {
                runOnUiThread(() -> {
                    String memberId = "";
                    for (JSONObject family : arrayObjects(data)) {
                        JSONArray members = family.optJSONArray("members");
                        if (members != null) {
                            for (JSONObject member : arrayObjects(members)) {
                                if (member.optBoolean("is_default") || memberId.isEmpty()) memberId = opt(member, "id");
                            }
                        }
                        if (memberId.isEmpty()) memberId = opt(family, "default_member_id");
                    }
                    if (memberId.isEmpty()) {
                        error("没有找到默认家庭成员档案");
                        return;
                    }
                    loadGoals(memberId);
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> error(message));
            }
        });
    }

    private void loadGoals(String memberId) {
        api.getArray("/api/v1/records/members/" + memberId + "/goals", new ApiClient.ArrayCallback() {
            @Override public void onSuccess(JSONArray goals) {
                api.getArray("/api/v1/records/members/" + memberId + "/tasks", new ApiClient.ArrayCallback() {
                    @Override public void onSuccess(JSONArray tasks) {
                        runOnUiThread(() -> {
                            status("");
                            content.removeAllViews();
                            section("健康目标");
                            if (goals == null || goals.length() == 0) {
                                cardWith("还没有健康目标", "可以在记录中心或问询中建立目标。");
                            } else {
                                for (JSONObject goal : arrayObjects(goals)) {
                                    cardWith(opt(goal, "title", "健康目标"), opt(goal, "description", "status"));
                                }
                            }
                            section("今日任务");
                            if (tasks == null || tasks.length() == 0) {
                                cardWith("今天没有待办", "给自己留一点轻松的时间。");
                            } else {
                                for (JSONObject task : arrayObjects(tasks)) {
                                    String tid = opt(task, "id");
                                    LinearLayout body = cardWith(opt(task, "title", "任务"), opt(task, "status", "") + " " + opt(task, "due_at", "scheduled_at"));
                                    com.google.android.material.button.MaterialButton done = NativeUi.ghostButton(UnifiedUserActivity.this, "完成");
                                    done.setOnClickListener(v -> completeTask(tid, memberId));
                                    body.addView(done);
                                }
                            }
                        });
                    }
                    @Override public void onError(String message) {
                        runOnUiThread(() -> error(message));
                    }
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> error(message));
            }
        });
    }

    private void completeTask(String taskId, String memberId) {
        api.post("/api/v1/records/tasks/" + taskId + "/complete", new JSONObject(), new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                runOnUiThread(() -> {
                    NativeUi.toast(UnifiedUserActivity.this, "任务已完成");
                    loadGoals(memberId);
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> NativeUi.toast(UnifiedUserActivity.this, NativeUi.prettyError(message)));
            }
        });
    }

    // ---------------- Devices ----------------
    private void loadDevices() {
        status("正在读取设备…");
        api.getArray("/api/v1/devices", new ApiClient.ArrayCallback() {
            @Override public void onSuccess(JSONArray data) {
                runOnUiThread(() -> {
                    status("");
                    content.removeAllViews();
                    List<JSONObject> list = arrayObjects(data);
                    if (list.isEmpty()) {
                        cardWith("还没有连接设备", "连接手环后，步数、睡眠和心率会自动同步。");
                    } else {
                        for (JSONObject d : list) {
                            cardWith(opt(d, "name", "康养手环"), opt(d, "status", "已连接") + " · " + opt(d, "last_sync_at", ""));
                        }
                    }
                    com.google.android.material.button.MaterialButton pair = NativeUi.primaryButton(UnifiedUserActivity.this, "输入配对码连接");
                    pair.setOnClickListener(v -> pairDevice());
                    content.addView(pair);
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> error(message));
            }
        });
    }

    private void pairDevice() {
        EditText code = NativeUi.input(this, "请输入设备配对码", false);
        new AlertDialog.Builder(this).setTitle(R.string.ujx_09d5f9199c3d).setView(code)
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .setPositiveButton(R.string.ujx_7328deebb5bc, (d, w) -> {
                    String c = text(code);
                    if (c.isEmpty()) return;
                    JSONObject body = new JSONObject();
                    try {
                        body.put("pairing_code", c);
                    } catch (Exception ignored) {
                    }
                    api.post("/api/v1/devices/pair", body, new ApiClient.JsonCallback() {
                        @Override public void onSuccess(JSONObject data) {
                            runOnUiThread(() -> {
                                NativeUi.toast(UnifiedUserActivity.this, "设备已连接");
                                loadDevices();
                            });
                        }
                        @Override public void onError(String message) {
                            runOnUiThread(() -> NativeUi.toast(UnifiedUserActivity.this, NativeUi.prettyError(message)));
                        }
                    });
                }).show();
    }

    // ---------------- Invites ----------------
    private void loadInvites() {
        status("正在读取邀请…");
        api.getArray("/api/v1/invites", new ApiClient.ArrayCallback() {
            @Override public void onSuccess(JSONArray data) {
                runOnUiThread(() -> {
                    status("");
                    content.removeAllViews();
                    section("我的邀请");
                    List<JSONObject> list = arrayObjects(data);
                    if (list.isEmpty()) cardWith("还没有邀请", "邀请家人加入，一起照顾彼此。");
                    for (JSONObject invite : list) {
                        String code = opt(invite, "code");
                        String url = opt(invite, "share_url", "shareUrl");
                        LinearLayout body = cardWith("邀请码 " + code, "已用 " + invite.optInt("used_count") + " / " + invite.optInt("max_uses"));
                        com.google.android.material.button.MaterialButton copy = NativeUi.ghostButton(UnifiedUserActivity.this, "复制分享链接");
                        copy.setOnClickListener(v -> copy(url.isEmpty() ? code : url));
                        body.addView(copy);
                    }
                    com.google.android.material.button.MaterialButton create = NativeUi.primaryButton(UnifiedUserActivity.this, "创建家庭邀请");
                    create.setOnClickListener(v -> createInvite());
                    content.addView(create);
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> error(message));
            }
        });
    }

    private void createInvite() {
        EditText uses = NativeUi.input(this, "本次邀请人数（剩余名额内）", false);
        new AlertDialog.Builder(this).setTitle(R.string.ujx_b7daaf25b6bf).setView(uses)
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .setPositiveButton(R.string.ujx_fcbd0932929e, (d, w) -> {
                    int maxUses;
                    try {
                        maxUses = Integer.parseInt(text(uses));
                    } catch (Exception e) {
                        maxUses = 1;
                    }
                    JSONObject body = new JSONObject();
                    try {
                        body.put("invite_type", "family");
                        body.put("role", "user");
                        body.put("max_uses", Math.max(1, maxUses));
                        body.put("expires_days", 30);
                    } catch (Exception ignored) {
                    }
                    api.post("/api/v1/invites", body, new ApiClient.JsonCallback() {
                        @Override public void onSuccess(JSONObject data) {
                            runOnUiThread(() -> {
                                String url = opt(data, "share_url", "shareUrl");
                                copy(url);
                                NativeUi.toast(UnifiedUserActivity.this, "邀请已创建并复制");
                                loadInvites();
                            });
                        }
                        @Override public void onError(String message) {
                            runOnUiThread(() -> NativeUi.toast(UnifiedUserActivity.this, NativeUi.prettyError(message)));
                        }
                    });
                }).show();
    }

    private void copy(String text) {
        ClipboardManager manager = (ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE);
        if (manager != null) manager.setPrimaryClip(ClipData.newPlainText("灵动康养云", text));
        NativeUi.toast(this, "已复制：" + text);
    }

    private String text(EditText edit) {
        return edit.getText() == null ? "" : edit.getText().toString().trim();
    }
}
