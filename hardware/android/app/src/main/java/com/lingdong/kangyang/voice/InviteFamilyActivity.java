package com.lingdong.kangyang.voice;

import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Intent;
import android.graphics.Bitmap;
import android.content.res.ColorStateList;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;

import androidx.appcompat.app.AppCompatActivity;
import androidx.core.widget.NestedScrollView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * 邀请家人：展示家庭人数与剩余名额，生成邀请码/链接并复制。
 * 接口：/api/v1/records/families、/api/v1/invites（GET/POST）。
 */
public class InviteFamilyActivity extends BaseActivity {
    private ApiClient api;
    private SessionStore session;
    private LinearLayout contentHost;
    private NestedScrollView scrollView;
    private TextView headerTitle;

    private final List<FamilyInfo> families = new ArrayList<>();
    private FamilyInfo selectedFamily;
    private JSONArray invites = new JSONArray();
    private boolean creating = false;

    private EditText maxUsesInput;
    private EditText expiresDaysInput;
    private MaterialButton createButton;
    /** 邀请码生成进度（爱马仕橙 + 动态百分比）。 */
    private TextView createProgressView;
    private AnalysisProgress createProgress;

    private static class FamilyInfo {
        String id = "";
        String name = "";
        int memberCount = 0;
        int seatLimit = 20;
        int remainingSlots = 0;
        String defaultMemberName = "";
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        api = new ApiClient(this);
        session = new SessionStore(this);

        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(color(R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), 0);
        root.addView(buildHeader());

        com.google.android.material.button.MaterialButton approvals =
                NativeUi.ghostButton(this, "审核加入申请（新申请会通知）");
        approvals.setOnClickListener(v -> startActivity(
                new Intent(this, FamilyJoinRequestsActivity.class)));
        LinearLayout.LayoutParams approvalsLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        approvalsLp.topMargin = dp(8);
        root.addView(approvals, approvalsLp);

        contentHost = NativeUi.column(this);
        contentHost.setPadding(0, dp(12), 0, dp(24));
        scrollView = NativeUi.scroll(this, contentHost);
        root.addView(scrollView, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));

