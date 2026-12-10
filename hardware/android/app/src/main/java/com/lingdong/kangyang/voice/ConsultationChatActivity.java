package com.lingdong.kangyang.voice;

import android.graphics.drawable.GradientDrawable;
import android.os.Bundle;
import android.text.TextUtils;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.inputmethod.InputMethodManager;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.annotation.NonNull;
import androidx.appcompat.app.AppCompatActivity;
import androidx.recyclerview.widget.LinearLayoutManager;
import androidx.recyclerview.widget.RecyclerView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;

/**
 * 咨询会话（原生消息列表 + 输入框），用户与康养师共用。
 *
 * mode=user：
 * - GET  /api/v1/coach-consultations/{id}
 * - POST /api/v1/coach-consultations/{id}/messages
 * mode=coach：
 * - GET  /api/v1/professional/consultations/{id}
 * - POST /api/v1/professional/consultations/{id}/messages
 */
public class ConsultationChatActivity extends BaseActivity {
    private ApiClient api;
    private RecyclerView recycler;
    private MessageAdapter adapter;
    private EditText input;
    private TextView titleView;
    private TextView subtitleView;
    private TextView emptyView;
    private LinearLayout overlay;
    private TextView overlayText;
    private MaterialButton overlayAction;

    private String consultationId;
    private boolean coachMode;
    private boolean sending;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        api = new ApiClient(this);
        coachMode = "coach".equals(getIntent().getStringExtra("mode"));
        consultationId = getIntent().getStringExtra("consultation_id");

        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));

        String initialTitle = getIntent().getStringExtra("title");
        root.addView(header(initialTitle == null ? "" : initialTitle));

        FrameLayout listHost = new FrameLayout(this);
        recycler = new RecyclerView(this);
        LinearLayoutManager manager = new LinearLayoutManager(this);
        manager.setStackFromEnd(false);
        recycler.setLayoutManager(manager);
        recycler.setClipToPadding(false);
        recycler.setPadding(dp(16), dp(8), dp(16), dp(8));
        adapter = new MessageAdapter();
        recycler.setAdapter(adapter);
        listHost.addView(recycler, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));

        emptyView = NativeUi.body(this, "还没有消息，先打个招呼吧。");
        emptyView.setGravity(Gravity.CENTER);
        emptyView.setVisibility(View.GONE);
        listHost.addView(emptyView, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT, Gravity.CENTER));

        overlay = buildOverlay();
        overlay.setVisibility(View.GONE);
        listHost.addView(overlay, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));

        NativeUi.applyImePadding(root);
        root.addView(listHost, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));

        View line = new View(this);
        line.setBackgroundColor(NativeUi.color(this, R.color.care_border));
        root.addView(line, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(1)));
        root.addView(composer());

        setContentView(root);
        loadDetail();
    }

    // ------------------------------------------------------------------
    // 头部与输入区
    // ------------------------------------------------------------------
    private View header(String initialTitle) {
        LinearLayout header = NativeUi.row(this);
        header.setPadding(dp(18), dp(14), dp(18), dp(10));

        FrameLayout back = new FrameLayout(this);
        back.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 21));
        back.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(dp(20), dp(20), Gravity.CENTER));
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(dp(42), dp(42)));

        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(12), 0, dp(8), 0);
        titles.addView(NativeUi.eyebrow(this, coachMode ? "COACH CONSULTATION" : "CONSULTATION"));
        titleView = NativeUi.text(this, initialTitle.isEmpty() ? "咨询会话" : initialTitle, 16,
                NativeUi.color(this, R.color.care_ink), true);
        titleView.setMaxLines(1);
        titleView.setEllipsize(TextUtils.TruncateAt.END);
        titleView.setPadding(0, dp(3), 0, 0);
        titles.addView(titleView);
        subtitleView = NativeUi.text(this, coachMode ? "康养师回复" : "与康养师沟通", 10,
                NativeUi.color(this, R.color.care_sub), false);
        subtitleView.setPadding(0, dp(2), 0, 0);
        titles.addView(subtitleView);
        header.addView(titles, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));

        MaterialButton refresh = NativeUi.ghostButton(this, "刷新");
        refresh.setOnClickListener(v -> loadDetail());
        header.addView(refresh);
        return header;
    }

    private View composer() {
        LinearLayout bar = NativeUi.row(this);
        bar.setBackgroundColor(NativeUi.color(this, R.color.care_surface));
        bar.setPadding(dp(14), dp(10), dp(14), dp(10));

        input = NativeUi.input(this, "输入消息…", true);
        input.setMinLines(1);
        input.setMaxLines(4);
        input.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_soft), 18));
        input.setPadding(dp(14), dp(10), dp(14), dp(10));
        bar.addView(input, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));

        FrameLayout send = new FrameLayout(this);
        GradientDrawable circle = new GradientDrawable();
        circle.setShape(GradientDrawable.OVAL);
        circle.setColor(NativeUi.color(this, R.color.care_purple));
        send.setBackground(circle);
        send.addView(NativeUi.icon(this, R.drawable.ic_send, R.color.care_white),
                new FrameLayout.LayoutParams(dp(18), dp(18), Gravity.CENTER));
        send.setOnClickListener(v -> sendMessage());
        LinearLayout.LayoutParams sendLp = new LinearLayout.LayoutParams(dp(42), dp(42));
        sendLp.leftMargin = dp(10);
        bar.addView(send, sendLp);
        return bar;
    }

    private LinearLayout buildOverlay() {
        LinearLayout wrap = NativeUi.column(this);
        wrap.setGravity(Gravity.CENTER);
        wrap.setBackgroundColor(NativeUi.color(this, R.color.care_bg));

        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setPadding(dp(18), dp(18), dp(18), dp(18));
        overlayText = NativeUi.body(this, "正在加载消息…");
        overlayText.setGravity(Gravity.CENTER);
        box.addView(overlayText);
        overlayAction = NativeUi.ghostButton(this, "重新加载");
        overlayAction.setVisibility(View.GONE);
        LinearLayout.LayoutParams actionLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        actionLp.topMargin = dp(12);
        actionLp.gravity = Gravity.CENTER_HORIZONTAL;
        box.addView(overlayAction, actionLp);
        overlayAction.setOnClickListener(v -> loadDetail());
        card.addView(box, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT));

        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.gravity = Gravity.CENTER;
        cardLp.leftMargin = dp(24);
        cardLp.rightMargin = dp(24);
        wrap.addView(card, cardLp);
        return wrap;
    }

    // ------------------------------------------------------------------
    // 数据加载
    // ------------------------------------------------------------------
    private String detailPath() {
        return coachMode
                ? "/api/v1/professional/consultations/" + consultationId
                : "/api/v1/coach-consultations/" + consultationId;
    }

    private String messagesPath() {
        return coachMode
                ? "/api/v1/professional/consultations/" + consultationId + "/messages"
                : "/api/v1/coach-consultations/" + consultationId + "/messages";
    }

    private void loadDetail() {
        if (consultationId == null || consultationId.trim().isEmpty()) {
            showOverlay("缺少会话信息，请返回重新进入", false);
            return;
        }
        boolean empty = adapter == null || adapter.getItemCount() == 0;
        if (empty) holdOverlay();
        api.get(detailPath(), new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (isFinishing() || isDestroyed()) return;
                hideOverlay();
                if (data == null) {
                    showOverlay("会话内容为空，请稍后重试", true);
                    return;
                }
                applyDetail(data);
                renderMessages(data);
            }

            @Override
            public void onError(String message) {
                if (isFinishing() || isDestroyed()) return;
                String friendly = NativeUi.prettyError(message);
                if (adapter == null || adapter.getItemCount() == 0) {
                    showOverlay(friendly, true);
                } else {
                    NativeUi.toast(ConsultationChatActivity.this, friendly);
                }
            }
        });
    }

    private void applyDetail(JSONObject data) {
        String coachName = str(data, "coach_name");
        String title = str(data, "title");
        String status = statusLabel(str(data, "status"));
        String head;
        if (coachMode) {
            head = title.isEmpty() ? "咨询会话" : title;
        } else if (!coachName.isEmpty()) {
            head = title.isEmpty() || title.startsWith(coachName)
                    ? coachName : coachName + " · " + title;
        } else {
            head = title.isEmpty() ? "咨询会话" : title;
        }
        if (titleView != null) titleView.setText(head);
        if (subtitleView != null) {
            StringBuilder builder = new StringBuilder();
            builder.append(coachMode ? "康养师回复" : "与康养师沟通");
            if (!status.isEmpty()) builder.append(" · ").append(status);
            if (!coachName.isEmpty() && !coachMode) builder.append(" · ").append(coachName);
            subtitleView.setText(builder.toString());
        }
    }

    private void renderMessages(JSONObject data) {
        adapter.clear();
        JSONArray messages = data.optJSONArray("messages");
        if (messages != null) {
            for (int i = 0; i < messages.length(); i++) {
                JSONObject message = messages.optJSONObject(i);
                if (message == null) continue;
                String role = str(message, "sender_role");
                if (role.isEmpty()) role = str(message, "role");
                String content = str(message, "content");
                if (content.isEmpty()) continue;
                adapter.add(new ChatMessage(role, content, prettyTime(str(message, "created_at"))));
            }
        }
        String finalAdvice = str(data, "final_advice");
        if (!finalAdvice.isEmpty()) {
            adapter.add(new ChatMessage("system", "最终建议：\n" + finalAdvice,
                    prettyTime(str(data, "final_advice_at"))));
        }
        if (emptyView != null) {
            emptyView.setVisibility(adapter.getItemCount() == 0 ? View.VISIBLE : View.GONE);
        }
        scrollToBottom();
    }

    private void sendMessage() {
        if (sending) return;
        if (consultationId == null || consultationId.trim().isEmpty()) {
            NativeUi.toast(this, "缺少会话信息，无法发送");
            return;
        }
        String content = input == null || input.getText() == null
                ? "" : input.getText().toString().trim();
        if (content.isEmpty()) return;

        final JSONObject body = new JSONObject();
        try {
            body.put("content", content);
        } catch (JSONException e) {
            NativeUi.toast(this, "消息内容有误，请重试");
            return;
        }
        sending = true;
        hideKeyboard();
        api.post(messagesPath(), body, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (isFinishing() || isDestroyed()) return;
                sending = false;
                if (input != null) input.setText("");
                JSONObject message = data == null ? null : data.optJSONObject("message");
                if (message != null) {
                    String role = str(message, "sender_role");
                    if (role.isEmpty()) role = coachMode ? "coach" : "user";
                    String text = str(message, "content");
                    if (!text.isEmpty()) {
                        adapter.add(new ChatMessage(role, text,
                                prettyTime(str(message, "created_at"))));
                        if (emptyView != null) emptyView.setVisibility(View.GONE);
                        scrollToBottom();
                    } else {
                        loadDetail();
                    }
                } else {
                    loadDetail();
                }
            }

            @Override
            public void onError(String message) {
                if (isFinishing() || isDestroyed()) return;
                sending = false;
                NativeUi.toast(ConsultationChatActivity.this, NativeUi.prettyError(message));
            }
        });
    }

    private void scrollToBottom() {
        if (adapter == null || adapter.getItemCount() == 0) return;
        recycler.post(() -> recycler.scrollToPosition(adapter.getItemCount() - 1));
    }

    private void holdOverlay() {
        if (overlay == null) return;
        overlayText.setText(R.string.ujx_c0b4e9bde7fe);
        overlayAction.setVisibility(View.GONE);
        overlay.setVisibility(View.VISIBLE);
    }

    private void showOverlay(String message, boolean retry) {
        if (overlay == null) return;
        overlayText.setText(message == null ? "加载失败，请稍后重试" : message);
        overlayAction.setVisibility(retry ? View.VISIBLE : View.GONE);
        overlay.setVisibility(View.VISIBLE);
    }

    private void hideOverlay() {
        if (overlay != null) overlay.setVisibility(View.GONE);
    }

    private void hideKeyboard() {
        View focus = getCurrentFocus();
        if (focus == null) return;
        InputMethodManager manager = (InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
        if (manager != null) manager.hideSoftInputFromWindow(focus.getWindowToken(), 0);
    }

    private String statusLabel(String status) {
        if ("open".equals(status)) return "进行中";
        if ("pending".equals(status)) return "待回复";
        if ("in_progress".equals(status)) return "处理中";
        if ("closed".equals(status)) return "已结束";
        if ("cancelled".equals(status)) return "已取消";
        return "";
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

    // ------------------------------------------------------------------
    // 消息模型与列表
    // ------------------------------------------------------------------
    private static class ChatMessage {
        final String role;
        final String content;
        final String time;

        ChatMessage(String role, String content, String time) {
            this.role = role == null ? "" : role;
            this.content = content == null ? "" : content;
            this.time = time == null ? "" : time;
        }
    }

    private class MessageAdapter extends RecyclerView.Adapter<MessageAdapter.Holder> {
        private final List<ChatMessage> items = new ArrayList<>();

        void clear() {
            items.clear();
            notifyDataSetChanged();
        }

        void add(ChatMessage message) {
            items.add(message);
            notifyItemInserted(items.size() - 1);
        }

        @Override
        public int getItemCount() {
            return items.size();
        }

        @NonNull
        @Override
        public Holder onCreateViewHolder(@NonNull ViewGroup parent, int viewType) {
            LinearLayout wrapper = NativeUi.column(ConsultationChatActivity.this);
            RecyclerView.LayoutParams lp = new RecyclerView.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.bottomMargin = dp(10);
            wrapper.setLayoutParams(lp);
            return new Holder(wrapper);
        }

        @Override
        public void onBindViewHolder(@NonNull Holder holder, int position) {
            holder.bind(items.get(position));
        }

        class Holder extends RecyclerView.ViewHolder {
            private final LinearLayout wrapper;

            Holder(LinearLayout view) {
                super(view);
                this.wrapper = view;
            }

            void bind(ChatMessage message) {
                wrapper.removeAllViews();
                boolean system = "system".equals(message.role);
                boolean mine = !system && (coachMode
                        ? "coach".equals(message.role)
                        : "user".equals(message.role));

                if (system) {
                    TextView label = NativeUi.text(ConsultationChatActivity.this,
                            message.content, 12,
                            NativeUi.color(ConsultationChatActivity.this, R.color.care_purple_deep), false);
                    label.setPadding(dp(14), dp(12), dp(14), dp(12));
                    label.setBackground(NativeUi.rounded(ConsultationChatActivity.this,
                            NativeUi.color(ConsultationChatActivity.this, R.color.care_lavender), 16));
                    wrapper.addView(label, new LinearLayout.LayoutParams(
                            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
                    return;
                }

                LinearLayout line = NativeUi.row(ConsultationChatActivity.this);
                line.setGravity(mine
                        ? (Gravity.END | Gravity.CENTER_VERTICAL)
                        : (Gravity.START | Gravity.CENTER_VERTICAL));
                TextView bubble = NativeUi.text(ConsultationChatActivity.this, message.content, 13,
                        NativeUi.color(ConsultationChatActivity.this,
                                mine ? R.color.care_white : R.color.care_ink), false);
                bubble.setLineSpacing(dp(3), 1f);
                bubble.setPadding(dp(14), dp(11), dp(14), dp(11));
                bubble.setMaxWidth((int) (getResources().getDisplayMetrics().widthPixels * 0.72f));
                bubble.setBackground(NativeUi.rounded(ConsultationChatActivity.this,
                        NativeUi.color(ConsultationChatActivity.this,
                                mine ? R.color.care_purple : R.color.care_surface), 18));
                line.addView(bubble, new LinearLayout.LayoutParams(
                        ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT));
                wrapper.addView(line, new LinearLayout.LayoutParams(
                        ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));

                if (!message.time.isEmpty()) {
                    TextView time = NativeUi.text(ConsultationChatActivity.this, message.time, 9,
                            NativeUi.color(ConsultationChatActivity.this, R.color.care_muted), false);
                    time.setGravity(mine ? Gravity.END : Gravity.START);
                    time.setPadding(mine ? 0 : dp(2), dp(4), mine ? dp(2) : 0, 0);
                    wrapper.addView(time, new LinearLayout.LayoutParams(
                            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
                }
            }
        }
    }
}
