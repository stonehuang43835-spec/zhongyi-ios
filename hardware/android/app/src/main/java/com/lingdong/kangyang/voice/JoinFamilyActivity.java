package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.graphics.Color;
import android.os.Bundle;
import android.text.InputType;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;

import org.json.JSONObject;

/** 登录用户通过邀请链接加入家庭：填写个人信息 → 兑换邀请码 → 加入完成。 */
public class JoinFamilyActivity extends BaseActivity {

    public static final String EXTRA_CODE = "invite_code";

    private String code = "";
    private EditText nameInput;
    private EditText birthInput;
    private EditText phoneInput;
    private TextView familyInfo;
    private MaterialButton submit;
    private String relation = "other";
    private String gender = "unknown";
    private boolean submitting;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        code = getIntent().getStringExtra(EXTRA_CODE);
        if (code != null) code = code.trim().toUpperCase();
        buildUi();
        if (new SessionStore(this).token().trim().isEmpty()) {
            startActivity(new Intent(this, LoginActivity.class));
            finish();
            return;
        }
        validateCode();
    }

    private void buildUi() {
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(NativeUi.dp(this, 20), NativeUi.dp(this, 28), NativeUi.dp(this, 20), NativeUi.dp(this, 32));
        root.addView(NativeUi.eyebrow(this, "FAMILY INVITE"));
        root.addView(NativeUi.title(this, "申请加入康养家庭"));
        root.addView(NativeUi.body(this, "填写个人信息并提交申请；家庭创建者审核通过后即可加入，档案自动归入家庭空间。"));

        com.google.android.material.card.MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(NativeUi.dp(this, 16), NativeUi.dp(this, 14), NativeUi.dp(this, 16), NativeUi.dp(this, 16));
        card.addView(body);

        familyInfo = NativeUi.body(this, "正在读取邀请信息…");
        body.addView(familyInfo);

        nameInput = NativeUi.input(this, "姓名（必填）", false);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(this, 12);
        body.addView(nameInput, lp);

        body.addView(section("与邀请家庭的关系"));
        body.addView(chips(new String[]{"本人", "配偶", "子女", "父母", "其他"},
                new String[]{"self", "spouse", "child", "parent", "other"}, "relation", "other"));

        body.addView(section("性别"));
        body.addView(chips(new String[]{"男", "女", "其他", "未知"},
                new String[]{"male", "female", "other", "unknown"}, "gender", "unknown"));

        birthInput = NativeUi.input(this, "生日（可选，如 1990-01-01）", false);
        birthInput.setInputType(InputType.TYPE_CLASS_DATETIME);
        body.addView(birthInput, topLp(10));

        phoneInput = NativeUi.input(this, "手机号（可选）", false);
        phoneInput.setInputType(InputType.TYPE_CLASS_PHONE);
        body.addView(phoneInput, topLp(10));

        submit = NativeUi.primaryButton(this, "提交加入申请");
        body.addView(submit, topLp(16));
        submit.setOnClickListener(v -> submit());

        MaterialButton back = NativeUi.ghostButton(this, "暂不加入，返回");
        back.setOnClickListener(v -> finish());
        body.addView(back, topLp(8));

        root.addView(card, topLp(16));
        setContentView(NativeUi.scroll(this, root));
    }

    private View section(String text) {
        TextView view = NativeUi.text(this, text, 12, NativeUi.color(this, R.color.care_sub), true);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(this, 14);
        view.setLayoutParams(lp);
        return view;
    }

    private LinearLayout.LayoutParams topLp(int dp) {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(this, dp);
        return lp;
    }

    private LinearLayout chips(String[] labels, String[] values, String kind, String initial) {
        LinearLayout row = NativeUi.row(this);
        for (int i = 0; i < labels.length && i < values.length; i++) {
            final String value = values[i];
            final MaterialButton button = NativeUi.ghostButton(this, labels[i]);
            button.setTextSize(11);
            button.setCornerRadius(NativeUi.dp(this, 18));
            if (value.equals(initial)) {
                button.setBackgroundTintList(android.content.res.ColorStateList.valueOf(
                        NativeUi.color(this, R.color.care_purple)));
                button.setTextColor(Color.WHITE);
            }
            button.setOnClickListener(v -> {
                if ("relation".equals(kind)) relation = value;
                else gender = value;
                for (int j = 0; j < row.getChildCount(); j++) {
                    MaterialButton child = (MaterialButton) row.getChildAt(j);
                    boolean active = values[j].equals(value);
                    child.setBackgroundTintList(android.content.res.ColorStateList.valueOf(
                            NativeUi.color(this, active ? R.color.care_purple : R.color.care_lavender)));
                    child.setTextColor(active ? Color.WHITE : NativeUi.color(this, R.color.care_purple_deep));
                }
            });
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
            lp.rightMargin = NativeUi.dp(this, 6);
            row.addView(button, lp);
        }
        return row;
    }

    private void validateCode() {
        if (code == null || code.isEmpty()) {
            familyInfo.setText("邀请码缺失，请重新打开邀请链接。");
            return;
        }
        new ApiClient(this).get("/api/v1/invites/validate?code=" + code, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONObject target = data;
                if (data != null && data.optJSONObject("Data") != null) target = data.optJSONObject("Data");
                String familyName = target == null ? "" : target.optString("family_name", "");
                String status = target == null ? "" : target.optString("status", "");
                familyInfo.setText("邀请码：" + code + (familyName.isEmpty() ? "" : " · 家庭：" + familyName)
                        + (status.isEmpty() ? "" : " · " + status));
            }

            @Override public void onError(String message) {
                familyInfo.setText("邀请码校验失败：" + NativeUi.prettyError(message));
            }
        });
    }

    private void submit() {
        if (submitting) return;
        String name = nameInput.getText().toString().trim();
        if (name.isEmpty()) {
            NativeUi.toast(this, "请填写姓名");
            return;
        }
        submitting = true;
        submit.setEnabled(false);
        submit.setText("正在提交申请…");
        JSONObject payload = new JSONObject();
        try {
            payload.put("display_name", name);
            payload.put("relation", relation);
            payload.put("gender", gender);
            String birth = birthInput.getText().toString().trim();
            if (!birth.isEmpty()) payload.put("birth_date", birth);
            String phone = phoneInput.getText().toString().trim();
            if (!phone.isEmpty()) payload.put("phone", phone);
        } catch (Exception ignored) {
        }
        new ApiClient(this).post("/api/v1/invites/" + code + "/redeem", payload, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                String status = data == null ? "" : data.optString("status", "");
                boolean pending = data != null && (data.optBoolean("pending", false) || "pending".equals(status));
                if (pending) {
                    new androidx.appcompat.app.AlertDialog.Builder(JoinFamilyActivity.this)
                            .setTitle("申请已提交")
                            .setMessage("已提交加入「" + code + "」家庭的申请，等待家庭创建者审核。"
                                    + "审核通过后你会收到通知，并自动出现在家庭档案中。")
                            .setPositiveButton("知道了", (d, w) -> {
                                startActivity(new Intent(JoinFamilyActivity.this, MainActivity.class)
                                        .putExtra("tab", 2));
                                finish();
                            })
                            .show();
                    return;
                }
                NativeUi.toast(JoinFamilyActivity.this, "已加入家庭");
                Intent intent = new Intent(JoinFamilyActivity.this, MainActivity.class);
                intent.putExtra("tab", 2);
                intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
                startActivity(intent);
                finish();
            }

            @Override public void onError(String message) {
                submitting = false;
                submit.setEnabled(true);
                submit.setText("提交加入申请");
                NativeUi.toast(JoinFamilyActivity.this, "加入失败：" + NativeUi.prettyError(message));
            }
        });
    }
}