        setContentView(root);
        loadData();
    }

    // ------------------------------------------------------------------
    // 外壳
    // ------------------------------------------------------------------

    private LinearLayout buildHeader() {
        LinearLayout header = NativeUi.row(this);
        FrameLayout back = new FrameLayout(this);
        back.setBackground(NativeUi.rounded(this, color(R.color.care_surface), 21));
        back.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(dp(20), dp(20), Gravity.CENTER));
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(dp(42), dp(42)));

        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(12), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "FAMILY INVITE"));
        headerTitle = NativeUi.title(this, "邀请家人");
        headerTitle.setPadding(0, dp(3), 0, 0);
        titles.addView(headerTitle);
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        return header;
    }

    private LinearLayout cardBody(int paddingDp) {
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(paddingDp), dp(paddingDp), dp(paddingDp), dp(paddingDp));
        return body;
    }

    private LinearLayout.LayoutParams cardLp() {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = dp(12);
        return lp;
    }

    // ------------------------------------------------------------------
    // 数据加载
    // ------------------------------------------------------------------

    private void loadData() {
        renderLoading("正在读取家庭与邀请码…");
        families.clear();
        invites = new JSONArray();
        final int[] pending = {2};
        final String[] failure = {""};

        api.get("/api/v1/records/families", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                JSONArray items = data.optJSONArray("items");
                if (items != null) {
                    for (int i = 0; i < items.length(); i++) {
                        JSONObject raw = items.optJSONObject(i);
                        if (raw == null) continue;
                        FamilyInfo family = new FamilyInfo();
                        family.id = str(raw, "id");
                        family.name = str(raw, "name");
                        if (family.name.isEmpty()) family.name = "我的家庭";
                        family.memberCount = raw.optInt("member_count", 0);
                        family.seatLimit = raw.optInt("seat_limit", 20);
                        family.remainingSlots = raw.optInt("remaining_slots",
                                Math.max(0, family.seatLimit - family.memberCount));
                        family.defaultMemberName = str(raw, "default_member_name");
                        if (!family.id.isEmpty()) families.add(family);
                    }
                }
                if (!families.isEmpty()) {
                    String defaultFamilyId = str(data, "default_family_id");
                    FamilyInfo chosen = families.get(0);
                    for (FamilyInfo family : families) {
                        if (family.id.equals(defaultFamilyId)) {
                            chosen = family;
                            break;
                        }
                    }
                    selectedFamily = chosen;
                }
                partDone(pending, failure);
            }

            @Override
            public void onError(String message) {
                if (failure[0].isEmpty()) failure[0] = message;
                partDone(pending, failure);
            }
        });

        api.get("/api/v1/invites", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                JSONArray items = data.optJSONArray("items");
                if (items != null) invites = items;
                partDone(pending, failure);
            }

            @Override
            public void onError(String message) {
                if (failure[0].isEmpty()) failure[0] = message;
                partDone(pending, failure);
            }
        });
    }

    private void partDone(int[] pending, String[] failure) {
        pending[0]--;
        if (pending[0] > 0) return;
        if (!failure[0].isEmpty()) {
            renderError(NativeUi.prettyError(failure[0]));
            return;
        }
        if (families.isEmpty()) {
            renderNoFamily();
            return;
        }
        if (selectedFamily == null) selectedFamily = families.get(0);
        renderData();
    }

    private void renderLoading(String label) {
        contentHost.removeAllViews();
        LinearLayout box = NativeUi.column(this);
        box.setGravity(Gravity.CENTER_HORIZONTAL);
        box.setPadding(0, dp(60), 0, 0);
        box.addView(new ProgressBar(this));
        TextView text = NativeUi.body(this, label);
        text.setPadding(0, dp(12), 0, 0);
        box.addView(text);
        contentHost.addView(box);
    }

    private void renderError(String message) {
        contentHost.removeAllViews();
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(18);
        body.addView(NativeUi.iconCircle(this, R.drawable.ic_family, R.color.care_purple, R.color.care_lavender));
        TextView title = NativeUi.text(this, "邀请信息读取失败", 16, color(R.color.care_ink), true);
        title.setPadding(0, dp(12), 0, 0);
        body.addView(title);
        TextView detail = NativeUi.body(this, message);
        detail.setPadding(0, dp(6), 0, 0);
        body.addView(detail);
        MaterialButton retry = NativeUi.primaryButton(this, "重新加载");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(14);
        retry.setLayoutParams(lp);
        retry.setOnClickListener(v -> loadData());
        body.addView(retry);
        card.addView(body);
        contentHost.addView(card);
    }

    private void renderNoFamily() {
        contentHost.removeAllViews();
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(20);
        body.addView(NativeUi.iconCircle(this, R.drawable.ic_family, R.color.care_green, R.color.care_mint));
        TextView title = NativeUi.text(this, "还没有家庭", 16, color(R.color.care_ink), true);
        title.setPadding(0, dp(12), 0, 0);
        body.addView(title);
        TextView detail = NativeUi.body(this, "完成资料后会自动创建家庭和名额，之后即可邀请家人加入。");
        detail.setPadding(0, dp(6), 0, 0);
        body.addView(detail);

        MaterialButton onboarding = NativeUi.primaryButton(this, "去完善资料");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(14);
        onboarding.setLayoutParams(lp);
        onboarding.setOnClickListener(v -> startActivity(new Intent(this, OnboardingActivity.class)));
        body.addView(onboarding);

        MaterialButton retry = NativeUi.ghostButton(this, "重新加载");
        LinearLayout.LayoutParams rlp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        rlp.topMargin = dp(10);
        retry.setLayoutParams(rlp);
        retry.setOnClickListener(v -> loadData());
        body.addView(retry);

        card.addView(body);
        contentHost.addView(card);
    }

    // ------------------------------------------------------------------
    // 主界面
    // ------------------------------------------------------------------

    private void renderData() {
        if (selectedFamily == null) return;
        contentHost.removeAllViews();
        contentHost.addView(buildFamilyCard(), cardLp());
        contentHost.addView(buildCreateCard(), cardLp());
        contentHost.addView(buildInvitesCard(), cardLp());

        MaterialButton reload = NativeUi.ghostButton(this, "刷新邀请");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(4);
        reload.setLayoutParams(lp);
        reload.setOnClickListener(v -> loadData());
        contentHost.addView(reload);
    }

    private MaterialCardView buildFamilyCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);

        LinearLayout head = NativeUi.row(this);
        head.addView(NativeUi.iconCircle(this, R.drawable.ic_family, R.color.care_green, R.color.care_mint));
        LinearLayout texts = NativeUi.column(this);
        texts.setPadding(dp(12), 0, 0, 0);
        texts.addView(NativeUi.text(this, selectedFamily.name, 15, color(R.color.care_ink), true));
        TextView sub = NativeUi.body(this,
                getString(R.string.fb_family_meta,
                        selectedFamily.memberCount, selectedFamily.seatLimit));
        sub.setPadding(0, dp(3), 0, 0);
        texts.addView(sub);
        head.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        body.addView(head);

        if (families.size() > 1) {
            body.addView(NativeUi.sectionTitle(this, "选择家庭"));
            List<MaterialButton> buttons = new ArrayList<>();
            for (FamilyInfo family : families) {
                MaterialButton button = NativeUi.ghostButton(this, family.name);
                button.setTextSize(10);
                button.setCornerRadius(dp(18));
                styleChip(button, family == selectedFamily);
                button.setOnClickListener(v -> {
                    selectedFamily = family;
                    renderData();
                });
                buttons.add(button);
            }
            addChipRow(body, buttons.toArray(new MaterialButton[0]));
        }

        body.addView(NativeUi.divider(this));

        LinearLayout seats = NativeUi.row(this);
        TextView seatTitle = NativeUi.text(this, "剩余名额", 11, color(R.color.care_sub), false);
        seats.addView(seatTitle, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        TextView seatValue = NativeUi.text(this, selectedFamily.remainingSlots + " 个", 13,
                color(selectedFamily.remainingSlots > 0 ? R.color.care_green : R.color.care_sos), true);
        seats.addView(seatValue);
        body.addView(seats);

        ProgressBar progress = new ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal);
        progress.setMax(Math.max(1, selectedFamily.seatLimit));
        progress.setProgress(Math.min(selectedFamily.memberCount, selectedFamily.seatLimit));
        progress.setProgressTintList(ColorStateList.valueOf(color(R.color.care_purple)));
        progress.setProgressBackgroundTintList(ColorStateList.valueOf(color(R.color.care_border)));
        LinearLayout.LayoutParams plp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(6));
        plp.topMargin = dp(10);
        progress.setLayoutParams(plp);
        body.addView(progress);

        TextView hint = NativeUi.body(this, selectedFamily.remainingSlots > 0
                ? "邀请名额会按剩余 " + selectedFamily.remainingSlots + " 个名额核定。"
                : "家庭名额已满，可调整家庭人数后再邀请。");
        hint.setPadding(0, dp(8), 0, 0);
        body.addView(hint);

        card.addView(body);
        return card;
    }

    private MaterialCardView buildCreateCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);
        body.addView(NativeUi.text(this, "生成邀请码", 15, color(R.color.care_ink), true));
        TextView hint = NativeUi.body(this, "邀请码可分享给家人，注册时填写即可加入当前家庭。");
        hint.setPadding(0, dp(4), 0, 0);
        body.addView(hint);

        int maxAllowed = Math.min(100, Math.max(0, selectedFamily.remainingSlots));
        int defaultUses = Math.max(1, maxAllowed);

        maxUsesInput = NativeUi.input(this, "邀请名额（最多 " + maxAllowed + " 个）", false);
        maxUsesInput.setInputType(android.text.InputType.TYPE_CLASS_NUMBER);
        maxUsesInput.setText(String.valueOf(defaultUses));
        body.addView(maxUsesInput);

        expiresDaysInput = NativeUi.input(this, "有效期（天，1–365）", false);
        expiresDaysInput.setInputType(android.text.InputType.TYPE_CLASS_NUMBER);
        expiresDaysInput.setText("30");
        body.addView(expiresDaysInput);

        createButton = NativeUi.primaryButton(this, creating ? "正在生成…"
                : (maxAllowed <= 0 ? "名额已满" : "生成邀请码"));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(10);
        createButton.setLayoutParams(lp);
        createButton.setEnabled(maxAllowed > 0 && !creating);
        createButton.setAlpha(maxAllowed > 0 ? 1f : 0.5f);
        createButton.setOnClickListener(v -> createInvite());
        body.addView(createButton);

        createProgressView = NativeUi.body(this, "");
        createProgressView.setVisibility(android.view.View.GONE);
        createProgressView.setPadding(0, dp(8), 0, 0);
        body.addView(createProgressView);

        card.addView(body);
        return card;
    }

    private MaterialCardView buildInvitesCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);

        LinearLayout head = NativeUi.row(this);
        head.addView(NativeUi.text(this, "我的邀请", 15, color(R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        head.addView(chip(invites.length() + " 个", R.color.care_purple_deep, R.color.care_lavender));
        body.addView(head);

        if (invites.length() == 0) {
            TextView empty = NativeUi.body(this, "还没有邀请码，可在上方生成一个分享给家人。");
            empty.setPadding(0, dp(10), 0, 0);
            body.addView(empty);
            card.addView(body);
            return card;
        }

        for (int i = 0; i < invites.length(); i++) {
            JSONObject invite = invites.optJSONObject(i);
            if (invite == null) continue;
            body.addView(NativeUi.divider(this));
            body.addView(buildInviteRow(invite));
        }
        card.addView(body);
        return card;
    }

    private LinearLayout buildInviteRow(final JSONObject invite) {
        final String code = str(invite, "code");
        LinearLayout box = NativeUi.column(this);
        box.setBackground(NativeUi.rounded(this, color(R.color.care_soft), 16));
        box.setPadding(dp(12), dp(12), dp(12), dp(12));

        LinearLayout head = NativeUi.row(this);
        LinearLayout texts = NativeUi.column(this);
        texts.addView(NativeUi.text(this, "邀请码", 9, color(R.color.care_muted), true));
        TextView codeView = NativeUi.text(this, code.isEmpty() ? "—" : code, 22,
                color(R.color.care_purple_deep), true);
        codeView.setLetterSpacing(0.16f);
        codeView.setPadding(0, dp(3), 0, 0);
        texts.addView(codeView);
        head.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        head.addView(inviteStatusChip(invite));
        box.addView(head);

        String shareUrl = session.server().replaceAll("/+$", "")
                    + "/downloads/join.html?code=" + code;
        if (shareUrl.isEmpty() && !code.isEmpty()) {
            shareUrl = session.server().replaceAll("/+$", "")
                    + "/register/user?invite=" + code;
        }
        if (!shareUrl.isEmpty()) {
            TextView link = NativeUi.text(this, shareUrl, 10, color(R.color.care_sub), false);
            link.setPadding(0, dp(6), 0, 0);
            box.addView(link);
        }

        String familyId = str(invite, "family_id");
        String familyName = "";
        for (FamilyInfo family : families) {
            if (family.id.equals(familyId)) familyName = family.name;
        }
        int maxUses = invite.optInt("max_uses", 1);
        int usedCount = invite.optInt("used_count", 0);
        int remaining = invite.optInt("remaining_uses", Math.max(0, maxUses - usedCount));
        String expires = formatDate(str(invite, "expires_at"));
        StringBuilder meta = new StringBuilder();
        if (!familyName.isEmpty()) meta.append(familyName).append(" · ");
        meta.append("已用 ").append(usedCount).append(" / ").append(maxUses)
                .append(" · 剩余 ").append(remaining);
        if (!expires.isEmpty()) meta.append(" · 有效期至 ").append(expires);
        TextView metaView = NativeUi.text(this, meta.toString(), 10, color(R.color.care_sub), false);
        metaView.setPadding(0, dp(4), 0, 0);
        box.addView(metaView);

        if (!shareUrl.isEmpty()) {
            android.widget.ImageView qr = new android.widget.ImageView(this);
            Bitmap qrBitmap = QrShareCard.createQr(shareUrl, 480);
            if (qrBitmap != null) {
                qr.setImageBitmap(qrBitmap);
                LinearLayout.LayoutParams qrLp = new LinearLayout.LayoutParams(dp(150), dp(150));
                qrLp.topMargin = dp(10);
                box.addView(qr, qrLp);
                TextView qrHint = NativeUi.text(this, "扫码可直接加入家庭", 9,
                        color(R.color.care_muted), false);
                box.addView(qrHint);
            }
        }

        LinearLayout actions = NativeUi.row(this);
        actions.setPadding(0, dp(10), 0, 0);
        MaterialButton copyCode = NativeUi.ghostButton(this, "复制邀请码");
        copyCode.setTextSize(10);
        copyCode.setCornerRadius(dp(18));
        MaterialButton copyLink = NativeUi.ghostButton(this, "复制邀请链接");
        copyLink.setTextSize(10);
        copyLink.setCornerRadius(dp(18));
        LinearLayout.LayoutParams lp1 = new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        lp1.rightMargin = dp(6);
        actions.addView(copyCode, lp1);
        actions.addView(copyLink, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        final String shareLink = shareUrl;
        MaterialButton share = NativeUi.primaryButton(this, "分享邀请");
        share.setTextSize(10);
        share.setCornerRadius(dp(18));
        LinearLayout.LayoutParams lpShare = new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        lpShare.leftMargin = dp(6);
        final String familyLabel = familyName;
        final String inviteCode = code;
        final String inviteLink = shareLink;
        share.setOnClickListener(v -> {
            String text = "邀请你加入灵动康养云家庭" + (familyLabel.isEmpty() ? "" : "「" + familyLabel + "」")
                    + "，邀请码：" + inviteCode
                    + "\n打开链接会自动匹配你手机该装的版本（鸿蒙 5.0 及以上装鸿蒙版，鸿蒙 4.x 和安卓装安卓版）：\n"
                    + inviteLink
                    + "\n\n【重要】如果在微信里点开，微信不让直接装 App："
                    + "请点右上角「···」→「在浏览器打开」，再点下载按钮就能装了。";
            Bitmap card = QrShareCard.create(InviteFamilyActivity.this,
                    "邀请加入家庭", familyLabel, inviteCode, inviteLink);
            if (card != null) {
                QrShareCard.share(InviteFamilyActivity.this, card, text, "分享家庭邀请");
            } else {
                Intent send = new Intent(Intent.ACTION_SEND);
                send.setType("text/plain");
                send.putExtra(Intent.EXTRA_TEXT, text);
                startActivity(Intent.createChooser(send, "分享邀请"));
            }
        });
        actions.addView(share, lpShare);

        copyCode.setOnClickListener(v -> copyText("邀请码", code));
        copyLink.setOnClickListener(v -> copyText("邀请链接", shareLink));
        box.addView(actions);

        return box;
    }

    // ------------------------------------------------------------------
    // 写操作
    // ------------------------------------------------------------------

    private void createInvite() {
        if (creating || selectedFamily == null) return;
        int maxAllowed = Math.min(100, Math.max(0, selectedFamily.remainingSlots));
        if (maxAllowed <= 0) {
            NativeUi.toast(this, "家庭名额已满，暂时无法邀请");
            return;
        }
        int uses;
        try {
            uses = Integer.parseInt(text(maxUsesInput));
        } catch (NumberFormatException e) {
            uses = -1;
        }
        if (uses < 1 || uses > maxAllowed) {
            NativeUi.toast(this, "邀请名额需在 1–" + maxAllowed + " 之间");
            if (maxUsesInput != null) maxUsesInput.requestFocus();
            return;
        }
        int days;
        try {
            days = Integer.parseInt(text(expiresDaysInput));
        } catch (NumberFormatException e) {
            days = -1;
        }
        if (days < 1 || days > 365) {
            NativeUi.toast(this, "有效期需在 1–365 天之间");
            if (expiresDaysInput != null) expiresDaysInput.requestFocus();
            return;
        }

        JSONObject body = new JSONObject();
        put(body, "invite_type", "family");
        put(body, "family_id", selectedFamily.id);
        put(body, "role", "user");
        put(body, "max_uses", uses);
        put(body, "expires_days", days);

        creating = true;
        if (createButton != null) {
            createButton.setEnabled(false);
            createButton.setText(R.string.ujx_3885305c66e6);
        }
        if (createProgressView != null) {
            createProgressView.setVisibility(android.view.View.VISIBLE);
            if (createProgress != null) createProgress.cancel();
            createProgress = AnalysisProgress.start(createProgressView, getString(R.string.analysis_invite));
        }
        api.post("/api/v1/invites", body, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                creating = false;
                stopCreateProgress(true);
                String code = str(data, "code");
                NativeUi.toast(InviteFamilyActivity.this,
                        code.isEmpty() ? "邀请码已生成" : "邀请码 " + code + " 已生成");
                loadData();
            }

            @Override
            public void onError(String message) {
                creating = false;
                stopCreateProgress(false);
                NativeUi.toast(InviteFamilyActivity.this, NativeUi.prettyError(message));
                loadData();
            }
        });
    }

    private void stopCreateProgress(boolean success) {
        if (createProgress == null) return;
        if (success) {
            createProgress.succeed();
        } else {
            createProgress.fail(getString(R.string.analysis_failed));
        }
        createProgress = null;
        if (createProgressView != null) createProgressView.setVisibility(android.view.View.GONE);
    }

    // ------------------------------------------------------------------
    // 状态与小工具
    // ------------------------------------------------------------------

    private TextView inviteStatusChip(JSONObject invite) {
        int maxUses = invite.optInt("max_uses", 1);
        int usedCount = invite.optInt("used_count", 0);
        int remaining = invite.optInt("remaining_uses", Math.max(0, maxUses - usedCount));
        String expires = str(invite, "expires_at");
        String status = str(invite, "status");
        if (remaining <= 0) return chip("已用尽", R.color.care_sub, R.color.care_soft);
        if (!expires.isEmpty() && expires.compareTo(nowIso()) < 0) {
            return chip("已过期", R.color.care_sub, R.color.care_soft);
        }
        if ("revoked".equals(status)) return chip("已撤销", R.color.care_sos, R.color.care_peach);
        if ("expired".equals(status)) return chip("已过期", R.color.care_sub, R.color.care_soft);
        return chip("可用", R.color.care_green, R.color.care_mint);
    }

    private static String nowIso() {
        return new java.text.SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.CHINA)
                .format(new java.util.Date());
    }

    private void copyText(String label, String value) {
        if (value == null || value.trim().isEmpty()) {
            NativeUi.toast(this, "暂无可复制的" + label);
            return;
        }
        ClipboardManager manager = (ClipboardManager) getSystemService(CLIPBOARD_SERVICE);
        if (manager == null) {
            NativeUi.toast(this, "复制失败，请手动记录");
            return;
        }
        manager.setPrimaryClip(ClipData.newPlainText(label, value.trim()));
        NativeUi.toast(this, label + "已复制");
    }

    private TextView chip(String label, int fg, int bg) {
        TextView view = NativeUi.text(this, label, 9, color(fg), true);
        view.setBackground(NativeUi.rounded(this, color(bg), 10));
        view.setPadding(dp(8), dp(3), dp(8), dp(3));
        return view;
    }

    private void styleChip(MaterialButton button, boolean selected) {
        if (button == null) return;
        button.setBackgroundTintList(ColorStateList.valueOf(
                color(selected ? R.color.care_purple : R.color.care_lavender)));
        button.setTextColor(color(selected ? R.color.care_white : R.color.care_purple_deep));
    }

    private void addChipRow(LinearLayout parent, MaterialButton... buttons) {
        LinearLayout row = NativeUi.row(this);
        row.setPadding(0, dp(4), 0, 0);
        for (int i = 0; i < buttons.length; i++) {
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
            if (i > 0) lp.leftMargin = dp(6);
            row.addView(buttons[i], lp);
        }
        parent.addView(row);
    }

    private static String formatDate(String iso) {
        if (iso == null) return "";
        String value = iso.trim();
        if (value.length() >= 10) return value.substring(0, 10);
        return value;
    }

    private int dp(float value) {
        return NativeUi.dp(this, value);
    }

    private int color(int id) {
        return NativeUi.color(this, id);
    }

    private String text(EditText input) {
        if (input == null || input.getText() == null) return "";
        return input.getText().toString().trim();
    }

    private static String str(JSONObject data, String key) {
        if (data == null || data.isNull(key)) return "";
        String value = data.optString(key, "");
        return "null".equals(value) ? "" : value.trim();
    }

    private static void put(JSONObject target, String key, Object value) {
        if (value == null) return;
        try {
            target.put(key, value);
        } catch (Exception ignored) {
        }
    }

    @Override
    protected void onDestroy() {
        if (createProgress != null) {
            createProgress.cancel();
            createProgress = null;
        }
        super.onDestroy();
    }
}
