package com.lingdong.kangyang.voice;

import android.content.Intent;

import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.AdapterView;
import android.widget.ArrayAdapter;
import android.widget.LinearLayout;
import android.widget.Spinner;
import android.widget.TextView;

import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.widget.NestedScrollView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * 会员中心（原生页）。
 *
 * 接口：
 * - GET  /api/v1/membership/plans              套餐与价格（公开）
 * - GET  /api/v1/membership/status             当前会员状态
 * - POST /api/v1/membership/orders             创建订单
 * - POST /api/v1/membership/orders/{id}/pay    开发期模拟支付
 */
public class MembershipActivity extends BaseActivity {
    private ApiClient api;
    private LinearLayout content;
    private JSONArray plans;
    private JSONObject statusInfo;
    private boolean plansLoading = true;
    private boolean statusLoading = true;
    private String plansError;
    private String statusError;
    private boolean submitting;
    private String selectedPlanType = "personal";
    private int selectedTier = 199;
    private LinearLayout planDetailBox;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        api = new ApiClient(this);

        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), 0);
        root.addView(header());

        content = NativeUi.column(this);
        content.setPadding(0, dp(6), 0, dp(28));
        NestedScrollView scroll = NativeUi.scroll(this, content);
        root.addView(scroll, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(root);

        loadAll();
    }

    // ------------------------------------------------------------------
    // 布局骨架
    // ------------------------------------------------------------------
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
        titles.addView(NativeUi.eyebrow(this, "MEMBERSHIP"));
        TextView title = NativeUi.title(this, "会员中心");
        title.setPadding(0, dp(3), 0, 0);
        titles.addView(title);
        header.addView(titles, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        return header;
    }

    private void render() {
        if (content == null) return;
        content.removeAllViews();
        content.addView(NativeUi.sectionTitle(this, "当前权益"));
        content.addView(statusBlock());
        content.addView(NativeUi.sectionTitle(this, getString(R.string.token_entry_title)));
        content.addView(tokenEntryCard());
        content.addView(NativeUi.sectionTitle(this, "会员套餐"));
        content.addView(plansBlock());
        content.addView(NativeUi.sectionTitle(this, "说明"));
        content.addView(noteCard());
    }

    // ------------------------------------------------------------------
    // 数据加载
    // ------------------------------------------------------------------
    private void loadAll() {
        loadStatus();
        loadPlans();
    }

    private void loadStatus() {
        statusLoading = true;
        statusError = null;
        render();
        api.get("/api/v1/membership/status", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (isFinishing() || isDestroyed()) return;
                statusLoading = false;
                statusInfo = data;
                if (data != null) {
                    int tier = data.optInt("tier_yuan", 0);
                    if (tier > 0) selectedTier = tier;
                    String plan = data.optString("plan_type", "");
                    if ("family".equals(plan)) selectedPlanType = "family";
                }
                render();
            }

            @Override
            public void onError(String message) {
                if (isFinishing() || isDestroyed()) return;
                statusLoading = false;
                statusError = NativeUi.prettyError(message);
                render();
            }
        });
    }

    private void loadPlans() {
        plansLoading = true;
        plansError = null;
        render();
        api.get("/api/v1/membership/plans", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (isFinishing() || isDestroyed()) return;
                plansLoading = false;
                plans = data == null ? new JSONArray() : data.optJSONArray("plans");
                if (plans == null) plans = new JSONArray();
                render();
            }

            @Override
            public void onError(String message) {
                if (isFinishing() || isDestroyed()) return;
                plansLoading = false;
                plansError = NativeUi.prettyError(message);
                render();
            }
        });
    }

    // ------------------------------------------------------------------
    // 会员状态
    // ------------------------------------------------------------------
    private View statusBlock() {
        if (statusLoading && statusInfo == null) {
            return stateCard("正在读取会员权益…", null, null);
        }
        if (statusError != null && statusInfo == null) {
            return stateCard(statusError, "重新加载", this::loadStatus);
        }
        if (statusInfo == null) {
            return stateCard("暂无会员信息", "刷新", this::loadAll);
        }

        final boolean hasAccess = statusInfo.optBoolean("has_access", false);
        final String planType = str(statusInfo, "plan_type");
        final String statusText = statusLabel(str(statusInfo, "status"));
        final int daysLeft = statusInfo.optInt("days_left", 0);
        final String expires = prettyDate(str(statusInfo, "expires_at"));
        final int seats = statusInfo.optInt("seats", 1);
        final boolean trial = statusInfo.optBoolean("trial", false) || "trial".equals(planType);
        final boolean onboarding = statusInfo.optBoolean("onboarding_completed", true);
        final boolean legacy = statusInfo.optBoolean("legacy", false);

        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setPadding(dp(16), dp(16), dp(16), dp(16));

        LinearLayout top = NativeUi.row(this);
        TextView planView = NativeUi.text(this, planLabel(planType), 17,
                NativeUi.color(this, R.color.care_ink), true);
        top.addView(planView, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        LinearLayout.LayoutParams badgeLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        badgeLp.leftMargin = dp(8);
        top.addView(badge(statusText,
                hasAccess ? R.color.care_green : R.color.care_sos,
                hasAccess ? R.color.care_mint : R.color.care_peach), badgeLp);
        box.addView(top);

        if (hasAccess) {
            box.addView(infoRow("剩余天数", daysLeft + " 天"));
            if (!expires.isEmpty()) box.addView(infoRow("有效期至", expires));
        } else {
            box.addView(infoRow("当前状态", "尚未开通有效会员"));
        }
        if ("family".equals(planType)) {
            box.addView(infoRow("家庭席位", seats + " 个"));
        }
        if (trial) {
            box.addView(hintLine("试用期结束后，可在此页开通会员继续使用。"));
        }
        if (!onboarding) {
            box.addView(hintLine("补全个人档案后，可解锁全部个性化服务。"));
        }
        if (legacy) {
            box.addView(hintLine("老用户权益已自动保留，无需重复开通。"));
        }

        JSONObject quota = statusInfo.optJSONObject("quota");
        if (quota != null) {
            int tier = quota.optInt("tier_yuan", statusInfo.optInt("tier_yuan", 0));
            if (tier > 0) box.addView(infoRow("套餐档位", tier + " 元/年"));
            JSONObject features = quota.optJSONObject("features");
            if (features != null) {
                TextView quotaTitle = NativeUi.sectionTitle(this, "本年度 AI 额度（已用 / 剩余）");
                quotaTitle.setPadding(0, dp(12), 0, dp(2));
                box.addView(quotaTitle);
                String[] keys = {"ai_chat", "report_parse", "health_analysis"};
                for (String key : keys) {
                    JSONObject feature = features.optJSONObject(key);
                    if (feature == null) continue;
                    box.addView(infoRow(feature.optString("label", key),
                            "已用 " + feature.optInt("used", 0) + " 次 / 剩余 "
                                    + feature.optInt("remaining", 0) + " 次（共 "
                                    + feature.optInt("limit", 0) + " 次）"));
                }
                box.addView(hintLine("额度按自然年重置；家庭套餐由家庭共享同一额度池。"));
            }
        }

        MaterialButton refresh = NativeUi.ghostButton(this, statusLoading ? "刷新中…" : "刷新权益");
        refresh.setEnabled(!statusLoading);
        refresh.setOnClickListener(v -> loadAll());
        LinearLayout.LayoutParams refreshLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        refreshLp.topMargin = dp(14);
        box.addView(refresh, refreshLp);

        card.addView(box, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        card.setLayoutParams(cardLp());
        return card;
    }

    // ------------------------------------------------------------------
    // 套餐列表
    // ------------------------------------------------------------------
    /** task-85：套餐额度 + TOKEN 加油包入口。 */
    private View tokenEntryCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(14), dp(16), dp(14));
        body.addView(NativeUi.text(this, getString(R.string.token_entry_desc), 9,
                NativeUi.color(this, R.color.care_sub), false));
        MaterialButton open = NativeUi.primaryButton(this, getString(R.string.token_entry_title));
        open.setOnClickListener(v -> startActivity(new Intent(this, TokenCenterActivity.class)));
        body.addView(open, cardLp());
        card.addView(body);
        return card;
    }

    private View plansBlock() {
        LinearLayout box = NativeUi.column(this);
        if (plansLoading && plans == null) {
            box.addView(stateCard("正在加载套餐…", null, null));
            return box;
        }
        if (plansError != null && plans == null) {
            box.addView(stateCard(plansError, "重新加载", this::loadPlans));
            return box;
        }
        if (plans == null || plans.length() == 0) {
            box.addView(stateCard("暂时没有可开通的套餐，稍后再看看。", "刷新", this::loadPlans));
            return box;
        }

        // 个人/家庭切换
        LinearLayout typeRow = NativeUi.row(this);
        final MaterialButton personal = NativeUi.ghostButton(this, "个人");
        final MaterialButton family = NativeUi.ghostButton(this, "家庭");
        LinearLayout.LayoutParams toggleLp = new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        toggleLp.rightMargin = dp(6);
        typeRow.addView(personal, toggleLp);
        typeRow.addView(family, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        styleToggle(personal, "personal".equals(selectedPlanType));
        styleToggle(family, "family".equals(selectedPlanType));
        personal.setOnClickListener(v -> {
            if ("personal".equals(selectedPlanType)) return;
            selectedPlanType = "personal";
            render();
        });
        family.setOnClickListener(v -> {
            if ("family".equals(selectedPlanType)) return;
            selectedPlanType = "family";
            render();
        });
        box.addView(typeRow);

        // 档位下拉（价格只在选择后展示）
        List<Integer> tiers = new ArrayList<>();
        for (int i = 0; i < plans.length(); i++) {
            JSONObject plan = plans.optJSONObject(i);
            if (plan == null || !selectedPlanType.equals(plan.optString("plan_type"))) continue;
            int tier = plan.optInt("tier_yuan", 0);
            if (tier > 0 && !tiers.contains(tier)) tiers.add(tier);
        }
        java.util.Collections.sort(tiers);
        if (tiers.isEmpty()) {
            box.addView(stateCard("该类型暂无套餐", "刷新", this::loadPlans));
            return box;
        }
        if (!tiers.contains(selectedTier)) selectedTier = tiers.get(0);

        LinearLayout pickerRow = NativeUi.row(this);
        pickerRow.setGravity(Gravity.CENTER_VERTICAL);
        pickerRow.setPadding(0, dp(12), 0, 0);
        pickerRow.addView(NativeUi.text(this, "选择年费档位", 11,
                NativeUi.color(this, R.color.care_sub), false),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        final Spinner spinner = new Spinner(this);
        List<String> labels = new ArrayList<>();
        for (int tier : tiers) labels.add(tier + " 元/年");
        ArrayAdapter<String> adapter = new ArrayAdapter<>(this,
                android.R.layout.simple_spinner_item, labels);
        adapter.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item);
        spinner.setAdapter(adapter);
        spinner.setSelection(tiers.indexOf(selectedTier), false);
        spinner.setOnItemSelectedListener(new AdapterView.OnItemSelectedListener() {
            @Override public void onItemSelected(AdapterView<?> parent, android.view.View view, int position, long id) {
                selectedTier = tiers.get(position);
                renderSelectedPlan();
            }
            @Override public void onNothingSelected(AdapterView<?> parent) {
            }
        });
        pickerRow.addView(spinner, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1.25f));
        box.addView(pickerRow);
        box.addView(NativeUi.text(this, "价格只在选中档位后显示；额度按年刷新，当年未用完不结转。",
                9, NativeUi.color(this, R.color.care_muted), false));

        planDetailBox = NativeUi.column(this);
        planDetailBox.setPadding(0, dp(4), 0, 0);
        box.addView(planDetailBox);
        renderSelectedPlan();
        return box;
    }

    private void renderSelectedPlan() {
        if (planDetailBox == null || plans == null) return;
        planDetailBox.removeAllViews();
        JSONObject selected = null;
        for (int i = 0; i < plans.length(); i++) {
            JSONObject plan = plans.optJSONObject(i);
            if (plan != null && selectedPlanType.equals(plan.optString("plan_type"))
                    && plan.optInt("tier_yuan", 0) == selectedTier) {
                selected = plan;
                break;
            }
        }
        if (selected == null) return;
        planDetailBox.addView(planDetailCard(selected));
    }

    private View planDetailCard(final JSONObject plan) {
        final String planType = str(plan, "plan_type");
        final int tier = plan.optInt("tier_yuan", selectedTier);
        final int cents = plan.optInt("unit_price_cents", tier * 100);
        final boolean perPerson = plan.optBoolean("per_person", "family".equals(planType));
        JSONObject quota = plan.optJSONObject("quota");
        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setPadding(dp(16), dp(16), dp(16), dp(16));

        LinearLayout head = NativeUi.row(this);
        head.setGravity(Gravity.CENTER_VERTICAL);
        head.addView(NativeUi.text(this, (perPerson ? "家庭会员" : "个人会员") + " · " + tier + " 元/年",
                16, NativeUi.color(this, R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        box.addView(head);
        TextView price = NativeUi.text(this, "¥" + money(cents) + (perPerson ? " / 人 / 年" : " / 年"),
                24, NativeUi.color(this, R.color.care_purple), true);
        price.setPadding(0, dp(6), 0, 0);
        box.addView(price);
        if (perPerson) {
            box.addView(NativeUi.text(this, "家庭套餐按当前家庭成员人数计费，额度家庭共享；下方按 1 人展示，实际额度随人数等比例增加。 家庭会员优惠：每位家庭成员每年 AI 健康对话额度比个人会员多 30 次。",
                    10, NativeUi.color(this, R.color.care_sub), false));
        }
        if (quota != null) {
            JSONObject features = quota.optJSONObject("features");
            if (features != null) {
                box.addView(NativeUi.sectionTitle(this, "年度额度"));
                String[] keys = {"ai_chat", "report_parse", "health_analysis"};
                for (String key : keys) {
                    JSONObject feature = features.optJSONObject(key);
                    if (feature == null) continue;
                    box.addView(infoRow(feature.optString("label", key),
                            feature.optInt("limit", 0) + " 次/年"));
                }
            }
        }
        MaterialButton action = NativeUi.primaryButton(this,
                statusInfo != null && statusInfo.optBoolean("has_access", false)
                        && planType.equals(str(statusInfo, "plan_type"))
                        && tier == statusInfo.optInt("tier_yuan", -1) ? "续费" : "立即开通");
        action.setOnClickListener(v -> confirmPurchase(planType,
                (perPerson ? "家庭会员" : "个人会员") + " " + tier + " 元/年", cents, perPerson, tier));
        LinearLayout.LayoutParams actionLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        actionLp.topMargin = dp(14);
        box.addView(action, actionLp);
        card.addView(box, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        card.setLayoutParams(cardLp());
        return card;
    }

    private void styleToggle(MaterialButton button, boolean selected) {
        button.setBackgroundTintList(android.content.res.ColorStateList.valueOf(
                NativeUi.color(this, selected ? R.color.care_purple : R.color.care_lavender)));
        button.setTextColor(NativeUi.color(this, selected ? R.color.care_white : R.color.care_purple_deep));
    }

    private View noteCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setPadding(dp(16), dp(14), dp(16), dp(14));
        TextView text = NativeUi.text(this,
                "会员按年生效，开通后可在此页查看状态、到期时间与家庭席位。"
                        + "开发期开通走模拟流程，不会产生真实扣款。",
                11, NativeUi.color(this, R.color.care_sub), false);
        box.addView(text);
        card.addView(box, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        card.setLayoutParams(cardLp());
        return card;
    }

    // ------------------------------------------------------------------
    // 下单与开通
    // ------------------------------------------------------------------
    private void confirmPurchase(String planType, String label, int cents, boolean perPerson, int tierYuan) {
        if (submitting) {
            NativeUi.toast(this, "正在处理上一笔开通，请稍候");
            return;
        }
        String price = "¥" + money(cents) + (perPerson ? " / 人·年" : " / 年");
        new AlertDialog.Builder(this)
                .setTitle(R.string.ujx_a20949550eb5 + label)
                .setMessage(R.string.ujx_8492933e3d0c + label + "\n价格：" + price
                        + "\n\n确认后创建订单并完成模拟开通，会员立即生效。")
                .setNegativeButton(R.string.ujx_6b7712fdce32, null)
                .setPositiveButton(R.string.ujx_4d44fccef049, (dialog, which) -> createOrder(planType, tierYuan))
                .show();
    }

    private void createOrder(String planType, int tierYuan) {
        submitting = true;
        final JSONObject body = new JSONObject();
        try {
            // 家庭套餐的人数由服务端按家庭成员数核定，这里不再传 seats，避免人数校验冲突
            body.put("plan_type", planType);
            body.put("tier_yuan", tierYuan);
        } catch (JSONException e) {
            submitting = false;
            NativeUi.toast(this, "请求参数有误，请稍后重试");
            return;
        }
        NativeUi.toast(this, "正在创建订单…");
        api.post("/api/v1/membership/orders", body, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (isFinishing() || isDestroyed()) return;
                String orderId = data == null ? "" : data.optString("id", "");
                if (orderId.isEmpty()) {
                    submitting = false;
                    NativeUi.toast(MembershipActivity.this, "订单创建异常，请稍后重试");
                    return;
                }
                payOrder(orderId);
            }

            @Override
            public void onError(String message) {
                if (isFinishing() || isDestroyed()) return;
                submitting = false;
                NativeUi.toast(MembershipActivity.this, NativeUi.prettyError(message));
            }
        });
    }

    private void payOrder(String orderId) {
        NativeUi.toast(this, "正在完成开通…");
        api.post("/api/v1/membership/orders/" + orderId + "/pay", new JSONObject(),
                new ApiClient.JsonCallback() {
                    @Override
                    public void onSuccess(JSONObject data) {
                        if (isFinishing() || isDestroyed()) return;
                        submitting = false;
                        NativeUi.toast(MembershipActivity.this, "会员已生效，权益已更新");
                        loadAll();
                    }

                    @Override
                    public void onError(String message) {
                        if (isFinishing() || isDestroyed()) return;
                        submitting = false;
                        NativeUi.toast(MembershipActivity.this, NativeUi.prettyError(message));
                        loadAll();
                    }
                });
    }

    // ------------------------------------------------------------------
    // 小部件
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
        card.setLayoutParams(cardLp());
        return card;
    }

    private View infoRow(String label, String value) {
        LinearLayout row = NativeUi.row(this);
        row.setPadding(0, dp(6), 0, 0);
        TextView labelView = NativeUi.text(this, label, 11,
                NativeUi.color(this, R.color.care_sub), false);
        row.addView(labelView, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        TextView valueView = NativeUi.text(this, value, 12,
                NativeUi.color(this, R.color.care_ink), true);
        valueView.setGravity(Gravity.END);
        row.addView(valueView);
        return row;
    }

    private View hintLine(String message) {
        TextView view = NativeUi.text(this, message, 11,
                NativeUi.color(this, R.color.care_purple_deep), false);
        view.setPadding(dp(12), dp(8), dp(12), dp(8));
        view.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_lavender), 12));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(10);
        view.setLayoutParams(lp);
        return view;
    }

    private View badge(String text, int textColor, int bgColor) {
        TextView view = NativeUi.text(this, text, 10,
                NativeUi.color(this, textColor), true);
        view.setPadding(dp(10), dp(4), dp(10), dp(4));
        view.setBackground(NativeUi.rounded(this, NativeUi.color(this, bgColor), 12));
        return view;
    }

    private LinearLayout.LayoutParams cardLp() {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = dp(10);
        return lp;
    }

    private int dp(float value) {
        return NativeUi.dp(this, value);
    }

    // ------------------------------------------------------------------
    // 文案与格式化
    // ------------------------------------------------------------------
    private String planLabel(String planType) {
        if ("personal".equals(planType)) return "个人会员";
        if ("family".equals(planType)) return "家庭会员";
        if ("trial".equals(planType)) return "7 天试用";
        if ("legacy_vip".equals(planType)) return "老用户权益";
        if (planType == null || planType.isEmpty() || "none".equals(planType)) return "未开通会员";
        return planType;
    }

    private String statusLabel(String status) {
        if ("active".equals(status)) return "生效中";
        if ("expired".equals(status)) return "已到期";
        if ("cancelled".equals(status)) return "已取消";
        if ("trial".equals(status)) return "试用中";
        if ("pending".equals(status)) return "待生效";
        if (status == null || status.isEmpty() || "none".equals(status)) return "未开通";
        return status;
    }

    private String money(int cents) {
        if (cents % 100 == 0) return String.valueOf(cents / 100);
        return String.format(Locale.CHINA, "%.2f", cents / 100.0);
    }

    private String prettyDate(String iso) {
        if (iso == null) return "";
        String text = iso.trim();
        if (text.isEmpty() || "null".equals(text)) return "";
        return text.length() >= 10 ? text.substring(0, 10) : text;
    }

    private String str(JSONObject object, String key) {
        if (object == null || object.isNull(key)) return "";
        String value = object.optString(key, "");
        return "null".equals(value) ? "" : value;
    }
}
