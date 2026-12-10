package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

/** C4 专业转介包：把家庭记录整理成一页，就诊时给医生看，也可一键分享。 */
public class ReferralActivity extends BaseActivity {
    private LinearLayout content;
    private TextView status;
    private String shareText = "";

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
        titles.addView(NativeUi.eyebrow(this, "REFERRAL PACK"));
        titles.addView(NativeUi.title(this, "就医转介单"));
        header.addView(titles, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        root.addView(NativeUi.body(this,
                "把家里记的慢病、用药、指标、检查和症状整理成一页，就诊时直接给医生看。"));
        status = NativeUi.body(this, "正在整理…");
        status.setPadding(0, dp(8), 0, dp(6));
        root.addView(status);

        content = NativeUi.column(this);
        root.addView(content);

        MaterialButton share = NativeUi.ghostButton(this, "分享给家人或医生");
        share.setOnClickListener(v -> share());
        LinearLayout.LayoutParams shareLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        shareLp.topMargin = dp(12);
        root.addView(share, shareLp);

        setContentView(NativeUi.scroll(this, root));
        load();
    }

    private void load() {
        new ApiClient(this).get("/api/v1/care/referral", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONObject page = data == null ? null : data.optJSONObject("Data");
                if (page == null) page = data;
                if (page == null) {
                    status.setText("暂时没有可整理的内容。");
                    return;
                }
                status.setText(page.optString("title", ""));
                shareText = page.optString("text", "");
                render(page);
            }

            @Override public void onError(String message) {
                status.setText("整理失败：" + NativeUi.prettyError(message));
            }
        });
    }

    private void render(JSONObject page) {
        content.removeAllViews();
        JSONArray sections = page.optJSONArray("sections");
        if (sections != null) {
            for (int i = 0; i < sections.length(); i++) {
                JSONObject section = sections.optJSONObject(i);
                if (section == null) continue;
                content.addView(sectionCard(section.optString("title", ""),
                        section.optJSONArray("lines")));
            }
        }
        JSONArray questions = page.optJSONArray("questions");
        if (questions != null && questions.length() > 0) {
            content.addView(sectionCard("想请教医生", questions));
        }
        TextView disclaimer = NativeUi.text(this, page.optString("disclaimer", ""), 9,
                NativeUi.color(this, R.color.care_muted), false);
        disclaimer.setPadding(0, dp(10), 0, 0);
        content.addView(disclaimer);
    }

    private MaterialCardView sectionCard(String title, JSONArray lines) {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(12), dp(16), dp(12));
        body.addView(NativeUi.sectionTitle(this, title));
        if (lines != null) {
            for (int i = 0; i < lines.length(); i++) {
                String line = lines.optString(i, "").trim();
                if (line.isEmpty()) continue;
                TextView row = NativeUi.body(this, line);
                row.setPadding(0, dp(3), 0, dp(3));
                body.addView(row);
            }
        }
        card.addView(body);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(10);
        card.setLayoutParams(lp);
        return card;
    }

    private void share() {
        if (shareText == null || shareText.isEmpty()) {
            NativeUi.toast(this, "还没有内容可以分享");
            return;
        }
        try {
            Intent intent = new Intent(Intent.ACTION_SEND);
            intent.setType("text/plain");
            intent.putExtra(Intent.EXTRA_SUBJECT, "就医转介单");
            intent.putExtra(Intent.EXTRA_TEXT, shareText);
            startActivity(Intent.createChooser(intent, "分享就医转介单"));
        } catch (Throwable exc) {
            NativeUi.toast(this, "分享失败：" + exc.getMessage());
        }
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
