package com.lingdong.kangyang.voice;

import android.os.Bundle;
import android.speech.tts.TextToSpeech;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONObject;

import java.util.Locale;

/** S2 主动报平安：我起床了 / 我出门了 / 我回来了 / 报个平安，一键告诉家人。 */
public class CheckInActivity extends BaseActivity {
    private TextToSpeech tts;
    private TextView status;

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
        titles.addView(NativeUi.eyebrow(this, "CHECK IN"));
        titles.addView(NativeUi.title(this, "报个平安"));
        header.addView(titles, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        root.addView(NativeUi.body(this, "点一下，家人就会收到消息，不用打电话。"));
        root.addView(NativeUi.space(this, 8));

        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(12), dp(16), dp(12));
        body.addView(checkInButton("我起床了", "wake"));
        body.addView(checkInButton("我出门了", "out"));
        body.addView(checkInButton("我回来了", "back"));
        body.addView(checkInButton("报个平安", "safe"));
        card.addView(body);
        root.addView(card);

        status = NativeUi.body(this, "");
        status.setPadding(0, dp(12), 0, 0);
        root.addView(status);

        setContentView(NativeUi.scroll(this, root));
        initTts();
    }

    private void initTts() {
        try {
            tts = new TextToSpeech(this, code -> {
                if (code == TextToSpeech.SUCCESS && tts != null) tts.setLanguage(Locale.CHINA);
            });
        } catch (Throwable ignored) {
        }
    }

    private MaterialButton checkInButton(String label, String kind) {
        MaterialButton button = NativeUi.ghostButton(this, label);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(8);
        button.setLayoutParams(lp);
        button.setOnClickListener(v -> send(kind, label));
        return button;
    }

    private void send(String kind, String label) {
        status.setText("正在告诉家人…");
        JSONObject body = new JSONObject();
        try {
            String memberId = new SessionStore(this).memberId();
            if (memberId != null && !memberId.isEmpty()) body.put("member_id", memberId);
            body.put("kind", kind);
        } catch (Exception ignored) {
        }
        new ApiClient(this).post("/api/v1/care/check-in", body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONObject page = data == null ? null : data.optJSONObject("Data");
                if (page == null) page = data;
                boolean published = page != null && page.optBoolean("published", true);
                if (published) {
                    status.setText("已告诉家人：" + label);
                    if (tts != null) tts.speak("好，已经告诉家人了。", TextToSpeech.QUEUE_FLUSH, null, "check-in");
                } else {
                    status.setText("刚才已经告诉过家人了。");
                }
            }

            @Override public void onError(String message) {
                status.setText("没发出去：" + NativeUi.prettyError(message) + "，请再试一次。");
            }
        });
    }

    @Override
    protected void onDestroy() {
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

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
