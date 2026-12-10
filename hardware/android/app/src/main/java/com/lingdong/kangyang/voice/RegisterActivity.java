package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.os.Bundle;
import android.text.TextUtils;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import androidx.appcompat.app.AppCompatActivity;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.textfield.TextInputEditText;
import com.google.android.material.textfield.TextInputLayout;

import org.json.JSONObject;

/** 原生注册页：手机号唯一、用户名可重名、家庭人数名额。 */
public class RegisterActivity extends BaseActivity {

    public static final String EXTRA_INVITE_CODE = "invite_code";
    public static final String EXTRA_REFERRAL_CODE = "referral_code";
    private String inviteCode = "";
    private String referralCode = "";
    private boolean familyInvite = false;
    private TextInputEditText etName, etPhone, etEmail, etPassword, etConfirm;
    private TextInputEditText etFamilyName, etFamilySize;
    private TextInputLayout nameLayout, phoneLayout, passwordLayout, confirmLayout, familyNameLayout, familySizeLayout;
    private LinearLayout familyFields;
    private TextView modePersonal, modeFamily, tvError;
    private MaterialButton btnRegister;
    private View progress;
    private boolean familyMode = false;
    private VoiceRobotClient client;
    private SessionStore sessionStore;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_register);
        sessionStore = new SessionStore(this);
        client = new VoiceRobotClient();
        client.setBaseUrl(sessionStore.server());

        etName = findViewById(R.id.etRegName);
        etPhone = findViewById(R.id.etRegPhone);
        etEmail = findViewById(R.id.etRegEmail);
        etPassword = findViewById(R.id.etRegPassword);
        etConfirm = findViewById(R.id.etRegConfirm);
        etFamilyName = findViewById(R.id.etRegFamilyName);
        etFamilySize = findViewById(R.id.etRegFamilySize);
        nameLayout = findViewById(R.id.regNameLayout);
        phoneLayout = findViewById(R.id.regPhoneLayout);
        passwordLayout = findViewById(R.id.regPasswordLayout);
        confirmLayout = findViewById(R.id.regConfirmLayout);
        familyNameLayout = findViewById(R.id.regFamilyNameLayout);
        familySizeLayout = findViewById(R.id.regFamilySizeLayout);
        familyFields = findViewById(R.id.familyFields);
        modePersonal = findViewById(R.id.modePersonal);
        modeFamily = findViewById(R.id.modeFamily);
        tvError = findViewById(R.id.tvRegisterError);
        String extraInvite = getIntent().getStringExtra(EXTRA_INVITE_CODE);
        if (extraInvite != null) inviteCode = extraInvite.trim().toUpperCase();
        if (!inviteCode.isEmpty()) {
            tvError.setTextColor(getResources().getColor(R.color.care_purple_deep));
            tvError.setText("已识别邀请码 " + inviteCode);
            tvError.setVisibility(View.VISIBLE);
            btnRegister = findViewById(R.id.btnRegister);
            tvError.setText("正在校验家庭邀请…");
            modePersonal.setVisibility(View.GONE);
            modeFamily.setVisibility(View.GONE);
            familyFields.setVisibility(View.GONE);
            btnRegister.setEnabled(false);
            new ApiClient(this).get("/api/v1/invites/validate?code=" + android.net.Uri.encode(inviteCode),
                    new ApiClient.JsonCallback() {
                        @Override public void onSuccess(JSONObject data) {
                            boolean family = "family".equals(data.optString("invite_type", ""));
                            familyInvite = family;
                            btnRegister.setEnabled(true);
                            if (family) {
                                modePersonal.setVisibility(View.GONE);
                                modeFamily.setVisibility(View.GONE);
                                familyFields.setVisibility(View.GONE);
                                String familyName = data.optString("family_name", "");
                                tvError.setText("将加入家庭：" + (familyName.isEmpty() ? "邀请家庭" : familyName)
                                        + "\n仅能以家庭成员身份加入，注册后等待家庭创建者审核，不可选择个人用户");
                            } else {
                                modePersonal.setVisibility(View.VISIBLE);
                                modeFamily.setVisibility(View.VISIBLE);
                                tvError.setText("邀请码有效：注册后直接生效，无需审核");
                            }
                        }

                        @Override public void onError(String message) {
                            btnRegister.setEnabled(true);
                            tvError.setText("已识别邀请码 " + inviteCode);
                        }
                    });
        }
        String extraReferral = getIntent().getStringExtra(EXTRA_REFERRAL_CODE);
        if (extraReferral != null) referralCode = extraReferral.trim().toUpperCase();
        if (!referralCode.isEmpty()) {
            tvError.setTextColor(getResources().getColor(R.color.care_purple_deep));
            tvError.setText("已识别推荐码 " + referralCode + "：注册成功可得 7 天试用；邀请人获得 10 积分");
            tvError.setVisibility(View.VISIBLE);
        }
        btnRegister = findViewById(R.id.btnRegister);
        progress = findViewById(R.id.registerProgress);

        findViewById(R.id.btnRegisterBack).setOnClickListener(v -> finish());
        findViewById(R.id.tvGoLogin).setOnClickListener(v -> finish());
        modePersonal.setOnClickListener(v -> setFamilyMode(false));
        modeFamily.setOnClickListener(v -> setFamilyMode(true));
        btnRegister.setOnClickListener(v -> submit());
    }

    private void setFamilyMode(boolean family) {
        familyMode = family;
        familyFields.setVisibility(family ? View.VISIBLE : View.GONE);
        modeFamily.setBackgroundResource(family ? R.drawable.bg_chip_selected : R.drawable.bg_chip);
        modeFamily.setTextColor(getColor(family ? R.color.care_white : R.color.care_sub));
        modePersonal.setBackgroundResource(family ? R.drawable.bg_chip : R.drawable.bg_chip_selected);
        modePersonal.setTextColor(getColor(family ? R.color.care_sub : R.color.care_white));
    }

    private void submit() {
        tvError.setVisibility(View.GONE);
        String name = text(etName);
        String phone = text(etPhone);
        String email = text(etEmail);
        String password = text(etPassword);
        String confirm = text(etConfirm);
        nameLayout.setError(null);
        phoneLayout.setError(null);
        passwordLayout.setError(null);
        confirmLayout.setError(null);
        familyNameLayout.setError(null);
        familySizeLayout.setError(null);

        if (name.length() < 2) {
            nameLayout.setError("用户名至少 2 个字符");
            return;
        }
        if (!phone.matches("^1[3-9]\\d{9}$")) {
            phoneLayout.setError("请输入正确的 11 位手机号");
            return;
        }
        if (password.length() < 6) {
            passwordLayout.setError("密码至少 6 位");
            return;
        }
        if (!password.equals(confirm)) {
            confirmLayout.setError("两次密码不一致");
            return;
        }
        int familySize = 0;
        String familyName = text(etFamilyName);
        if (familyMode) {
            if (familyName.isEmpty()) familyName = "我的家庭";
            try {
                familySize = Integer.parseInt(text(etFamilySize));
            } catch (Exception e) {
                familySize = 0;
            }
            if (familySize < 2 || familySize > 20) {
                familySizeLayout.setError("家庭人数需为 2–20 人");
                return;
            }
        }

        JSONObject payload = new JSONObject();
        try {
            payload.put("username", name);
            payload.put("phone", phone);
            if (!email.isEmpty()) payload.put("email", email);
            payload.put("password", password);
            payload.put("role", "patient");
            if (!inviteCode.isEmpty()) payload.put("invite_code", inviteCode);
            if (!referralCode.isEmpty()) payload.put("referral_code", referralCode);
            payload.put("creation_mode", familyMode ? "family" : "personal");
            if (familyMode) {
                payload.put("family_name", familyName);
                payload.put("family_size", familySize);
            }
        } catch (Exception e) {
            showError("提交信息格式有误");
            return;
        }

        setLoading(true);
        String finalPassword = password;
        String finalPhone = phone;
        String finalName = name;
        client.register(payload, new VoiceRobotClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                // 注册成功后直接登录，减少一次输入。
                client.login(finalPhone, finalPassword, new VoiceRobotClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject login) {
                        String token = login.optString("access_token", client.getToken());
                        sessionStore.save(client.getBaseUrl(), finalPhone, token, finalName);
                        client.fetchMe(new VoiceRobotClient.JsonCallback() {
                            @Override public void onSuccess(JSONObject me) {
                                String real = me.optString("real_name", "");
                                if (real.isEmpty()) real = me.optString("username", "");
                                if (!real.isEmpty()) sessionStore.save(client.getBaseUrl(), finalPhone, token, real);
                                runOnUiThread(RegisterActivity.this::goMain);
                            }
                            @Override public void onError(String message) {
                                runOnUiThread(RegisterActivity.this::goMain);
                            }
                        });
                    }
                    @Override public void onError(String message) {
                        runOnUiThread(() -> {
                            setLoading(false);
                            showError("注册成功，但自动登录失败，请返回登录页手动登录");
                        });
                    }
                });
            }

            @Override public void onError(String message) {
                runOnUiThread(() -> {
                    setLoading(false);
                    showError(readableError(message));
                });
            }
        });
    }

    private void goMain() {
        new SessionStore(this).saveRole("user");
        android.widget.Toast.makeText(this,
                familyInvite ? "注册成功，已提交加入家庭申请，等待创建者审核（7天试用已生效）"
                        : "注册成功，已获得 7 天试用",
                android.widget.Toast.LENGTH_LONG).show();
        if (familyInvite) new SessionStore(this).setFamilyApprovalPending(true);
        // 与登录一致：新账号必须立即进入资料向导，不能先进首页再补。
        if (!familyInvite) {
            new ApiClient(this).get("/api/v1/onboarding/status", new ApiClient.JsonCallback() {
                @Override public void onSuccess(JSONObject data) {
                    boolean completed = data.optBoolean("completed", data.optBoolean("onboarding_completed", true));
                    runOnUiThread(() -> openAfterRegister(completed));
                }
                @Override public void onError(String message) {
                    runOnUiThread(() -> openAfterRegister(false));
                }
            });
            return;
        }
        openAfterRegister(true);
    }

    private void openAfterRegister(boolean onboardingCompleted) {
        Intent next = new Intent(this, onboardingCompleted ? MainActivity.class : OnboardingActivity.class);
        next.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
        startActivity(next);
        finish();
    }

    private String readableError(String message) {
        if (message == null) return "注册失败，请稍后重试";
        if (message.contains("手机号已注册") || message.contains("PHONE_ALREADY_EXISTS")) return "这个手机号已经注册过了，可以直接登录";
        if (message.contains("邮箱已注册")) return "这个邮箱已经注册过了，可以不填邮箱";
        if (message.contains("用户名")) return "用户名格式不符合要求";
        if (message.contains("HTTP 400")) return "注册信息有误，请检查后重试";
        if (message.length() > 120) return "连接服务失败，请检查网络后重试";
        return message;
    }

    private void showError(String message) {
        tvError.setText(message);
        tvError.setVisibility(View.VISIBLE);
        Toast.makeText(this, message, Toast.LENGTH_SHORT).show();
    }

    private void setLoading(boolean loading) {
        progress.setVisibility(loading ? View.VISIBLE : View.GONE);
        btnRegister.setEnabled(!loading);
        btnRegister.setText(loading ? "正在创建…" : "注册并完善资料");
    }

    private String text(TextInputEditText view) {
        return view.getText() == null ? "" : view.getText().toString().trim();
    }
}
