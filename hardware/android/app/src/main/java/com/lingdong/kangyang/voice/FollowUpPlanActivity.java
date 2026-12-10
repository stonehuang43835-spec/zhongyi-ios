package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.List;

/**
 * 「我的 → 复检计划」独立页。
 *
 * <p>把原来混在健康档案概览里的检验趋势与复查计划单独收口：只展示
 * CareTrendPlanner 生成的事实、计划复查日期和提前一天提醒状态；不重复档案概览。</p>
 */
public class FollowUpPlanActivity extends BaseActivity {
    private LinearLayout content;
    private TextView reminderStatus;
    private String memberId;
    private boolean loading;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), dp(26));

        LinearLayout header = NativeUi.row(this);
        FrameLayout back = new FrameLayout(this);
        back.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 21));
        back.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(dp(20), dp(20), Gravity.CENTER));
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(dp(42), dp(42)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(12), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "FOLLOW-UP PLAN"));
        titles.addView(NativeUi.title(this, "复检计划"));
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        root.addView(NativeUi.body(this,
                "按最近几次报告整理同一指标的走向、是否控制住、下次计划复查日期。"
                        + "具体复查时间与项目以医生意见为准。"));

        content = NativeUi.column(this);
        LinearLayout.LayoutParams contentLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        contentLp.topMargin = dp(12);
        root.addView(content, contentLp);

        LinearLayout.LayoutParams statusLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        statusLp.topMargin = dp(8);
        reminderStatus = NativeUi.text(this, "", 10,
                NativeUi.color(this, R.color.care_muted), false);
        root.addView(reminderStatus, statusLp);

        MaterialButton reminders = NativeUi.ghostButton(this, "查看复查提醒");
        reminders.setOnClickListener(v -> startActivity(new Intent(this, GoalsTasksActivity.class)));
        LinearLayout.LayoutParams btnLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        btnLp.topMargin = dp(10);
        root.addView(reminders, btnLp);

        setContentView(NativeUi.scroll(this, root));
        memberId = new SessionStore(this).memberId();
        loadPlans();
    }

    private void loadPlans() {
        if (memberId == null || memberId.isEmpty()) {
            showEmpty("还没有登录成员，无法读取复检计划");
            return;
        }
        if (loading) return;
        loading = true;
        content.removeAllViews();
        content.addView(NativeUi.body(this, "正在读取最近报告…"));
        new ApiClient(this).get("/api/v1/records/members/" + memberId + "/checkups?limit=50",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        loading = false;
                        JSONArray items = data == null ? null : data.optJSONArray("items");
                        renderPlans(items);
                    }

                    @Override public void onError(String message) {
                        loading = false;
                        showEmpty("暂时读不到检验报告：" + NativeUi.prettyError(message));
                    }
                });
    }

    private void renderPlans(JSONArray checkups) {
        content.removeAllViews();
        List<CareTrendPlanner.Plan> plans = CareTrendPlanner.analyze(checkups, null);
        HealthNarrativeCorrector.remember(this, plans);
        if (plans.isEmpty()) {
            showEmpty("还没有足够的连续检验报告；上传或补充报告后，这里会自动整理复检计划。");
            return;
        }
        for (CareTrendPlanner.Plan plan : plans) {
            if (plan == null) continue;
            MaterialCardView card = NativeUi.card(this);
            LinearLayout body = NativeUi.column(this);
            body.setPadding(dp(16), dp(14), dp(16), dp(14));
            body.addView(NativeUi.text(this, plan.title, 14,
                    NativeUi.color(this, R.color.care_ink), true));
            TextView summary = NativeUi.body(this, plan.summary == null ? "" : plan.summary);
            summary.setTextSize(12);
            summary.setLineSpacing(dp(3), 1f);
            summary.setPadding(0, dp(5), 0, 0);
            body.addView(summary);
            String label = PlanUrgency.stateLabel(plan) + "：" + plan.nextDateIso
                    + " · 提前一天提醒已计划";
            TextView next = NativeUi.text(this, label, 11,
                    NativeUi.color(this, PlanUrgency.colorRes(plan)), true);
            next.setPadding(0, dp(6), 0, 0);
            body.addView(next);
            card.addView(body);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = dp(8);
            content.addView(card, lp);
        }
        reminderStatus.setText("正在为你设置提前一天的复查提醒…");
        FollowUpReminder.sync(this, memberId, plans, (created, existing, failed) -> {
            if (created > 0) {
                reminderStatus.setText("已自动创建 " + created + " 条复查提醒（提前一天）；可在「查看复查提醒」中查看。");
            } else if (existing > 0 && failed == 0) {
                reminderStatus.setText("复查提醒已在提醒列表中，不会重复创建。");
            } else if (failed > 0) {
                reminderStatus.setText("部分提醒设置失败，可到「查看复查提醒」手动添加；计划仍按上方日期执行。");
            } else {
                reminderStatus.setText("可在「查看复查提醒」中确认复查安排。");
            }
        });
    }

    private void showEmpty(String text) {
        content.removeAllViews();
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(16), dp(16), dp(16));
        body.addView(NativeUi.text(this, text, 12,
                NativeUi.color(this, R.color.care_sub), false));
        card.addView(body);
        content.addView(card);
        if (reminderStatus != null) reminderStatus.setText("");
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
