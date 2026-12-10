package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.provider.Settings;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONObject;

/** X5 隐私与授权：状态可见 + 一键撤回/恢复（定位、语音、健康咨询）。 */
public class PrivacyActivity extends BaseActivity {
    private LinearLayout statusBox;
    private TextView status;
    private boolean locationEnabled;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), dp(28));

        LinearLayout header = NativeUi.row(this);
        header.setGravity(Gravity.CENTER_VERTICAL);
        MaterialButton back = NativeUi.ghostButton(this, "返回");
        back.setOnClickListener(v -> finish());
        header.addView(back);
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(10), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "PRIVACY"));
        titles.addView(NativeUi.title(this, "隐私与授权"));
        header.addView(titles, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        root.addView(NativeUi.body(this,
                "这里可以看到哪些数据在采集，也可以随时撤回；撤回后立即停止对应功能。"));
        status = NativeUi.body(this, "正在读取…");
        status.setPadding(0, dp(8), 0, dp(6));
        root.addView(status);

        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(12), dp(16), dp(12));
        statusBox = NativeUi.column(this);
        body.addView(statusBox);
        card.addView(body);
        root.addView(card);

        MaterialButton mic = NativeUi.ghostButton(this, "打开系统设置管理麦克风权限");
        mic.setOnClickListener(v -> openSystemSettings());
        LinearLayout.LayoutParams micLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        micLp.topMargin = dp(12);
        root.addView(mic, micLp);

        setContentView(NativeUi.scroll(this, root));
        load();
    }

    private void openSystemSettings() {
        try {
            Intent intent = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.parse("package:" + getPackageName()));
            startActivity(intent);
        } catch (Throwable exc) {
            NativeUi.toast(this, "请在系统设置里关闭麦克风权限");
        }
    }

    private void load() {
        new ApiClient(this).get("/api/v1/privacy/status", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONObject page = data == null ? null : data.optJSONObject("Data");
                if (page == null) page = data;
                if (page == null) {
                    status.setText("状态读取失败，稍后再试。");
                    return;
                }
                JSONObject location = page.optJSONObject("location");
                locationEnabled = location != null && location.optBoolean("enabled", false);
                status.setText("定位采集：" + (locationEnabled ? "已开启" : "已关闭"));
                render(page);
            }

            @Override public void onError(String message) {
                status.setText("状态读取失败：" + NativeUi.prettyError(message));
            }
        });
    }

    private void render(JSONObject page) {
        statusBox.removeAllViews();
        JSONObject location = page.optJSONObject("location");
        boolean enabled = location != null && location.optBoolean("enabled", false);
        statusBox.addView(row("外出定位", enabled ? "已开启：按设置上报位置" : "已关闭：不上报、不提醒",
                enabled ? "关闭定位" : "重新开启",
                () -> action(enabled ? "withdraw" : "grant", "location")));
        statusBox.addView(NativeUi.divider(this));
        statusBox.addView(row("语音与健康咨询", "已记录同意；可随时撤回", "撤回授权",
                () -> action("withdraw", "health_consultation")));
        statusBox.addView(NativeUi.divider(this));
        TextView hint = NativeUi.text(this,
                "麦克风权限由手机系统控制；关闭后唤醒词也会停止，可在上方按钮里修改。", 9,
                NativeUi.color(this, R.color.care_muted), false);
        hint.setPadding(0, dp(6), 0, 0);
        statusBox.addView(hint);
    }

    private LinearLayout row(String title, String subtitle, String action, Runnable onClick) {
        LinearLayout row = NativeUi.row(this);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setPadding(0, dp(8), 0, dp(8));
        LinearLayout texts = NativeUi.column(this);
        texts.addView(NativeUi.text(this, title, 12, NativeUi.color(this, R.color.care_ink), true));
        texts.addView(NativeUi.text(this, subtitle, 9, NativeUi.color(this, R.color.care_sub), false));
        row.addView(texts, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        MaterialButton button = NativeUi.ghostButton(this, action);
        button.setOnClickListener(v -> onClick.run());
        row.addView(button);
        return row;
    }

    private void action(String mode, String kind) {
        JSONObject body = new JSONObject();
        try {
            String memberId = new SessionStore(this).memberId();
            if (memberId != null && !memberId.isEmpty()) body.put("member_id", memberId);
            body.put("kind", kind);
        } catch (Exception ignored) {
        }
        new ApiClient(this).post("/api/v1/privacy/" + mode, body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONObject page = data == null ? null : data.optJSONObject("Data");
                if (page == null) page = data;
                NativeUi.toast(PrivacyActivity.this,
                        "withdraw".equals(mode) ? "已撤回，立即生效" : "已重新开启");
                if (page != null) {
                    JSONObject location = page.optJSONObject("location");
                    locationEnabled = location != null && location.optBoolean("enabled", false);
                    status.setText("定位采集：" + (locationEnabled ? "已开启" : "已关闭"));
                    render(page);
                } else {
                    load();
                }
            }

            @Override public void onError(String message) {
                status.setText("操作失败：" + NativeUi.prettyError(message));
            }
        });
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
