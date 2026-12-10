package com.lingdong.kangyang.voice;

import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.text.TextUtils;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.widget.NestedScrollView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.HashMap;
import java.util.Map;

/**
 * 历史问询（原生页）。
 *
 * 接口：
 * - GET  /api/v1/conversations/me             我的会话列表
 * - POST /api/v1/conversations/messages       单个会话的消息（Data 为数组）
 * - POST /api/v1/conversations/delete         删除会话
 *
 * 说明：消息接口把数组放在响应 Data 中，ApiClient 的数组回调仅支持 GET，
 * 因此该请求在页面内用原生 HTTP 完成；其余请求全部走 ApiClient。
 */
public class HistoryActivity extends BaseActivity {
    private ApiClient api;
    private LinearLayout listBox;
    private TextView countView;
    private JSONArray conversations = new JSONArray();
    private boolean loading = true;
    private String error;

    private String expandedId = "";
    private String detailLoadingId = "";
    private final Map<String, JSONArray> messageCache = new HashMap<>();
    private final Map<String, String> messageErrors = new HashMap<>();
    private final Handler main = new Handler(Looper.getMainLooper());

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
        titleBox.addView(NativeUi.body(this, "过往的问询记录可以展开查看，也可以删除。"));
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
        titles.addView(NativeUi.eyebrow(this, "HISTORY"));
        TextView title = NativeUi.title(this, "历史问询");
        title.setPadding(0, dp(3), 0, 0);
        titles.addView(title);
        header.addView(titles, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        return header;
    }

