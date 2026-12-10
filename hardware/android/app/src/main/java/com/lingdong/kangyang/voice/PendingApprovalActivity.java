package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;

import org.json.JSONArray;
import org.json.JSONObject;

/** 家庭邀请申请人等待创建者审核：审核通过前不允许使用首页功能。 */
public class PendingApprovalActivity extends BaseActivity {
    private final Handler handler = new Handler(Looper.getMainLooper());
    private TextView familyNameView;
    private TextView statusView;
    private MaterialButton refreshButton;
    private boolean checking;
    private boolean finished;
    private final Runnable poll = new Runnable() {
        @Override public void run() {
            if (finished) return;
            checkStatus();
            handler.postDelayed(this, 5000);
        }
    };

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(22), dp(24), dp(22), dp(24));
        root.setGravity(Gravity.CENTER_HORIZONTAL);

        FrameLayout icon = new FrameLayout(this);
        icon.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_lavender), 46));
        icon.addView(NativeUi.icon(this, R.drawable.ic_bell, R.color.care_purple),
                new FrameLayout.LayoutParams(dp(34), dp(34), Gravity.CENTER));
        root.addView(icon, new LinearLayout.LayoutParams(dp(92), dp(92)));
        root.addView(NativeUi.eyebrow(this, "FAMILY REVIEW"));
        root.addView(NativeUi.title(this, "等待家庭审核"));
        LinearLayout.LayoutParams subLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        subLp.topMargin = dp(8);
        TextView sub = NativeUi.body(this,
                "你通过家庭邀请注册，加入申请已提交。家庭创建者审核通过前，首页功能暂不可用；审核结果会自动检测。");
        sub.setGravity(Gravity.CENTER);
        root.addView(sub, subLp);

        com.google.android.material.card.MaterialCardView card = NativeUi.card(this);
        LinearLayout cardBody = NativeUi.column(this);
        cardBody.setPadding(dp(18), dp(18), dp(18), dp(18));
        cardBody.setGravity(Gravity.CENTER_HORIZONTAL);
        cardBody.addView(NativeUi.text(this, "申请家庭", 10,
                NativeUi.color(this, R.color.care_sub), false));
        familyNameView = NativeUi.text(this, "家庭", 20,
                NativeUi.color(this, R.color.care_purple_deep), true);
        cardBody.addView(familyNameView);
        statusView = NativeUi.body(this, "状态：等待家庭创建者审核");
        statusView.setGravity(Gravity.CENTER);
        cardBody.addView(statusView);
        refreshButton = NativeUi.primaryButton(this, "刷新审核状态");
        refreshButton.setOnClickListener(v -> checkStatus());
        LinearLayout.LayoutParams refreshLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        refreshLp.topMargin = dp(12);
        cardBody.addView(refreshButton, refreshLp);
        card.addView(cardBody);
        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.topMargin = dp(20);
        root.addView(card, cardLp);

        MaterialButton logout = NativeUi.ghostButton(this, "退出登录");
        logout.setOnClickListener(v -> logout());
        LinearLayout.LayoutParams logoutLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        logoutLp.topMargin = dp(12);
        root.addView(logout, logoutLp);
        root.addView(NativeUi.text(this, "审核通过后会自动进入首页；也可稍后重新打开 App 查看。",
                9, NativeUi.color(this, R.color.care_muted), false));
        setContentView(NativeUi.scroll(this, root));
        RealtimeNotifyService.start(this);
        checkStatus();
    }

    @Override
    protected void onResume() {
        super.onResume();
        handler.removeCallbacks(poll);
        handler.post(poll);
    }

    @Override
    protected void onPause() {
        super.onPause();
        handler.removeCallbacks(poll);
    }

    private void checkStatus() {
        if (checking || finished) return;
        checking = true;
        if (refreshButton != null) refreshButton.setEnabled(false);
        new ApiClient(this).get("/api/v1/invites/my-requests", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                checking = false;
                if (refreshButton != null) refreshButton.setEnabled(true);
                if (finished) return;
                JSONArray items = data == null ? null : data.optJSONArray("items");
                if (items == null || items.length() == 0) {
                    // 没有家庭申请记录：放行到首页
                    goHome();
                    return;
                }
                JSONObject latest = items.optJSONObject(0);
                String status = latest == null ? "" : latest.optString("status", "");
                String family = latest == null ? "" : latest.optString("family_name", "家庭");
                if (!family.isEmpty()) familyNameView.setText(family);
                if ("approved".equals(status) || "joined".equals(status)) {
                    statusView.setText("状态：审核已通过，正在进入首页…");
                    new SessionStore(PendingApprovalActivity.this).setFamilyApprovalPending(false);
                    goHome();
                } else if ("rejected".equals(status)) {
                    statusView.setText("状态：申请未通过，请联系家庭创建者或退出登录");
                    refreshButton.setText("重新检查");
                    handler.removeCallbacks(poll);
                } else {
                    statusView.setText("状态：等待家庭创建者审核");
                }
            }

            @Override public void onError(String message) {
                checking = false;
                if (refreshButton != null) refreshButton.setEnabled(true);
                statusView.setText("状态查询失败：" + NativeUi.prettyError(message));
            }
        });
    }

    private void goHome() {
        if (finished) return;
        finished = true;
        handler.removeCallbacksAndMessages(null);
        Intent home = new Intent(this, MainActivity.class);
        home.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
        startActivity(home);
        finish();
    }

    private void logout() {
        finished = true;
        handler.removeCallbacksAndMessages(null);
        RealtimeNotifyService.stop(this);
        RingSessionGuard.onLogout(this);
                        new SessionStore(this).clear();
        Intent login = new Intent(this, LoginActivity.class);
        login.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
        startActivity(login);
        finish();
    }

    @Override
    protected void onDestroy() {
        finished = true;
        handler.removeCallbacksAndMessages(null);
        super.onDestroy();
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
