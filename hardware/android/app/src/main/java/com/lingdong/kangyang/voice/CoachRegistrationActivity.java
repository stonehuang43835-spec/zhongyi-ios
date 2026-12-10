package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.os.Bundle;
import android.text.InputType;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.inputmethod.InputMethodManager;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;

import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.widget.NestedScrollView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONObject;

/**
 * 康养师注册（原生）：POST /api/v1/professional/register（无需 token）。
 * 注册成功后提示并使用邮箱回到康养师登录入口。
 */
public class CoachRegistrationActivity extends BaseActivity {
    private android.widget.EditText etUsername;
    private android.widget.EditText etEmail;
    private android.widget.EditText etPassword;
    private android.widget.EditText etConfirm;
    private android.widget.EditText etRealName;
    private android.widget.EditText etPhone;

    private TextView tvError;
    private LinearLayout progressRow;
    private MaterialButton btnRegister;
    private boolean loading = false;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        setContentView(buildRoot());
    }

    private View buildRoot() {
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setFitsSystemWindows(true);

        LinearLayout content = NativeUi.column(this);
        content.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 14),
                NativeUi.dp(this, 18), NativeUi.dp(this, 24));
        content.addView(buildHeader());
        content.addView(buildIntro());

        content.addView(NativeUi.sectionTitle(this, "注册信息"));
        etUsername = field(content, "用户名", "2–50 个字符", false);
        etUsername.setInputType(InputType.TYPE_CLASS_TEXT);

        etEmail = field(content, "邮箱", "用于登录康养师工作台", false);
        etEmail.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS);

        etPassword = field(content, "密码", "至少 6 位", false);
        etPassword.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_PASSWORD);

        etConfirm = field(content, "确认密码", "再输入一次密码", false);
        etConfirm.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_PASSWORD);

        etRealName = field(content, "真实姓名", "用户看到的康养师姓名", false);
        etRealName.setInputType(InputType.TYPE_CLASS_TEXT);

        etPhone = field(content, "手机号（选填）", "11 位手机号，便于联系", false);
        etPhone.setInputType(InputType.TYPE_CLASS_PHONE);

        tvError = NativeUi.text(this, "", 10,
                NativeUi.color(this, R.color.care_sos), false);
        tvError.setBackground(NativeUi.rounded(this,
                NativeUi.color(this, R.color.care_peach), 12));
        tvError.setPadding(NativeUi.dp(this, 10), NativeUi.dp(this, 8),
                NativeUi.dp(this, 10), NativeUi.dp(this, 8));
        tvError.setVisibility(View.GONE);
        LinearLayout.LayoutParams errorLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        errorLp.topMargin = NativeUi.dp(this, 12);
        tvError.setLayoutParams(errorLp);
        content.addView(tvError);

        progressRow = NativeUi.row(this);
        progressRow.setGravity(Gravity.CENTER);
        progressRow.setPadding(0, NativeUi.dp(this, 12), 0, 0);
        progressRow.setVisibility(View.GONE);
        ProgressBar progress = new ProgressBar(this, null,
                android.R.attr.progressBarStyleSmall);
        progress.setIndeterminateTintList(android.content.res.ColorStateList.valueOf(
                NativeUi.color(this, R.color.care_purple)));
        progressRow.addView(progress, new LinearLayout.LayoutParams(
                NativeUi.dp(this, 18), NativeUi.dp(this, 18)));
        TextView progressText = NativeUi.text(this, "正在创建康养师账号…", 10,
                NativeUi.color(this, R.color.care_sub), false);
        progressText.setPadding(NativeUi.dp(this, 8), 0, 0, 0);
        progressRow.addView(progressText);
        content.addView(progressRow);

        btnRegister = NativeUi.primaryButton(this, "注册康养师账号");
        LinearLayout.LayoutParams registerLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        registerLp.topMargin = NativeUi.dp(this, 14);
        btnRegister.setLayoutParams(registerLp);
        btnRegister.setOnClickListener(v -> submit());
        content.addView(btnRegister);

        TextView loginLink = NativeUi.text(this, "已有康养师账号？返回登录", 11,
                NativeUi.color(this, R.color.care_purple_deep), true);
        loginLink.setGravity(Gravity.CENTER);
        loginLink.setPadding(0, NativeUi.dp(this, 16), 0, 0);
        loginLink.setOnClickListener(v -> goLogin());
        content.addView(loginLink);

        TextView note = NativeUi.text(this,
                "注册成功后可登录工作台，继续完善擅长领域与认证材料。",
                9, NativeUi.color(this, R.color.care_muted), false);
        note.setGravity(Gravity.CENTER);
        note.setPadding(0, NativeUi.dp(this, 10), 0, 0);
        content.addView(note);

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
        titles.setPadding(NativeUi.dp(this, 12), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "COACH REGISTRATION"));
        TextView title = NativeUi.title(this, "康养师注册");
        title.setPadding(0, NativeUi.dp(this, 3), 0, 0);
        titles.addView(title);
        TextView subtitle = NativeUi.body(this, "创建账号，加入康养师工作台");
        subtitle.setPadding(0, NativeUi.dp(this, 3), 0, 0);
        titles.addView(subtitle);
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        return header;
    }

    private View buildIntro() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout row = NativeUi.row(this);
        row.setPadding(NativeUi.dp(this, 14), NativeUi.dp(this, 12),
                NativeUi.dp(this, 12), NativeUi.dp(this, 12));
        row.addView(NativeUi.iconCircle(this, R.drawable.ic_leaf,
                R.color.care_green, R.color.care_mint));
        LinearLayout text = NativeUi.column(this);
        text.setPadding(NativeUi.dp(this, 12), 0, 0, 0);
        text.addView(NativeUi.text(this, "用专业与耐心服务用户", 12,
                NativeUi.color(this, R.color.care_ink), true));
        TextView subtitle = NativeUi.body(this,
                "注册后使用邮箱登录；认证通过后，用户可以在康养师列表找到你。");
        subtitle.setPadding(0, NativeUi.dp(this, 3), 0, 0);
        text.addView(subtitle);
        row.addView(text, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        card.addView(row);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(this, 12);
        card.setLayoutParams(lp);
        return card;
    }

    private android.widget.EditText field(LinearLayout parent, String label,
                                          String hint, boolean multiline) {
        TextView labelView = NativeUi.text(this, label, 11,
                NativeUi.color(this, R.color.care_ink), true);
        labelView.setPadding(0, NativeUi.dp(this, 12), 0, 0);
        parent.addView(labelView);
        android.widget.EditText input = NativeUi.input(this, hint, multiline);
        parent.addView(input);
        return input;
    }

    private void submit() {
        if (loading) return;
        clearErrors();
        String username = text(etUsername);
        String email = text(etEmail);
        String password = text(etPassword);
        String confirm = text(etConfirm);
        String realName = text(etRealName);
        String phone = text(etPhone);

        if (username.length() < 2 || username.length() > 50) {
            etUsername.setError("用户名需为 2–50 个字符");
            etUsername.requestFocus();
            return;
        }
        if (!email.matches("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$")) {
            etEmail.setError("请输入正确的邮箱");
            etEmail.requestFocus();
            return;
        }
        if (password.length() < 6) {
            etPassword.setError("密码至少 6 位");
            etPassword.requestFocus();
            return;
        }
        if (!password.equals(confirm)) {
            etConfirm.setError("两次输入的密码不一致");
            etConfirm.requestFocus();
            return;
        }
        if (realName.length() < 2 || realName.length() > 50) {
            etRealName.setError("请填写 2–50 个字符的真实姓名");
            etRealName.requestFocus();
            return;
        }
        if (!phone.isEmpty() && !phone.matches("^1[3-9]\\d{9}$")) {
            etPhone.setError("请输入正确的 11 位手机号");
            etPhone.requestFocus();
            return;
        }

        JSONObject body = new JSONObject();
        try {
            body.put("username", username);
            body.put("email", email);
            body.put("password", password);
            body.put("real_name", realName);
            if (!phone.isEmpty()) body.put("phone", phone);
        } catch (Exception e) {
            showError("注册信息格式有误，请检查后重试");
            return;
        }

        hideKeyboard();
        setLoading(true);
        ApiClient.request(this, "POST", "/api/v1/professional/register", body,
                new ApiClient.JsonCallback() {
                    @Override
                    public void onSuccess(JSONObject data) {
                        setLoading(false);
                        showSuccess();
                    }

                    @Override
                    public void onError(String message) {
                        setLoading(false);
                        String friendly = friendlyError(message);
                        showError(friendly);
                        if (friendly.contains("邮箱")) {
                            etEmail.setError(friendly);
                            etEmail.requestFocus();
                        } else if (friendly.contains("用户名")) {
                            etUsername.setError(friendly);
                            etUsername.requestFocus();
                        }
                    }
                });
    }

    private void showSuccess() {
        new AlertDialog.Builder(this)
                .setTitle(R.string.ujx_4a1935bccfd3)
                .setMessage(R.string.ujx_078e14b7478c)
                .setCancelable(false)
                .setPositiveButton(R.string.ujx_6c01b0cfd0e4, (dialog, which) -> goLogin())
                .show();
    }

    private void setLoading(boolean value) {
        loading = value;
        progressRow.setVisibility(value ? View.VISIBLE : View.GONE);
        btnRegister.setEnabled(!value);
        btnRegister.setText(value ? "正在注册…" : "注册康养师账号");
        if (value) tvError.setVisibility(View.GONE);
    }

    private void showError(String message) {
        tvError.setText(message);
        tvError.setVisibility(View.VISIBLE);
    }

    private void clearErrors() {
        tvError.setVisibility(View.GONE);
        etUsername.setError(null);
        etEmail.setError(null);
        etPassword.setError(null);
        etConfirm.setError(null);
        etRealName.setError(null);
        etPhone.setError(null);
    }

    private String friendlyError(String message) {
        String text = sanitize(message);
        String lower = text.toLowerCase(java.util.Locale.ROOT);
        if (lower.contains("email_already_exists") || text.contains("邮箱已注册")) {
            return "该邮箱已注册，请直接登录";
        }
        if (lower.contains("username_already_exists") || text.contains("用户名已存在")) {
            return "用户名已被使用，请换一个";
        }
        if (text.contains("邮箱格式")) {
            return "邮箱格式不正确，请检查后重试";
        }
        if (text.contains("HTTP 400")) {
            return "注册信息有误，请检查各项内容";
        }
        if (text.contains("HTTP 422")) {
            return "注册信息格式不正确，请检查后重试";
        }
        return text;
    }

    private String sanitize(String message) {
        String text = NativeUi.prettyError(message);
        if (text == null) return "注册失败，请稍后重试";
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

    private String text(android.widget.EditText input) {
        if (input == null || input.getText() == null) return "";
        return input.getText().toString().trim();
    }

    private void hideKeyboard() {
        View focus = getCurrentFocus();
        if (focus == null) return;
        InputMethodManager imm = (InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
        if (imm != null) {
            imm.hideSoftInputFromWindow(focus.getWindowToken(), 0);
        }
    }

    private void goLogin() {
        Intent intent = new Intent(this, LoginActivity.class);
        intent.putExtra("role", "coach");
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
        startActivity(intent);
        finish();
    }
}
