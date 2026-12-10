package com.lingdong.kangyang.voice;

import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import androidx.appcompat.app.AppCompatActivity;

import org.json.JSONArray;
import org.json.JSONObject;

/** 用户求助/转人工：原生创建升级工单并查看处理状态。 */
public class UserEscalationActivity extends BaseActivity {
    private LinearLayout list;
    private TextView status;
    private String level = "urgent";

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 12), NativeUi.dp(this, 18), NativeUi.dp(this, 20));

        LinearLayout header = NativeUi.row(this);
        TextView back = NativeUi.text(this, "‹", 34, NativeUi.color(this, R.color.care_ink), true);
        back.setGravity(Gravity.CENTER);
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(NativeUi.dp(this, 42), NativeUi.dp(this, 46)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(NativeUi.dp(this, 8), 0, 0, 0);
        titles.addView(NativeUi.text(this, "需要支持与转接", 18, NativeUi.color(this, R.color.care_ink), true));
        titles.addView(NativeUi.text(this, "转人工 · 安全求助", 10, NativeUi.color(this, R.color.care_sub), false));
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        root.addView(header);

        ScrollView scroll = new ScrollView(this);
        LinearLayout content = NativeUi.column(this);
        content.setPadding(0, NativeUi.dp(this, 14), 0, NativeUi.dp(this, 60));

        com.google.android.material.card.MaterialCardView note = NativeUi.card(this);
        LinearLayout noteBody = NativeUi.column(this);
        noteBody.setPadding(NativeUi.dp(this, 16), NativeUi.dp(this, 14), NativeUi.dp(this, 16), NativeUi.dp(this, 14));
        noteBody.addView(NativeUi.text(this, "如果正在发生紧急危险，请立即拨打 120；如有自伤风险，请拨打 12356 或联系身边可信任的人。", 12, NativeUi.color(this, R.color.care_sos), false));
        note.addView(noteBody);
        content.addView(note);

        content.addView(NativeUi.sectionTitle(this, "我想申请"));
        LinearLayout levelRow = NativeUi.row(this);
        TextView urgent = NativeUi.ghostButton(this, "尽快");
        TextView crisis = NativeUi.ghostButton(this, "心理危机");
        levelRow.addView(urgent, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        LinearLayout.LayoutParams second = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1);
        second.leftMargin = NativeUi.dp(this, 8);
        levelRow.addView(crisis, second);
        content.addView(levelRow);
        urgent.setOnClickListener(v -> selectLevel("urgent"));
        crisis.setOnClickListener(v -> selectLevel("crisis"));
        selectLevel("urgent");

        android.widget.EditText reason = NativeUi.input(this, "现在最需要帮助的是什么？", true);
        content.addView(reason);
        android.widget.EditText contact = NativeUi.input(this, "联系电话（选填，方便康养师联系）", false);
        content.addView(contact);
        com.google.android.material.button.MaterialButton submit = NativeUi.primaryButton(this, "提交求助");
        content.addView(submit, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        status = NativeUi.body(this, "");
        status.setPadding(0, NativeUi.dp(this, 8), 0, 0);
        content.addView(status);

        content.addView(NativeUi.sectionTitle(this, "我的求助记录"));
        list = NativeUi.column(this);
        content.addView(list);
        submit.setOnClickListener(v -> {
            String text = reason.getText() == null ? "" : reason.getText().toString().trim();
            if (text.isEmpty()) {
                NativeUi.toast(this, "请先写下需要帮助的内容");
                return;
            }
            JSONObject body = new JSONObject();
            try {
                body.put("level", level);
                body.put("source", "chat");
                body.put("reason", text);
                String phone = contact.getText() == null ? "" : contact.getText().toString().trim();
                if (!phone.isEmpty()) body.put("contact", phone);
            } catch (Exception e) {
                NativeUi.toast(this, "提交信息格式有误");
                return;
            }
            submit.setEnabled(false);
            status.setText(R.string.ujx_904167d17a24);
            new ApiClient(this).post("/api/v1/clinical/escalations", body, new ApiClient.JsonCallback() {
                @Override public void onSuccess(JSONObject data) {
                    runOnUiThread(() -> {
                        submit.setEnabled(true);
                        status.setText(R.string.ujx_814a2f5dc0dd + data.optString("id", "已创建"));
                        NativeUi.toast(UserEscalationActivity.this, "已提交求助，请保持电话畅通");
                        loadTickets();
                    });
                }
                @Override public void onError(String message) {
                    runOnUiThread(() -> {
                        submit.setEnabled(true);
                        status.setText(NativeUi.prettyError(message));
                    });
                }
            });
        });
        scroll.addView(content);
        root.addView(scroll, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(root);
        loadTickets();
    }

    private void selectLevel(String value) {
        level = value;
    }

    private void loadTickets() {
        list.removeAllViews();
        new ApiClient(this).get("/api/v1/clinical/escalations", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONArray rawItems = data.optJSONArray("items");
                if (rawItems == null) rawItems = data.optJSONArray("escalations");
                final JSONArray items = rawItems;
                runOnUiThread(() -> render(items));
            }
            @Override public void onError(String message) {
                runOnUiThread(() -> list.addView(NativeUi.body(UserEscalationActivity.this, "求助记录暂不可用")));
            }
        });
    }

    private void render(JSONArray items) {
        list.removeAllViews();
        if (items == null || items.length() == 0) {
            list.addView(NativeUi.body(this, "还没有求助记录。遇到需要支持的时候，可以在这里提交。"));
            return;
        }
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            com.google.android.material.card.MaterialCardView card = NativeUi.card(this);
            LinearLayout body = NativeUi.column(this);
            body.setPadding(NativeUi.dp(this, 14), NativeUi.dp(this, 12), NativeUi.dp(this, 14), NativeUi.dp(this, 12));
            body.addView(NativeUi.text(this, item.optString("reason", "求助申请"), 12, NativeUi.color(this, R.color.care_ink), true));
            body.addView(NativeUi.text(this, "状态：" + item.optString("status", "处理中") + " · " + item.optString("level", ""), 10, NativeUi.color(this, R.color.care_sub), false));
            card.addView(body);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.bottomMargin = NativeUi.dp(this, 8);
            list.addView(card, lp);
        }
    }
}
