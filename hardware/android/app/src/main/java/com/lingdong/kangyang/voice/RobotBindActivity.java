package com.lingdong.kangyang.voice;

import android.app.AlertDialog;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.activity.result.ActivityResultLauncher;
import androidx.core.content.ContextCompat;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;
import com.journeyapps.barcodescanner.ScanContract;
import com.journeyapps.barcodescanner.ScanOptions;

import org.json.JSONArray;
import org.json.JSONObject;

/**
 * 我的 → 灵动机器人：扫 ESP 屏幕二维码 → 确认家庭/模式 → 等设备点同意。
 */
public class RobotBindActivity extends BaseActivity {
    private ApiClient api;
    private LinearLayout content;
    private MaterialButton scanButton;
    private final ActivityResultLauncher<ScanOptions> qrScanLauncher =
            registerForActivityResult(new ScanContract(), result -> {
                if (result.getContents() != null && !result.getContents().trim().isEmpty()) {
                    handleQrText(result.getContents());
                }
            });
    private final Handler handler = new Handler(Looper.getMainLooper());
    private String sessionId = "";
    private String pendingDeviceId = "";
    private int pollCount = 0;

    private final Runnable pollRunnable = new Runnable() {
        @Override public void run() {
            if (sessionId == null || sessionId.isEmpty()) return;
            if (++pollCount > 75) {
                renderWaiting("等待设备确认超时，请确认灵动机器人屏幕已点“同意”。", true);
                return;
            }
            api.get("/api/v1/xiaozhi/pair/status?session_id=" + Uri.encode(sessionId),
                    new ApiClient.JsonCallback() {
                        @Override public void onSuccess(JSONObject data) {
                            String status = data.optString("status", "");
                            if ("approved".equals(status)) {
                                renderResult(true, "绑定成功",
                                        pendingDeviceId + " 已绑定到当前账号");
                                loadBindings();
                                return;
                            }
                            if ("rejected".equals(status)) {
                                renderResult(false, "设备已拒绝",
                                        "灵动机器人屏幕上选择了“拒绝”，未绑定。");
                                return;
                            }
                            if ("expired".equals(status)) {
                                renderResult(false, "绑定已过期",
                                        "二维码/请求已过期，请重新扫描设备二维码。");
                                return;
                            }
                            renderWaiting("已通知灵动机器人，请在设备屏幕上点“同意”。", false);
                            handler.postDelayed(pollRunnable, 1000);
                        }

                        @Override public void onError(String message) {
                            handler.postDelayed(pollRunnable, 1000);
                        }
                    });
        }
    };

