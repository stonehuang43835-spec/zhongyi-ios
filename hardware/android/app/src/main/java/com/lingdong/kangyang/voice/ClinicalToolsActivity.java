package com.lingdong.kangyang.voice;

import android.os.Bundle;
import android.text.InputType;
import android.text.TextUtils;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.appcompat.app.AppCompatActivity;
import androidx.core.widget.NestedScrollView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.io.UnsupportedEncodingException;
import java.net.URLEncoder;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.Map;
import java.util.Set;

/**
 * 康养工具（原生页）：心理自评（PHQ-9 / GAD-7）、预防保健、结构化问询。
 *
 * 接口：
 * - POST /api/v1/clinical/mental/phq9 | gad7
 * - GET  /api/v1/clinical/preventive/recommendations?age=&sex=&risk_factors=
 * - POST /api/v1/clinical/consultations
 */
public class ClinicalToolsActivity extends BaseActivity {
    private static final String[] PHQ9_ITEMS = {
            "做事时提不起劲或没有兴趣",
            "感到心情低落、沮丧或绝望",
            "入睡困难、睡不安稳或睡眠过多",
            "感觉疲倦或没有活力",
            "食欲不振或吃太多",
            "觉得自己很糟，或觉得自己让家人失望",
            "注意力不集中，例如看报纸或看电视时",
            "动作或说话速度缓慢到别人可察觉（或相反：烦躁、坐立不安）",
            "有不如死掉或伤害自己的念头"
    };
    private static final String[] GAD7_ITEMS = {
            "感到紧张、焦虑或急切",
            "不能停止或控制担忧",
            "对各种各样的事情担忧过多",
            "很难放松下来",
            "由于不安而无法静坐",
            "变得容易烦恼或易激惹",
            "感到害怕，似乎将有可怕的事情发生"
    };
    private static final String[] OPTION_LABELS = {"完全没有", "有几天", "一半以上时间", "几乎每天"};
    private static final String[] RISK_KEYS = {"smoking", "hypertension", "diabetes", "obesity"};
    private static final String[] RISK_LABELS = {"吸烟", "高血压", "糖尿病", "肥胖"};

    private ApiClient api;

    // 心理自评
    private String instrument = "PHQ-9";
    private int[] answers = new int[9];
    private LinearLayout questionsBox;
    private LinearLayout resultBox;
    private MaterialButton submitButton;
    private TextView phqChip;
    private TextView gadChip;
    private boolean submitting;
    /** 心理自评计分中的「正在分析」提示。 */
    private AnalysisProgress scoringProgress;

    // 预防保健
    private EditText ageInput;
    private String sex = "";
    private final Set<String> riskKeys = new LinkedHashSet<>();
    private final Map<String, TextView> riskChips = new LinkedHashMap<>();
    private final TextView[] sexChips = new TextView[3];
    private LinearLayout preventiveResult;
    private MaterialButton preventiveButton;
    private boolean preventiveLoading;
    private String preventiveError;
    private String preventivePath = "";
    private JSONArray preventiveItems;
    private String preventiveHint = "";
    /** 预防保健建议生成中的「正在分析」提示。 */
    private AnalysisProgress preventiveProgress;

