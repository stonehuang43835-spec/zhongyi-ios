package com.lingdong.kangyang.voice;

import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.Locale;

/** 家庭创建者：审核家庭成员加入申请。 */
public class FamilyJoinRequestsActivity extends BaseActivity {
    private LinearLayout contentHost;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), dp(24));

        LinearLayout header = NativeUi.row(this);
        FrameLayout back = new FrameLayout(this);
        back.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 21));
        back.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(dp(20), dp(20), Gravity.CENTER));
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(dp(42), dp(42)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(12), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "FAMILY APPROVAL"));
        titles.addView(NativeUi.title(this, "加入申请审核"));
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        root.addView(NativeUi.body(this, "家庭创建者审核通过后，申请人才能加入家庭并查看家庭档案。通过/拒绝结果会通知申请人。"));
        contentHost = NativeUi.column(this);
        LinearLayout.LayoutParams hostLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        hostLp.topMargin = dp(12);
        root.addView(contentHost, hostLp);
        setContentView(NativeUi.scroll(this, root));
        load();
    }

    private void load() {
        contentHost.removeAllViews();
        contentHost.addView(NativeUi.body(FamilyJoinRequestsActivity.this, "正在读取申请…"));
        new ApiClient(this).get("/api/v1/invites/requests", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                contentHost.removeAllViews();
                JSONArray items = data == null ? null : data.optJSONArray("items");
                if (items == null || items.length() == 0) {
                    contentHost.addView(NativeUi.body(FamilyJoinRequestsActivity.this, "暂无待审核的加入申请。"));
                    return;
                }
                for (int i = 0; i < items.length(); i++) {
                    JSONObject item = items.optJSONObject(i);
                    if (item != null) contentHost.addView(buildCard(item), cardLp());
                }
            }

            @Override public void onError(String message) {
                contentHost.removeAllViews();
                contentHost.addView(NativeUi.body(FamilyJoinRequestsActivity.this, "读取失败：" + NativeUi.prettyError(message)));
            }
        });
    }

    private MaterialCardView buildCard(JSONObject item) {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(14), dp(16), dp(16));
        String name = item.optString("display_name", "家人");
        body.addView(NativeUi.text(this, name, 15,
                NativeUi.color(this, R.color.care_ink), true));
        String family = item.optString("family_name", "");
        String relation = relationLabel(item.optString("relation", ""));
        String gender = genderLabel(item.optString("gender", ""));
        StringBuilder meta = new StringBuilder();
        if (!family.isEmpty()) meta.append(family).append(" · ");
        if (!relation.isEmpty()) meta.append(relation).append(" · ");
        if (!gender.isEmpty()) meta.append(gender).append(" · ");
        String phone = item.optString("phone", "");
        if (!phone.isEmpty()) meta.append(phone);
        if (meta.length() > 3) meta.setLength(meta.length() - 3);
        if (meta.length() > 0) {
            body.addView(NativeUi.body(this, meta.toString()));
        }
        String createdAt = item.optString("created_at", "");
        if (!createdAt.isEmpty()) {
            body.addView(NativeUi.text(this, "申请时间：" + WearableFreshness.formatIso(createdAt),
                    9, NativeUi.color(this, R.color.care_muted), false));
        }
        LinearLayout actions = NativeUi.row(this);
        LinearLayout.LayoutParams actionsLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        actionsLp.topMargin = dp(10);
        MaterialButton reject = NativeUi.ghostButton(this, "拒绝");
        MaterialButton approve = NativeUi.primaryButton(this, "同意加入");
        LinearLayout.LayoutParams lp1 = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        lp1.rightMargin = dp(6);
        actions.addView(reject, lp1);
        actions.addView(approve, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        body.addView(actions, actionsLp);
        String requestId = item.optString("request_id", "");
        reject.setOnClickListener(v -> review(requestId, false, reject, approve));
        approve.setOnClickListener(v -> review(requestId, true, reject, approve));
        card.addView(body);
        return card;
    }

    private void review(String requestId, boolean approve, MaterialButton reject, MaterialButton agree) {
        reject.setEnabled(false);
        agree.setEnabled(false);
        agree.setText(approve ? "处理中…" : agree.getText());
        JSONObject payload = new JSONObject();
        try {
            payload.put("approve", approve);
            payload.put("note", approve ? "欢迎加入" : "");
        } catch (Exception ignored) {
        }
        new ApiClient(this).post("/api/v1/invites/requests/" + requestId + "/review", payload,
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        NativeUi.toast(FamilyJoinRequestsActivity.this,
                                data == null || data.optString("message", "").isEmpty()
                                        ? (approve ? "已通过" : "已拒绝")
                                        : data.optString("message"));
                        load();
                    }

                    @Override public void onError(String message) {
                        reject.setEnabled(true);
                        agree.setEnabled(true);
                        NativeUi.toast(FamilyJoinRequestsActivity.this, NativeUi.prettyError(message));
                    }
                });
    }

    private String relationLabel(String value) {
        switch (value == null ? "" : value) {
            case "self": return "本人";
            case "spouse": return "配偶";
            case "child": return "子女";
            case "parent": return "父母";
            case "other": return "家人";
            default: return value == null ? "" : value;
        }
    }

    private String genderLabel(String value) {
        switch (value == null ? "" : value) {
            case "male": return "男";
            case "female": return "女";
            default: return "";
        }
    }

    private LinearLayout.LayoutParams cardLp() {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = dp(10);
        return lp;
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
