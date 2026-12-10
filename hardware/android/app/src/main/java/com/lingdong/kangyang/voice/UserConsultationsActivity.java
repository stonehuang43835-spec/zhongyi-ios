package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.os.Bundle;
import android.text.TextUtils;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.appcompat.app.AppCompatActivity;
import androidx.core.widget.NestedScrollView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

/**
 * 我的咨询列表（原生页）：展示状态与最近消息，点击进入问询。
 *
 * 接口：GET /api/v1/coach-consultations
 */
public class UserConsultationsActivity extends BaseActivity {
    private ApiClient api;
    private LinearLayout listBox;
    private TextView countView;
    private JSONArray items = new JSONArray();
    private boolean loading = true;
    private String error;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        api = new ApiClient(this);

        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), 0);
        root.addView(header());

        LinearLayout content = NativeUi.column(this);
        content.setPadding(0, dp(8), 0, dp(28));

        LinearLayout toolbar = NativeUi.row(this);
        LinearLayout titleBox = NativeUi.column(this);
        TextView hint = NativeUi.body(this, "与康养师的每次沟通都可以在这里继续。");
        titleBox.addView(hint);
        countView = NativeUi.text(this, "", 9, NativeUi.color(this, R.color.care_muted), true);
        countView.setPadding(0, dp(2), 0, 0);
        titleBox.addView(countView);
        toolbar.addView(titleBox, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        MaterialButton refresh = NativeUi.ghostButton(this, "刷新");
        refresh.setOnClickListener(v -> load());
        toolbar.addView(refresh);
        content.addView(toolbar);

        listBox = NativeUi.column(this);
        listBox.setPadding(0, dp(10), 0, 0);
        content.addView(listBox);

        NestedScrollView scroll = NativeUi.scroll(this, content);
        root.addView(scroll, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(root);

        load();
    }

    private View header() {
        LinearLayout header = NativeUi.row(this);
        FrameLayout back = new FrameLayout(this);
        back.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 21));
        back.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(dp(20), dp(20), Gravity.CENTER));
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(dp(42), dp(42)));

        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(12), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "MY CONSULTATIONS"));
        TextView title = NativeUi.title(this, "我的咨询");
        title.setPadding(0, dp(3), 0, 0);
        titles.addView(title);
        header.addView(titles, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        return header;
    }

    private void load() {
        loading = true;
        error = null;
        render();
        api.getArray("/api/v1/coach-consultations", new ApiClient.ArrayCallback() {
            @Override
            public void onSuccess(JSONArray data) {
                if (isFinishing() || isDestroyed()) return;
                items = data == null ? new JSONArray() : data;
                loading = false;
                render();
            }

            @Override
            public void onError(String message) {
                if (isFinishing() || isDestroyed()) return;
                loading = false;
                error = NativeUi.prettyError(message);
                render();
            }
        });
    }

    private void render() {
        if (listBox == null) return;
        listBox.removeAllViews();
        if (countView != null) {
            countView.setText(items.length() > 0 ? "共 " + items.length() + " 条咨询记录" : "");
        }
        if (loading && items.length() == 0) {
            listBox.addView(stateCard("正在加载咨询记录…", null, null));
            return;
        }
        if (error != null && items.length() == 0) {
            listBox.addView(stateCard(error, "重新加载", this::load));
            return;
        }
        if (items.length() == 0) {
            listBox.addView(stateCard("还没有发起过咨询。可以选择一位康养师，写下想了解的情况。",
                    "去看康养师", () -> startActivity(
                            new Intent(UserConsultationsActivity.this, CoachListActivity.class))));
            return;
        }
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item != null) listBox.addView(consultationCard(item));
        }
    }

    private View consultationCard(JSONObject item) {
        final String id = str(item, "id");
        String titleText = str(item, "title");
        if (titleText.isEmpty()) titleText = "康养咨询";
        final String title = titleText;
        final String coachName = str(item, "coach_name");
        final String status = str(item, "status");
        final String updated = prettyTime(str(item, "updated_at"));
        final String created = prettyTime(str(item, "created_at"));
        final String preview = buildPreview(item);
        final String aiSummary = str(item, "ai_review_summary");

        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setPadding(dp(16), dp(14), dp(16), dp(14));

        LinearLayout head = NativeUi.row(this);
        TextView titleView = NativeUi.text(this, title, 14,
                NativeUi.color(this, R.color.care_ink), true);
        titleView.setMaxLines(1);
        titleView.setEllipsize(TextUtils.TruncateAt.END);
        head.addView(titleView, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        LinearLayout.LayoutParams badgeLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        badgeLp.leftMargin = dp(8);
        head.addView(badge(statusLabel(status), statusColor(status), statusBg(status)), badgeLp);
        box.addView(head);

        StringBuilder metaText = new StringBuilder();
        if (!coachName.isEmpty()) metaText.append("康养师 ").append(coachName);
        if (!updated.isEmpty()) {
            if (metaText.length() > 0) metaText.append(" · ");
            metaText.append("更新于 ").append(updated);
        } else if (!created.isEmpty()) {
            if (metaText.length() > 0) metaText.append(" · ");
            metaText.append("发起于 ").append(created);
        }
        if (metaText.length() > 0) {
            TextView meta = NativeUi.text(this, metaText.toString(), 10,
                    NativeUi.color(this, R.color.care_sub), false);
            meta.setPadding(0, dp(4), 0, 0);
            box.addView(meta);
        }

        if (!preview.isEmpty()) {
            TextView previewView = NativeUi.text(this, preview, 11,
                    NativeUi.color(this, R.color.care_sub), false);
            previewView.setMaxLines(2);
            previewView.setEllipsize(TextUtils.TruncateAt.END);
            previewView.setPadding(dp(12), dp(8), dp(12), dp(8));
            previewView.setBackground(NativeUi.rounded(this,
                    NativeUi.color(this, R.color.care_soft), 12));
            LinearLayout.LayoutParams previewLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            previewLp.topMargin = dp(10);
            previewView.setLayoutParams(previewLp);
            box.addView(previewView);
        }

        if (!aiSummary.isEmpty()) {
            TextView summaryView = NativeUi.text(this, "AI 小结：" + aiSummary, 10,
                    NativeUi.color(this, R.color.care_purple_deep), false);
            summaryView.setMaxLines(2);
            summaryView.setEllipsize(TextUtils.TruncateAt.END);
            summaryView.setPadding(0, dp(6), 0, 0);
            box.addView(summaryView);
        }

        LinearLayout footer = NativeUi.row(this);
        footer.setPadding(0, dp(10), 0, 0);
        TextView continueHint = NativeUi.text(this, "查看进展与回复", 10,
                NativeUi.color(this, R.color.care_purple_deep), true);
        footer.addView(continueHint, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        footer.addView(NativeUi.icon(this, R.drawable.ic_chevron, R.color.care_muted),
                new LinearLayout.LayoutParams(dp(15), dp(15)));
        box.addView(footer);

        card.addView(box, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.bottomMargin = dp(10);
        card.setLayoutParams(cardLp);
        card.setOnClickListener(v -> openChat(id, title));
        return card;
    }

    private void openChat(String id, String title) {
        if (id == null || id.isEmpty()) {
            NativeUi.toast(this, "这条记录暂时打不开，请刷新后重试");
            return;
        }
        Intent intent = new Intent(this, ConsultationChatActivity.class);
        intent.putExtra("mode", "user");
        intent.putExtra("consultation_id", id);
        intent.putExtra("title", title);
        startActivity(intent);
    }

    private String buildPreview(JSONObject item) {
        String[] keys = {"last_message", "last_message_content", "lastMessage", "preview"};
        for (String key : keys) {
            String value = str(item, key);
            if (!value.isEmpty()) return "最近：" + value;
        }
        String question = str(item, "question");
        if (!question.isEmpty()) return "问题：" + question;
        String advice = str(item, "final_advice");
        if (!advice.isEmpty()) return "建议：" + advice;
        return "";
    }

    private View stateCard(String message, String actionLabel, Runnable action) {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setPadding(dp(16), dp(16), dp(16), dp(16));
        box.addView(NativeUi.body(this, message));
        if (actionLabel != null && action != null) {
            MaterialButton button = NativeUi.ghostButton(this, actionLabel);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = dp(12);
            box.addView(button, lp);
            button.setOnClickListener(v -> action.run());
        }
        card.addView(box, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.bottomMargin = dp(10);
        card.setLayoutParams(cardLp);
        return card;
    }

    private View badge(String text, int textColor, int bgColor) {
        TextView view = NativeUi.text(this, text, 10, NativeUi.color(this, textColor), true);
        view.setPadding(dp(10), dp(4), dp(10), dp(4));
        view.setBackground(NativeUi.rounded(this, NativeUi.color(this, bgColor), 12));
        return view;
    }

    private String statusLabel(String status) {
        if ("open".equals(status)) return "进行中";
        if ("in_progress".equals(status)) return "处理中";
        if ("pending".equals(status)) return "待回复";
        if ("closed".equals(status)) return "已结束";
        if ("cancelled".equals(status)) return "已取消";
        if (status == null || status.isEmpty()) return "进行中";
        return status;
    }

    private int statusColor(String status) {
        if ("closed".equals(status) || "cancelled".equals(status)) return R.color.care_sub;
        if ("pending".equals(status)) return R.color.care_orange;
        return R.color.care_green;
    }

    private int statusBg(String status) {
        if ("closed".equals(status) || "cancelled".equals(status)) return R.color.care_soft;
        if ("pending".equals(status)) return R.color.care_peach;
        return R.color.care_mint;
    }

    private String prettyTime(String iso) {
        if (iso == null) return "";
        String text = iso.trim();
        if (text.isEmpty() || "null".equals(text)) return "";
        text = text.replace('T', ' ');
        if (text.length() > 16) return text.substring(0, 16);
        return text;
    }

    private int dp(float value) {
        return NativeUi.dp(this, value);
    }

    private String str(JSONObject object, String key) {
        if (object == null || object.isNull(key)) return "";
        String value = object.optString(key, "");
        return "null".equals(value) ? "" : value;
    }
}
