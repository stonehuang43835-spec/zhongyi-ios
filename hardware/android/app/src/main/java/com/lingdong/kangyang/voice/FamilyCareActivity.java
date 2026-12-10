package com.lingdong.kangyang.voice;

import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

/** C5 家人留言 + C6 即将到来的节日/生日。 */
public class FamilyCareActivity extends BaseActivity {
    private LinearLayout messagesBox;
    private LinearLayout celebrationsBox;
    private EditText input;
    private TextView status;
    private String memberId = "";

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        memberId = new SessionStore(this).memberId();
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
        titles.addView(NativeUi.eyebrow(this, "FAMILY"));
        titles.addView(NativeUi.title(this, "家人留言与节日"));
        header.addView(titles, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        status = NativeUi.body(this, "正在读取…");
        status.setPadding(0, dp(6), 0, dp(6));
        root.addView(status);

        MaterialCardView msgCard = NativeUi.card(this);
        LinearLayout msgBody = NativeUi.column(this);
        msgBody.setPadding(dp(16), dp(12), dp(16), dp(12));
        msgBody.addView(NativeUi.sectionTitle(this, "家人留言"));
        messagesBox = NativeUi.column(this);
        msgBody.addView(messagesBox);
        input = NativeUi.input(this, "给家人留一句话，比如：今天降温，记得加衣服", false);
        LinearLayout.LayoutParams inputLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        inputLp.topMargin = dp(8);
        msgBody.addView(input, inputLp);
        MaterialButton send = NativeUi.primaryButton(this, "发出去");
        send.setOnClickListener(v -> sendMessage());
        LinearLayout.LayoutParams sendLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        sendLp.topMargin = dp(8);
        msgBody.addView(send, sendLp);
        msgCard.addView(msgBody);
        root.addView(msgCard);

        MaterialCardView festCard = NativeUi.card(this);
        LinearLayout festBody = NativeUi.column(this);
        festBody.setPadding(dp(16), dp(12), dp(16), dp(12));
        festBody.addView(NativeUi.sectionTitle(this, "即将到来（45 天内）"));
        celebrationsBox = NativeUi.column(this);
        festBody.addView(celebrationsBox);
        festCard.addView(festBody);
        LinearLayout.LayoutParams festLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        festLp.topMargin = dp(12);
        root.addView(festCard, festLp);

        setContentView(NativeUi.scroll(this, root));
        if (memberId == null || memberId.isEmpty()) {
            status.setText("请先登录并选择家庭成员。");
            return;
        }
        loadMessages();
        loadCelebrations();
    }

    private void loadMessages() {
        new ApiClient(this).get("/api/v1/care/messages?limit=20", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONObject page = data == null ? null : data.optJSONObject("Data");
                if (page == null) page = data;
                renderMessages(page == null ? null : page.optJSONArray("items"));
            }

            @Override public void onError(String message) {
                status.setText("留言读取失败：" + NativeUi.prettyError(message));
            }
        });
    }

    private void renderMessages(JSONArray items) {
        messagesBox.removeAllViews();
        if (items == null || items.length() == 0) {
            messagesBox.addView(NativeUi.body(this, "还没有留言，先给家人说一句吧。"));
            return;
        }
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            String who = item.optString("from_name", "家人");
            String when = item.optString("created_at", "");
            if (when.length() >= 16) when = when.substring(5, 16).replace("T", " ");
            TextView row = NativeUi.body(this, who + "：" + item.optString("text", ""))
                    ;
            row.setPadding(0, dp(4), 0, dp(1));
            messagesBox.addView(row);
            messagesBox.addView(NativeUi.text(this, when, 9, NativeUi.color(this, R.color.care_muted), false));
            messagesBox.addView(NativeUi.divider(this));
        }
    }

    private void sendMessage() {
        String text = input.getText() == null ? "" : input.getText().toString().trim();
        if (text.isEmpty()) {
            NativeUi.toast(this, "先写一句话再发");
            return;
        }
        JSONObject body = new JSONObject();
        try {
            body.put("member_id", memberId);
            body.put("text", text);
            body.put("from_name", new SessionStore(this).displayName());
        } catch (Exception ignored) {
        }
        new ApiClient(this).post("/api/v1/care/messages", body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                input.setText("");
                status.setText("已发出，家人打开就能看到。");
                loadMessages();
            }

            @Override public void onError(String message) {
                status.setText("发送失败：" + NativeUi.prettyError(message));
            }
        });
    }

    private void loadCelebrations() {
        new ApiClient(this).get("/api/v1/care/celebrations", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONObject page = data == null ? null : data.optJSONObject("Data");
                if (page == null) page = data;
                renderCelebrations(page == null ? null : page.optJSONArray("items"));
            }

            @Override public void onError(String message) {
                celebrationsBox.addView(NativeUi.body(FamilyCareActivity.this,
                        "节日读取失败：" + NativeUi.prettyError(message)));
            }
        });
    }

    private void renderCelebrations(JSONArray items) {
        celebrationsBox.removeAllViews();
        if (items == null || items.length() == 0) {
            celebrationsBox.addView(NativeUi.body(this, "45 天内没有特别的节日或生日。"));
            return;
        }
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            int days = item.optInt("days_until", 0);
            String date = item.optString("date", "");
            String title = item.optString("title", "");
            LinearLayout row = NativeUi.column(this);
            row.setPadding(0, dp(6), 0, dp(6));
            row.addView(NativeUi.text(this, title + " · " + (days == 0 ? "今天" : days + " 天后"),
                    12, NativeUi.color(this, R.color.care_ink), true));
            row.addView(NativeUi.text(this, date + "  " + item.optString("text", ""), 9,
                    NativeUi.color(this, R.color.care_sub), false));
            row.addView(NativeUi.text(this, "可以这样： " + item.optString("suggestion", ""), 9,
                    NativeUi.color(this, R.color.care_purple_deep), false));
            celebrationsBox.addView(row);
            celebrationsBox.addView(NativeUi.divider(this));
        }
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
