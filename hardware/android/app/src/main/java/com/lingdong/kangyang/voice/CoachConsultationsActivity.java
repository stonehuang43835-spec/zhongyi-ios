package com.lingdong.kangyang.voice;

import android.content.ActivityNotFoundException;
import android.content.DialogInterface;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.text.TextUtils;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.HorizontalScrollView;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;

import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.widget.NestedScrollView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.time.LocalDateTime;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;

/**
 * 康养师咨询工作台（原生）：真实拉取 /api/v1/professional/consultations，
 * 支持状态筛选、进入共享 ConsultationChatActivity（mode=coach）、
 * 以及 POST /api/v1/professional/consultations/{id}/finalize。
 */
public class CoachConsultationsActivity extends BaseActivity {
    private static final String BASE = "/api/v1/professional/consultations";
    private static final String[] FILTER_VALUES = {"", "open", "replied", "closed"};
    private static final String[] FILTER_LABELS = {"全部", "待接", "已回复", "已结束"};

    private ApiClient api;
    private SessionStore store;
    private NestedScrollView scrollView;

    private LinearLayout filterRow;
    private LinearLayout stateContainer;
    private LinearLayout listContainer;
    private TextView tvCount;

    private String filter = "";
    private int requestSeq = 0;
    private boolean redirected = false;
    private boolean rootReady = false;
    private boolean resumedOnce = false;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        store = new SessionStore(this);
        api = new ApiClient(this);
        if (store.token() == null || store.token().trim().isEmpty()) {
            goLogin();
            return;
        }
        setContentView(buildRoot());
        rootReady = true;
        load();
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (!rootReady) return;
        if (!resumedOnce) {
            resumedOnce = true;
            return;
        }
        load();
    }

    private View buildRoot() {
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setFitsSystemWindows(true);

        LinearLayout content = NativeUi.column(this);
        content.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 14),
                NativeUi.dp(this, 18), NativeUi.dp(this, 24));
        content.addView(buildHeader());
        content.addView(buildFilters());

        tvCount = NativeUi.text(this, "正在加载咨询…", 10,
                NativeUi.color(this, R.color.care_sub), false);
        tvCount.setPadding(NativeUi.dp(this, 2), NativeUi.dp(this, 8), 0, NativeUi.dp(this, 8));
        content.addView(tvCount);

        stateContainer = NativeUi.column(this);
        listContainer = NativeUi.column(this);
        listContainer.setVisibility(View.GONE);
        content.addView(stateContainer);
        content.addView(listContainer);

        scrollView = new NestedScrollView(this);
        scrollView.setFillViewport(true);
        scrollView.setOverScrollMode(View.OVER_SCROLL_NEVER);
        scrollView.addView(content, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        root.addView(scrollView, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        return root;
    }

    private View buildHeader() {
        LinearLayout header = NativeUi.row(this);
        FrameLayout back = new FrameLayout(this);
        back.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 21));
        back.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(NativeUi.dp(this, 20), NativeUi.dp(this, 20), Gravity.CENTER));
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(NativeUi.dp(this, 42), NativeUi.dp(this, 42)));

        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(NativeUi.dp(this, 12), 0, NativeUi.dp(this, 8), 0);
        titles.addView(NativeUi.eyebrow(this, "CONSULTATIONS"));
        TextView title = NativeUi.title(this, "咨询工作台");
        title.setPadding(0, NativeUi.dp(this, 3), 0, 0);
        titles.addView(title);
        TextView subtitle = NativeUi.body(this, "待接、进行中与已结束的康养咨询");
        subtitle.setPadding(0, NativeUi.dp(this, 3), 0, 0);
        titles.addView(subtitle);
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));

        TextView refresh = NativeUi.text(this, "刷新", 10,
                NativeUi.color(this, R.color.care_purple_deep), true);
        refresh.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_lavender), 12));
        refresh.setPadding(NativeUi.dp(this, 11), NativeUi.dp(this, 6),
                NativeUi.dp(this, 11), NativeUi.dp(this, 6));
        refresh.setOnClickListener(v -> load());
        header.addView(refresh);
        return header;
    }

    private View buildFilters() {
        HorizontalScrollView scroll = new HorizontalScrollView(this);
        scroll.setHorizontalScrollBarEnabled(false);
        scroll.setOverScrollMode(View.OVER_SCROLL_NEVER);
        filterRow = NativeUi.row(this);
        filterRow.setPadding(0, NativeUi.dp(this, 14), 0, NativeUi.dp(this, 4));
        scroll.addView(filterRow, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        renderFilters();
        return scroll;
    }

    private void renderFilters() {
        if (filterRow == null) return;
        filterRow.removeAllViews();
        for (int i = 0; i < FILTER_VALUES.length; i++) {
            final String value = FILTER_VALUES[i];
            boolean selected = filter.equals(value);
            TextView chip = NativeUi.text(this, FILTER_LABELS[i], 11,
                    NativeUi.color(this, selected ? R.color.care_white : R.color.care_sub), true);
            chip.setBackgroundResource(selected ? R.drawable.bg_chip_selected : R.drawable.bg_chip);
            chip.setPadding(NativeUi.dp(this, 14), NativeUi.dp(this, 7),
                    NativeUi.dp(this, 14), NativeUi.dp(this, 7));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.rightMargin = NativeUi.dp(this, 8);
            chip.setLayoutParams(lp);
            chip.setOnClickListener(v -> {
                if (filter.equals(value)) return;
                filter = value;
                renderFilters();
                load();
            });
            filterRow.addView(chip);
        }
    }

    private void load() {
        if (api == null) return;
        final int seq = ++requestSeq;
        redirected = false;
        showLoading();
        tvCount.setText(R.string.ujx_5175abb746ab);
        String path = BASE + "?limit=50";
        if (!filter.isEmpty()) path += "&status=" + Uri.encode(filter);
        api.get(path, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (seq != requestSeq) return;
                JSONArray items = data.optJSONArray("items");
                if (items == null) items = new JSONArray();
                int total = data.optInt("total", items.length());
                tvCount.setText(R.string.ujx_497064be1f41 + total + " 条咨询" + (filter.isEmpty() ? "" : " · " + filterLabel(filter)));
                if (items.length() == 0) {
                    showEmpty();
                } else {
                    renderList(items);
                }
            }

            @Override
            public void onError(String message) {
                if (seq != requestSeq) return;
                if (handleAuthError(message)) return;
                tvCount.setText(R.string.ujx_f6b7a41e5600);
                showError(sanitize(message));
            }
        });
    }

    private void showLoading() {
        if (stateContainer == null) return;
        stateContainer.removeAllViews();
        stateContainer.setVisibility(View.VISIBLE);
        listContainer.setVisibility(View.GONE);

        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setGravity(Gravity.CENTER_HORIZONTAL);
        box.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 28),
                NativeUi.dp(this, 18), NativeUi.dp(this, 28));
        ProgressBar progress = new ProgressBar(this);
        progress.setIndeterminateTintList(android.content.res.ColorStateList.valueOf(
                NativeUi.color(this, R.color.care_purple)));
        box.addView(progress, new LinearLayout.LayoutParams(
                NativeUi.dp(this, 30), NativeUi.dp(this, 30)));
        TextView label = NativeUi.body(this, "正在加载咨询…");
        label.setPadding(0, NativeUi.dp(this, 10), 0, 0);
        box.addView(label);
        card.addView(box);
        stateContainer.addView(card);
    }

    private void showEmpty() {
        stateContainer.removeAllViews();
        stateContainer.setVisibility(View.VISIBLE);
        listContainer.setVisibility(View.GONE);
        if (filter.isEmpty()) {
            stateContainer.addView(stateCard(R.drawable.ic_chat,
                    "还没有咨询", "当用户发起康养咨询后，会出现在这里。", "刷新", this::load));
        } else {
            stateContainer.addView(stateCard(R.drawable.ic_chat,
                    "当前筛选下没有咨询", "可以切换到「全部」查看其他状态的咨询。", "查看全部",
                    () -> {
                        filter = "";
                        renderFilters();
                        load();
                    }));
        }
    }

    private void showError(String message) {
        stateContainer.removeAllViews();
        stateContainer.setVisibility(View.VISIBLE);
        listContainer.setVisibility(View.GONE);
        stateContainer.addView(stateCard(R.drawable.ic_shield,
                "咨询加载失败", message, "重试", this::load));
    }

    private View stateCard(int icon, String title, String message,
                           String actionLabel, Runnable action) {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setGravity(Gravity.CENTER_HORIZONTAL);
        box.setPadding(NativeUi.dp(this, 20), NativeUi.dp(this, 26),
                NativeUi.dp(this, 20), NativeUi.dp(this, 22));
        LinearLayout iconRow = NativeUi.row(this);
        iconRow.setGravity(Gravity.CENTER);
        iconRow.addView(NativeUi.iconCircle(this, icon, R.color.care_purple, R.color.care_lavender));
        box.addView(iconRow);
        TextView titleView = NativeUi.text(this, title, 15,
                NativeUi.color(this, R.color.care_ink), true);
        titleView.setGravity(Gravity.CENTER);
        titleView.setPadding(0, NativeUi.dp(this, 12), 0, 0);
        box.addView(titleView);
        TextView messageView = NativeUi.body(this, message);
        messageView.setGravity(Gravity.CENTER);
        messageView.setPadding(0, NativeUi.dp(this, 6), 0, 0);
        box.addView(messageView);
        MaterialButton button = NativeUi.ghostButton(this, actionLabel);
        LinearLayout.LayoutParams buttonLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        buttonLp.gravity = Gravity.CENTER_HORIZONTAL;
        buttonLp.topMargin = NativeUi.dp(this, 14);
        button.setLayoutParams(buttonLp);
        button.setOnClickListener(v -> action.run());
        box.addView(button);
        card.addView(box);
        return card;
    }

    private void renderList(JSONArray items) {
        stateContainer.setVisibility(View.GONE);
        listContainer.setVisibility(View.VISIBLE);
        listContainer.removeAllViews();
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item != null) listContainer.addView(buildConsultationCard(item));
        }
    }

    private View buildConsultationCard(JSONObject item) {
        final String id = item.optString("id", "");
        final String status = item.optString("status", "open");
        String name = displayName(item);
        String question = item.optString("question", "").trim();
        if (question.isEmpty()) question = item.optString("title", "").trim();
        if (question.isEmpty()) question = "用户暂未填写问题描述";
        String time = formatTime(item.optString("created_at",
                item.optString("updated_at", "")));
        String consultationTitle = item.optString("title", "").trim();

        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setPadding(NativeUi.dp(this, 14), NativeUi.dp(this, 13),
                NativeUi.dp(this, 14), NativeUi.dp(this, 13));

        LinearLayout top = NativeUi.row(this);
        TextView avatar = NativeUi.text(this, firstChar(name), 15,
                NativeUi.color(this, R.color.care_purple_deep), true);
        avatar.setGravity(Gravity.CENTER);
        avatar.setBackgroundResource(R.drawable.bg_avatar);
        top.addView(avatar, new LinearLayout.LayoutParams(
                NativeUi.dp(this, 38), NativeUi.dp(this, 38)));

        LinearLayout identity = NativeUi.column(this);
        identity.setPadding(NativeUi.dp(this, 10), 0, NativeUi.dp(this, 6), 0);
        TextView nameView = NativeUi.text(this, name, 13,
                NativeUi.color(this, R.color.care_ink), true);
        nameView.setSingleLine(true);
        nameView.setEllipsize(TextUtils.TruncateAt.END);
        identity.addView(nameView);
        TextView timeView = NativeUi.text(this, time, 9,
                NativeUi.color(this, R.color.care_muted), false);
        timeView.setPadding(0, NativeUi.dp(this, 3), 0, 0);
        identity.addView(timeView);
        top.addView(identity, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        top.addView(statusBadge(status));
        box.addView(top);

        TextView questionView = NativeUi.text(this, question, 13,
                NativeUi.color(this, R.color.care_ink), false);
        questionView.setPadding(0, NativeUi.dp(this, 11), 0, 0);
        questionView.setMaxLines(3);
        questionView.setEllipsize(TextUtils.TruncateAt.END);
        box.addView(questionView);

        String advice = item.optString("final_advice", "").trim();
        if (!advice.isEmpty()) {
            TextView adviceView = NativeUi.text(this, "最终建议：" + advice, 10,
                    NativeUi.color(this, R.color.care_purple_deep), false);
            adviceView.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_lavender), 12));
            adviceView.setPadding(NativeUi.dp(this, 10), NativeUi.dp(this, 8),
                    NativeUi.dp(this, 10), NativeUi.dp(this, 8));
            adviceView.setMaxLines(2);
            adviceView.setEllipsize(TextUtils.TruncateAt.END);
            LinearLayout.LayoutParams adviceLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            adviceLp.topMargin = NativeUi.dp(this, 10);
            adviceView.setLayoutParams(adviceLp);
            box.addView(adviceView);
        }

        LinearLayout actions = NativeUi.row(this);
        actions.setPadding(0, NativeUi.dp(this, 11), 0, 0);
        MaterialButton chat = NativeUi.ghostButton(this, "进入问询");
        chat.setOnClickListener(v -> openChat(id, consultationTitle));
        actions.addView(chat, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        if (!"closed".equals(status) && !"cancelled".equals(status)) {
            MaterialButton finalize = NativeUi.ghostButton(this, "结束并给出建议");
            finalize.setBackgroundTintList(android.content.res.ColorStateList.valueOf(
                    NativeUi.color(this, R.color.care_mint)));
            finalize.setTextColor(NativeUi.color(this, R.color.care_green));
            LinearLayout.LayoutParams finalizeLp = new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1);
            finalizeLp.leftMargin = NativeUi.dp(this, 8);
            finalize.setLayoutParams(finalizeLp);
            finalize.setOnClickListener(v -> showFinalize(item));
            actions.addView(finalize);
        }
        box.addView(actions);
        card.addView(box);

        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = NativeUi.dp(this, 10);
        card.setLayoutParams(lp);
        card.setOnClickListener(v -> openChat(id, consultationTitle));
        return card;
    }

    private TextView statusBadge(String status) {
        String label;
        int textColor;
        int bgColor;
        switch (status) {
            case "open":
                label = "待接";
                textColor = R.color.care_purple_deep;
                bgColor = R.color.care_lavender;
                break;
            case "replied":
            case "in_progress":
                label = "进行中";
                textColor = R.color.care_green;
                bgColor = R.color.care_mint;
                break;
            case "cancelled":
                label = "已取消";
                textColor = R.color.care_sos;
                bgColor = R.color.care_peach;
                break;
            case "closed":
                label = "已结束";
                textColor = R.color.care_sub;
                bgColor = R.color.care_soft;
                break;
            default:
                label = status.isEmpty() ? "未知" : status;
                textColor = R.color.care_sub;
                bgColor = R.color.care_soft;
                break;
        }
        TextView badge = NativeUi.text(this, label, 9, NativeUi.color(this, textColor), true);
        badge.setBackground(NativeUi.rounded(this, NativeUi.color(this, bgColor), 10));
        badge.setPadding(NativeUi.dp(this, 8), NativeUi.dp(this, 3),
                NativeUi.dp(this, 8), NativeUi.dp(this, 3));
        return badge;
    }

    private void openChat(String id, String title) {
        if (id == null || id.isEmpty()) {
            NativeUi.toast(this, "咨询信息不完整，请刷新后重试");
            return;
        }
        // 共享问询页由并行模块提供，用户端/康养师端复用同一个原生 Activity。
        Intent intent = new Intent(this, ConsultationChatActivity.class);
        intent.putExtra("mode", "coach");
        intent.putExtra("consultation_id", id);
        if (title != null && !title.isEmpty()) intent.putExtra("title", title);
        try {
            startActivity(intent);
        } catch (ActivityNotFoundException e) {
            NativeUi.toast(this, "咨询会话模块正在接入，请稍后重试");
        }
    }

    private void showFinalize(JSONObject item) {
        final String id = item.optString("id", "");
        if (id.isEmpty()) {
            NativeUi.toast(this, "咨询信息不完整，请刷新后重试");
            return;
        }
        LinearLayout box = NativeUi.column(this);
        box.setPadding(NativeUi.dp(this, 20), NativeUi.dp(this, 6),
                NativeUi.dp(this, 20), 0);
        TextView hint = NativeUi.body(this, "结束后本轮咨询将关闭，用户会看到这段最终建议。");
        box.addView(hint);
        final android.widget.EditText adviceInput = NativeUi.input(this,
                "本轮最终建议（可选）", true);
        box.addView(adviceInput);

        final AlertDialog dialog = new AlertDialog.Builder(this)
                .setTitle(R.string.ujx_99ca2aff4b11)
                .setView(box)
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .setPositiveButton(R.string.ujx_a189485f899a, null)
                .create();
        dialog.setOnShowListener(d -> dialog.getButton(DialogInterface.BUTTON_POSITIVE)
                .setOnClickListener(v -> {
                    android.widget.Button positive =
                            dialog.getButton(DialogInterface.BUTTON_POSITIVE);
                    String advice = adviceInput.getText() == null ? ""
                            : adviceInput.getText().toString().trim();
                    JSONObject body = new JSONObject();
                    try {
                        body.put("final_advice", advice);
                    } catch (Exception ignored) {
                        NativeUi.toast(this, "建议内容格式有误");
                        return;
                    }
                    positive.setEnabled(false);
                    positive.setText(R.string.ujx_17e519c5a6bd);
                    api.post(BASE + "/" + Uri.encode(id) + "/finalize", body,
                            new ApiClient.JsonCallback() {
                                @Override
                                public void onSuccess(JSONObject data) {
                                    dialog.dismiss();
                                    NativeUi.toast(CoachConsultationsActivity.this,
                                            "咨询已结束，最终建议已保存");
                                    load();
                                }

                                @Override
                                public void onError(String message) {
                                    positive.setEnabled(true);
                                    positive.setText(R.string.ujx_a189485f899a);
                                    if (handleAuthError(message)) return;
                                    NativeUi.toast(CoachConsultationsActivity.this,
                                            sanitize(message));
                                }
                            });
                }));
        dialog.show();
    }

    private String displayName(JSONObject item) {
        String name = item.optString("user_name", "").trim();
        if (name.isEmpty()) name = item.optString("member_name", "").trim();
        if (name.isEmpty()) {
            String accountId = item.optString("user_account_id", "");
            if (accountId.length() >= 4) {
                name = "康养用户 " + accountId.substring(accountId.length() - 4);
            } else {
                name = "康养用户";
            }
        }
        return name;
    }

    private String firstChar(String value) {
        if (value == null || value.trim().isEmpty()) return "康";
        return value.trim().substring(0, 1);
    }

    private String filterLabel(String value) {
        for (int i = 0; i < FILTER_VALUES.length; i++) {
            if (FILTER_VALUES[i].equals(value)) return FILTER_LABELS[i];
        }
        return value;
    }

    private String formatTime(String iso) {
        if (iso == null || iso.trim().isEmpty()) return "时间未知";
        try {
            OffsetDateTime time = OffsetDateTime.parse(iso);
            return time.atZoneSameInstant(ZoneId.systemDefault())
                    .format(DateTimeFormatter.ofPattern("MM-dd HH:mm"));
        } catch (Exception ignored) {
        }
        try {
            LocalDateTime time = LocalDateTime.parse(iso);
            return time.format(DateTimeFormatter.ofPattern("MM-dd HH:mm"));
        } catch (Exception ignored) {
        }
        String text = iso.replace('T', ' ');
        return text.length() > 16 ? text.substring(0, 16) : text;
    }

    private String sanitize(String message) {
        String text = NativeUi.prettyError(message);
        if (text == null) return "网络请求失败";
        // 后端历史文案中的旧称在展示前统一替换为当前口径。
        String[][] legacy = {
                {"\u533b\u751f", "康养师"},
                {"\u60a3\u8005", "用户"},
                {"\u95ee\u8bca", "咨询"},
                {"\u8bca\u7597", "咨询"},
                {"\u533b\u7597", "康养"},
                {"\u6cbb\u7597", "调理"}
        };
        for (String[] pair : legacy) text = text.replace(pair[0], pair[1]);
        return text;
    }

    private boolean handleAuthError(String message) {
        if (message == null) return false;
        if (redirected) return true;
        if (message.contains("HTTP 401")) {
            redirected = true;
            goLogin();
            return true;
        }
        return false;
    }

    private void goLogin() {
        Intent intent = new Intent(this, LoginActivity.class);
        intent.putExtra("role", "coach");
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
        startActivity(intent);
        finish();
    }
}
