package com.lingdong.kangyang.voice;

import android.net.Uri;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.CompoundButton;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;
import com.google.android.material.checkbox.MaterialCheckBox;

import org.json.JSONObject;

/**
 * 可分享成果卡（task-81）：每日/每周分享卡、隐私开关、保存图片与系统分享。
 *
 * <p>后端 task-80 share-card 接口就绪前，用本地已有数据（AI 今日行动缓存）构造兜底卡；
 * 字段缺失自动隐藏；隐私默认脱敏；后端就绪后自动改用接口数据。</p>
 */
public class ShareCardActivity extends BaseActivity {
    private static final String STATS_URL_DAILY = "/api/v1/share/daily-card?member_id=";
    private boolean weekly;
    private LinearLayout cardContainer;
    private JSONObject cardData;
    private MaterialButton dailyTab;
    private MaterialButton weeklyTab;
    private MaterialCheckBox maskName;
    private MaterialCheckBox maskMetrics;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), dp(28));

        LinearLayout header = NativeUi.row(this);
        header.setGravity(Gravity.CENTER_VERTICAL);
        MaterialButton back = NativeUi.ghostButton(this, getString(R.string.share_close));
        back.setOnClickListener(v -> finish());
        header.addView(back);
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(10), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "SHARE · CARD"));
        titles.addView(NativeUi.title(this, getString(R.string.share_title)));
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        dailyTab = NativeUi.softButton(this, getString(R.string.share_tab_daily));
        weeklyTab = NativeUi.softButton(this, getString(R.string.share_tab_weekly));
        LinearLayout tabs = NativeUi.row(this);
        tabs.setPadding(0, dp(10), 0, dp(6));
        tabs.addView(dailyTab, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        LinearLayout.LayoutParams weeklyLp = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        weeklyLp.leftMargin = dp(8);
        tabs.addView(weeklyTab, weeklyLp);
        root.addView(tabs);
        dailyTab.setOnClickListener(v -> switchTab(false));
        weeklyTab.setOnClickListener(v -> switchTab(true));

        cardContainer = NativeUi.column(this);
        root.addView(cardContainer);

        LinearLayout privacyRow = NativeUi.row(this);
        privacyRow.setPadding(0, dp(10), 0, dp(2));
        maskName = new MaterialCheckBox(this);
        maskName.setText(getString(R.string.share_privacy_name));
        maskName.setTextSize(11);
        maskName.setChecked(ShareCards.privacy(this).optBoolean("mask_name", true));
        maskName.setOnCheckedChangeListener(this::onPrivacyChanged);
        maskMetrics = new MaterialCheckBox(this);
        maskMetrics.setText(getString(R.string.share_privacy_metrics));
        maskMetrics.setTextSize(11);
        maskMetrics.setChecked(ShareCards.privacy(this).optBoolean("mask_metrics", true));
        maskMetrics.setOnCheckedChangeListener(this::onPrivacyChanged);
        privacyRow.addView(maskName, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        privacyRow.addView(maskMetrics, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(privacyRow);

        LinearLayout actions = NativeUi.row(this);
        actions.setPadding(0, dp(10), 0, 0);
        MaterialButton save = NativeUi.ghostButton(this, getString(R.string.share_save));
        save.setOnClickListener(v -> saveImage());
        MaterialButton share = NativeUi.primaryButton(this, getString(R.string.share_send));
        share.setOnClickListener(v -> shareImage());
        actions.addView(save, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        LinearLayout.LayoutParams shareLp = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        shareLp.leftMargin = dp(8);
        actions.addView(share, shareLp);
        root.addView(actions);

        TextView note = NativeUi.text(this, getString(R.string.share_privacy_note), 9, NativeUi.color(this, R.color.care_muted), false);
        note.setPadding(0, dp(10), 0, 0);
        root.addView(note);

        setContentView(NativeUi.scroll(this, root));
        switchTab(false);
    }

    private void switchTab(boolean weekly) {
        this.weekly = weekly;
        styleTab(dailyTab, !weekly);
        styleTab(weeklyTab, weekly);
        cardData = null;
        cardContainer.removeAllViews();
        cardContainer.addView(NativeUi.text(this, getString(R.string.share_loading), 10,
                NativeUi.color(this, R.color.care_hermes_orange), false));
        String memberId = new SessionStore(this).memberId();
        if (memberId == null || memberId.isEmpty()) {
            renderFallback();
            return;
        }
        String lang = new SessionStore(this).language();
        if (lang == null || lang.isEmpty()) lang = "zh-CN";
        String path = (weekly ? "/api/v1/share/weekly-card?member_id=" : STATS_URL_DAILY)
                + memberId + "&lang=" + android.net.Uri.encode(lang);
        new ApiClient(this).get(path, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                if (isFinishing() || data == null) return;
                cardData = data;
                renderCard();
            }

            @Override public void onError(String message) {
                if (isFinishing()) return;
                renderFallback();
            }
        });
    }

    private void styleTab(MaterialButton button, boolean selected) {
        if (button == null) return;
        button.setBackgroundTintList(android.content.res.ColorStateList.valueOf(
                NativeUi.color(this, selected ? R.color.care_purple : R.color.care_soft)));
        button.setTextColor(NativeUi.color(this, selected ? R.color.care_white : R.color.care_sub));
    }

    private void renderFallback() {
        cardData = ShareCards.buildLocalDailyCard(this);
        if (cardData == null) {
            cardContainer.removeAllViews();
            TextView empty = NativeUi.body(this, getString(R.string.share_no_data));
            empty.setPadding(dp(8), dp(20), dp(8), dp(20));
            cardContainer.addView(empty);
            return;
        }
        renderCard();
    }

    private void renderCard() {
        cardContainer.removeAllViews();
        if (cardData == null) return;
        boolean hideName = ShareCards.privacy(this).optBoolean("mask_name", true);
        boolean hideMetrics = ShareCards.privacy(this).optBoolean("mask_metrics", false);
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(18), dp(16), dp(18), dp(16));

        body.addView(NativeUi.eyebrow(this, getString(R.string.share_brand)));
        TextView title = NativeUi.title(this,
                weekly ? getString(R.string.share_card_weekly_title) : getString(R.string.share_card_daily_title));
        title.setPadding(0, dp(2), 0, dp(2));
        body.addView(title);
        String date = cardData.optString("date", "");
        if (!date.isEmpty()) {
            body.addView(NativeUi.text(this, getString(R.string.share_date, date), 9,
                    NativeUi.color(this, R.color.care_muted), false));
        }
        String summary = cardData.optString("ai_summary", "").trim();
        if (summary.isEmpty()) {
            JSONObject today = InterventionTodayStore.get(this, new SessionStore(this).memberId());
            if (today != null) summary = today.optString("summary", "").trim();
        }
        if (!summary.isEmpty()) {
            TextView summaryView = NativeUi.body(this, summary);
            summaryView.setPadding(0, dp(8), 0, dp(4));
            body.addView(summaryView);
        }

        JSONObject adherence = cardData.optJSONObject("adherence");
        int behavior = rate(adherence, "behaviors_rate");
        int medication = rate(adherence, "medication_rate");
        int streak = cardData.optInt("streak_days", 0);
        LinearLayout stats = NativeUi.row(this);
        stats.setPadding(0, dp(10), 0, dp(2));
        if (behavior >= 0 || medication >= 0) {
            String text = getString(R.string.share_adherence, Math.max(0, behavior), Math.max(0, medication));
            stats.addView(NativeUi.text(this, text, 10,
                    NativeUi.color(this, R.color.care_purple_deep), true),
                    new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        }
        if (streak > 0) {
            stats.addView(NativeUi.text(this, getString(R.string.share_streak, streak), 10,
                    NativeUi.color(this, R.color.care_hermes_orange), true));
        }
        body.addView(stats);

        String risk = cardData.optString("risk_level", "");
        if (!risk.isEmpty()) {
            String riskText = "high".equals(risk) ? getString(R.string.share_risk_high)
                    : ("medium".equals(risk) ? getString(R.string.share_risk_medium)
                    : getString(R.string.share_risk_low));
            body.addView(NativeUi.text(this, getString(R.string.share_risk_label, riskText), 9,
                    NativeUi.color(this, R.color.care_sub), false));
        }
        String basis = cardData.optString("basis", "").trim();
        if (!basis.isEmpty()) {
            body.addView(NativeUi.text(this, getString(R.string.share_basis, basis), 9,
                    NativeUi.color(this, R.color.care_sub), false));
        }
        String invite = cardData.optString("invite_code", "").trim();
        if (!invite.isEmpty() && !hideName) {
            body.addView(NativeUi.text(this, getString(R.string.share_invite, invite), 10,
                    NativeUi.color(this, R.color.care_purple_deep), true));
        }
        String disclaimer = cardData.optString("disclaimer", getString(R.string.iv_disclaimer));
        TextView disclaimerView = NativeUi.text(this, disclaimer, 9, NativeUi.color(this, R.color.care_muted), false);
        disclaimerView.setPadding(0, dp(10), 0, 0);
        body.addView(disclaimerView);
        TextView privacyView = NativeUi.text(this,
                getString((hideName || hideMetrics) ? R.string.share_privacy_on : R.string.share_privacy_off), 9, NativeUi.color(this, R.color.care_muted), false);
        body.addView(privacyView);

        card.addView(body);
        cardContainer.addView(card);
    }

    private int rate(JSONObject adherence, String key) {
        if (adherence == null) return -1;
        double value = adherence.optDouble(key, -1);
        if (value < 0) return -1;
        return (int) Math.round(value <= 1 ? value * 100 : value);
    }

    private void onPrivacyChanged(CompoundButton button, boolean checked) {
        ShareCards.savePrivacy(this, maskName.isChecked(), maskMetrics.isChecked());
        renderCard();
    }

    private void saveImage() {
        if (cardContainer == null || cardContainer.getChildCount() == 0) return;
        Uri uri = ShareCards.saveViewToPictures(this, cardContainer,
                "lingdong_share_" + (weekly ? "weekly_" : "daily_")
                        + System.currentTimeMillis() + ".png");
        NativeUi.toast(this, getString(uri != null ? R.string.share_saved : R.string.share_failed));
    }

    private void shareImage() {
        if (cardContainer == null || cardContainer.getChildCount() == 0) return;
        Uri uri = ShareCards.saveViewToPictures(this, cardContainer,
                "lingdong_share_" + (weekly ? "weekly_" : "daily_")
                        + System.currentTimeMillis() + ".png");
        if (uri == null) {
            NativeUi.toast(this, getString(R.string.share_failed));
            return;
        }
        boolean ok = ShareCards.shareImage(this, uri, getString(R.string.share_send_text));
        if (!ok) NativeUi.toast(this, getString(R.string.share_failed));
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