    // ------------------------------------------------------------------
    // 列表
    // ------------------------------------------------------------------
    private void load() {
        loading = true;
        error = null;
        render();
        api.getArray("/api/v1/conversations/me", new ApiClient.ArrayCallback() {
            @Override
            public void onSuccess(JSONArray data) {
                if (isFinishing() || isDestroyed()) return;
                conversations = data == null ? new JSONArray() : data;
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
            countView.setText(conversations.length() > 0
                    ? "共 " + conversations.length() + " 条历史问询" : "");
        }
        if (loading && conversations.length() == 0) {
            listBox.addView(stateCard("正在加载历史问询…", null, null));
            return;
        }
        if (error != null && conversations.length() == 0) {
            listBox.addView(stateCard(error, "重新加载", this::load));
            return;
        }
        if (conversations.length() == 0) {
            listBox.addView(stateCard("还没有历史问询，在主界面沟通后会自动保存到这里。",
                    "刷新", this::load));
            return;
        }
        for (int i = 0; i < conversations.length(); i++) {
            JSONObject conversation = conversations.optJSONObject(i);
            if (conversation != null) listBox.addView(conversationCard(conversation));
        }
    }

    private View conversationCard(JSONObject conversation) {
        final String id = str(conversation, "id");
        String titleText = str(conversation, "title");
        if (titleText.isEmpty()) titleText = "未命名问询";
        final String title = titleText;
        final String type = typeLabel(str(conversation, "conversation_type"));
        final String status = str(conversation, "status");
        final int total = conversation.optInt("total_messages", 0);
        final String updated = prettyTime(str(conversation, "updated_at"));
        final String created = prettyTime(str(conversation, "created_at"));
        final boolean expanded = !id.isEmpty() && id.equals(expandedId);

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
        metaText.append(type);
        metaText.append(" · ").append(total).append(" 条消息");
        String time = updated.isEmpty() ? created : updated;
        if (!time.isEmpty()) metaText.append(" · ").append(time);
        TextView meta = NativeUi.text(this, metaText.toString(), 10,
                NativeUi.color(this, R.color.care_sub), false);
        meta.setPadding(0, dp(4), 0, 0);
        box.addView(meta);

        LinearLayout actions = NativeUi.row(this);
        actions.setPadding(0, dp(10), 0, 0);
        TextView toggle = smallButton(expanded ? "收起" : "展开", false);
        toggle.setOnClickListener(v -> toggleConversation(id));
        actions.addView(toggle);
        TextView delete = smallButton("删除", true);
        delete.setOnClickListener(v -> confirmDelete(id, title));
        LinearLayout.LayoutParams deleteLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        deleteLp.leftMargin = dp(8);
        actions.addView(delete, deleteLp);
        TextView spacer = NativeUi.text(this, "", 10,
                NativeUi.color(this, R.color.care_muted), false);
        actions.addView(spacer, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        box.addView(actions);

        if (expanded) {
            box.addView(detailBlock(id));
        }

        card.addView(box, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.bottomMargin = dp(10);
        card.setLayoutParams(cardLp);
        return card;
    }

    private View detailBlock(String id) {
        LinearLayout detail = NativeUi.column(this);
        detail.setPadding(dp(12), dp(12), dp(12), dp(12));
        detail.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_soft), 14));
        LinearLayout.LayoutParams detailLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        detailLp.topMargin = dp(10);
        detail.setLayoutParams(detailLp);

        if (id.equals(detailLoadingId)) {
            detail.addView(NativeUi.body(this, "正在加载消息…"));
            return detail;
        }
        String messageError = messageErrors.get(id);
        if (messageError != null) {
            detail.addView(NativeUi.body(this, messageError));
            TextView retry = smallButton("重新加载", false);
            LinearLayout.LayoutParams retryLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            retryLp.topMargin = dp(10);
            detail.addView(retry, retryLp);
            retry.setOnClickListener(v -> loadMessages(id));
            return detail;
        }
        JSONArray messages = messageCache.get(id);
        if (messages == null) {
            detail.addView(NativeUi.body(this, "正在加载消息…"));
            return detail;
        }
        if (messages.length() == 0) {
            detail.addView(NativeUi.body(this, "这段问询还没有消息。"));
            return detail;
        }
        for (int i = 0; i < messages.length(); i++) {
            JSONObject message = messages.optJSONObject(i);
            if (message == null) continue;
            String role = str(message, "role");
            if (role.isEmpty()) role = str(message, "sender");
            String content = str(message, "content");
            if (content.isEmpty()) content = str(message, "message");
            if (content.isEmpty()) continue;
            if (content.length() > 800) content = content.substring(0, 800) + "…";

            LinearLayout line = NativeUi.column(this);
            line.setPadding(dp(10), dp(8), dp(10), dp(8));
            line.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 10));
            LinearLayout.LayoutParams lineLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lineLp.topMargin = dp(6);
            line.setLayoutParams(lineLp);
            line.addView(NativeUi.text(this, roleLabel(role), 9,
                    NativeUi.color(this, R.color.care_purple_deep), true));
            TextView contentView = NativeUi.text(this, content, 11,
                    NativeUi.color(this, R.color.care_sub), false);
            contentView.setPadding(0, dp(3), 0, 0);
            line.addView(contentView);
            detail.addView(line);
        }
        return detail;
    }

    private void toggleConversation(String id) {
        if (id == null || id.isEmpty()) {
            NativeUi.toast(this, "这段问询暂时打不开，请刷新后重试");
            return;
        }
        expandedId = id.equals(expandedId) ? "" : id;
        render();
        if (!expandedId.isEmpty()
                && !messageCache.containsKey(expandedId)
                && !messageErrors.containsKey(expandedId)
                && !expandedId.equals(detailLoadingId)) {
            loadMessages(expandedId);
        }
    }

    // ------------------------------------------------------------------
    // 消息加载（原生 HTTP：ApiClient 的数组回调仅支持 GET）
    // ------------------------------------------------------------------
    private void loadMessages(final String conversationId) {
        if (conversationId == null || conversationId.isEmpty()) return;
        if (conversationId.equals(detailLoadingId)) return;
        detailLoadingId = conversationId;
        messageErrors.remove(conversationId);
        render();

        final SessionStore store = new SessionStore(this);
        final String base = store.server().replaceAll("/+$", "");
        final String token = store.token();
        final JSONObject body = new JSONObject();
        try {
            body.put("conversation_id", conversationId);
        } catch (JSONException e) {
            detailLoadingId = "";
            messageErrors.put(conversationId, "请求参数有误");
            render();
            return;
        }

        new Thread(() -> {
            JSONArray result = null;
            String failure = null;
            HttpURLConnection conn = null;
            try {
                URL url = new URL(base + "/api/v1/conversations/messages");
                conn = (HttpURLConnection) url.openConnection();
                conn.setRequestMethod("POST");
                conn.setConnectTimeout(15000);
                conn.setReadTimeout(45000);
                conn.setRequestProperty("Accept", "application/json");
                conn.setRequestProperty("Content-Type", "application/json; charset=utf-8");
                if (token != null && !token.isEmpty()) {
                    conn.setRequestProperty("Authorization", "Bearer " + token);
                }
                conn.setDoOutput(true);
                try (OutputStream os = conn.getOutputStream()) {
                    os.write(body.toString().getBytes(StandardCharsets.UTF_8));
                }
                int code = conn.getResponseCode();
                InputStream stream = code >= 200 && code < 300
                        ? conn.getInputStream() : conn.getErrorStream();
                String text = readAll(stream);
                if (code < 200 || code >= 300) {
                    throw new IOException("HTTP " + code);
                }
                result = extractMessages(text);
            } catch (Exception e) {
                failure = e.getMessage() == null ? "加载消息失败" : e.getMessage();
            } finally {
                if (conn != null) conn.disconnect();
            }

            final JSONArray data = result;
            final String errorMessage = failure;
            main.post(() -> {
                if (isFinishing() || isDestroyed()) return;
                detailLoadingId = "";
                if (errorMessage != null) {
                    messageErrors.put(conversationId, NativeUi.prettyError(errorMessage));
                } else {
                    messageCache.put(conversationId, data == null ? new JSONArray() : data);
                    messageErrors.remove(conversationId);
                }
                render();
            });
        }).start();
    }

    private JSONArray extractMessages(String text) {
        if (text == null) return new JSONArray();
        String trimmed = text.trim();
        if (trimmed.isEmpty()) return new JSONArray();
        try {
            if (trimmed.startsWith("[")) return new JSONArray(trimmed);
            JSONObject envelope = new JSONObject(trimmed);
            Object data = envelope.opt("Data");
            if (data == null) data = envelope.opt("data");
            if (data instanceof JSONArray) return (JSONArray) data;
            if (data instanceof JSONObject) {
                JSONObject object = (JSONObject) data;
                JSONArray items = object.optJSONArray("items");
                if (items == null) items = object.optJSONArray("messages");
                if (items == null) items = object.optJSONArray("list");
                if (items != null) return items;
            }
        } catch (Exception ignored) {
            // 响应不是合法 JSON 时按空列表处理
        }
        return new JSONArray();
    }

    private String readAll(InputStream stream) throws IOException {
        if (stream == null) return "";
        BufferedReader reader = new BufferedReader(
                new InputStreamReader(stream, StandardCharsets.UTF_8));
        StringBuilder builder = new StringBuilder();
        String line;
        while ((line = reader.readLine()) != null) builder.append(line);
        reader.close();
        return builder.toString();
    }

    // ------------------------------------------------------------------
    // 删除
    // ------------------------------------------------------------------
    private void confirmDelete(String id, String title) {
        new AlertDialog.Builder(this)
                .setTitle(R.string.ujx_ad3c89670105)
                .setMessage(R.string.ujx_3349719e9496 + title + "」？")
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .setPositiveButton(R.string.ujx_3c06abe11651, (dialog, which) -> deleteConversation(id))
                .show();
    }

    private void deleteConversation(final String id) {
        final JSONObject body = new JSONObject();
        try {
            body.put("conversation_id", id);
        } catch (JSONException e) {
            NativeUi.toast(this, "请求参数有误，请重试");
            return;
        }
        api.post("/api/v1/conversations/delete", body, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (isFinishing() || isDestroyed()) return;
                messageCache.remove(id);
                messageErrors.remove(id);
                if (id.equals(expandedId)) expandedId = "";
                NativeUi.toast(HistoryActivity.this, "问询记录已删除");
                load();
            }

            @Override
            public void onError(String message) {
                if (isFinishing() || isDestroyed()) return;
                NativeUi.toast(HistoryActivity.this, NativeUi.prettyError(message));
            }
        });
    }

    // ------------------------------------------------------------------
    // 小部件与文案
    // ------------------------------------------------------------------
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

    private TextView smallButton(String label, boolean danger) {
        TextView view = NativeUi.text(this, label, 10,
                NativeUi.color(this, danger ? R.color.care_sos : R.color.care_purple_deep), true);
        view.setPadding(dp(12), dp(6), dp(12), dp(6));
        view.setBackground(NativeUi.rounded(this,
                NativeUi.color(this, danger ? R.color.care_peach : R.color.care_lavender), 12));
        return view;
    }

    private View badge(String text, int textColor, int bgColor) {
        TextView view = NativeUi.text(this, text, 10, NativeUi.color(this, textColor), true);
        view.setPadding(dp(10), dp(4), dp(10), dp(4));
        view.setBackground(NativeUi.rounded(this, NativeUi.color(this, bgColor), 12));
        return view;
    }

    private String typeLabel(String type) {
        if ("diagnosis".equals(type)) return "健康问询";
        if ("herb_consultation".equals(type)) return "本草咨询";
        if ("classic_search".equals(type)) return "经典检索";
        if ("case_reference".equals(type)) return "案例参考";
        if ("image_analysis".equals(type)) return "图像分析";
        if ("general_chat".equals(type)) return "日常问询";
        if (type == null || type.isEmpty()) return "问询";
        return type;
    }

    private String statusLabel(String status) {
        if ("active".equals(status)) return "进行中";
        if ("completed".equals(status)) return "已结束";
        if ("cancelled".equals(status)) return "已取消";
        return "进行中";
    }

    private int statusColor(String status) {
        if ("completed".equals(status) || "cancelled".equals(status)) return R.color.care_sub;
        return R.color.care_green;
    }

    private int statusBg(String status) {
        if ("completed".equals(status) || "cancelled".equals(status)) return R.color.care_soft;
        return R.color.care_mint;
    }

    private String roleLabel(String role) {
        if ("user".equals(role)) return "我";
        if ("assistant".equals(role) || "ai".equals(role)) return "康养助手";
        if ("system".equals(role)) return "系统";
        return role == null || role.isEmpty() ? "消息" : role;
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
