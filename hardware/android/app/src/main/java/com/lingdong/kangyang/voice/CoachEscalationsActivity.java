package com.lingdong.kangyang.voice;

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
import android.widget.ScrollView;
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
 * 康养师升级工单（原生）：真实读取 /api/v1/clinical/escalations 与 /stats，
 * 支持详情 GET、认领 POST /assign、状态流转 PATCH /{id}、备注 POST /notes。
 */
public class CoachEscalationsActivity extends BaseActivity {
    private static final String BASE = "/api/v1/clinical/escalations";
    private static final String[] FILTER_VALUES = {"", "open", "in_progress", "closed"};
    private static final String[] FILTER_LABELS = {"全部", "待处理", "处理中", "已关闭"};

    private ApiClient api;
    private SessionStore store;

    private TextView tvOpen;
    private TextView tvInProgress;
    private TextView tvOverdue;
    private TextView tvTotal;
    private TextView tvStatsHint;
    private TextView tvCount;
    private LinearLayout filterRow;
    private LinearLayout stateContainer;
    private LinearLayout listContainer;

    private String filter = "";
    private int listSeq = 0;
    private int statsSeq = 0;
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
        loadAll();
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (!rootReady) return;
        if (!resumedOnce) {
            resumedOnce = true;
            return;
        }
        loadAll();
    }

    private View buildRoot() {
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setFitsSystemWindows(true);

        LinearLayout content = NativeUi.column(this);
        content.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 14),
                NativeUi.dp(this, 18), NativeUi.dp(this, 24));
        content.addView(buildHeader());

        content.addView(NativeUi.sectionTitle(this, "工单统计"));
        LinearLayout firstRow = NativeUi.row(this);
        tvOpen = statCard(firstRow, "待处理", R.color.care_purple, 0, 6);
        tvInProgress = statCard(firstRow, "处理中", R.color.care_green, 6, 0);
        content.addView(firstRow);

        LinearLayout secondRow = NativeUi.row(this);
        LinearLayout.LayoutParams secondLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        secondLp.topMargin = NativeUi.dp(this, 8);
        tvOverdue = statCard(secondRow, "逾期", R.color.care_sos, 6, 6);
        tvTotal = statCard(secondRow, "工单总数", R.color.care_ink, 6, 0);
        secondRow.setLayoutParams(secondLp);
        content.addView(secondRow);

        tvStatsHint = NativeUi.text(this, "", 9, NativeUi.color(this, R.color.care_sos), false);
        tvStatsHint.setPadding(NativeUi.dp(this, 2), NativeUi.dp(this, 8), 0, 0);
        tvStatsHint.setVisibility(View.GONE);
        tvStatsHint.setOnClickListener(v -> loadAll());
        content.addView(tvStatsHint);

        content.addView(buildFilters());
        tvCount = NativeUi.text(this, "正在加载工单…", 10,
                NativeUi.color(this, R.color.care_sub), false);
        tvCount.setPadding(NativeUi.dp(this, 2), NativeUi.dp(this, 8), 0, NativeUi.dp(this, 8));
        content.addView(tvCount);

        stateContainer = NativeUi.column(this);
        listContainer = NativeUi.column(this);
        listContainer.setVisibility(View.GONE);
        content.addView(stateContainer);
        content.addView(listContainer);

        NestedScrollView scroll = new NestedScrollView(this);
        scroll.setFillViewport(true);
        scroll.setOverScrollMode(View.OVER_SCROLL_NEVER);
        scroll.addView(content, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        root.addView(scroll, new LinearLayout.LayoutParams(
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
        titles.addView(NativeUi.eyebrow(this, "ESCALATIONS"));
        TextView title = NativeUi.title(this, "升级工单");
        title.setPadding(0, NativeUi.dp(this, 3), 0, 0);
        titles.addView(title);
        TextView subtitle = NativeUi.body(this, "高风险工单的认领、流转与处理备注");
        subtitle.setPadding(0, NativeUi.dp(this, 3), 0, 0);
        titles.addView(subtitle);
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));

        TextView refresh = NativeUi.text(this, "刷新", 10,
                NativeUi.color(this, R.color.care_purple_deep), true);
        refresh.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_lavender), 12));
        refresh.setPadding(NativeUi.dp(this, 11), NativeUi.dp(this, 6),
                NativeUi.dp(this, 11), NativeUi.dp(this, 6));
        refresh.setOnClickListener(v -> loadAll());
        header.addView(refresh);
        return header;
    }

    private TextView statCard(LinearLayout row, String label, int colorRes,
                              int topMarginDp, int rightMarginDp) {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setPadding(NativeUi.dp(this, 14), NativeUi.dp(this, 11),
                NativeUi.dp(this, 12), NativeUi.dp(this, 11));
        TextView value = NativeUi.text(this, "—", 21, NativeUi.color(this, colorRes), true);
        TextView labelView = NativeUi.text(this, label, 9,
                NativeUi.color(this, R.color.care_sub), true);
        labelView.setPadding(0, NativeUi.dp(this, 2), 0, 0);
        box.addView(value);
        box.addView(labelView);
        card.addView(box);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                0, NativeUi.dp(this, 76), 1);
        lp.topMargin = NativeUi.dp(this, topMarginDp);
        lp.rightMargin = NativeUi.dp(this, rightMarginDp);
        row.addView(card, lp);
        return value;
    }

    private View buildFilters() {
        HorizontalScrollView scroll = new HorizontalScrollView(this);
        scroll.setHorizontalScrollBarEnabled(false);
        scroll.setOverScrollMode(View.OVER_SCROLL_NEVER);
        filterRow = NativeUi.row(this);
        filterRow.setPadding(0, NativeUi.dp(this, 10), 0, NativeUi.dp(this, 4));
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
                loadList();
            });
            filterRow.addView(chip);
        }
    }

    private void loadAll() {
        loadStats();
        loadList();
    }

    private void loadStats() {
        if (api == null) return;
        final int seq = ++statsSeq;
        tvStatsHint.setVisibility(View.GONE);
        api.get(BASE + "/stats?scope=all", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (seq != statsSeq) return;
                JSONObject byStatus = data.optJSONObject("by_status");
                int open = byStatus != null ? byStatus.optInt("open", 0) : data.optInt("open", 0);
                int inProgress = byStatus != null ? byStatus.optInt("in_progress", 0)
                        : data.optInt("in_progress", 0);
                int closed = byStatus != null ? byStatus.optInt("closed", 0)
                        : data.optInt("closed", 0);
                int overdue = data.optInt("overdue", 0);
                int total = data.optInt("total", open + inProgress + closed);
                tvOpen.setText(String.valueOf(open));
                tvInProgress.setText(String.valueOf(inProgress));
                tvOverdue.setText(String.valueOf(overdue));
                tvTotal.setText(String.valueOf(total));
            }

            @Override
            public void onError(String message) {
                if (seq != statsSeq) return;
                if (handleAuthError(message)) return;
                tvOpen.setText("—");
                tvInProgress.setText("—");
                tvOverdue.setText("—");
                tvTotal.setText("—");
                tvStatsHint.setText(R.string.ujx_46ced42c12fd + shorten(sanitize(message)));
                tvStatsHint.setVisibility(View.VISIBLE);
            }
        });
    }

    private void loadList() {
        if (api == null) return;
        final int seq = ++listSeq;
        redirected = false;
        showLoading();
        tvCount.setText(R.string.ujx_3eb80ddd73c5);
        String path = BASE + "?scope=all&limit=100";
        if (!filter.isEmpty()) path += "&status=" + Uri.encode(filter);
        api.get(path, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (seq != listSeq) return;
                JSONArray items = data.optJSONArray("items");
                if (items == null) items = new JSONArray();
                int total = data.optInt("total", items.length());
                tvCount.setText(R.string.ujx_497064be1f41 + total + " 个工单"
                        + (filter.isEmpty() ? "" : " · " + filterLabel(filter)));
                if (items.length() == 0) {
                    showEmpty();
                } else {
                    renderList(items);
                }
            }

            @Override
            public void onError(String message) {
                if (seq != listSeq) return;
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
        TextView label = NativeUi.body(this, "正在加载工单…");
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
            stateContainer.addView(stateCard(R.drawable.ic_sparkle,
                    "暂无升级工单", "当用户在问询中出现高风险信号时，系统会生成升级工单。",
                    "刷新", this::loadAll));
        } else {
            stateContainer.addView(stateCard(R.drawable.ic_sparkle,
                    "当前筛选下没有工单", "可以切换到「全部」查看其他状态的工单。",
                    "查看全部", () -> {
                        filter = "";
                        renderFilters();
                        loadList();
                    }));
        }
    }

    private void showError(String message) {
        stateContainer.removeAllViews();
        stateContainer.setVisibility(View.VISIBLE);
        listContainer.setVisibility(View.GONE);
        stateContainer.addView(stateCard(R.drawable.ic_shield,
                "工单加载失败", message, "重试", this::loadList));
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
        iconRow.addView(NativeUi.iconCircle(this, icon, R.color.care_orange, R.color.care_peach));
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
            if (item != null) listContainer.addView(buildTicketCard(item));
        }
    }

    private View buildTicketCard(JSONObject ticket) {
        final String id = ticket.optString("id", "");
        String status = ticket.optString("status", "open");
        String level = ticket.optString("level", "urgent");
        String reason = ticket.optString("reason", "").trim();
        if (reason.isEmpty()) reason = "未填写工单原因";

        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setPadding(NativeUi.dp(this, 14), NativeUi.dp(this, 12),
                NativeUi.dp(this, 14), NativeUi.dp(this, 12));

        LinearLayout top = NativeUi.row(this);
        top.addView(levelBadge(level));
        top.addView(new View(this), new LinearLayout.LayoutParams(0, 1, 1));
        top.addView(statusBadge(status));
        box.addView(top);

        TextView reasonView = NativeUi.text(this, reason, 13,
                NativeUi.color(this, R.color.care_ink), false);
        reasonView.setPadding(0, NativeUi.dp(this, 10), 0, 0);
        reasonView.setMaxLines(3);
        reasonView.setEllipsize(TextUtils.TruncateAt.END);
        box.addView(reasonView);

        String contact = ticket.optString("contact", "");
        if (contact.trim().isEmpty()) contact = "—";
        TextView meta = NativeUi.text(this,
                "联系方式 " + contact + " · " + formatTime(ticket.optString("created_at", "")),
                9, NativeUi.color(this, R.color.care_sub), false);
        meta.setPadding(0, NativeUi.dp(this, 9), 0, 0);
        box.addView(meta);

        String assignee = ticket.optString("assignee", "").trim();
        LinearLayout bottom = NativeUi.row(this);
        bottom.setPadding(0, NativeUi.dp(this, 6), 0, 0);
        TextView owner = NativeUi.text(this,
                assignee.isEmpty() ? "未认领" : "处理人 " + assignee,
                9, NativeUi.color(this, R.color.care_muted), false);
        bottom.addView(owner, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        boolean overdue = ticket.optBoolean("overdue", false);
        TextView sla = NativeUi.text(this, slaText(ticket), 9,
                NativeUi.color(this, overdue ? R.color.care_sos : R.color.care_sub), true);
        bottom.addView(sla);
        box.addView(bottom);

        card.addView(box);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = NativeUi.dp(this, 10);
        card.setLayoutParams(lp);
        card.setOnClickListener(v -> openDetail(id));
        return card;
    }

    private TextView levelBadge(String level) {
        String label;
        int textColor;
        int bgColor;
        switch (level) {
            case "emergency":
                label = "急症";
                textColor = R.color.care_sos;
                bgColor = R.color.care_peach;
                break;
            case "crisis":
                label = "心理危机";
                textColor = R.color.care_sos;
                bgColor = R.color.care_peach;
                break;
            case "urgent":
                label = "紧急";
                textColor = R.color.care_warning;
                bgColor = R.color.care_peach;
                break;
            case "routine":
                label = "一般";
                textColor = R.color.care_purple_deep;
                bgColor = R.color.care_lavender;
                break;
            default:
                label = level.isEmpty() ? "未分级" : level;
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

    private TextView statusBadge(String status) {
        String label;
        int textColor;
        int bgColor;
        switch (status) {
            case "in_progress":
                label = "处理中";
                textColor = R.color.care_green;
                bgColor = R.color.care_mint;
                break;
            case "closed":
                label = "已关闭";
                textColor = R.color.care_sub;
                bgColor = R.color.care_soft;
                break;
            case "open":
            default:
                label = "open".equals(status) ? "待处理" : (status.isEmpty() ? "未知" : status);
                textColor = R.color.care_purple_deep;
                bgColor = R.color.care_lavender;
                break;
        }
        TextView badge = NativeUi.text(this, label, 9, NativeUi.color(this, textColor), true);
        badge.setBackground(NativeUi.rounded(this, NativeUi.color(this, bgColor), 10));
        badge.setPadding(NativeUi.dp(this, 8), NativeUi.dp(this, 3),
                NativeUi.dp(this, 8), NativeUi.dp(this, 3));
        return badge;
    }

    private void openDetail(String id) {
        if (id == null || id.isEmpty()) {
            NativeUi.toast(this, "工单信息不完整，请刷新后重试");
            return;
        }
        final AlertDialog loading = progressDialog("正在加载工单详情…");
        loading.show();
        api.get(BASE + "/" + Uri.encode(id), new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                dismissSafely(loading);
                JSONObject ticket = data.optJSONObject("ticket");
                if (ticket == null) ticket = data;
                showDetailDialog(ticket);
            }

            @Override
            public void onError(String message) {
                dismissSafely(loading);
                if (handleAuthError(message)) return;
                retryDialog("工单详情加载失败", sanitize(message), () -> openDetail(id));
            }
        });
    }

    private void showDetailDialog(final JSONObject ticket) {
        final String id = ticket.optString("id", "");
        final String status = ticket.optString("status", "open");
        final String level = ticket.optString("level", "urgent");
        String reason = ticket.optString("reason", "").trim();
        if (reason.isEmpty()) reason = "未填写工单原因";

        ScrollView scroll = new ScrollView(this);
        final LinearLayout box = NativeUi.column(this);
        box.setPadding(NativeUi.dp(this, 20), NativeUi.dp(this, 8),
                NativeUi.dp(this, 20), NativeUi.dp(this, 8));

        LinearLayout badges = NativeUi.row(this);
        badges.addView(levelBadge(level));
        View spacer = new View(this);
        badges.addView(spacer, new LinearLayout.LayoutParams(
                NativeUi.dp(this, 8), NativeUi.dp(this, 1)));
        badges.addView(statusBadge(status));
        box.addView(badges);

        TextView reasonView = NativeUi.text(this, reason, 14,
                NativeUi.color(this, R.color.care_ink), false);
        reasonView.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_soft), 14));
        reasonView.setPadding(NativeUi.dp(this, 12), NativeUi.dp(this, 10),
                NativeUi.dp(this, 12), NativeUi.dp(this, 10));
        LinearLayout.LayoutParams reasonLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        reasonLp.topMargin = NativeUi.dp(this, 12);
        reasonView.setLayoutParams(reasonLp);
        box.addView(reasonView);

        String contact = ticket.optString("contact", "");
        addDetailRow(box, "联系方式", contact.trim().isEmpty() ? "—" : contact);
        String assignee = ticket.optString("assignee", "").trim();
        addDetailRow(box, "处理人", assignee.isEmpty() ? "未认领" : assignee);
        addDetailRow(box, "创建时间", formatTime(ticket.optString("created_at", "")));
        String dueAt = ticket.optString("sla_due_at", "");
        addDetailRow(box, "SLA 截止",
                (dueAt.isEmpty() ? "未设置" : formatTime(dueAt)) + " · " + slaText(ticket));

        TextView notesTitle = NativeUi.sectionTitle(this, "处理备注");
        box.addView(notesTitle);
        JSONArray notes = ticket.optJSONArray("notes");
        if (notes == null || notes.length() == 0) {
            TextView empty = NativeUi.body(this, "暂无处理备注。");
            empty.setPadding(0, 0, 0, NativeUi.dp(this, 4));
            box.addView(empty);
        } else {
            for (int i = 0; i < notes.length(); i++) {
                JSONObject note = notes.optJSONObject(i);
                if (note == null) continue;
                String text = note.optString("text", note.optString("content", "")).trim();
                if (text.isEmpty()) continue;
                String author = note.optString("author", "").trim();
                String at = formatTime(note.optString("created_at", ""));
                TextView noteView = NativeUi.text(this,
                        (author.isEmpty() ? "处理记录" : author) + " · " + at + "\n" + text,
                        10, NativeUi.color(this, R.color.care_sub), false);
                noteView.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_soft), 12));
                noteView.setPadding(NativeUi.dp(this, 10), NativeUi.dp(this, 8),
                        NativeUi.dp(this, 10), NativeUi.dp(this, 8));
                LinearLayout.LayoutParams noteLp = new LinearLayout.LayoutParams(
                        ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                noteLp.bottomMargin = NativeUi.dp(this, 6);
                noteView.setLayoutParams(noteLp);
                box.addView(noteView);
            }
        }

        final AlertDialog dialog = new AlertDialog.Builder(this)
                .setTitle(R.string.ujx_90e24acc91ef)
                .setView(scroll)
                .setNegativeButton(R.string.ujx_6c14bd7f6f9e, null)
                .create();
        scroll.addView(box, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));

        box.addView(NativeUi.sectionTitle(this, "工单操作"));
        if (!"closed".equals(status)) {
            if (assignee.isEmpty()) {
                MaterialButton assign = NativeUi.ghostButton(this, "认领工单");
                LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                        ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                lp.bottomMargin = NativeUi.dp(this, 8);
                assign.setLayoutParams(lp);
                assign.setOnClickListener(v -> assignTicket(dialog, id));
                box.addView(assign);
            }
            if ("open".equals(status)) {
                MaterialButton start = NativeUi.primaryButton(this, "开始处理");
                LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                        ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                lp.bottomMargin = NativeUi.dp(this, 8);
                start.setLayoutParams(lp);
                start.setOnClickListener(v -> patchStatus(dialog, id, "in_progress"));
                box.addView(start);
            } else if ("in_progress".equals(status)) {
                MaterialButton close = NativeUi.primaryButton(this, "关闭工单");
                LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                        ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
                lp.bottomMargin = NativeUi.dp(this, 8);
                close.setLayoutParams(lp);
                close.setOnClickListener(v -> showCloseDialog(dialog, id));
                box.addView(close);
            }
        } else {
            TextView closed = NativeUi.body(this, "该工单已关闭，仍可补充处理备注。");
            closed.setPadding(0, 0, 0, 0);
            box.addView(closed);
        }
        MaterialButton note = NativeUi.ghostButton(this, "添加处理备注");
        LinearLayout.LayoutParams noteLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        noteLp.topMargin = NativeUi.dp(this, 8);
        note.setLayoutParams(noteLp);
        note.setOnClickListener(v -> showNoteDialog(dialog, id));
        box.addView(note);
        dialog.show();
    }

    private void addDetailRow(LinearLayout parent, String label, String value) {
        LinearLayout row = NativeUi.row(this);
        row.setPadding(0, NativeUi.dp(this, 8), 0, 0);
        TextView labelView = NativeUi.text(this, label, 10,
                NativeUi.color(this, R.color.care_muted), false);
        labelView.setMinWidth(NativeUi.dp(this, 66));
        row.addView(labelView);
        TextView valueView = NativeUi.text(this, value, 11,
                NativeUi.color(this, R.color.care_ink), false);
        row.addView(valueView, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        parent.addView(row);
    }

    private void assignTicket(final AlertDialog detail, String id) {
        final AlertDialog busy = progressDialog("正在认领工单…");
        busy.show();
        JSONObject body = new JSONObject();
        try {
            body.put("assignee", currentAssignee());
        } catch (Exception e) {
            dismissSafely(busy);
            NativeUi.toast(this, "处理人信息有误，请重新登录后重试");
            return;
        }
        api.post(BASE + "/" + Uri.encode(id) + "/assign", body, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                dismissSafely(busy);
                dismissSafely(detail);
                NativeUi.toast(CoachEscalationsActivity.this, "工单已认领");
                loadAll();
            }

            @Override
            public void onError(String message) {
                dismissSafely(busy);
                if (handleAuthError(message)) return;
                NativeUi.toast(CoachEscalationsActivity.this, sanitize(message));
            }
        });
    }

    private void patchStatus(final AlertDialog detail, String id, String status) {
        final AlertDialog busy = progressDialog("正在更新工单状态…");
        busy.show();
        JSONObject body = new JSONObject();
        try {
            body.put("status", status);
        } catch (Exception e) {
            dismissSafely(busy);
            return;
        }
        api.patch(BASE + "/" + Uri.encode(id), body, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                dismissSafely(busy);
                dismissSafely(detail);
                NativeUi.toast(CoachEscalationsActivity.this, "工单状态已更新");
                loadAll();
            }

            @Override
            public void onError(String message) {
                dismissSafely(busy);
                if (handleAuthError(message)) return;
                NativeUi.toast(CoachEscalationsActivity.this, sanitize(message));
            }
        });
    }

    private void showCloseDialog(final AlertDialog detail, String id) {
        LinearLayout box = NativeUi.column(this);
        box.setPadding(NativeUi.dp(this, 20), NativeUi.dp(this, 6),
                NativeUi.dp(this, 20), 0);
        box.addView(NativeUi.body(this, "关闭后该工单不再计入待处理；可写一条处理结论。"));
        final android.widget.EditText noteInput = NativeUi.input(this,
                "处理结论（可选，500 字以内）", true);
        box.addView(noteInput);
        final AlertDialog dialog = new AlertDialog.Builder(this)
                .setTitle(R.string.ujx_992e0f5bd8e1)
                .setView(box)
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .setPositiveButton(R.string.ujx_992e0f5bd8e1, null)
                .create();
        dialog.setOnShowListener(d -> dialog.getButton(DialogInterface.BUTTON_POSITIVE)
                .setOnClickListener(v -> {
                    android.widget.Button positive =
                            dialog.getButton(DialogInterface.BUTTON_POSITIVE);
                    String note = noteInput.getText() == null ? ""
                            : noteInput.getText().toString().trim();
                    if (note.length() > 500) {
                        noteInput.setError("处理结论不能超过 500 字");
                        return;
                    }
                    positive.setEnabled(false);
                    positive.setText(R.string.ujx_17e519c5a6bd);
                    JSONObject body = new JSONObject();
                    try {
                        body.put("status", "closed");
                        if (!note.isEmpty()) body.put("note", note);
                    } catch (Exception ignored) {
                        positive.setEnabled(true);
                        positive.setText(R.string.ujx_992e0f5bd8e1);
                        return;
                    }
                    api.patch(BASE + "/" + Uri.encode(id), body, new ApiClient.JsonCallback() {
                        @Override
                        public void onSuccess(JSONObject data) {
                            dismissSafely(dialog);
                            dismissSafely(detail);
                            NativeUi.toast(CoachEscalationsActivity.this, "工单已关闭");
                            loadAll();
                        }

                        @Override
                        public void onError(String message) {
                            positive.setEnabled(true);
                            positive.setText(R.string.ujx_992e0f5bd8e1);
                            if (handleAuthError(message)) return;
                            NativeUi.toast(CoachEscalationsActivity.this, sanitize(message));
                        }
                    });
                }));
        dialog.show();
    }

    private void showNoteDialog(final AlertDialog detail, String id) {
        LinearLayout box = NativeUi.column(this);
        box.setPadding(NativeUi.dp(this, 20), NativeUi.dp(this, 6),
                NativeUi.dp(this, 20), 0);
        box.addView(NativeUi.body(this, "记录联系结果、处理经过或后续安排。"));
        final android.widget.EditText noteInput = NativeUi.input(this,
                "处理备注（必填，2000 字以内）", true);
        box.addView(noteInput);
        final AlertDialog dialog = new AlertDialog.Builder(this)
                .setTitle(R.string.ujx_dd6c3b9f3349)
                .setView(box)
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .setPositiveButton(R.string.ujx_606e82096d63, null)
                .create();
        dialog.setOnShowListener(d -> dialog.getButton(DialogInterface.BUTTON_POSITIVE)
                .setOnClickListener(v -> {
                    android.widget.Button positive =
                            dialog.getButton(DialogInterface.BUTTON_POSITIVE);
                    String text = noteInput.getText() == null ? ""
                            : noteInput.getText().toString().trim();
                    if (text.isEmpty()) {
                        noteInput.setError("请填写处理备注");
                        return;
                    }
                    if (text.length() > 2000) {
                        noteInput.setError("处理备注不能超过 2000 字");
                        return;
                    }
                    positive.setEnabled(false);
                    positive.setText(R.string.ujx_6644f06197a4);
                    JSONObject body = new JSONObject();
                    try {
                        body.put("text", text);
                    } catch (Exception ignored) {
                        positive.setEnabled(true);
                        positive.setText(R.string.ujx_606e82096d63);
                        return;
                    }
                    api.post(BASE + "/" + Uri.encode(id) + "/notes", body,
                            new ApiClient.JsonCallback() {
                                @Override
                                public void onSuccess(JSONObject data) {
                                    dismissSafely(dialog);
                                    dismissSafely(detail);
                                    NativeUi.toast(CoachEscalationsActivity.this, "处理备注已保存");
                                    loadAll();
                                }

                                @Override
                                public void onError(String message) {
                                    positive.setEnabled(true);
                                    positive.setText(R.string.ujx_606e82096d63);
                                    if (handleAuthError(message)) return;
                                    NativeUi.toast(CoachEscalationsActivity.this,
                                            sanitize(message));
                                }
                            });
                }));
        dialog.show();
    }

    private AlertDialog progressDialog(String message) {
        LinearLayout box = NativeUi.column(this);
        box.setGravity(Gravity.CENTER_HORIZONTAL);
        box.setPadding(NativeUi.dp(this, 28), NativeUi.dp(this, 24),
                NativeUi.dp(this, 28), NativeUi.dp(this, 20));
        ProgressBar progress = new ProgressBar(this);
        progress.setIndeterminateTintList(android.content.res.ColorStateList.valueOf(
                NativeUi.color(this, R.color.care_purple)));
        box.addView(progress, new LinearLayout.LayoutParams(
                NativeUi.dp(this, 28), NativeUi.dp(this, 28)));
        TextView text = NativeUi.body(this, message);
        text.setGravity(Gravity.CENTER);
        text.setPadding(0, NativeUi.dp(this, 10), 0, 0);
        box.addView(text);
        return new AlertDialog.Builder(this).setView(box).setCancelable(false).create();
    }

    private void retryDialog(String title, String message, Runnable retry) {
        new AlertDialog.Builder(this)
                .setTitle(title)
                .setMessage(message)
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .setPositiveButton(R.string.ujx_e2d53a6d3a6a, (dialog, which) -> retry.run())
                .show();
    }

    private void dismissSafely(AlertDialog dialog) {
        if (dialog == null) return;
        try {
            if (dialog.isShowing()) dialog.dismiss();
        } catch (Exception ignored) {
        }
    }

    private String currentAssignee() {
        String name = store.displayName();
        String email = store.email();
        if ((name == null || name.trim().isEmpty() || "康养用户".equals(name))
                && email != null && !email.trim().isEmpty()) {
            name = email;
        }
        if (name == null || name.trim().isEmpty()) name = "康养师";
        name = name.trim();
        return name.length() > 64 ? name.substring(0, 64) : name;
    }

    private String slaText(JSONObject ticket) {
        if ("closed".equals(ticket.optString("status", ""))) return "已关闭";
        long due = parseIsoMillis(ticket.optString("sla_due_at", ""));
        if (due <= 0) {
            long created = parseIsoMillis(ticket.optString("created_at", ""));
            int minutes = ticket.optInt("sla_minutes", 0);
            if (minutes <= 0) {
                String level = ticket.optString("level", "");
                minutes = "emergency".equals(level) || "crisis".equals(level) ? 15
                        : ("urgent".equals(level) ? 120 : 1440);
            }
            if (created > 0) due = created + minutes * 60000L;
        }
        if (due <= 0) return "SLA 未设置";
        long diff = due - System.currentTimeMillis();
        if (diff < 0) return "已逾期 " + duration(-diff);
        return "SLA 剩余 " + duration(diff);
    }

    private String duration(long millis) {
        long minutes = Math.max(0, millis / 60000);
        if (minutes < 1) return "<1 分钟";
        if (minutes < 60) return minutes + " 分钟";
        long hours = minutes / 60;
        long rest = minutes % 60;
        if (hours < 24) return hours + " 小时" + (rest > 0 ? " " + rest + " 分" : "");
        long days = hours / 24;
        long restHours = hours % 24;
        return days + " 天" + (restHours > 0 ? " " + restHours + " 小时" : "");
    }

    private long parseIsoMillis(String iso) {
        if (iso == null || iso.trim().isEmpty()) return 0;
        try {
            return OffsetDateTime.parse(iso).toInstant().toEpochMilli();
        } catch (Exception ignored) {
        }
        try {
            return LocalDateTime.parse(iso).atZone(ZoneId.systemDefault()).toInstant().toEpochMilli();
        } catch (Exception ignored) {
        }
        return 0;
    }

    private String formatTime(String iso) {
        long millis = parseIsoMillis(iso);
        if (millis <= 0) {
            if (iso == null || iso.trim().isEmpty()) return "时间未知";
            String text = iso.replace('T', ' ');
            return text.length() > 16 ? text.substring(0, 16) : text;
        }
        return OffsetDateTime.ofInstant(java.time.Instant.ofEpochMilli(millis), ZoneId.systemDefault())
                .format(DateTimeFormatter.ofPattern("MM-dd HH:mm"));
    }

    private String filterLabel(String value) {
        for (int i = 0; i < FILTER_VALUES.length; i++) {
            if (FILTER_VALUES[i].equals(value)) return FILTER_LABELS[i];
        }
        return value;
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

    private String shorten(String text) {
        if (text == null) return "网络请求失败";
        return text.length() > 48 ? text.substring(0, 48) + "…" : text;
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
