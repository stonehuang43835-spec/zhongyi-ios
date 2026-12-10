package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.content.res.ColorStateList;
import android.os.Bundle;
import android.text.TextUtils;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.ImageView;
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

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/**
 * 康养师原生工作台：身份与认证状态、咨询/工单真实统计、快捷入口与退出登录。
 * 数据来源：/api/v1/professional/profile、/api/v1/professional/consultations、
 * /api/v1/clinical/escalations/stats（全部为真实请求，界面由原生 View 构建）。
 */
public class CoachMainActivity extends BaseActivity {
    private ApiClient api;
    private SessionStore store;
    private NestedScrollView scrollView;

    private TextView tvAvatar;
    private TextView tvName;
    private TextView tvCert;
    private TextView tvOnline;
    private View onlineDot;
    private TextView tvSync;
    private TextView btnRetry;
    private ProgressBar syncProgress;
    private TextView tvPending;
    private TextView tvActive;
    private TextView tvEscOpen;
    private TextView tvEscOverdue;
    private TextView tvEscSummary;
    private TextView tvEmptyHint;

    private int requestSeq = 0;
    private int pendingRequests = 0;
    private int errorCount = 0;
    private String firstError;
    private boolean redirected = false;
    private boolean rootReady = false;
    private boolean resumedOnce = false;
    private int consultationTotal = -1;
    private int escalationTotal = -1;

    private static class Stat {
        MaterialCardView card;
        TextView value;
    }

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
        UpdateManager.check(this, false);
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
        TextView welcome = NativeUi.body(this, "把每一次咨询跟好，也把每一次升级接住。");
        welcome.setPadding(0, NativeUi.dp(this, 10), 0, NativeUi.dp(this, 12));
        content.addView(welcome);
        content.addView(buildSyncCard());

        content.addView(NativeUi.sectionTitle(this, "工作台概览"));
        LinearLayout firstRow = NativeUi.row(this);
        Stat pending = statCard("待接咨询", "用户正在等待回应", R.color.care_purple);
        Stat active = statCard("进行中", "已回复、待继续跟进", R.color.care_green);
        tvPending = pending.value;
        tvActive = active.value;
        firstRow.addView(pending.card, weightParams(0, 6));
        firstRow.addView(active.card, weightParams(6, 0));
        content.addView(firstRow);

        LinearLayout secondRow = NativeUi.row(this);
        Stat escOpen = statCard("待处理工单", "需要尽快响应", R.color.care_orange);
        Stat escOverdue = statCard("逾期工单", "已超过响应时限", R.color.care_sos);
        tvEscOpen = escOpen.value;
        tvEscOverdue = escOverdue.value;
        secondRow.addView(escOpen.card, weightParams(6, 6));
        secondRow.addView(escOverdue.card, weightParams(6, 0));
        LinearLayout.LayoutParams secondLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        secondLp.topMargin = NativeUi.dp(this, 8);
        secondRow.setLayoutParams(secondLp);
        content.addView(secondRow);

        tvEmptyHint = NativeUi.body(this, "暂无待办，新的咨询或升级工单会出现在这里。");
        tvEmptyHint.setTextColor(NativeUi.color(this, R.color.care_muted));
        tvEmptyHint.setPadding(NativeUi.dp(this, 4), NativeUi.dp(this, 10), NativeUi.dp(this, 4), 0);
        tvEmptyHint.setVisibility(View.GONE);
        content.addView(tvEmptyHint);

        content.addView(buildEscalationSummary());

        content.addView(NativeUi.sectionTitle(this, "快捷入口"));
        addEntry(content, R.drawable.ic_chat, R.color.care_purple, "咨询工作台",
                "查看待接咨询，进入问询或结束咨询", () -> openCoach(CoachConsultationsActivity.class));
        addEntry(content, R.drawable.ic_sparkle, R.color.care_orange, "升级工单",
                "认领、流转工单，记录处理备注", () -> openCoach(CoachEscalationsActivity.class));
        addEntry(content, R.drawable.ic_user, R.color.care_green, "我的资料",
                "擅长领域、简介与认证状态", () -> openCoach(CoachProfileActivity.class));

        MaterialButton logout = NativeUi.ghostButton(this, "退出登录");
        logout.setTextColor(NativeUi.color(this, R.color.care_sos));
        logout.setBackgroundTintList(ColorStateList.valueOf(NativeUi.color(this, R.color.care_peach)));
        LinearLayout.LayoutParams logoutLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        logoutLp.topMargin = NativeUi.dp(this, 18);
        logout.setLayoutParams(logoutLp);
        logout.setOnClickListener(v -> confirmLogout());
        content.addView(logout);

