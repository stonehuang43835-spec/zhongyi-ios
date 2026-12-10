package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import java.util.List;

/**
 * 我的慢病策略：把《慢病与大病全域康养策略矩阵 V1.0》内置到 App。
 *
 * <p>按档案匹配疾病卡，展示关键指标、复查频率、恶化信号、共情禁区，
 * 并集中展示通用红旗与就医时间窗；只作康养信息与风险提示，不替代医生。</p>
 */
public class DiseaseStrategyActivity extends BaseActivity {
    private LinearLayout content;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), dp(24));

        LinearLayout header = NativeUi.row(this);
        FrameLayout back = new FrameLayout(this);
        back.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 21));
        back.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(dp(20), dp(20), Gravity.CENTER));
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(dp(42), dp(42)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(12), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "MY DISEASE STRATEGY"));
        titles.addView(NativeUi.title(this, "我的慢病策略"));
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        root.addView(NativeUi.body(this,
                "按《慢病与大病全域康养策略矩阵 V1.0》匹配档案：看关键指标、复查节奏、恶化信号与沟通边界。"
                        + "这是康养信息，不替代医生诊断、处方或预后判断。"));

        content = NativeUi.column(this);
        LinearLayout.LayoutParams contentLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        contentLp.topMargin = dp(12);
        root.addView(content, contentLp);
        setContentView(NativeUi.scroll(this, root));

        StrategyMatrix.load(this);
        HealthContext.load(this, ctx -> render(ctx));
    }

    private void render(HealthContext ctx) {
        content.removeAllViews();
        List<StrategyMatrix.Disease> cards = StrategyMatrix.match(this, ctx);
        if (cards.isEmpty()) {
            MaterialCardView empty = NativeUi.card(this);
            LinearLayout body = NativeUi.column(this);
            body.setPadding(dp(16), dp(14), dp(16), dp(14));
            body.addView(NativeUi.text(this, "档案里还没有匹配到明确的慢病诊断", 14,
                    NativeUi.color(this, R.color.care_ink), true));
            body.addView(NativeUi.text(this,
                    "完善档案中的既往史/慢病标签后，这里会自动显示对应疾病卡；也可以先看下面的通用红旗自查。",
                    11, NativeUi.color(this, R.color.care_sub), false));
            empty.addView(body);
            content.addView(empty, cardLp());
        } else {
            for (StrategyMatrix.Disease card : cards) content.addView(diseaseCard(card), cardLp());
        }

        // 通用红旗：任何疾病出现都要立即升级
        MaterialCardView flags = NativeUi.card(this);
        LinearLayout flagBody = NativeUi.column(this);
        flagBody.setPadding(dp(16), dp(14), dp(16), dp(14));
        flagBody.addView(NativeUi.text(this, "通用红旗 · 立即就医/拨 120", 14,
                NativeUi.color(this, R.color.care_hermes_orange), true));
        for (StrategyMatrix.RedFlag flag : StrategyMatrix.redFlags(this)) {
            TextView line = NativeUi.text(this,
                    "• " + flag.signal + " → " + flag.possible + "；" + flag.action + "（" + flag.window + "）",
                    10, NativeUi.color(this, R.color.care_ink), false);
            line.setPadding(0, dp(4), 0, dp(4));
            flagBody.addView(line);
        }
        flags.addView(flagBody);
        content.addView(flags, cardLp());

        // 多病共存排序与安全底线
        MaterialCardView rules = NativeUi.card(this);
        LinearLayout ruleBody = NativeUi.column(this);
        ruleBody.setPadding(dp(16), dp(14), dp(16), dp(14));
        ruleBody.addView(NativeUi.text(this, "多病共存怎么排序", 14,
                NativeUi.color(this, R.color.care_ink), true));
        for (String line : StrategyMatrix.comorbidityRules(this)) {
            ruleBody.addView(NativeUi.text(this, "• " + line, 10,
                    NativeUi.color(this, R.color.care_sub), false));
        }
        String empathy = StrategyMatrix.multiDiseaseEmpathy(this);
        if (!empathy.isEmpty()) {
            TextView e = NativeUi.text(this, empathy, 10,
                    NativeUi.color(this, R.color.care_purple_deep), false);
            e.setPadding(0, dp(8), 0, 0);
            ruleBody.addView(e);
        }
        ruleBody.addView(NativeUi.text(this, "安全底线", 12,
                NativeUi.color(this, R.color.care_hermes_orange), true));
        for (String line : StrategyMatrix.safetyLines(this)) {
            ruleBody.addView(NativeUi.text(this, "• " + line, 10,
                    NativeUi.color(this, R.color.care_sub), false));
        }
        rules.addView(ruleBody);
        content.addView(rules, cardLp());

        MaterialButton ask = NativeUi.primaryButton(this, "让 AI 结合我的策略解释");
        ask.setOnClickListener(v -> {
            StringBuilder prompt = new StringBuilder("请按《慢病与大病全域康养策略矩阵 V1.0》回答我的问题。");
            prompt.append("我的匹配疾病：");
            if (cards.isEmpty()) prompt.append("暂未匹配");
            for (StrategyMatrix.Disease card : cards) {
                prompt.append(card.disease).append("（").append(card.prototype).append("，关键指标：")
                        .append(card.indicators).append("；复查频率：").append(card.frequency).append("）");
            }
            prompt.append("。只做康养解释，不给处方/停药建议，先讲安全红旗，再讲今天能做什么。");
            ChatFragment.setPendingPrompt(prompt.toString());
            startActivity(new Intent(DiseaseStrategyActivity.this, MainActivity.class)
                    .putExtra("tab", 1));
        });
        LinearLayout.LayoutParams askLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        askLp.topMargin = dp(12);
        content.addView(ask, askLp);

        TextView note = NativeUi.text(this,
                "策略矩阵 V" + StrategyMatrix.version(this) + " · 内置 " + StrategyMatrix.diseaseCount(this)
                        + " 张疾病卡（本页显示与档案匹配的 " + cards.size() + " 张）· 数据源：语音训练/慢病与大病全域康养策略矩阵 · "
                        + "具体诊断、用药与预后以医生意见为准。", 9,
                NativeUi.color(this, R.color.care_muted), false);
        note.setPadding(0, dp(10), 0, 0);
        content.addView(note);
    }

    private MaterialCardView diseaseCard(StrategyMatrix.Disease card) {
        MaterialCardView view = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(14), dp(16), dp(14));
        body.addView(NativeUi.text(this, card.disease, 16,
                NativeUi.color(this, R.color.care_purple_deep), true));
        String meta = (card.system.isEmpty() ? "" : card.system)
                + (card.prototype.isEmpty() ? "" : " · " + card.prototype);
        if (!meta.isEmpty()) body.addView(NativeUi.text(this, meta, 9,
                NativeUi.color(this, R.color.care_muted), false));
        addLine(body, "关键指标", card.indicators);
        addLine(body, "复查/自测", card.frequency);
        addLine(body, "恶化信号", card.warning);
        addLine(body, "共情与禁区", card.empathy);
        view.addView(body);
        return view;
    }

    private void addLine(LinearLayout body, String label, String value) {
        if (value == null || value.trim().isEmpty()) return;
        TextView view = NativeUi.text(this, label + "：" + value, 11,
                label.contains("恶化") ? NativeUi.color(this, R.color.care_hermes_orange)
                        : NativeUi.color(this, R.color.care_ink), false);
        view.setPadding(0, dp(5), 0, 0);
        body.addView(view);
    }

    private LinearLayout.LayoutParams cardLp() {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(10);
        return lp;
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
