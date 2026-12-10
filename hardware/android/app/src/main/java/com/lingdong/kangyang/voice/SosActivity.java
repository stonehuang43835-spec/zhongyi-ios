package com.lingdong.kangyang.voice;

import android.Manifest;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.location.Location;
import android.location.LocationManager;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.speech.tts.TextToSpeech;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.core.content.ContextCompat;

import com.google.android.material.button.MaterialButton;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.Locale;

/**
 * 一键 SOS：5 秒倒计时后通知全家，并提供拨打 120 / 家人电话。
 * 决策：不自动直拨 120（避免误触占用急救资源）。
 */
public class SosActivity extends BaseActivity {
    private static final int COUNTDOWN = 5;

    private final Handler handler = new Handler(Looper.getMainLooper());
    private TextToSpeech tts;
    private TextView countdown;
    private TextView status;
    private LinearLayout actions;
    private boolean fired;
    private int left = COUNTDOWN;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(0xFFFFF4F4);
        root.setPadding(dp(20), dp(18), dp(20), dp(28));

        root.addView(NativeUi.eyebrow(this, "EMERGENCY"));
        root.addView(NativeUi.title(this, "紧急求助"));
        root.addView(NativeUi.body(this,
                "点下面的大按钮会通知全家（5 秒后可取消）。不会自动拨打 120，需要您自己按。"));
        root.addView(NativeUi.space(this, 10));

        countdown = NativeUi.text(this, String.valueOf(COUNTDOWN), 72, 0xFFE5484D, true);
        countdown.setGravity(Gravity.CENTER);
        root.addView(countdown, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));

        MaterialButton trigger = NativeUi.primaryButton(this, "通知家人");
        trigger.setOnClickListener(v -> triggerNow());
        root.addView(trigger, lp(10));

        MaterialButton cancel = NativeUi.ghostButton(this, "取消（我没事）");
        cancel.setOnClickListener(v -> {
            handler.removeCallbacksAndMessages(null);
            finish();
        });
        root.addView(cancel, lp(8));

        status = NativeUi.body(this, "");
        status.setPadding(0, dp(12), 0, 0);
        root.addView(status);

        actions = NativeUi.column(this);
        root.addView(actions);

        setContentView(NativeUi.scroll(this, root));
        initTts();
        startCountdown();
    }

    private void initTts() {
        try {
            tts = new TextToSpeech(this, code -> {
                if (code == TextToSpeech.SUCCESS && tts != null) {
                    tts.setLanguage(Locale.CHINA);
                    tts.speak("五秒后通知家人，按取消可以停止。", TextToSpeech.QUEUE_FLUSH, null, "sos");
                }
            });
        } catch (Throwable ignored) {
        }
    }

    private void startCountdown() {
        left = COUNTDOWN;
        countdown.setText(String.valueOf(left));
        handler.postDelayed(new Runnable() {
            @Override public void run() {
                if (isFinishing() || isDestroyed() || fired) return;
                left--;
                if (left > 0) {
                    countdown.setText(String.valueOf(left));
                    handler.postDelayed(this, 1000);
                } else {
                    countdown.setText("");
                    triggerNow();
                }
            }
        }, 1000);
    }

    private void triggerNow() {
        if (fired) return;
        fired = true;
        handler.removeCallbacksAndMessages(null);
        countdown.setText("已通知");
        status.setText("正在通知家人…");
        JSONObject body = new JSONObject();
        try {
            String memberId = new SessionStore(this).memberId();
            if (memberId != null && !memberId.isEmpty()) body.put("member_id", memberId);
            double[] position = currentPosition();
            if (position != null) {
                body.put("lat", position[0]);
                body.put("lng", position[1]);
            }
            body.put("message", "我按了紧急求助");
        } catch (Exception ignored) {
        }
        new ApiClient(this).post("/api/v1/sos", body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONObject payload = data == null ? null : data.optJSONObject("Data");
                if (payload == null) payload = data;
                String name = payload == null ? "家人" : payload.optString("member_name", "家人");
                status.setText("已通知全家（" + name + "）。请根据需要拨打 120 或家人电话。");
                renderContacts(payload == null ? null : payload.optJSONArray("contacts"));
                if (tts != null) tts.speak("已经通知家人了。", TextToSpeech.QUEUE_FLUSH, null, "sos-done");
            }

            @Override public void onError(String message) {
                status.setText("通知发送失败：" + NativeUi.prettyError(message)
                        + " 请直接拨打 120 或家人电话。");
            }
        });
    }

    private void renderContacts(JSONArray contacts) {
        actions.removeAllViews();
        MaterialButton dial120 = NativeUi.primaryButton(this, "拨打 120");
        dial120.setOnClickListener(v -> dial("120"));
        actions.addView(dial120, lp(6));
        if (contacts == null) return;
        for (int i = 0; i < contacts.length(); i++) {
            JSONObject item = contacts.optJSONObject(i);
            if (item == null) continue;
            String phone = item.optString("phone", "");
            String name = item.optString("name", "家人");
            if (phone.isEmpty()) continue;
            MaterialButton call = NativeUi.ghostButton(this,
                    "拨打 " + name + "  " + phone);
            call.setOnClickListener(v -> dial(phone));
            actions.addView(call, lp(6));
        }
    }

    private void dial(String number) {
        try {
            startActivity(new Intent(Intent.ACTION_DIAL, Uri.parse("tel:" + number)));
        } catch (Throwable exc) {
            NativeUi.toast(this, "无法打开拨号，请手动拨打 " + number);
        }
    }

    private double[] currentPosition() {
        try {
            if (ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION)
                    != PackageManager.PERMISSION_GRANTED) {
                return null;
            }
            LocationManager manager = (LocationManager) getSystemService(LOCATION_SERVICE);
            if (manager == null) return null;
            Location best = null;
            for (String provider : manager.getProviders(true)) {
                Location location = manager.getLastKnownLocation(provider);
                if (location == null) continue;
                if (best == null || location.getTime() > best.getTime()) best = location;
            }
            return best == null ? null : new double[]{best.getLatitude(), best.getLongitude()};
        } catch (Throwable ignored) {
            return null;
        }
    }

    @Override
    protected void onDestroy() {
        handler.removeCallbacksAndMessages(null);
        if (tts != null) {
            try {
                tts.stop();
                tts.shutdown();
            } catch (Throwable ignored) {
            }
            tts = null;
        }
        super.onDestroy();
    }

    private LinearLayout.LayoutParams lp(int topDp) {
        LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        params.topMargin = dp(topDp);
        return params;
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