        TextView footer = NativeUi.text(this, "内容用于日常康养参考，不替代专业判断。",
                9, NativeUi.color(this, R.color.care_muted), false);
        footer.setGravity(Gravity.CENTER);
        footer.setPadding(0, NativeUi.dp(this, 14), 0, NativeUi.dp(this, 8));
        content.addView(footer);

        scrollView = new NestedScrollView(this);
        scrollView.setFillViewport(true);
        scrollView.setOverScrollMode(View.OVER_SCROLL_NEVER);
        scrollView.addView(content, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        root.addView(scrollView, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        root.addView(buildBottomBar(), new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        return root;
    }

    private View buildHeader() {
        LinearLayout header = NativeUi.row(this);

        tvAvatar = NativeUi.text(this, "康", 20, NativeUi.color(this, R.color.care_purple_deep), true);
        tvAvatar.setGravity(Gravity.CENTER);
        tvAvatar.setBackgroundResource(R.drawable.bg_avatar);
        header.addView(tvAvatar, new LinearLayout.LayoutParams(NativeUi.dp(this, 52), NativeUi.dp(this, 52)));

        LinearLayout identity = NativeUi.column(this);
        identity.setPadding(NativeUi.dp(this, 12), 0, NativeUi.dp(this, 8), 0);
        tvName = NativeUi.text(this, "康养师工作台", 19, NativeUi.color(this, R.color.care_ink), true);
        tvName.setSingleLine(true);
        tvName.setEllipsize(TextUtils.TruncateAt.END);
        identity.addView(tvName);

        LinearLayout meta = NativeUi.row(this);
        meta.setPadding(0, NativeUi.dp(this, 5), 0, 0);
        tvCert = NativeUi.text(this, getString(R.string.lk_loading, 5), 9,
                NativeUi.color(this, R.color.care_purple_deep), true);
        tvCert.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_lavender), 10));
        tvCert.setPadding(NativeUi.dp(this, 8), NativeUi.dp(this, 3),
                NativeUi.dp(this, 8), NativeUi.dp(this, 3));
        meta.addView(tvCert);

