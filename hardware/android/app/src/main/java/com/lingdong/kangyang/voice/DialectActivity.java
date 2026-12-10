package com.lingdong.kangyang.voice;

import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONObject;

/**
 * S8 方言偏好：普通话 / 粤语 / 四川话。
 * 只改小安的回答口吻与确认短句，不改数据口径和安全提示。
 */
public class DialectActivity extends BaseActivity {
    private LinearLayout options;
    private TextView status;
    private String current = "mandarin";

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
        titles.addView(NativeUi.eyebrow(this, "DIALECT"));
        titles.addView(NativeUi.title(this, "语音与方言"));
        header.addView(titles, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        root.addView(NativeUi.body(this,
                "选好后，小安回答时会换成这个口吻；血压、睡眠等数据和就医提示不会变。"));
        status = NativeUi.body(this, "正在读取…");
        status.setPadding(0, dp(8), 0, dp(6));
        root.addView(status);

        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(12), dp(16), dp(12));
        options = NativeUi.column(this);
        body.addView(options);
        card.addView(body);
        root.addView(card);

        setContentView(NativeUi.scroll(this, root));
        load();
    }

    private void load() {
        new ApiClient(this).get("/api/v1/care/dialect", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONObject page = data == null ? null : data.optJSONObject("Data");
                if (page == null) page = data;
                if (page == null) return;
                current = page.optString("dialect", "mandarin");
                status.setText("当前：" + page.optString("label", "普通话"));
                render(page);
            }

            @Override public void onError(String message) {
                status.setText("读取失败：" + NativeUi.prettyError(message));
            }
        });
    }

    private void render(JSONObject page) {
        options.removeAllViews();
        org.json.JSONArray list = page == null ? null : page.optJSONArray("options");
        String[][] fallback = {{"mandarin", "普通话"}, {"yue", "粤语"}, {"sichuan", "四川话"}};
        int length = list == null ? fallback.length : list.length();
        for (int i = 0; i < length; i++) {
            String code;
            String label;
            if (list == null) {
                code = fallback[i][0];
                label = fallback[i][1];
            } else {
                JSONObject item = list.optJSONObject(i);
                if (item == null) continue;
                code = item.optString("code", "mandarin");
                label = item.optString("label", code);
            }
            String shown = label + (code.equals(current) ? "（当前）" : "");
            MaterialButton button = NativeUi.ghostButton(this, shown);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = dp(6);
            button.setLayoutParams(lp);
            String finalCode = code;
            button.setOnClickListener(v -> save(finalCode));
            options.addView(button);
        }
    }

    private void save(String code) {
        JSONObject body = new JSONObject();
        try {
            String memberId = new SessionStore(this).memberId();
            if (memberId != null && !memberId.isEmpty()) body.put("member_id", memberId);
            body.put("dialect", code);
        } catch (Exception ignored) {
        }
        new ApiClient(this).put("/api/v1/care/dialect", body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONObject page = data == null ? null : data.optJSONObject("Data");
                if (page == null) page = data;
                current = page == null ? code : page.optString("dialect", code);
                status.setText("已切换到：" + (page == null ? code : page.optString("label", code)));
                render(page);
            }

            @Override public void onError(String message) {
                status.setText("保存失败：" + NativeUi.prettyError(message));
            }
        });
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