    // 结构化问询
    private boolean inquiryOpen;
    private LinearLayout inquiryBody;
    private MaterialButton inquiryToggle;
    private EditText chiefInput;
    private EditText presentInput;
    private EditText pastInput;
    private EditText allergyInput;
    private EditText medicationInput;
    private EditText inquiryAgeInput;
    private String inquirySex = "";
    private final TextView[] inquirySexChips = new TextView[3];
    private LinearLayout inquiryResult;
    private MaterialButton inquirySubmit;
    private boolean inquirySubmitting;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        api = new ApiClient(this);

        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), 0);
        root.addView(header());

        LinearLayout content = NativeUi.column(this);
        content.setPadding(0, dp(6), 0, dp(28));
        content.addView(desc("三个小工具：心理自评、预防保健、结构化问询，结果仅用于健康管理参考。"));
        content.addView(assessmentCard());
        content.addView(preventiveCard());
        content.addView(inquiryCard());

        NativeUi.applyImePadding(root);
        NestedScrollView scroll = NativeUi.scroll(this, content);
        root.addView(scroll, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(root);

        selectInstrument("PHQ-9");
        loadPreventive(true);
    }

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
        titles.addView(NativeUi.eyebrow(this, "HEALTH TOOLS"));
        TextView title = NativeUi.title(this, "康养工具");
        title.setPadding(0, dp(3), 0, 0);
        titles.addView(title);
        header.addView(titles, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        return header;
    }

    // ==================================================================
    // 心理自评
    // ==================================================================
    private View assessmentCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setPadding(dp(16), dp(16), dp(16), dp(16));
        box.addView(NativeUi.eyebrow(this, "MENTAL CHECK"));
        box.addView(heading("心理自评"));
        box.addView(desc("PHQ-9 关注情绪，GAD-7 关注紧张与担忧。请按最近两周的真实感受选择。"));

        LinearLayout chips = NativeUi.row(this);
        chips.setPadding(0, dp(12), 0, 0);
        phqChip = chip("PHQ-9 · 9 题", true, () -> selectInstrument("PHQ-9"));
        gadChip = chip("GAD-7 · 7 题", false, () -> selectInstrument("GAD-7"));
        LinearLayout.LayoutParams firstLp = new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1);
        chips.addView(phqChip, firstLp);
        LinearLayout.LayoutParams secondLp = new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1);
        secondLp.leftMargin = dp(8);
        chips.addView(gadChip, secondLp);
        box.addView(chips);

        questionsBox = NativeUi.column(this);
        questionsBox.setPadding(0, dp(4), 0, 0);
        box.addView(questionsBox);

        submitButton = NativeUi.primaryButton(this, "查看结果");
        submitButton.setOnClickListener(v -> submitAssessment());
        LinearLayout.LayoutParams submitLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        submitLp.topMargin = dp(16);
        box.addView(submitButton, submitLp);

        resultBox = NativeUi.column(this);
        resultBox.setPadding(0, dp(4), 0, 0);
        box.addView(resultBox);

        card.addView(box, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        card.setLayoutParams(cardLp());
        return card;
    }

    private void selectInstrument(String value) {
        instrument = value;
        int length = "PHQ-9".equals(value) ? PHQ9_ITEMS.length : GAD7_ITEMS.length;
        answers = new int[length];
        for (int i = 0; i < length; i++) answers[i] = -1;
        if (resultBox != null) resultBox.removeAllViews();
        refreshInstrumentChips();
        renderQuestions();
        resetSubmitButton();
    }

    private void refreshInstrumentChips() {
        styleChip(phqChip, "PHQ-9".equals(instrument));
        styleChip(gadChip, "GAD-7".equals(instrument));
    }

    private void renderQuestions() {
        if (questionsBox == null) return;
        questionsBox.removeAllViews();
        String[] items = "PHQ-9".equals(instrument) ? PHQ9_ITEMS : GAD7_ITEMS;
        for (int i = 0; i < items.length; i++) {
            final int index = i;
            LinearLayout block = NativeUi.column(this);
            block.setPadding(0, dp(12), 0, 0);
            TextView question = NativeUi.text(this, (i + 1) + ". " + items[i], 12,
                    NativeUi.color(this, R.color.care_ink), false);
            block.addView(question);

            LinearLayout options = NativeUi.row(this);
            options.setPadding(0, dp(8), 0, 0);
            for (int j = 0; j < OPTION_LABELS.length; j++) {
                final int value = j;
                TextView option = NativeUi.text(this, OPTION_LABELS[j], 9,
                        NativeUi.color(this, answers[index] == j ? R.color.care_white : R.color.care_sub), false);
                option.setGravity(Gravity.CENTER);
                option.setPadding(dp(4), dp(8), dp(4), dp(8));
                option.setBackground(NativeUi.rounded(this,
                        NativeUi.color(this, answers[index] == j ? R.color.care_purple : R.color.care_soft), 12));
                option.setOnClickListener(v -> {
                    answers[index] = value;
                    renderQuestions();
                });
                LinearLayout.LayoutParams optionLp = new LinearLayout.LayoutParams(
                        0, ViewGroup.LayoutParams.WRAP_CONTENT, 1);
                if (j > 0) optionLp.leftMargin = dp(5);
                options.addView(option, optionLp);
            }
            block.addView(options);
            questionsBox.addView(block);
        }
    }

    private void submitAssessment() {
        if (submitting) return;
        int length = "PHQ-9".equals(instrument) ? PHQ9_ITEMS.length : GAD7_ITEMS.length;
        int missing = 0;
        for (int i = 0; i < length; i++) {
            if (answers[i] < 0) missing++;
        }
        if (missing > 0) {
            NativeUi.toast(this, "还有 " + missing + " 题没有选择");
            return;
        }
        final String path = "PHQ-9".equals(instrument)
                ? "/api/v1/clinical/mental/phq9"
                : "/api/v1/clinical/mental/gad7";
        final JSONObject body = new JSONObject();
        try {
            JSONArray array = new JSONArray();
            for (int i = 0; i < length; i++) array.put(answers[i]);
            body.put("answers", array);
        } catch (JSONException e) {
            NativeUi.toast(this, "请求参数有误，请重试");
            return;
        }
        submitting = true;
        if (submitButton != null) {
            submitButton.setEnabled(false);
            submitButton.setText(R.string.ujx_4344b23da3e2);
        }
        if (resultBox != null) {
            resultBox.removeAllViews();
            TextView loading = NativeUi.body(this, getString(R.string.analysis_scoring, 5));
            resultBox.addView(loading);
            if (scoringProgress != null) scoringProgress.cancel();
            scoringProgress = AnalysisProgress.start(loading, getString(R.string.analysis_scoring));
        }
        api.post(path, body, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (isFinishing() || isDestroyed()) return;
                submitting = false;
                if (scoringProgress != null) {
                    scoringProgress.succeed();
                    scoringProgress = null;
                }
                resetSubmitButton();
                renderAssessmentResult(data);
            }

            @Override
            public void onError(String message) {
                if (isFinishing() || isDestroyed()) return;
                submitting = false;
                if (scoringProgress != null) {
                    scoringProgress.fail(getString(R.string.analysis_failed));
                    scoringProgress = null;
                }
                resetSubmitButton();
                if (resultBox != null) {
                    resultBox.removeAllViews();
                    resultBox.addView(stateCard(NativeUi.prettyError(message), "重新提交",
                            ClinicalToolsActivity.this::submitAssessment));
                }
            }
        });
    }

    private void resetSubmitButton() {
        if (submitButton == null) return;
        submitButton.setEnabled(!submitting);
        submitButton.setText(R.string.ujx_0ef38438801b);
    }

    private void renderAssessmentResult(JSONObject data) {
        if (resultBox == null) return;
        resultBox.removeAllViews();
        if (data == null) {
            resultBox.addView(stateCard("没有返回结果，请重新提交", "重新提交", this::submitAssessment));
            return;
        }
        int score = data.optInt("score", 0);
        int maxScore = data.optInt("max_score", "PHQ-9".equals(instrument) ? 27 : 21);
        String severity = str(data, "severity");
        String riskLevel = riskLabel(str(data, "risk_level"));
        String interpretation = str(data, "interpretation");
        String advice = adviceText(data.opt("advice"));
        boolean crisis = data.optBoolean("crisis", false)
                || data.optBoolean("crisis_recommended", false)
                || data.optBoolean("self_harm_risk", false);

        LinearLayout card = NativeUi.column(this);
        card.setPadding(dp(14), dp(14), dp(14), dp(14));
        card.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_soft), 16));
        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.topMargin = dp(14);
        card.setLayoutParams(cardLp);

        LinearLayout head = NativeUi.row(this);
        TextView scoreView = NativeUi.text(this, "得分 " + score + " / " + maxScore, 20,
                NativeUi.color(this, R.color.care_purple_deep), true);
        head.addView(scoreView, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        if (!severity.isEmpty()) {
            head.addView(badge(severity, R.color.care_purple_deep, R.color.care_lilac));
        }
        card.addView(head);

        if (!riskLevel.isEmpty()) {
            TextView riskView = NativeUi.text(this, "风险分级：" + riskLevel, 11,
                    NativeUi.color(this, R.color.care_purple_deep), true);
            riskView.setPadding(0, dp(6), 0, 0);
            card.addView(riskView);
        }

        if (!interpretation.isEmpty()) {
            TextView interpretationView = NativeUi.text(this, interpretation, 12,
                    NativeUi.color(this, R.color.care_ink), false);
            interpretationView.setPadding(0, dp(8), 0, 0);
            card.addView(interpretationView);
        }
        if (!advice.isEmpty()) {
            TextView adviceView = NativeUi.text(this, advice, 11,
                    NativeUi.color(this, R.color.care_sub), false);
            adviceView.setPadding(0, dp(8), 0, 0);
            card.addView(adviceView);
        }
        if (crisis) {
            TextView warning = NativeUi.text(this,
                    "如出现伤害自己的想法，请先确保自身安全，联系身边信任的人，"
                            + "并拨打心理援助热线 12356 或 120。",
                    11, NativeUi.color(this, R.color.care_sos), true);
            warning.setPadding(dp(12), dp(10), dp(12), dp(10));
            warning.setBackground(NativeUi.rounded(this,
                    NativeUi.color(this, R.color.care_peach), 12));
            LinearLayout.LayoutParams warningLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            warningLp.topMargin = dp(10);
            warning.setLayoutParams(warningLp);
            card.addView(warning);
        }
        MaterialButton again = NativeUi.ghostButton(this, "重新填写");
        again.setOnClickListener(v -> selectInstrument(instrument));
        LinearLayout.LayoutParams againLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        againLp.topMargin = dp(12);
        card.addView(again, againLp);

        resultBox.addView(card);
    }

    // ==================================================================
    // 预防保健
    // ==================================================================
    private View preventiveCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setPadding(dp(16), dp(16), dp(16), dp(16));
        box.addView(NativeUi.eyebrow(this, "PREVENTIVE"));
        box.addView(heading("预防保健"));
        box.addView(desc("按年龄与风险因素生成疫苗、筛查、体检与生活方式建议。"));

        box.addView(formLabel("年龄"));
        ageInput = NativeUi.input(this, "例如 35", false);
        ageInput.setInputType(InputType.TYPE_CLASS_NUMBER);
        box.addView(ageInput);

        box.addView(formLabel("性别"));
        LinearLayout sexRow = NativeUi.row(this);
        String[] sexLabels = {"男", "女", "其他"};
        String[] sexValues = {"male", "female", "other"};
        for (int i = 0; i < sexLabels.length; i++) {
            final String value = sexValues[i];
            TextView chip = chip(sexLabels[i], value.equals(sex), () -> {
                sex = value;
                refreshSexChips();
            });
            sexChips[i] = chip;
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1);
            if (i > 0) lp.leftMargin = dp(6);
            sexRow.addView(chip, lp);
        }
        box.addView(sexRow);

        box.addView(formLabel("风险因素（可多选）"));
        LinearLayout riskRow1 = NativeUi.row(this);
        LinearLayout riskRow2 = NativeUi.row(this);
        riskRow2.setPadding(0, dp(6), 0, 0);
        for (int i = 0; i < RISK_KEYS.length; i++) {
            final String key = RISK_KEYS[i];
            TextView chip = chip(RISK_LABELS[i], riskKeys.contains(key), () -> {
                if (riskKeys.contains(key)) {
                    riskKeys.remove(key);
                } else {
                    riskKeys.add(key);
                }
                styleChip(riskChips.get(key), riskKeys.contains(key));
            });
            riskChips.put(key, chip);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1);
            if (i % 2 == 1) lp.leftMargin = dp(6);
            if (i < 2) {
                riskRow1.addView(chip, lp);
            } else {
                riskRow2.addView(chip, lp);
            }
        }
        box.addView(riskRow1);
        box.addView(riskRow2);

        preventiveButton = NativeUi.primaryButton(this, "获取建议");
        preventiveButton.setOnClickListener(v -> loadPreventive(false));
        LinearLayout.LayoutParams buttonLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        buttonLp.topMargin = dp(14);
        box.addView(preventiveButton, buttonLp);

        preventiveResult = NativeUi.column(this);
        preventiveResult.setPadding(0, dp(4), 0, 0);
        box.addView(preventiveResult);

        card.addView(box, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        card.setLayoutParams(cardLp());
        return card;
    }

    private void refreshSexChips() {
        styleChip(sexChips[0], "male".equals(sex));
        styleChip(sexChips[1], "female".equals(sex));
        styleChip(sexChips[2], "other".equals(sex));
    }

    private void loadPreventive(boolean automatic) {
        if (preventiveLoading) return;
        int age;
        if (automatic) {
            age = 35;
            preventiveHint = "默认按 35 岁通用情况展示，填写年龄后重新获取会更贴合。";
        } else {
            String text = textOf(ageInput);
            if (text.isEmpty()) {
                NativeUi.toast(this, "请先填写年龄");
                return;
            }
            try {
                age = Integer.parseInt(text);
            } catch (NumberFormatException e) {
                NativeUi.toast(this, "年龄请输入数字");
                return;
            }
            if (age < 0 || age > 120) {
                NativeUi.toast(this, "年龄需在 0-120 之间");
                return;
            }
            preventiveHint = "";
        }

        StringBuilder path = new StringBuilder("/api/v1/clinical/preventive/recommendations?age=").append(age);
        if (!sex.isEmpty()) path.append("&sex=").append(sex);
        if (!riskKeys.isEmpty()) {
            String joined = TextUtils.join(",", riskKeys);
            try {
                path.append("&risk_factors=").append(URLEncoder.encode(joined, "UTF-8"));
            } catch (UnsupportedEncodingException ignored) {
                // UTF-8 一定可用，忽略
            }
        }

        preventivePath = path.toString();
        requestPreventive(preventivePath);
    }

    private void requestPreventive(String requestPath) {
        if (preventiveLoading) return;
        preventiveLoading = true;
        preventiveError = null;
        renderPreventive();
        if (preventiveButton != null) {
            preventiveButton.setEnabled(false);
            preventiveButton.setText(R.string.ujx_6f4d0cc7827a);
        }
        api.get(requestPath, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (isFinishing() || isDestroyed()) return;
                preventiveLoading = false;
                finishPreventiveProgress(true);
                if (preventiveButton != null) {
                    preventiveButton.setEnabled(true);
                    preventiveButton.setText(R.string.ujx_e616c6f837ac);
                }
                preventiveItems = data == null ? null : data.optJSONArray("recommendations");
                if (preventiveItems == null) preventiveItems = new JSONArray();
                renderPreventive();
            }

            @Override
            public void onError(String message) {
                if (isFinishing() || isDestroyed()) return;
                preventiveLoading = false;
                finishPreventiveProgress(false);
                if (preventiveButton != null) {
                    preventiveButton.setEnabled(true);
                    preventiveButton.setText(R.string.ujx_e616c6f837ac);
                }
                preventiveError = NativeUi.prettyError(message);
                renderPreventive();
            }
        });
    }

    private void finishPreventiveProgress(boolean success) {
        if (preventiveProgress == null) return;
        if (success) {
            preventiveProgress.succeed();
        } else {
            preventiveProgress.fail(getString(R.string.analysis_failed));
        }
        preventiveProgress = null;
    }

    private void renderPreventive() {
        if (preventiveResult == null) return;
        preventiveResult.removeAllViews();
        if (!preventiveHint.isEmpty()) {
            TextView hint = NativeUi.text(this, preventiveHint, 10,
                    NativeUi.color(this, R.color.care_muted), false);
            hint.setPadding(0, dp(10), 0, 0);
            preventiveResult.addView(hint);
        }
        if (preventiveLoading) {
            TextView loading = NativeUi.body(this, getString(R.string.analysis_preventive, 5));
            preventiveResult.addView(loading);
            if (preventiveProgress != null) preventiveProgress.cancel();
            preventiveProgress = AnalysisProgress.start(loading, getString(R.string.analysis_preventive));
            return;
        }
        if (preventiveError != null) {
            preventiveResult.addView(stateCard(preventiveError, "重新获取",
                    this::retryPreventive));
            return;
        }
        if (preventiveItems == null) return;
        if (preventiveItems.length() == 0) {
            preventiveResult.addView(stateCard("暂时没有可展示的建议，换个年龄或风险因素再试试。",
                    "重新获取", this::retryPreventive));
            return;
        }
        for (int i = 0; i < preventiveItems.length(); i++) {
            JSONObject item = preventiveItems.optJSONObject(i);
            if (item != null) preventiveResult.addView(preventiveItem(item));
        }
    }

    private void retryPreventive() {
        if (preventivePath.isEmpty()) {
            loadPreventive(true);
            return;
        }
        requestPreventive(preventivePath);
    }

    private View preventiveItem(JSONObject item) {
        String name = str(item, "name");
        if (name.isEmpty()) name = str(item, "title");
        if (name.isEmpty()) name = "健康建议";
        String category = categoryLabel(str(item, "category"));
        String level = levelLabel(str(item, "level"));
        String when = str(item, "when");
        String why = str(item, "why");
        String note = str(item, "note");
        String source = str(item, "source");
        String nextDue = str(item, "next_due");

        LinearLayout card = NativeUi.column(this);
        card.setPadding(dp(12), dp(12), dp(12), dp(12));
        card.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_soft), 14));
        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.topMargin = dp(10);
        card.setLayoutParams(cardLp);

        LinearLayout head = NativeUi.row(this);
        TextView nameView = NativeUi.text(this, name, 12,
                NativeUi.color(this, R.color.care_ink), true);
        head.addView(nameView, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        LinearLayout.LayoutParams badgeLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        badgeLp.leftMargin = dp(6);
        head.addView(badge(category, R.color.care_green, R.color.care_mint), badgeLp);
        LinearLayout.LayoutParams levelLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        levelLp.leftMargin = dp(4);
        head.addView(badge(level, R.color.care_purple_deep, R.color.care_lavender), levelLp);
        card.addView(head);

        if (!when.isEmpty() || !nextDue.isEmpty()) {
            StringBuilder schedule = new StringBuilder();
            if (!when.isEmpty()) schedule.append("建议时间：").append(when);
            if (!nextDue.isEmpty()) {
                if (schedule.length() > 0) schedule.append(" · ");
                schedule.append("下次：").append(nextDue);
            }
            TextView scheduleView = NativeUi.text(this, schedule.toString(), 10,
                    NativeUi.color(this, R.color.care_purple_deep), false);
            scheduleView.setPadding(0, dp(6), 0, 0);
            card.addView(scheduleView);
        }
        if (!why.isEmpty()) {
            TextView whyView = NativeUi.text(this, why, 11,
                    NativeUi.color(this, R.color.care_sub), false);
            whyView.setPadding(0, dp(6), 0, 0);
            card.addView(whyView);
        }
        if (!note.isEmpty()) {
            TextView noteView = NativeUi.text(this, "说明：" + note, 10,
                    NativeUi.color(this, R.color.care_muted), false);
            noteView.setPadding(0, dp(6), 0, 0);
            card.addView(noteView);
        }
        if (!source.isEmpty()) {
            TextView sourceView = NativeUi.text(this, "来源：" + source, 9,
                    NativeUi.color(this, R.color.care_muted), false);
            sourceView.setPadding(0, dp(6), 0, 0);
            card.addView(sourceView);
        }
        return card;
    }

    // ==================================================================
    // 结构化问询
    // ==================================================================
    private View inquiryCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setPadding(dp(16), dp(16), dp(16), dp(16));
        box.addView(NativeUi.eyebrow(this, "STRUCTURED FORM"));
        box.addView(heading("结构化问询"));
        box.addView(desc("填写一份简单的原生表单，生成可回看的健康咨询记录。"));

        inquiryToggle = NativeUi.ghostButton(this, "打开表单");
        inquiryToggle.setOnClickListener(v -> toggleInquiry());
        LinearLayout.LayoutParams toggleLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        toggleLp.topMargin = dp(12);
        box.addView(inquiryToggle, toggleLp);

        inquiryBody = NativeUi.column(this);
        inquiryBody.setVisibility(View.GONE);
        box.addView(inquiryBody);
        buildInquiryForm(inquiryBody);

        inquiryResult = NativeUi.column(this);
        inquiryResult.setPadding(0, dp(4), 0, 0);
        box.addView(inquiryResult);

        card.addView(box, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        card.setLayoutParams(cardLp());
        return card;
    }

    private void buildInquiryForm(LinearLayout parent) {
        parent.addView(formLabel("目前最不舒服的地方"));
        chiefInput = NativeUi.input(this, "例如：最近总是睡不踏实、白天没精神", false);
        parent.addView(chiefInput);

        parent.addView(formLabel("近期情况"));
        presentInput = NativeUi.input(this, "什么时候开始、有没有诱因、和什么有关", true);
        parent.addView(presentInput);

        parent.addView(formLabel("既往情况"));
        pastInput = NativeUi.input(this, "以往类似情况、长期关注的问题（选填）", true);
        parent.addView(pastInput);

        parent.addView(formLabel("过敏情况"));
        allergyInput = NativeUi.input(this, "例如：青霉素（选填，没有可留空）", false);
        parent.addView(allergyInput);

        parent.addView(formLabel("正在使用"));
        medicationInput = NativeUi.input(this, "例如：维生素 D（选填）", false);
        parent.addView(medicationInput);

        parent.addView(formLabel("年龄"));
        inquiryAgeInput = NativeUi.input(this, "选填", false);
        inquiryAgeInput.setInputType(InputType.TYPE_CLASS_NUMBER);
        parent.addView(inquiryAgeInput);

        parent.addView(formLabel("性别"));
        LinearLayout sexRow = NativeUi.row(this);
        String[] labels = {"男", "女", "其他"};
        String[] values = {"male", "female", "other"};
        for (int i = 0; i < labels.length; i++) {
            final String value = values[i];
            TextView chip = chip(labels[i], value.equals(inquirySex), () -> {
                inquirySex = value;
                refreshInquirySexChips();
            });
            inquirySexChips[i] = chip;
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1);
            if (i > 0) lp.leftMargin = dp(6);
            sexRow.addView(chip, lp);
        }
        parent.addView(sexRow);

        inquirySubmit = NativeUi.primaryButton(this, "生成记录");
        inquirySubmit.setOnClickListener(v -> submitInquiry());
        LinearLayout.LayoutParams submitLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        submitLp.topMargin = dp(14);
        parent.addView(inquirySubmit, submitLp);
    }

    private void toggleInquiry() {
        inquiryOpen = !inquiryOpen;
        if (inquiryBody != null) {
            inquiryBody.setVisibility(inquiryOpen ? View.VISIBLE : View.GONE);
        }
        if (inquiryToggle != null) {
            inquiryToggle.setText(inquiryOpen ? "收起表单" : "打开表单");
        }
    }

    private void refreshInquirySexChips() {
        styleChip(inquirySexChips[0], "male".equals(inquirySex));
        styleChip(inquirySexChips[1], "female".equals(inquirySex));
        styleChip(inquirySexChips[2], "other".equals(inquirySex));
    }

    private void submitInquiry() {
        if (inquirySubmitting) return;
        String chief = textOf(chiefInput);
        if (chief.isEmpty()) {
            NativeUi.toast(this, "请先填写目前最不舒服的地方");
            return;
        }
        final JSONObject body = new JSONObject();
        try {
            JSONObject intake = new JSONObject();
            intake.put("chief_complaint", chief);
            String present = textOf(presentInput);
            if (!present.isEmpty()) intake.put("present_history", present);
            String past = textOf(pastInput);
            if (!past.isEmpty()) intake.put("past_history", past);
            String allergy = textOf(allergyInput);
            if (!allergy.isEmpty()) intake.put("allergies", allergy);
            String medication = textOf(medicationInput);
            if (!medication.isEmpty()) intake.put("medications", medication);
            String ageText = textOf(inquiryAgeInput);
            if (!ageText.isEmpty()) {
                try {
                    intake.put("age", Integer.parseInt(ageText));
                } catch (NumberFormatException ignored) {
                    // 年龄非法时不提交该字段
                }
            }
            if (!inquirySex.isEmpty()) intake.put("sex", inquirySex);
            body.put("intake", intake);
        } catch (JSONException e) {
            NativeUi.toast(this, "请求参数有误，请重试");
            return;
        }

        inquirySubmitting = true;
        if (inquirySubmit != null) {
            inquirySubmit.setEnabled(false);
            inquirySubmit.setText(R.string.ujx_3885305c66e6);
        }
        api.post("/api/v1/clinical/consultations", body, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (isFinishing() || isDestroyed()) return;
                inquirySubmitting = false;
                resetInquiryButton();
                NativeUi.toast(ClinicalToolsActivity.this, "记录已生成");
                renderInquiryResult(data);
            }

            @Override
            public void onError(String message) {
                if (isFinishing() || isDestroyed()) return;
                inquirySubmitting = false;
                resetInquiryButton();
                NativeUi.toast(ClinicalToolsActivity.this, NativeUi.prettyError(message));
            }
        });
    }

    private void resetInquiryButton() {
        if (inquirySubmit == null) return;
        inquirySubmit.setEnabled(true);
        inquirySubmit.setText(R.string.ujx_71afc8a559c8);
    }

    private void renderInquiryResult(JSONObject data) {
        if (inquiryResult == null) return;
        inquiryResult.removeAllViews();
        if (data == null) {
            inquiryResult.addView(stateCard("没有返回记录内容，请重新提交", null, null));
            return;
        }
        JSONObject soap = data.optJSONObject("soap");
        String subjective = soap == null ? "" : str(soap, "subjective");
        String objective = soap == null ? "" : str(soap, "objective");
        String assessment = soap == null ? "" : str(soap, "assessment");
        String plan = soap == null ? "" : str(soap, "plan");

        LinearLayout card = NativeUi.column(this);
        card.setPadding(dp(14), dp(14), dp(14), dp(14));
        card.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_soft), 16));
        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.topMargin = dp(14);
        card.setLayoutParams(cardLp);
        card.addView(NativeUi.text(this, "健康咨询记录", 14,
                NativeUi.color(this, R.color.care_ink), true));

        boolean hasContent = false;
        hasContent |= addSection(card, "S 主观资料", subjective);
        hasContent |= addSection(card, "O 客观资料", objective);
        hasContent |= addSection(card, "A 评估", assessment);
        hasContent |= addSection(card, "P 计划", plan);

        JSONObject follow = data.optJSONObject("follow_up");
        if (follow != null) {
            JSONArray items = follow.optJSONArray("items");
            JSONArray safety = follow.optJSONArray("safety_net");
            boolean hasFollow = (items != null && items.length() > 0)
                    || (safety != null && safety.length() > 0);
            if (hasFollow) {
                TextView heading = NativeUi.text(this, "随访建议", 12,
                        NativeUi.color(this, R.color.care_purple_deep), true);
                heading.setPadding(0, dp(10), 0, 0);
                card.addView(heading);
                addLines(card, items);
                addLines(card, safety);
                hasContent = true;
            }
        }
        if (!hasContent) {
            card.addView(NativeUi.body(this, "记录已保存，详情暂时没有返回内容。"));
        }
        inquiryResult.addView(card);
    }

    private boolean addSection(LinearLayout parent, String heading, String content) {
        if (content == null || content.trim().isEmpty()) return false;
        TextView headingView = NativeUi.text(this, heading, 12,
                NativeUi.color(this, R.color.care_purple_deep), true);
        headingView.setPadding(0, dp(10), 0, 0);
        parent.addView(headingView);
        TextView bodyView = NativeUi.text(this, content, 11,
                NativeUi.color(this, R.color.care_sub), false);
        bodyView.setPadding(0, dp(4), 0, 0);
        parent.addView(bodyView);
        return true;
    }

    private void addLines(LinearLayout parent, JSONArray lines) {
        if (lines == null) return;
        for (int i = 0; i < lines.length(); i++) {
            String line = lines.optString(i, "");
            if (line == null || line.trim().isEmpty()) continue;
            TextView lineView = NativeUi.text(this, "· " + line.trim(), 11,
                    NativeUi.color(this, R.color.care_sub), false);
            lineView.setPadding(0, dp(4), 0, 0);
            parent.addView(lineView);
        }
    }

    // ==================================================================
    // 公共小部件
    // ==================================================================
    private View stateCard(String message, String actionLabel, Runnable action) {
        LinearLayout box = NativeUi.column(this);
        box.setPadding(dp(12), dp(12), dp(12), dp(12));
        box.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_soft), 14));
        LinearLayout.LayoutParams boxLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        boxLp.topMargin = dp(10);
        box.setLayoutParams(boxLp);
        box.addView(NativeUi.body(this, message));
        if (actionLabel != null && action != null) {
            MaterialButton button = NativeUi.ghostButton(this, actionLabel);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = dp(10);
            box.addView(button, lp);
            button.setOnClickListener(v -> action.run());
        }
        return box;
    }

    private TextView heading(String text) {
        TextView view = NativeUi.text(this, text, 17, NativeUi.color(this, R.color.care_ink), true);
        view.setPadding(0, dp(4), 0, 0);
        return view;
    }

    private TextView desc(String text) {
        TextView view = NativeUi.text(this, text, 11,
                NativeUi.color(this, R.color.care_sub), false);
        view.setPadding(0, dp(6), 0, 0);
        return view;
    }

    private TextView formLabel(String label) {
        TextView view = NativeUi.text(this, label, 11,
                NativeUi.color(this, R.color.care_purple_deep), true);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        lp.bottomMargin = dp(2);
        view.setLayoutParams(lp);
        return view;
    }

    private TextView chip(String label, boolean selected, Runnable onClick) {
        TextView view = NativeUi.text(this, label, 11,
                NativeUi.color(this, selected ? R.color.care_white : R.color.care_purple_deep), selected);
        view.setGravity(Gravity.CENTER);
        view.setPadding(dp(8), dp(8), dp(8), dp(8));
        view.setBackground(NativeUi.rounded(this,
                NativeUi.color(this, selected ? R.color.care_purple : R.color.care_lavender), 14));
        view.setOnClickListener(v -> onClick.run());
        return view;
    }

    private void styleChip(TextView chip, boolean selected) {
        if (chip == null) return;
        chip.setTextColor(NativeUi.color(this,
                selected ? R.color.care_white : R.color.care_purple_deep));
        chip.setBackground(NativeUi.rounded(this,
                NativeUi.color(this, selected ? R.color.care_purple : R.color.care_lavender), 14));
    }

    private View badge(String text, int textColor, int bgColor) {
        TextView view = NativeUi.text(this, text, 9, NativeUi.color(this, textColor), true);
        view.setPadding(dp(8), dp(3), dp(8), dp(3));
        view.setBackground(NativeUi.rounded(this, NativeUi.color(this, bgColor), 10));
        return view;
    }

    private LinearLayout.LayoutParams cardLp() {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = dp(12);
        return lp;
    }

    private int dp(float value) {
        return NativeUi.dp(this, value);
    }

    private String textOf(EditText edit) {
        if (edit == null || edit.getText() == null) return "";
        return edit.getText().toString().trim();
    }

    private String categoryLabel(String category) {
        if ("vaccine".equals(category)) return "疫苗";
        if ("screening".equals(category)) return "筛查";
        if ("checkup".equals(category)) return "体检";
        if ("lifestyle".equals(category)) return "生活方式";
        return "综合建议";
    }

    private String levelLabel(String level) {
        if ("recommended".equals(level) || "strong".equals(level)) return "建议";
        if ("optional".equals(level) || "consider".equals(level)) return "可选";
        if ("routine".equals(level) || "info".equals(level)) return "常规";
        if (level == null || level.isEmpty()) return "常规";
        return level;
    }

    private String riskLabel(String riskLevel) {
        if ("crisis".equals(riskLevel)) return "高风险（建议立即求助）";
        if ("high".equals(riskLevel)) return "高风险";
        if ("moderate".equals(riskLevel)) return "中风险";
        if ("low".equals(riskLevel)) return "低风险";
        if ("none".equals(riskLevel)) return "未见明显风险";
        return "";
    }

    private String adviceText(Object value) {
        if (value == null || value == JSONObject.NULL) return "";
        if (value instanceof JSONArray) {
            JSONArray array = (JSONArray) value;
            StringBuilder builder = new StringBuilder();
            for (int i = 0; i < array.length(); i++) {
                String line = array.optString(i, "");
                if (line == null || line.trim().isEmpty()) continue;
                if (builder.length() > 0) builder.append("\n");
                builder.append("· ").append(line.trim());
            }
            return builder.toString();
        }
        String text = String.valueOf(value);
        return "null".equals(text) ? "" : text;
    }

    private String str(JSONObject object, String key) {
        if (object == null || object.isNull(key)) return "";
        String value = object.optString(key, "");
        return "null".equals(value) ? "" : value;
    }

    @Override
    protected void onDestroy() {
        if (scoringProgress != null) {
            scoringProgress.cancel();
            scoringProgress = null;
        }
        if (preventiveProgress != null) {
            preventiveProgress.cancel();
            preventiveProgress = null;
        }
        super.onDestroy();
    }
}
