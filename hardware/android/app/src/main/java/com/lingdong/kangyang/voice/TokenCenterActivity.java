package com.lingdong.kangyang.voice;

import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.List;

/**
 * 会员额度 + TOKEN 加油包中心（task-85）。
 *
 * <p>展示当前账号套餐额度已用/剩余/购买次数、TOKEN 余额与 5 档购买卡、订单与消耗流水；
 * 购买（mock 支付）后即时刷新；数据仅当前登录账号可见（接口带登录态）。</p>
 */
public class TokenCenterActivity extends BaseActivity {
    private LinearLayout content;
    private JSONObject usage;
    private JSONObject tokenStatus;
    private String usageError = "";
    private String statusError = "";
    private TextView accountView;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), dp(28));

        LinearLayout header = NativeUi.row(this);
        header.setGravity(Gravity.CENTER_VERTICAL);
        MaterialButton back = NativeUi.ghostButton(this, getString(R.string.token_close));
        back.setOnClickListener(v -> finish());
        header.addView(back);
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(10), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "MEMBERSHIP · TOKEN"));
        titles.addView(NativeUi.title(this, getString(R.string.token_center_title)));
        header.addView(titles, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        SessionStore store = new SessionStore(this);
        accountView = NativeUi.text(this,
                getString(R.string.token_current_account, store.email()), 9,
                NativeUi.color(this, R.color.care_muted), false);
        accountView.setPadding(0, dp(4), 0, dp(8));
        root.addView(accountView);

        content = NativeUi.column(this);
        root.addView(content);
        setContentView(NativeUi.scroll(this, root));
        refresh();
    }

    private void refresh() {
        content.removeAllViews();
        usage = null;
        tokenStatus = null;
        usageError = "";
        statusError = "";
        content.addView(NativeUi.text(this, getString(R.string.token_loading), 10,
                NativeUi.color(this, R.color.care_hermes_orange), false));
        TokenPacks.fetchUsage(this, new TokenPacks.JsonCallback() {
            @Override public void onData(JSONObject data) {
                usage = data;
                render();
            }

            @Override public void onError(String message) {
                usageError = message;
                render();
            }
        });
        TokenPacks.fetchStatus(this, new TokenPacks.JsonCallback() {
            @Override public void onData(JSONObject data) {
                tokenStatus = data;
                render();
            }

            @Override public void onError(String message) {
                statusError = message;
                render();
            }
        });
    }

    private synchronized void render() {
        if (usage == null && tokenStatus == null && usageError.isEmpty() && statusError.isEmpty()) return;
        content.removeAllViews();
        content.addView(section(getString(R.string.token_quota_title)));
        content.addView(quotaCard());
        content.addView(section(getString(R.string.token_packs_title)));
        content.addView(balanceCard());
        loadPacks();
        content.addView(section(getString(R.string.token_orders_title)));
        content.addView(ordersCard());
        content.addView(section(getString(R.string.token_ledger_title)));
        content.addView(ledgerCard());
        TextView notes = NativeUi.text(this,
                getString(R.string.token_refund_note) + "\n"
                        + getString(R.string.token_privacy_note) + "\n"
                        + getString(R.string.token_daily_limit_note, TokenPacks.DAILY_LIMIT), 9, NativeUi.color(this, R.color.care_muted), false);
        notes.setPadding(0, dp(12), 0, 0);
        content.addView(notes);
    }

    private TextView section(String text) {
        TextView view = NativeUi.sectionTitle(this, text);
        view.setPadding(0, dp(12), 0, dp(2));
        return view;
    }

    private MaterialCardView card() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(14), dp(16), dp(14));
        card.addView(body);
        return card;
    }

    private LinearLayout body(MaterialCardView card) {
        return (LinearLayout) card.getChildAt(0);
    }

    private MaterialCardView quotaCard() {
        MaterialCardView card = card();
        LinearLayout body = body(card);
        if (usage == null) {
            body.addView(NativeUi.text(this,
                    usageError.isEmpty() ? getString(R.string.token_loading)
                            : getString(R.string.token_load_failed), 10,
                    NativeUi.color(this, R.color.care_sub), false));
            if (!usageError.isEmpty()) {
                MaterialButton retry = NativeUi.ghostButton(this, getString(R.string.token_retry));
                retry.setOnClickListener(v -> refresh());
                body.addView(retry);
            }
            return card;
        }
        body.addView(NativeUi.text(this, getString(R.string.token_quota_features), 11,
                NativeUi.color(this, R.color.care_ink), true));
        JSONObject plan = usage.optJSONObject("plan_quota");
        if (plan == null) plan = usage.optJSONObject("quota");
        JSONObject features = plan == null ? null : plan.optJSONObject("features");
        if (features == null) features = usage.optJSONObject("features");
        if (features != null) {
            addFeatureRow(body, "chat", features.optJSONObject("chat"));
            addFeatureRow(body, "report_parse", features.optJSONObject("report_parse"));
            addFeatureRow(body, "health_analysis", features.optJSONObject("health_analysis"));
        } else {
            body.addView(NativeUi.text(this, getString(R.string.token_usage_unavailable), 9,
                    NativeUi.color(this, R.color.care_sub), false));
        }
        int purchases = usage.optInt("purchase_count",
                plan == null ? 0 : plan.optInt("purchase_count", 0));
        body.addView(NativeUi.text(this, getString(R.string.token_purchase_count, purchases), 9,
                NativeUi.color(this, R.color.care_sub), false));
        return card;
    }

    private void addFeatureRow(LinearLayout body, String key, JSONObject item) {
        if (item == null) return;
        int used = item.optInt("used", item.optInt("used_count", 0));
        int limit = item.optInt("limit", item.optInt("quota", 0));
        int remaining = item.has("remaining") ? item.optInt("remaining", 0)
                : Math.max(0, limit - used);
        String label = getString("chat".equals(key) ? R.string.token_feature_chat
                : "report_parse".equals(key) ? R.string.token_feature_report
                : R.string.token_feature_analysis);
        body.addView(NativeUi.text(this,
                getString(R.string.token_feature_used_remaining, label, used, remaining), 10,
                NativeUi.color(this, R.color.care_ink), false));
    }

    private MaterialCardView balanceCard() {
        MaterialCardView card = card();
        LinearLayout body = body(card);
        int balance = tokenStatus == null ? 0 : tokenStatus.optInt("balance", 0);
        body.addView(NativeUi.text(this, getString(R.string.token_balance, balance), 14,
                NativeUi.color(this, R.color.care_purple_deep), true));
        if (tokenStatus != null) {
            int purchased = tokenStatus.optInt("total_purchased", 0);
            int used = tokenStatus.optInt("total_used", 0);
            int dailyUsed = tokenStatus.optInt("daily_used", 0);
            body.addView(NativeUi.text(this,
                    getString(R.string.token_total_purchased, purchased) + " · "
                            + getString(R.string.token_total_used, used) + " · "
                            + getString(R.string.token_daily_used, dailyUsed), 9,
                    NativeUi.color(this, R.color.care_sub), false));
        } else if (!statusError.isEmpty()) {
            body.addView(NativeUi.text(this, getString(R.string.token_load_failed), 9,
                    NativeUi.color(this, R.color.care_sub), false));
        }
        return card;
    }

    private void loadPacks() {
        TokenPacks.fetchPacks(this, (packs, fromServer) -> runOnUiThread(() -> {
            if (isFinishing()) return;
            for (TokenPacks.Pack pack : packs) {
                content.addView(packCard(pack));
            }
        }));
    }

    private MaterialCardView packCard(final TokenPacks.Pack pack) {
        MaterialCardView card = card();
        LinearLayout body = body(card);
        body.addView(NativeUi.text(this,
                getString(R.string.token_pack_title, pack.yuan(), pack.tokens), 12,
                NativeUi.color(this, R.color.care_ink), true));
        body.addView(NativeUi.text(this,
                getString(R.string.token_pack_equivalence, pack.tokens,
                        pack.tokens / TokenPacks.COST_REPORT,
                        pack.tokens / TokenPacks.COST_ANALYSIS), 9,
                NativeUi.color(this, R.color.care_sub), false));
        body.addView(NativeUi.text(this,
                getString(R.string.token_pack_validity, pack.validDays, pack.perPoint()), 9, NativeUi.color(this, R.color.care_muted), false));
        final MaterialButton buy = NativeUi.primaryButton(this, getString(R.string.token_buy));
        buy.setOnClickListener(v -> {
            buy.setEnabled(false);
            buy.setText(R.string.token_purchasing);
            TokenPacks.purchase(this, pack, new TokenPacks.PurchaseCallback() {
                @Override public void onPaid(int balance, String orderNo) {
                    buy.setEnabled(true);
                    buy.setText(R.string.token_buy);
                    NativeUi.toast(TokenCenterActivity.this,
                            getString(R.string.token_purchased, balance));
                    refresh();
                }

                @Override public void onError(String message) {
                    buy.setEnabled(true);
                    buy.setText(R.string.token_buy);
                    NativeUi.toast(TokenCenterActivity.this,
                            getString(R.string.token_purchase_failed));
                }
            });
        });
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(8);
        body.addView(buy, lp);
        return card;
    }

    private MaterialCardView ordersCard() {
        MaterialCardView card = card();
        LinearLayout body = body(card);
        JSONArray orders = tokenStatus == null ? null : tokenStatus.optJSONArray("orders");
        if (orders == null && usage != null) orders = usage.optJSONArray("orders");
        if (orders == null || orders.length() == 0) {
            body.addView(NativeUi.text(this, getString(R.string.token_no_orders), 9,
                    NativeUi.color(this, R.color.care_sub), false));
            return card;
        }
        for (int i = 0; i < Math.min(10, orders.length()); i++) {
            JSONObject order = orders.optJSONObject(i);
            if (order == null) continue;
            String no = order.optString("order_no", order.optString("id", "-"));
            int cents = order.optInt("price_cents", 0);
            String status = order.optString("status", "");
            body.addView(NativeUi.text(this,
                    getString(R.string.token_order_item, no, TokenPacks.formatYuan(cents), status),
                    9, NativeUi.color(this, R.color.care_ink), false));
        }
        return card;
    }

    private MaterialCardView ledgerCard() {
        MaterialCardView card = card();
        LinearLayout body = body(card);
        JSONArray ledger = tokenStatus == null ? null : tokenStatus.optJSONArray("ledger");
        if (ledger == null || ledger.length() == 0) {
            body.addView(NativeUi.text(this, getString(R.string.token_no_ledger), 9,
                    NativeUi.color(this, R.color.care_sub), false));
            return card;
        }
        for (int i = 0; i < Math.min(10, ledger.length()); i++) {
            JSONObject item = ledger.optJSONObject(i);
            if (item == null) continue;
            int delta = item.optInt("delta", 0);
            String reason = item.optString("reason", "");
            String source = item.optString("source", "");
            String label = "purchase".equals(reason) ? getString(R.string.token_source_purchase)
                    : "consume".equals(reason) ? getString(R.string.token_source_consume)
                    : reason;
            body.addView(NativeUi.text(this,
                    getString(R.string.token_ledger_item, label, delta,
                            source.isEmpty() ? "" : source), 9,
                    NativeUi.color(this, R.color.care_ink), false));
        }
        return card;
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
