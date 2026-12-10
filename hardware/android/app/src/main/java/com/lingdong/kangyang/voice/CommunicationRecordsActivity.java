package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.core.content.FileProvider;

import org.json.JSONArray;
import org.json.JSONObject;

/** 我的 → 沟通记录：按日期-时间列出问询/语音沟通，可分享。 */
public class CommunicationRecordsActivity extends BaseActivity {
    private LinearLayout content;

    @Override protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        LinearLayout root = NativeUi.column(this);
        root.setPadding(dp(18), dp(18), dp(18), dp(24));
        root.addView(header());
        content = NativeUi.column(this);
        root.addView(content);
        setContentView(NativeUi.scroll(this, root));
        load();
    }

    private LinearLayout header() {
        LinearLayout row = NativeUi.row(this);
        TextView back = NativeUi.text(this, "‹", 34, NativeUi.color(this, R.color.care_ink), true);
        back.setGravity(Gravity.CENTER);
        back.setOnClickListener(v -> finish());
        row.addView(back, new LinearLayout.LayoutParams(dp(42), dp(46)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(8), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "COMMUNICATION LOG"));
        titles.addView(NativeUi.title(this, "沟通记录"));
        row.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        return row;
    }

    private void load() {
        content.removeAllViews();
        content.addView(NativeUi.body(this, "正在读取沟通记录…"));
        new ApiClient(this).get("/api/v1/conversations/me", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONArray list = data == null ? null : data.optJSONArray("Data");
                if (list == null) list = data == null ? null : data.optJSONArray("data");
                content.removeAllViews();
                if (list == null || list.length() == 0) {
                    content.addView(NativeUi.body(CommunicationRecordsActivity.this,
                            "还没有沟通记录。和小安聊过之后，这里会按日期-时间显示。"));
                    return;
                }
                for (int i = 0; i < list.length(); i++) {
                    JSONObject item = list.optJSONObject(i);
                    if (item == null) continue;
                    content.addView(recordCard(item), new LinearLayout.LayoutParams(
                            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
                }
            }

            @Override public void onError(String message) {
                content.removeAllViews();
                content.addView(NativeUi.body(CommunicationRecordsActivity.this,
                        "沟通记录暂时读取失败：" + NativeUi.prettyError(message)));
            }
        });
    }

    private View recordCard(JSONObject item) {
        LinearLayout card = NativeUi.column(this);
        card.setPadding(dp(16), dp(14), dp(16), dp(14));
        card.setBackgroundColor(NativeUi.color(this, R.color.care_white));
        String title = item.optString("title", "沟通记录");
        String at = item.optString("updated_at", item.optString("created_at", ""));
        int total = item.optInt("total_messages", 0);
        TextView head = NativeUi.text(this, at.replace("T", " ").replace("Z", ""), 10,
                NativeUi.color(this, R.color.care_muted), false);
        card.addView(head);
        TextView name = NativeUi.text(this, title, 15,
                NativeUi.color(this, R.color.care_ink), true);
        name.setPadding(0, dp(4), 0, dp(2));
        card.addView(name);
        card.addView(NativeUi.body(this, total > 0 ? ("共 " + total + " 条问答") : "沟通记录"));
        TextView share = NativeUi.ghostButton(this, "分享这段沟通");
        share.setOnClickListener(v -> share(item));
        card.addView(share);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(10);
        card.setLayoutParams(lp);
        return card;
    }

    private void share(JSONObject item) {
        String title = item.optString("title", "沟通记录");
        String at = item.optString("updated_at", item.optString("created_at", ""));
        String text = "灵动康养云 · 沟通记录\n时间：" + at.replace("T", " ") + "\n主题：" + title;
        Intent send = new Intent(Intent.ACTION_SEND);
        send.setType("text/plain");
        send.putExtra(Intent.EXTRA_SUBJECT, "沟通记录");
        send.putExtra(Intent.EXTRA_TEXT, text);
        startActivity(Intent.createChooser(send, "分享沟通记录"));
    }

    private int dp(int value) { return Math.round(value * getResources().getDisplayMetrics().density); }
}
