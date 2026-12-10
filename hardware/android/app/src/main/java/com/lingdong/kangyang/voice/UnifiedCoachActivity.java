package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;

/** 康养师工作台：原生数据、咨询、工单、资料与退出。 */
public class UnifiedCoachActivity extends BaseActivity {
    private String feature = "dashboard";
    private ApiClient api;
    private LinearLayout content;
    private TextView pageStatus;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        feature = getIntent().getStringExtra("feature");
        if (feature == null) feature = "dashboard";
        api = new ApiClient(this);
        NativeUi.statusBar(this, true);
        setContentView(shell());
        load();
    }

    private LinearLayout shell() {
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 12), NativeUi.dp(this, 18), NativeUi.dp(this, 20));
        LinearLayout header = NativeUi.row(this);
        TextView back = NativeUi.text(this, "‹", 34, NativeUi.color(this, R.color.care_ink), true);
        back.setGravity(Gravity.CENTER);
        back.setOnClickListener(v -> {
            if ("dashboard".equals(feature)) finish();
            else {
                feature = "dashboard";
                load();
            }
        });
        header.addView(back, new LinearLayout.LayoutParams(NativeUi.dp(this, 40), NativeUi.dp(this, 44)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(NativeUi.dp(this, 8), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "COACH CARE"));
        titles.addView(NativeUi.title(this, title()));
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        root.addView(header);
        pageStatus = NativeUi.body(this, "");
        pageStatus.setPadding(0, NativeUi.dp(this, 4), 0, 0);
        root.addView(pageStatus);
        content = NativeUi.column(this);
        ScrollView scroll = new ScrollView(this);
        scroll.setFillViewport(true);
        scroll.addView(content);
        root.addView(scroll, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        return root;
    }

    private String title() {
        switch (feature) {
            case "consultations": return "咨询列表";
            case "escalations": return "升级工单";
            case "profile": return "康养师资料";
            default: return "康养师工作台";
        }
    }

    private void load() {
        content.removeAllViews();
        pageStatus.setText("");
        switch (feature) {
            case "consultations": loadConsultations(); break;
            case "escalations": loadEscalations(); break;
            case "profile": loadProfile(); break;
            default: loadDashboard(); break;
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

    private void card(String title, String subtitle, String featureToOpen) {
        com.google.android.material.card.MaterialCardView card = NativeUi.card(this);
        LinearLayout row = NativeUi.row(this);
        row.setPadding(NativeUi.dp(this, 14), NativeUi.dp(this, 13), NativeUi.dp(this, 14), NativeUi.dp(this, 13));
        LinearLayout text = NativeUi.column(this);
        text.addView(NativeUi.text(this, title, 13, NativeUi.color(this, R.color.care_ink), true));
        TextView sub = NativeUi.body(this, subtitle);
        sub.setPadding(0, NativeUi.dp(this, 3), 0, 0);
        text.addView(sub);
        row.addView(text, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        row.addView(NativeUi.icon(this, R.drawable.ic_chevron, R.color.care_muted),
                new LinearLayout.LayoutParams(NativeUi.dp(this, 15), NativeUi.dp(this, 15)));
        card.addView(row);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = NativeUi.dp(this, 8);
        content.addView(card, lp);
        card.setOnClickListener(v -> {
            feature = featureToOpen;
            load();
        });
    }

    private void loadDashboard() {
        status("正在读取工作台…");
        SessionStore store = new SessionStore(this);
        com.google.android.material.card.MaterialCardView hero = NativeUi.card(this);
        LinearLayout heroBody = NativeUi.column(this);
        heroBody.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 18), NativeUi.dp(this, 18), NativeUi.dp(this, 18));
        heroBody.addView(NativeUi.eyebrow(this, "WELCOME BACK"));
        heroBody.addView(NativeUi.title(this, store.displayName()));
        heroBody.addView(NativeUi.body(this, "康养师 · 在线接住每一份需要"));
        hero.addView(heroBody);
        content.addView(hero);

        content.addView(NativeUi.sectionTitle(this, "我的工作"));
        card("咨询列表", "查看用户咨询、进入会话与给出建议", "consultations");
        card("升级工单", "紧急、危机与转人工跟进", "escalations");
        card("康养师资料", "擅长方向、简介与认证状态", "profile");
        com.google.android.material.button.MaterialButton logout = NativeUi.ghostButton(this, "退出康养师账号");
        logout.setOnClickListener(v -> new AlertDialog.Builder(this).setTitle(R.string.ujx_4836f60681fb)
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .setPositiveButton(R.string.ujx_feecb1e6adec, (d, w) -> {
                    RingSessionGuard.onLogout(this);
                        new SessionStore(this).clear();
                    Intent intent = new Intent(this, LoginActivity.class);
                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
                    startActivity(intent);
                    finish();
                }).show());
        content.addView(logout);

        api.get("/api/v1/clinical/escalations/stats", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                runOnUiThread(() -> {
                    status("");
                    content.addView(NativeUi.sectionTitle(UnifiedCoachActivity.this, "今日提醒"));
                    TextView text = NativeUi.body(UnifiedCoachActivity.this,
                            "待处理工单：" + data.optInt("open", data.optInt("open_count", 0))
                                    + " · 进行中：" + data.optInt("in_progress", data.optInt("in_progress_count", 0)));
                    content.addView(text);
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> status(""));
            }
        });
    }

    private void loadConsultations() {
        status("正在读取咨询…");
        api.get("/api/v1/professional/consultations", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                runOnUiThread(() -> {
                    status("");
                    content.removeAllViews();
                    JSONArray items = data.optJSONArray("consultations");
                    if (items == null) items = data.optJSONArray("items");
                    if (items == null || items.length() == 0) {
                        content.addView(NativeUi.body(UnifiedCoachActivity.this, "暂时没有待接咨询。"));
                        return;
                    }
                    for (int i = 0; i < items.length(); i++) {
                        JSONObject item = items.optJSONObject(i);
                        if (item == null) continue;
                        String id = item.optString("id", "");
                        String title = item.optString("title", "康养咨询");
                        String question = item.optString("question", "");
                        com.google.android.material.card.MaterialCardView card = NativeUi.card(UnifiedCoachActivity.this);
                        LinearLayout body = NativeUi.column(UnifiedCoachActivity.this);
                        body.setPadding(NativeUi.dp(UnifiedCoachActivity.this, 16), NativeUi.dp(UnifiedCoachActivity.this, 14), NativeUi.dp(UnifiedCoachActivity.this, 16), NativeUi.dp(UnifiedCoachActivity.this, 14));
                        body.addView(NativeUi.text(UnifiedCoachActivity.this, title, 14, NativeUi.color(UnifiedCoachActivity.this, R.color.care_ink), true));
                        body.addView(NativeUi.body(UnifiedCoachActivity.this, item.optString("status", "进行中") + " · " + question));
                        com.google.android.material.button.MaterialButton open = NativeUi.softButton(UnifiedCoachActivity.this, "进入会话");
                        open.setOnClickListener(v -> {
                            Intent intent = new Intent(UnifiedCoachActivity.this, ConsultationChatActivity.class);
                            intent.putExtra("mode", "coach");
                            intent.putExtra("consultation_id", id);
                            startActivity(intent);
                        });
                        body.addView(open);
                        card.addView(body);
                        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                        lp.bottomMargin = NativeUi.dp(UnifiedCoachActivity.this, 8);
                        content.addView(card, lp);
                    }
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> error(message));
            }
        });
    }

    private void loadEscalations() {
        status("正在读取工单…");
        api.get("/api/v1/clinical/escalations", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                runOnUiThread(() -> {
                    status("");
                    content.removeAllViews();
                    JSONArray items = data.optJSONArray("items");
                    if (items == null) items = data.optJSONArray("escalations");
                    if (items == null || items.length() == 0) {
                        content.addView(NativeUi.body(UnifiedCoachActivity.this, "当前没有升级工单。"));
                        return;
                    }
                    for (int i = 0; i < items.length(); i++) {
                        JSONObject item = items.optJSONObject(i);
                        if (item == null) continue;
                        String id = item.optString("id", "");
                        com.google.android.material.card.MaterialCardView card = NativeUi.card(UnifiedCoachActivity.this);
                        LinearLayout body = NativeUi.column(UnifiedCoachActivity.this);
                        body.setPadding(NativeUi.dp(UnifiedCoachActivity.this, 16), NativeUi.dp(UnifiedCoachActivity.this, 14), NativeUi.dp(UnifiedCoachActivity.this, 16), NativeUi.dp(UnifiedCoachActivity.this, 14));
                        body.addView(NativeUi.text(UnifiedCoachActivity.this, item.optString("level", "urgent").toUpperCase() + " · " + item.optString("status", "open"), 10, NativeUi.color(UnifiedCoachActivity.this, R.color.care_sos), true));
                        body.addView(NativeUi.text(UnifiedCoachActivity.this, item.optString("reason", "用户求助"), 13, NativeUi.color(UnifiedCoachActivity.this, R.color.care_ink), true));
                        body.addView(NativeUi.body(UnifiedCoachActivity.this, item.optString("contact", "")));
                        com.google.android.material.button.MaterialButton take = NativeUi.softButton(UnifiedCoachActivity.this, "接手 / 更新状态");
                        take.setOnClickListener(v -> updateEscalation(id));
                        body.addView(take);
                        card.addView(body);
                        content.addView(card);
                    }
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> error(message));
            }
        });
    }

    private void updateEscalation(String id) {
        String[] statuses = {"in_progress", "closed"};
        new AlertDialog.Builder(this).setTitle(R.string.ujx_8ff88fa5d1a9)
                .setItems(statuses, (dialog, which) -> {
                    JSONObject body = new JSONObject();
                    try {
                        body.put("status", statuses[which]);
                    } catch (Exception ignored) {
                    }
                    api.patch("/api/v1/clinical/escalations/" + id, body, new ApiClient.JsonCallback() {
                        @Override public void onSuccess(JSONObject data) {
                            runOnUiThread(() -> {
                                NativeUi.toast(UnifiedCoachActivity.this, "工单状态已更新");
                                loadEscalations();
                            });
                        }
                        @Override public void onError(String message) {
                            runOnUiThread(() -> NativeUi.toast(UnifiedCoachActivity.this, NativeUi.prettyError(message)));
                        }
                    });
                }).show();
    }

    private void loadProfile() {
        status("正在读取资料…");
        api.get("/api/v1/professional/profile", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                runOnUiThread(() -> {
                    status("");
                    content.removeAllViews();
                    String name = data.optString("real_name", "");
                    String intro = data.optString("introduction", "");
                    String statusValue = data.optString("status", "draft");
                    content.addView(NativeUi.sectionTitle(UnifiedCoachActivity.this, "认证状态"));
                    content.addView(NativeUi.text(UnifiedCoachActivity.this, statusValue, 13, NativeUi.color(UnifiedCoachActivity.this, R.color.care_purple), true));
                    EditText realName = NativeUi.input(UnifiedCoachActivity.this, "真实姓名", false);
                    realName.setText(name);
                    EditText specialties = NativeUi.input(UnifiedCoachActivity.this, "擅长方向，用逗号分隔", false);
                    JSONArray sp = data.optJSONArray("specialties");
                    if (sp != null) {
                        StringBuilder sb = new StringBuilder();
                        for (int i = 0; i < sp.length(); i++) {
                            if (i > 0) sb.append("，");
                            sb.append(sp.optString(i));
                        }
                        specialties.setText(sb.toString());
                    }
                    EditText introduction = NativeUi.input(UnifiedCoachActivity.this, "个人简介", true);
                    introduction.setText(intro);
                    content.addView(realName);
                    content.addView(specialties);
                    content.addView(introduction);
                    com.google.android.material.button.MaterialButton save = NativeUi.primaryButton(UnifiedCoachActivity.this, "保存资料");
                    save.setOnClickListener(v -> saveProfile(realName, specialties, introduction));
                    content.addView(save);
                    com.google.android.material.button.MaterialButton submit = NativeUi.ghostButton(UnifiedCoachActivity.this, "提交认证审核");
                    submit.setOnClickListener(v -> api.post("/api/v1/professional/profile/submit", new JSONObject(), new ApiClient.JsonCallback() {
                        @Override public void onSuccess(JSONObject result) {
                            runOnUiThread(() -> {
                                NativeUi.toast(UnifiedCoachActivity.this, "已提交认证");
                                load();
                            });
                        }
                        @Override public void onError(String message) {
                            runOnUiThread(() -> NativeUi.toast(UnifiedCoachActivity.this, NativeUi.prettyError(message)));
                        }
                    }));
                    content.addView(submit);
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> error(message));
            }
        });
    }

    private void saveProfile(EditText realName, EditText specialties, EditText introduction) {
        JSONObject body = new JSONObject();
        try {
            body.put("real_name", realName.getText().toString().trim());
            body.put("introduction", introduction.getText().toString().trim());
            JSONArray array = new JSONArray();
            for (String item : specialties.getText().toString().split("[,，]")) {
                if (!item.trim().isEmpty()) array.put(item.trim());
            }
            body.put("specialties", array);
        } catch (Exception ignored) {
        }
        api.patch("/api/v1/professional/profile", body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                runOnUiThread(() -> {
                    NativeUi.toast(UnifiedCoachActivity.this, "资料已保存");
                    load();
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> NativeUi.toast(UnifiedCoachActivity.this, NativeUi.prettyError(message)));
            }
        });
    }
}
