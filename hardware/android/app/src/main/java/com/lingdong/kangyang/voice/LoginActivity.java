package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.os.Bundle;
import android.text.TextUtils;
import android.view.View;
import android.view.inputmethod.InputMethodManager;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;
import android.widget.Toast;

import androidx.appcompat.app.AppCompatActivity;
import androidx.appcompat.app.AppCompatDelegate;
import androidx.core.os.LocaleListCompat;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.textfield.TextInputEditText;
import com.google.android.material.textfield.TextInputLayout;

import org.json.JSONObject;

/** 原生登录页：手机号/邮箱 + 密码；旧账号兼容邮箱。 */
public class LoginActivity extends BaseActivity {
    private TextInputEditText etAccount;
    private TextInputEditText etPassword;
    private TextInputEditText etServer;
    private TextInputLayout accountLayout;
    private TextInputLayout passwordLayout;
    private LinearLayout serverRow;
    private MaterialButton btnLogin;
    private ProgressBar progress;
    private TextView tvError;
    private SessionStore sessionStore;
    private VoiceRobotClient client;
    private TextView roleUser;
    private TextView roleCoach;
    private String role = "user";

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        SessionStore languageStore = new SessionStore(this);
        if (!languageStore.language().isEmpty()) {
            AppLanguage.apply(this, languageStore.language());
        }
        setContentView(R.layout.activity_login);
        NativeUi.applyImePadding(findViewById(android.R.id.content));
        sessionStore = new SessionStore(this);
        client = new VoiceRobotClient();
        client.setBaseUrl(sessionStore.server());

        etAccount = findViewById(R.id.etAccount);
        etPassword = findViewById(R.id.etPassword);
        etServer = findViewById(R.id.etServer);
        accountLayout = findViewById(R.id.accountLayout);
        passwordLayout = findViewById(R.id.passwordLayout);
        serverRow = findViewById(R.id.serverRow);
        btnLogin = findViewById(R.id.btnLogin);
        progress = findViewById(R.id.loginProgress);
        tvError = findViewById(R.id.tvError);

        etAccount.setText(sessionStore.email());
        etServer.setText(sessionStore.server());
        roleUser = findViewById(R.id.roleUser);
        roleCoach = findViewById(R.id.roleCoach);
        roleUser.setOnClickListener(v -> setRole("user"));
        roleCoach.setOnClickListener(v -> setRole("coach"));
        if ("coach".equals(getIntent().getStringExtra("role"))) setRole("coach");

        findViewById(R.id.tvServerToggle).setOnClickListener(v -> {
            serverRow.setVisibility(serverRow.getVisibility() == View.VISIBLE ? View.GONE : View.VISIBLE);
            if (serverRow.getVisibility() == View.VISIBLE) etServer.requestFocus();
        });