        onlineDot = new View(this);
        onlineDot.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_muted), 4));
        LinearLayout.LayoutParams dotLp = new LinearLayout.LayoutParams(
                NativeUi.dp(this, 7), NativeUi.dp(this, 7));
        dotLp.leftMargin = NativeUi.dp(this, 10);
        dotLp.rightMargin = NativeUi.dp(this, 5);
        meta.addView(onlineDot, dotLp);

        tvOnline = NativeUi.text(this, "在线状态未知", 10, NativeUi.color(this, R.color.care_sub), false);
        meta.addView(tvOnline);
        identity.addView(meta);
        header.addView(identity, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));

        FrameLayout logout = new FrameLayout(this);
        logout.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 21));
        logout.addView(NativeUi.icon(this, R.drawable.ic_logout, R.color.care_sos),
                new FrameLayout.LayoutParams(NativeUi.dp(this, 18), NativeUi.dp(this, 18), Gravity.CENTER));
        logout.setContentDescription("退出登录");
        logout.setOnClickListener(v -> confirmLogout());
        header.addView(logout, new LinearLayout.LayoutParams(NativeUi.dp(this, 42), NativeUi.dp(this, 42)));
        return header;
    }

    private View buildSyncCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout row = NativeUi.row(this);
        row.setPadding(NativeUi.dp(this, 12), NativeUi.dp(this, 10),
                NativeUi.dp(this, 10), NativeUi.dp(this, 10));
        syncProgress = new ProgressBar(this, null, android.R.attr.progressBarStyleSmall);
        syncProgress.setIndeterminateTintList(ColorStateList.valueOf(
                NativeUi.color(this, R.color.care_purple)));
        row.addView(syncProgress, new LinearLayout.LayoutParams(
                NativeUi.dp(this, 18), NativeUi.dp(this, 18)));

        tvSync = NativeUi.text(this, "正在同步工作台数据…", 10,
                NativeUi.color(this, R.color.care_sub), false);
        tvSync.setPadding(NativeUi.dp(this, 8), 0, NativeUi.dp(this, 6), 0);
        row.addView(tvSync, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));

        btnRetry = NativeUi.text(this, "重试", 10, NativeUi.color(this, R.color.care_purple_deep), true);
        btnRetry.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_lavender), 12));
        btnRetry.setPadding(NativeUi.dp(this, 11), NativeUi.dp(this, 5),
                NativeUi.dp(this, 11), NativeUi.dp(this, 5));
        btnRetry.setVisibility(View.GONE);
        btnRetry.setOnClickListener(v -> load());
        row.addView(btnRetry);
        card.addView(row);

        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = NativeUi.dp(this, 4);
        card.setLayoutParams(lp);
        return card;
    }

    private Stat statCard(String label, String hint, int colorRes) {
        Stat stat = new Stat();
        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setPadding(NativeUi.dp(this, 14), NativeUi.dp(this, 12),
                NativeUi.dp(this, 12), NativeUi.dp(this, 12));
        stat.value = NativeUi.text(this, "—", 24, NativeUi.color(this, colorRes), true);
        TextView labelView = NativeUi.text(this, label, 10, NativeUi.color(this, R.color.care_ink), true);
        labelView.setPadding(0, NativeUi.dp(this, 3), 0, 0);
        TextView hintView = NativeUi.text(this, hint, 9, NativeUi.color(this, R.color.care_muted), false);
        hintView.setPadding(0, NativeUi.dp(this, 2), 0, 0);
        box.addView(stat.value);
        box.addView(labelView);
        box.addView(hintView);
        card.addView(box);
        stat.card = card;
        return stat;
    }

    private LinearLayout.LayoutParams weightParams(int topMarginDp, int rightMarginDp) {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                0, NativeUi.dp(this, 98), 1);
        lp.topMargin = NativeUi.dp(this, topMarginDp);
        lp.rightMargin = NativeUi.dp(this, rightMarginDp);
        return lp;
    }

    private View buildEscalationSummary() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout row = NativeUi.row(this);
        row.setPadding(NativeUi.dp(this, 14), NativeUi.dp(this, 12),
                NativeUi.dp(this, 12), NativeUi.dp(this, 12));
        row.addView(NativeUi.iconCircle(this, R.drawable.ic_sparkle,
                R.color.care_orange, R.color.care_peach));
        LinearLayout text = NativeUi.column(this);
        text.setPadding(NativeUi.dp(this, 12), 0, NativeUi.dp(this, 6), 0);
        text.addView(NativeUi.text(this, "工单概况", 13,
                NativeUi.color(this, R.color.care_ink), true));
        tvEscSummary = NativeUi.text(this, "正在同步工单统计…", 10,
                NativeUi.color(this, R.color.care_sub), false);
        tvEscSummary.setPadding(0, NativeUi.dp(this, 3), 0, 0);
        text.addView(tvEscSummary);
        row.addView(text, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        row.addView(NativeUi.icon(this, R.drawable.ic_chevron, R.color.care_muted),
                new LinearLayout.LayoutParams(NativeUi.dp(this, 15), NativeUi.dp(this, 15)));
        card.addView(row);

        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(this, 8);
        card.setLayoutParams(lp);
        card.setOnClickListener(v -> openCoach(CoachEscalationsActivity.class));
        return card;
    }

    private void addEntry(LinearLayout parent, int icon, int tint, String title,
                          String subtitle, Runnable action) {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout row = NativeUi.row(this);
        row.setPadding(NativeUi.dp(this, 14), NativeUi.dp(this, 12),
                NativeUi.dp(this, 12), NativeUi.dp(this, 12));
        row.addView(NativeUi.iconCircle(this, icon, tint, R.color.care_lavender));
        LinearLayout text = NativeUi.column(this);
        text.setPadding(NativeUi.dp(this, 12), 0, 0, 0);
        text.addView(NativeUi.text(this, title, 13, NativeUi.color(this, R.color.care_ink), true));
        TextView subtitleView = NativeUi.text(this, subtitle, 10,
                NativeUi.color(this, R.color.care_sub), false);
        subtitleView.setPadding(0, NativeUi.dp(this, 2), 0, 0);
        text.addView(subtitleView);
        row.addView(text, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        row.addView(NativeUi.icon(this, R.drawable.ic_chevron, R.color.care_muted),
                new LinearLayout.LayoutParams(NativeUi.dp(this, 15), NativeUi.dp(this, 15)));
        card.addView(row);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = NativeUi.dp(this, 8);
        card.setLayoutParams(lp);
        card.setOnClickListener(v -> action.run());
        parent.addView(card);
    }

    private View buildBottomBar() {
        LinearLayout bar = NativeUi.row(this);
        bar.setBackgroundColor(NativeUi.color(this, R.color.care_surface));
        bar.setPadding(NativeUi.dp(this, 8), NativeUi.dp(this, 4),
                NativeUi.dp(this, 8), NativeUi.dp(this, 8));
        bar.setElevation(NativeUi.dp(this, 10));

        int[] icons = {R.drawable.ic_home, R.drawable.ic_chat,
                R.drawable.ic_sparkle, R.drawable.ic_user};
        String[] labels = {"概览", "咨询", "工单", "我的"};
        for (int i = 0; i < labels.length; i++) {
            final int index = i;
            boolean selected = index == 0;
            LinearLayout item = NativeUi.column(this);
            item.setGravity(Gravity.CENTER_HORIZONTAL);
            item.setPadding(0, NativeUi.dp(this, 5), 0, 0);
            FrameLayout iconBox = new FrameLayout(this);
            if (selected) {
                iconBox.setBackground(NativeUi.rounded(this,
                        NativeUi.color(this, R.color.care_lavender), 16));
            }
            ImageView icon = NativeUi.icon(this, icons[i],
                    selected ? R.color.care_purple : R.color.care_muted);
            iconBox.addView(icon, new FrameLayout.LayoutParams(
                    NativeUi.dp(this, 19), NativeUi.dp(this, 19), Gravity.CENTER));
            item.addView(iconBox, new LinearLayout.LayoutParams(
                    NativeUi.dp(this, 34), NativeUi.dp(this, 30)));
            TextView label = NativeUi.text(this, labels[i], 10,
                    NativeUi.color(this, selected ? R.color.care_purple : R.color.care_muted),
                    selected);
            label.setGravity(Gravity.CENTER);
            label.setPadding(0, NativeUi.dp(this, 3), 0, 0);
            item.addView(label);
            item.setOnClickListener(v -> {
                if (index == 0) {
                    if (scrollView != null) scrollView.smoothScrollTo(0, 0);
                    load();
                } else if (index == 1) {
                    openCoach(CoachConsultationsActivity.class);
                } else if (index == 2) {
                    openCoach(CoachEscalationsActivity.class);
                } else {
                    openCoach(CoachProfileActivity.class);
                }
            });
            bar.addView(item, new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        }
        return bar;
    }

    private void load() {
        if (api == null) return;
        final int seq = ++requestSeq;
        pendingRequests = 3;
        errorCount = 0;
        firstError = null;
        redirected = false;
        syncProgress.setVisibility(View.VISIBLE);
        btnRetry.setVisibility(View.GONE);
        tvSync.setText(R.string.ujx_2230a61bce94);
        tvSync.setTextColor(NativeUi.color(this, R.color.care_sub));
        tvEmptyHint.setVisibility(View.GONE);

        api.get("/api/v1/professional/profile", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (seq != requestSeq) return;
                applyProfile(data);
                finishOne(seq);
            }

            @Override
            public void onError(String message) {
                if (seq != requestSeq) return;
                markError(message);
                finishOne(seq);
            }
        });

        api.get("/api/v1/professional/consultations?limit=50", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (seq != requestSeq) return;
                applyConsultations(data);
                finishOne(seq);
            }

            @Override
            public void onError(String message) {
                if (seq != requestSeq) return;
                markError(message);
                finishOne(seq);
            }
        });

        api.get("/api/v1/clinical/escalations/stats?scope=all", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (seq != requestSeq) return;
                applyEscalations(data);
                finishOne(seq);
            }

            @Override
            public void onError(String message) {
                if (seq != requestSeq) return;
                markError(message);
                finishOne(seq);
            }
        });
    }

    private void applyProfile(JSONObject data) {
        JSONObject profile = data.optJSONObject("profile");
        if (profile == null) profile = data;
        String name = profile.optString("real_name", "").trim();
        if (name.isEmpty()) name = store.displayName().trim();
        if (name.isEmpty() || "康养用户".equals(name)) name = "康养师";
        tvName.setText(name);
        tvAvatar.setText(name.substring(0, 1));

        String status = profile.optString("status", "draft");
        String reason = profile.optString("rejection_reason", "");
        if ("approved".equals(status)) {
            styleBadge(tvCert, "已认证", R.color.care_green, R.color.care_mint);
        } else if ("pending".equals(status)) {
            styleBadge(tvCert, "认证审核中", R.color.care_warning, R.color.care_peach);
        } else if ("rejected".equals(status)) {
            styleBadge(tvCert, "认证未通过", R.color.care_sos, R.color.care_peach);
            if (!reason.trim().isEmpty()) {
                tvCert.setContentDescription("认证未通过：" + sanitize(reason));
            }
        } else {
            styleBadge(tvCert, "待认证", R.color.care_sub, R.color.care_soft);
        }

        boolean online = profile.optBoolean("is_online", false);
        onlineDot.setBackground(NativeUi.rounded(this,
                NativeUi.color(this, online ? R.color.care_online : R.color.care_muted), 4));
        tvOnline.setText(online ? "在线接单" : "当前离线");
    }

    private void applyConsultations(JSONObject data) {
        JSONArray items = data.optJSONArray("items");
        if (items == null) items = new JSONArray();
        int open = 0;
        int active = 0;
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            String status = item.optString("status", "open");
            if ("open".equals(status)) open++;
            else if ("replied".equals(status) || "in_progress".equals(status)) active++;
        }
        consultationTotal = items.length();
        tvPending.setText(String.valueOf(open));
        tvActive.setText(String.valueOf(active));
        updateEmptyHint();
    }

    private void applyEscalations(JSONObject data) {
        JSONObject byStatus = data.optJSONObject("by_status");
        int open = byStatus != null ? byStatus.optInt("open", 0) : data.optInt("open", 0);
        int inProgress = byStatus != null ? byStatus.optInt("in_progress", 0)
                : data.optInt("in_progress", 0);
        int closed = byStatus != null ? byStatus.optInt("closed", 0) : data.optInt("closed", 0);
        int overdue = data.optInt("overdue", 0);
        int total = data.optInt("total", open + inProgress + closed);
        escalationTotal = total;
        tvEscOpen.setText(String.valueOf(open));
        tvEscOverdue.setText(String.valueOf(overdue));
        String summary = "工单 " + total + " 个 · 处理中 " + inProgress + " · 已关闭 " + closed;
        if (overdue > 0) summary += " · 逾期 " + overdue;
        tvEscSummary.setText(summary);
        updateEmptyHint();
    }

    private void updateEmptyHint() {
        if (tvEmptyHint == null) return;
        boolean empty = consultationTotal == 0 && escalationTotal == 0 && errorCount == 0;
        tvEmptyHint.setVisibility(empty ? View.VISIBLE : View.GONE);
    }

    private void finishOne(int seq) {
        if (seq != requestSeq) return;
        pendingRequests--;
        if (pendingRequests > 0) return;
        syncProgress.setVisibility(View.GONE);
        if (errorCount > 0) {
            tvSync.setText(R.string.ujx_55cc28e6403e + shorten(firstError));
            tvSync.setTextColor(NativeUi.color(this, R.color.care_sos));
            btnRetry.setVisibility(View.VISIBLE);
        } else {
            String time = new SimpleDateFormat("HH:mm", Locale.CHINA).format(new Date());
            tvSync.setText(R.string.ujx_77d2af7073c5 + time);
            tvSync.setTextColor(NativeUi.color(this, R.color.care_sub));
            btnRetry.setVisibility(View.GONE);
        }
        updateEmptyHint();
    }

    private void markError(String message) {
        if (handleAuthError(message)) return;
        errorCount++;
        if (firstError == null) firstError = sanitize(message);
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

    private void styleBadge(TextView view, String label, int textColorRes, int bgColorRes) {
        view.setText(label);
        view.setTextColor(NativeUi.color(this, textColorRes));
        view.setBackground(NativeUi.rounded(this, NativeUi.color(this, bgColorRes), 10));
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
        return text.length() > 54 ? text.substring(0, 54) + "…" : text;
    }

    private void confirmLogout() {
        new AlertDialog.Builder(this)
                .setTitle(R.string.ujx_094774b4a77b)
                .setMessage(R.string.ujx_7ed164c9ee9b)
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .setPositiveButton(R.string.ujx_feecb1e6adec, (dialog, which) -> {
                    RingSessionGuard.onLogout(this);
                        new SessionStore(this).clear();
                    goLogin();
                })
                .show();
    }

    private void goLogin() {
        Intent intent = new Intent(this, LoginActivity.class);
        intent.putExtra("role", "coach");
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
        startActivity(intent);
        finish();
    }

    private void openCoach(Class<?> target) {
        startActivity(new Intent(this, target));
    }
}
