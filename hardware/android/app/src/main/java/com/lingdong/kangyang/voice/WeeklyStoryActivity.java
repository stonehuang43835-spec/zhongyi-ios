package com.lingdong.kangyang.voice;

import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

/** S5 本周小结：一句话结论 + 一段人话叙事 + 下周一条建议。 */
public class WeeklyStoryActivity extends BaseActivity {

    private TextView headline;
    private TextView oneLine;
    private LinearLayout items;
    private TextView suggestion;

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
        titles.addView(NativeUi.eyebrow(this, "WEEKLY STORY"));
        titles.addView(NativeUi.title(this, "本周小结"));
        header.addView(titles, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(18), dp(16), dp(18), dp(16));
        headline = NativeUi.text(this, "正在整理这一周…", 20,
                NativeUi.color(this, R.color.care_purple_deep), true);
        body.addView(headline);
        oneLine = NativeUi.body(this, "");
        oneLine.setPadding(0, dp(8), 0, dp(8));
        body.addView(oneLine);
        items = NativeUi.column(this);
        body.addView(items);
        card.addView(body);
        root.addView(card);

        MaterialCardView tip = NativeUi.card(this);
        LinearLayout tipBody = NativeUi.column(this);
        tipBody.setPadding(dp(18), dp(14), dp(18), dp(14));
        tipBody.addView(NativeUi.sectionTitle(this, "下周一条建议"));
        suggestion = NativeUi.body(this, "");
        suggestion.setPadding(0, dp(6), 0, 0);
        tipBody.addView(suggestion);
        tip.addView(tipBody);
        LinearLayout.LayoutParams tipLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        tipLp.topMargin = dp(12);
        root.addView(tip, tipLp);

        setContentView(NativeUi.scroll(this, root));
        load();
    }

    private void load() {
        load(false);
    }

    /** 502/网关抖动时自动重试一次，避免用户只看到“读取失败”。 */
    private void load(final boolean retried) {
        new ApiClient(this).get("/api/v1/care/weekly-story?days=7",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        JSONObject page = data == null ? null : data.optJSONObject("Data");
                        if (page == null) page = data;
                        if (page == null) {
                            headline.setText("这一周还没有足够数据");
                            return;
                        }
                        headline.setText(page.optString("headline", ""));
                        oneLine.setText(page.optString("one_line", ""));
                        items.removeAllViews();
                        JSONArray list = page.optJSONArray("items");
                        if (list != null) {
                            for (int i = 0; i < list.length(); i++) {
                                String line = list.optString(i, "").trim();
                                if (line.isEmpty()) continue;
                                TextView row = NativeUi.body(WeeklyStoryActivity.this, "· " + line);
                                row.setPadding(0, dp(3), 0, dp(3));
                                items.addView(row);
                            }
                        }
                        suggestion.setText(page.optString("suggestion", ""));
                    }

                    @Override public void onError(String message) {
                        if (!retried && message != null
                                && (message.contains("502") || message.contains("503")
                                || message.contains("504") || message.contains("超时"))) {
                            oneLine.setText("本周小结正在重试…");
                            headline.setText("本周小结");
                            headline.postDelayed(() -> {
                                if (!isFinishing()) load(true);
                            }, 1200);
                            return;
                        }
                        headline.setText("本周小结读取失败");
                        oneLine.setText(NativeUi.prettyError(message));
                    }
                });
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