        findViewById(R.id.btnLanguage).setOnClickListener(v -> showLanguageDialog());
        findViewById(R.id.tvRegisterHint).setOnClickListener(v -> {
            if ("coach".equals(role)) {
                startActivity(new Intent(LoginActivity.this, CoachRegistrationActivity.class));
            } else {
                startActivity(new Intent(LoginActivity.this, RegisterActivity.class));
            }
        });
        btnLogin.setOnClickListener(v -> doLogin());
        etPassword.setOnEditorActionListener((v, actionId, event) -> {
            doLogin();
            return true;
        });
    }

    private static final String[] LANGUAGE_CODES = {
            "zh-CN", "en", "th-TH", "vi-VN", "id-ID", "ms-MY", "fil-PH", "km-KH", "lo-LA", "my-MM"
    };
    private static final String[] LANGUAGE_LABELS = {
            "简体中文", "English", "ภาษาไทย", "Tiếng Việt",
            "Bahasa Indonesia", "Bahasa Melayu", "Filipino", "ភាសាខ្មែរ", "ພາສາລາວ", "မြန်မာ"
    };

    private void showLanguageDialog() {
        new androidx.appcompat.app.AlertDialog.Builder(this)
                .setTitle(R.string.login_language)
                .setItems(LANGUAGE_LABELS, (dialog, which) -> {
                    sessionStore.saveLanguage(LANGUAGE_CODES[which]);
                    AppLanguage.apply(LoginActivity.this, LANGUAGE_CODES[which]);
                    recreate();
                })
                .setNegativeButton(android.R.string.cancel, null)
                .show();
    }

    private void setRole(String value) {
        role = value;
        boolean coach = "coach".equals(value);
        roleUser.setBackgroundResource(coach ? R.drawable.bg_chip : R.drawable.bg_chip_selected);
        roleUser.setTextColor(getColor(coach ? R.color.care_sub : R.color.care_white));
        roleCoach.setBackgroundResource(coach ? R.drawable.bg_chip_selected : R.drawable.bg_chip);
        roleCoach.setTextColor(getColor(coach ? R.color.care_white : R.color.care_sub));
        accountLayout.setHint(coach ? "康养师邮箱" : "手机号 / 邮箱");
        TextView registerHint = findViewById(R.id.tvRegisterHint);
        registerHint.setVisibility(View.VISIBLE);
        registerHint.setText(coach ? "注册康养师" : "注册新账号");
    }

    private void doLogin() {
        String account = text(etAccount);
        String password = text(etPassword);
        String server = text(etServer);
        tvError.setVisibility(View.GONE);
        if (TextUtils.isEmpty(account)) {
            accountLayout.setError("请输入手机号或邮箱");
            etAccount.requestFocus();
            return;
        }
        if (TextUtils.isEmpty(password) || password.length() < 6) {
            passwordLayout.setError("密码至少 6 位");
            etPassword.requestFocus();
            return;
        }
        if (server.startsWith("http://") || server.startsWith("https://")) {
            client.setBaseUrl(server);
        } else {
            client.setBaseUrl("http://" + server);
        }
        hideKeyboard();
        setLoading(true);
        String finalAccount = account;
        if ("coach".equals(role)) {
            doCoachLogin(account, password);
            return;
        }
        client.login(account, password, new VoiceRobotClient.JsonCallback() {
            @Override
            public void onSuccess(org.json.JSONObject data) {
                runOnUiThread(() -> {
                    setLoading(false);
                    String token = data.optString("access_token", client.getToken());
                    String name = clean(data.optString("name", ""));
                    if (name.isEmpty()) {
                        name = data.optJSONObject("profile") != null
                                ? clean(data.optJSONObject("profile").optString("name", ""))
                                : "";
                    }
                    if (name.isEmpty()) name = finalAccount;
                    sessionStore.save(client.getBaseUrl(), finalAccount, token, name);
                    sessionStore.saveRefreshToken(data.optString("refresh_token", ""));
                    sessionStore.saveRole("user");
                    client.fetchPreferences(new VoiceRobotClient.JsonCallback() {
                        @Override public void onSuccess(JSONObject prefs) {
                            String code = prefs.optString("language", "");
                            if (!code.isEmpty()) {
                                sessionStore.saveLanguage(code);
                                AppLanguage.apply(LoginActivity.this, code);
                            }
                        }
                        @Override public void onError(String message) { }
                    });
                    // 登录响应不含用户名；异步拉取 /users/me 后再进入，失败也能先进入。
                    client.fetchMe(new VoiceRobotClient.JsonCallback() {
                        @Override public void onSuccess(org.json.JSONObject me) {
                            String real = clean(me.optString("real_name", ""));
                            if (real.isEmpty()) real = clean(me.optString("username", ""));
                            if (real.isEmpty()) real = clean(me.optString("phone", ""));
                            if (!real.isEmpty()) {
                                sessionStore.save(client.getBaseUrl(), finalAccount, token, real);
                                sessionStore.saveRefreshToken(data.optString("refresh_token", ""));
                            }
                            runOnUiThread(() -> startMain());
                        }
                        @Override public void onError(String message) {
                            runOnUiThread(() -> startMain());
                        }
                    });
                });
            }

            @Override
            public void onError(String message) {
                runOnUiThread(() -> {
                    setLoading(false);
                    showError(readableError(message));
                });
            }
        });
    }

    private void startMain() {
        ApiClient api = new ApiClient(this);
        api.get("/api/v1/onboarding/status", new ApiClient.JsonCallback() {
            @Override public void onSuccess(org.json.JSONObject data) {
                boolean completed = data.optBoolean("completed", data.optBoolean("onboarding_completed", true));
                sessionStore.saveMembership(
                        data.optString("member_id", ""),
                        data.optString("family_id", ""),
                        data.optString("family_name", ""));
                // 换新手机/重装后：登录成功即从云端恢复该账号已绑定的穿戴设备（MAC 绑账号）。
                RingDeviceRestore.restoreAfterLogin(LoginActivity.this);
                runOnUiThread(() -> {
                    startActivity(new Intent(LoginActivity.this,
                            completed ? MainActivity.class : OnboardingActivity.class));
                    finish();
                });
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> {
                    startActivity(new Intent(LoginActivity.this, MainActivity.class));
                    finish();
                });
            }
        });
    }

    private void doCoachLogin(String account, String password) {
        if (!account.contains("@")) {
            setLoading(false);
            showError("康养师登录目前使用邮箱账号，请输入邮箱");
            return;
        }
        org.json.JSONObject body = new org.json.JSONObject();
        try {
            body.put("email", account);
            body.put("password", password);
        } catch (Exception e) {
            setLoading(false);
            showError("登录信息格式有误");
            return;
        }
        ApiClient.request(this, "POST", "/api/v1/professional/login", body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(org.json.JSONObject data) {
                String token = data.optString("access_token", data.optString("token", ""));
                if (token.isEmpty()) {
                    setLoading(false);
                    showError("康养师登录失败：服务未返回登录凭证");
                    return;
                }
                sessionStore.save(client.getBaseUrl(), account, token, account);
                sessionStore.saveRole("coach");
                ApiClient api = new ApiClient(LoginActivity.this, token);
                api.get("/api/v1/professional/me", new ApiClient.JsonCallback() {
                    @Override public void onSuccess(org.json.JSONObject me) {
                        String name = me.optString("real_name", me.optString("username", account));
                        sessionStore.save(client.getBaseUrl(), account, token, name);
                        runOnUiThread(() -> {
                            startActivity(new Intent(LoginActivity.this, CoachMainActivity.class));
                            finish();
                        });
                    }
                    @Override public void onError(String message) {
                        runOnUiThread(() -> {
                            startActivity(new Intent(LoginActivity.this, CoachMainActivity.class));
                            finish();
                        });
                    }
                });
            }

            @Override public void onError(String message) {
                runOnUiThread(() -> {
                    setLoading(false);
                    showError(NativeUi.prettyError(message));
                });
            }
        });
    }

    private String readableError(String message) {
        if (message == null) return "登录失败，请稍后重试";
        if (message.contains("用户") && message.contains("不存在")) return "账号不存在，请先注册";
        if (message.contains("密码")) return "账号或密码不正确，请再试一次";
        if (message.contains("HTTP 401")) return "登录状态已失效，请重新登录";
        if (message.contains("HTTP 400")) return "登录信息有误，请检查手机号和密码";
        if (message.length() > 120) return "连接服务失败，请检查网络和服务地址";
        return message;
    }

    private void showError(String message) {
        tvError.setText(message);
        tvError.setVisibility(View.VISIBLE);
    }

    private void setLoading(boolean loading) {
        progress.setVisibility(loading ? View.VISIBLE : View.GONE);
        btnLogin.setEnabled(!loading);
        btnLogin.setText(loading ? "正在进入…" : "进入我的康养空间");
    }

    private String text(TextInputEditText view) {
        return view.getText() == null ? "" : view.getText().toString().trim();
    }

    private static String clean(String value) {
        if (value == null) return "";
        String text = value.trim();
        if (text.isEmpty() || "null".equalsIgnoreCase(text) || "undefined".equalsIgnoreCase(text)) return "";
        return text;
    }

    private void hideKeyboard() {
        View focus = getCurrentFocus();
        if (focus == null) return;
        InputMethodManager imm = (InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
        if (imm != null) imm.hideSoftInputFromWindow(focus.getWindowToken(), 0);
    }

}
