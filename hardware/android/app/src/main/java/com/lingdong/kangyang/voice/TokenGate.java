package com.lingdong.kangyang.voice;

import android.app.Activity;
import android.content.Intent;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONObject;

import java.util.List;

/**
 * 额度耗尽（TokenRequired / HTTP 402）引导（task-85）。
 *
 * <p>AI 对话 / 报告解析 / 健康分析返回额度不足时，不再静默失败：
 * 弹「额度已用完」对话框，展示所需点数/当前余额/5 档 TOKEN 包 → 一键购买（mock 支付）
 * → 成功后自动重试原请求。</p>
 */
public final class TokenGate {
    private TokenGate() {
    }

    public static boolean isTokenRequired(String message) {
        return TokenPacks.isTokenRequired(message);
    }

    /** 显示额度不足对话框；购买成功后执行 retry。 */
    public static void show(final Activity activity, String errorMessage, final Runnable retry) {
        if (activity == null || activity.isFinishing()) return;
        JSONObject required = TokenPacks.extractTokenRequired(errorMessage);
        int requiredTokens = required == null ? 0 : required.optInt("required_tokens", 0);
        int balance = required == null ? 0 : required.optInt("balance", 0);
        String feature = required == null ? "" : required.optString("feature", "");

        LinearLayout root = NativeUi.column(activity);
        root.setPadding(dp(activity, 20), dp(activity, 18), dp(activity, 20), dp(activity, 10));
        root.addView(NativeUi.title(activity, activity.getString(R.string.token_required_title)));
        String message = activity.getString(R.string.token_required_message);
        if (requiredTokens > 0) {
            message = message + "\n" + activity.getString(R.string.token_required_detail,
                    requiredTokens, balance);
        }
        TextView desc = NativeUi.body(activity, message);
        desc.setPadding(0, dp(activity, 8), 0, dp(activity, 6));
        root.addView(desc);
        if (!feature.isEmpty()) {
            root.addView(NativeUi.text(activity,
                    activity.getString(R.string.token_feature_label, feature), 9,
                    NativeUi.color(activity, R.color.care_sub), false));
        }

        for (TokenPacks.Pack pack : TokenPacks.builtinPacks()) {
            root.addView(packRow(activity, pack, retry));
        }

        MaterialButton membership = NativeUi.ghostButton(activity,
                activity.getString(R.string.token_view_membership));
        membership.setOnClickListener(v -> {
            activity.startActivity(new Intent(activity, TokenCenterActivity.class));
            activity.finish();
        });
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(activity, 8);
        root.addView(membership, lp);
        TextView note = NativeUi.text(activity,
                activity.getString(R.string.token_footer_note), 9, NativeUi.color(activity, R.color.care_muted), false);
        note.setPadding(0, dp(activity, 8), 0, 0);
        root.addView(note);

        new androidx.appcompat.app.AlertDialog.Builder(activity)
                .setView(NativeUi.scroll(activity, root))
                .setNegativeButton(android.R.string.cancel, null)
                .show();
    }

    private static ViewGroup packRow(final Activity activity, final TokenPacks.Pack pack,
                                     final Runnable retry) {
        MaterialCardView card = NativeUi.card(activity);
        LinearLayout row = NativeUi.row(activity);
        row.setPadding(dp(activity, 14), dp(activity, 10), dp(activity, 10), dp(activity, 10));
        row.setGravity(Gravity.CENTER_VERTICAL);
        LinearLayout texts = NativeUi.column(activity);
        texts.addView(NativeUi.text(activity,
                activity.getString(R.string.token_pack_title, pack.yuan(), pack.tokens), 12,
                NativeUi.color(activity, R.color.care_ink), true));
        texts.addView(NativeUi.text(activity,
                activity.getString(R.string.token_pack_equivalence,
                        pack.tokens, pack.tokens / TokenPacks.COST_REPORT,
                        pack.tokens / TokenPacks.COST_ANALYSIS), 9,
                NativeUi.color(activity, R.color.care_sub), false));
        texts.addView(NativeUi.text(activity,
                activity.getString(R.string.token_pack_validity, pack.validDays,
                        pack.perPoint()), 9, NativeUi.color(activity, R.color.care_muted), false));
        row.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        MaterialButton buy = NativeUi.primaryButton(activity,
                activity.getString(R.string.token_buy));
        buy.setTextSize(10);
        buy.setPadding(dp(activity, 12), 0, dp(activity, 12), 0);
        buy.setOnClickListener(v -> {
            buy.setEnabled(false);
            buy.setText(R.string.token_purchasing);
            TokenPacks.purchase(activity, pack, new TokenPacks.PurchaseCallback() {
                @Override public void onPaid(int balance, String orderNo) {
                    buy.setEnabled(true);
                    buy.setText(R.string.token_buy);
                    NativeUi.toast(activity, activity.getString(R.string.token_purchased, balance));
                    if (retry != null) retry.run();
                }

                @Override public void onError(String message) {
                    buy.setEnabled(true);
                    buy.setText(R.string.token_buy);
                    NativeUi.toast(activity, activity.getString(R.string.token_purchase_failed));
                }
            });
        });
        row.addView(buy);
        card.addView(row);
        return card;
    }

    private static int dp(Activity activity, int value) {
        return Math.round(value * activity.getResources().getDisplayMetrics().density);
    }
}
