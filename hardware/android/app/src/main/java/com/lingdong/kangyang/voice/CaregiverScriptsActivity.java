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

/**
 * 照护者话术卡（W6）：卡住的时候，给照护者一句能照着说的话。
 * 四个场景：不肯吃药 / 反复问 / 情绪激动 / 不肯就医。
 */
public class CaregiverScriptsActivity extends BaseActivity {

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
        titles.addView(NativeUi.eyebrow(this, "CAREGIVER SCRIPTS"));
        titles.addView(NativeUi.title(this, "照护话术卡"));
        header.addView(titles, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        TextView hint = NativeUi.body(this, "正在读取话术…");
        hint.setPadding(0, dp(10), 0, dp(6));
        root.addView(hint);

        LinearLayout list = NativeUi.column(this);
        root.addView(list);
        setContentView(NativeUi.scroll(this, root));

        new ApiClient(this).get("/api/v1/care/scripts", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONObject page = data == null ? null : data.optJSONObject("Data");
                if (page == null) page = data;
                if (page == null) {
                    hint.setText("话术暂时读取失败，稍后再试。");
                    return;
                }
                hint.setText(page.optString("principle", ""));
                JSONArray scenarios = page.optJSONArray("scenarios");
                list.removeAllViews();
                if (scenarios == null) return;
                for (int i = 0; i < scenarios.length(); i++) {
                    JSONObject item = scenarios.optJSONObject(i);
                    if (item == null) continue;
                    list.addView(buildCard(item));
                }
            }

            @Override public void onError(String message) {
                hint.setText("话术读取失败：" + NativeUi.prettyError(message));
            }
        });
    }

    private MaterialCardView buildCard(JSONObject item) {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(14), dp(16), dp(14));
        body.addView(NativeUi.sectionTitle(this, item.optString("title", "场景")));
        String why = item.optString("why", "");
        if (!why.isEmpty()) {
            TextView whyView = NativeUi.body(this, why);
            whyView.setPadding(0, dp(4), 0, dp(6));
            body.addView(whyView);
        }
        body.addView(section("可以这样说", item.optJSONArray("say"), R.color.care_purple_deep));
        body.addView(section("别这样说", item.optJSONArray("avoid"), R.color.care_sos));
        card.addView(body);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(10);
        card.setLayoutParams(lp);
        return card;
    }

    private LinearLayout section(String title, JSONArray items, int colorRes) {
        LinearLayout box = NativeUi.column(this);
        TextView head = NativeUi.text(this, title, 11,
                NativeUi.color(this, colorRes), true);
        head.setPadding(0, dp(6), 0, dp(2));
        box.addView(head);
        if (items != null) {
            for (int i = 0; i < items.length(); i++) {
                String line = items.optString(i, "").trim();
                if (line.isEmpty()) continue;
                TextView row = NativeUi.body(this, "· " + line);
                row.setPadding(0, dp(2), 0, dp(2));
                box.addView(row);
            }
        }
        return box;
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