    @Override protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        api = new ApiClient(this);

        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(color(R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), 0);
        root.addView(buildHeader());
        content = NativeUi.column(this);
        content.setPadding(0, dp(12), 0, dp(24));
        root.addView(NativeUi.scroll(this, content));
        setContentView(root);
        loadBindings();
    }

    @Override protected void onDestroy() {
        handler.removeCallbacksAndMessages(null);
        super.onDestroy();
    }

    private LinearLayout buildHeader() {
        LinearLayout header = NativeUi.row(this);
        header.setGravity(Gravity.CENTER_VERTICAL);
        MaterialButton back = NativeUi.ghostButton(this, "返回");
        back.setOnClickListener(v -> finish());
        header.addView(back);
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(10), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "LINGDONG ROBOT"));
        titles.addView(NativeUi.title(this, "灵动机器人"));
        header.addView(titles, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        return header;
    }

    private LinearLayout cardBody(int padding) {
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(padding), dp(padding), dp(padding), dp(padding));
        return body;
    }

    /**
     * 「灵动语音设备」：为 ESP 语音设备生成 6 位配对码。
     *
     * 入口按要求从「我的 → 设备与数据 → 小智语音设备」搬到这里
     * （我的 → 灵动机器人 → 灵动语音设备），与扫码绑定放在同一页，
     * 用户不用再跨两个页面找。
     */
    private MaterialCardView buildVoiceDeviceCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(18);
        body.addView(NativeUi.sectionTitle(this, "灵动语音设备"));
        TextView desc = NativeUi.body(this,
                "为灵动语音设备（ESP 康养终端）生成 6 位配对码，"
                + "在设备屏幕的设备绑定页输入即可绑定到当前家庭。");
        desc.setPadding(0, dp(6), 0, 0);
        body.addView(desc);
        MaterialButton button = NativeUi.primaryButton(this, "生成配对码");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        button.setLayoutParams(lp);
        button.setOnClickListener(v -> {
            SessionStore session = new SessionStore(this);
            Intent intent = new Intent(this, XiaozhiBindActivity.class);
            intent.putExtra("member_id", session.memberId());
            intent.putExtra("member_name", session.displayName());
            startActivity(intent);
        });
        body.addView(button);
        card.addView(body);
        return card;
    }

    private void renderLoading(String text) {
        content.removeAllViews();
        TextView view = NativeUi.body(this, text);
        view.setPadding(0, dp(30), 0, 0);
        content.addView(view);
    }

    private void renderError(String message) {
        content.removeAllViews();
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(18);
        body.addView(NativeUi.text(this, "读取失败", 16, color(R.color.care_ink), true));
        TextView detail = NativeUi.body(this, NativeUi.prettyError(message));
        detail.setPadding(0, dp(6), 0, 0);
        body.addView(detail);
        MaterialButton retry = NativeUi.primaryButton(this, "重新加载");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        retry.setLayoutParams(lp);
        retry.setOnClickListener(v -> loadBindings());
        body.addView(retry);
        card.addView(body);
        content.addView(card);
        // 配对码入口不依赖「已绑定机器人」接口：接口挂了也要能生成配对码，
        // 否则后端 5xx 时用户连绑定设备的入口都没有。
        content.addView(buildVoiceDeviceCard());
    }

    private void loadBindings() {
        renderLoading("正在读取已绑定的灵动机器人…");
        api.get("/api/v1/xiaozhi/bindings", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONArray items = data.optJSONArray("items");
                content.removeAllViews();
                MaterialCardView intro = NativeUi.card(RobotBindActivity.this);
                LinearLayout body = cardBody(18);
                body.addView(NativeUi.sectionTitle(RobotBindActivity.this, "我的灵动机器人"));
                TextView hint = NativeUi.body(RobotBindActivity.this,
                        "手机扫描灵动机器人屏幕上的二维码；家庭创建者扫码后，设备支持全家成员语音沟通；"
                        + "其他成员扫码则为个人模式。");
                hint.setPadding(0, dp(5), 0, 0);
                body.addView(hint);
                scanButton = NativeUi.primaryButton(RobotBindActivity.this, "扫码绑定灵动机器人");
                LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                        ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                lp.topMargin = dp(12);
                scanButton.setLayoutParams(lp);
                scanButton.setOnClickListener(v -> startQrScan());
                body.addView(scanButton);
                intro.addView(body);
                content.addView(intro);

                content.addView(buildVoiceDeviceCard());

                if (items == null || items.length() == 0) {
                    TextView empty = NativeUi.body(RobotBindActivity.this, "还没有绑定灵动机器人。");
                    empty.setPadding(0, dp(16), 0, 0);
                    content.addView(empty);
                    return;
                }
                for (int i = 0; i < items.length(); i++) {
                    JSONObject item = items.optJSONObject(i);
                    if (item == null) continue;
                    content.addView(buildBindingCard(item));
                }
            }

            @Override public void onError(String message) {
                renderError(message);
            }
        });
    }

    private ViewGroup buildBindingCard(JSONObject item) {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);
        String address = item.optString("device_address", item.optString("device_id", ""));
        String name = item.optString("device_name", "灵动机器人");
        String family = item.optString("family_name", "");
        String modeLabel = item.optString("mode_label", "");
        body.addView(NativeUi.text(this, name, 15, color(R.color.care_ink), true));
        TextView addr = NativeUi.body(this, "地址：" + address);
        addr.setPadding(0, dp(4), 0, 0);
        body.addView(addr);
        TextView mode = NativeUi.body(this,
                (family.isEmpty() ? "" : "家庭：" + family + "  ·  ") + "模式：" + modeLabel);
        mode.setPadding(0, dp(2), 0, 0);
        body.addView(mode);
        MaterialButton unbind = NativeUi.ghostButton(this, "解绑");
        unbind.setOnClickListener(v -> confirmUnbind(address));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(8);
        unbind.setLayoutParams(lp);
        body.addView(unbind);
        card.addView(body);
        return card;
    }

    private void confirmUnbind(String address) {
        new AlertDialog.Builder(this)
                .setTitle("解绑灵动机器人")
                .setMessage("确定要解绑 " + address + " 吗？")
                .setNegativeButton("取消", null)
                .setPositiveButton("解绑", (d, w) -> api.delete(
                        "/api/v1/xiaozhi/bindings/" + Uri.encode(address),
                        new ApiClient.JsonCallback() {
                            @Override public void onSuccess(JSONObject data) {
                                NativeUi.toast(RobotBindActivity.this, "已解绑");
                                loadBindings();
                            }
                            @Override public void onError(String message) {
                                NativeUi.toast(RobotBindActivity.this, NativeUi.prettyError(message));
                            }
                        }))
                .show();
    }

    private void startQrScan() {
        ScanOptions options = new ScanOptions();
        options.setDesiredBarcodeFormats(ScanOptions.QR_CODE);
        options.setPrompt("将灵动机器人屏幕上的二维码放入框内");
        options.setBeepEnabled(false);
        options.setBarcodeImageEnabled(false);
        options.setOrientationLocked(false);
        qrScanLauncher.launch(options);
    }

    private void handleQrText(String text) {
        String deviceId = parseDeviceId(text);
        if (deviceId.isEmpty()) {
            NativeUi.toast(this, "二维码不是灵动机器人绑定码");
            return;
        }
        requestBind(deviceId);
    }

    private static String parseDeviceId(String qr) {
        String value = qr == null ? "" : qr.trim();
        try {
            JSONObject json = new JSONObject(value);
            String id = json.optString("device_id", "");
            if (!id.isEmpty()) return id;
        } catch (Exception ignored) {
        }
        // 兼容纯 MAC/设备地址二维码
        if (value.matches("(?i)[0-9a-f]{2}(:[0-9a-f]{2}){5}")) return value.toLowerCase();
        if (value.matches("(?i)[0-9a-f]{12}")) {
            StringBuilder sb = new StringBuilder();
            for (int i = 0; i < 12; i += 2) {
                if (i > 0) sb.append(':');
                sb.append(value, i, i + 2);
            }
            return sb.toString().toLowerCase();
        }
        return "";
    }

    private void requestBind(String deviceId) {
        pendingDeviceId = deviceId;
        JSONObject body = new JSONObject();
        try {
            body.put("device_id", deviceId);
            body.put("qr", "");
        } catch (Exception ignored) {
        }
        renderLoading("正在生成绑定确认…");
        api.post("/api/v1/xiaozhi/pair/scan", body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                sessionId = data.optString("session_id", "");
                String address = data.optString("device_address", deviceId.toUpperCase());
                String family = data.optString("family_name", "");
                String member = data.optString("member_name", "");
                String modeLabel = data.optString("mode_label", "");
                String message = "你要绑定的灵动机器人地址是 " + address + "。\n\n"
                        + (family.isEmpty() ? "" : "家庭：" + family + "\n")
                        + (member.isEmpty() ? "" : "发起人：" + member + "\n")
                        + "模式：" + modeLabel + "\n\n"
                        + "确认后请在灵动机器人屏幕上点“同意”。";
                new AlertDialog.Builder(RobotBindActivity.this)
                        .setTitle("确认绑定信息")
                        .setMessage(message)
                        .setNegativeButton("取消", null)
                        .setPositiveButton("确认绑定", (d, w) -> {
                            pollCount = 0;
                            renderWaiting("已通知灵动机器人，请在设备屏幕上点“同意”。", false);
                            handler.postDelayed(pollRunnable, 800);
                        })
                        .show();
            }

            @Override public void onError(String message) {
                renderResult(false, "绑定请求失败", NativeUi.prettyError(message));
            }
        });
    }

    private void renderWaiting(String text, boolean failed) {
        content.removeAllViews();
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(18);
        body.addView(NativeUi.text(this, failed ? "等待失败" : "等待设备确认",
                17, color(R.color.care_ink), true));
        TextView detail = NativeUi.body(this, text);
        detail.setPadding(0, dp(8), 0, 0);
        body.addView(detail);
        MaterialButton retry = NativeUi.ghostButton(this, "重新扫码");
        retry.setOnClickListener(v -> startQrScan());
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        retry.setLayoutParams(lp);
        body.addView(retry);
        card.addView(body);
        content.addView(card);
    }

    private void renderResult(boolean success, String title, String detailText) {
        content.removeAllViews();
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(18);
        body.addView(NativeUi.text(this, title, 18,
                color(success ? R.color.care_green : R.color.care_sos), true));
        TextView detail = NativeUi.body(this, detailText);
        detail.setPadding(0, dp(8), 0, 0);
        body.addView(detail);
        MaterialButton done = NativeUi.primaryButton(this, success ? "完成" : "重新扫码");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        done.setLayoutParams(lp);
        done.setOnClickListener(v -> {
            if (success) loadBindings(); else startQrScan();
        });
        body.addView(done);
        card.addView(body);
        content.addView(card);
    }

    private int dp(float value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }

    private int color(int resId) {
        return ContextCompat.getColor(this, resId);
    }
}
