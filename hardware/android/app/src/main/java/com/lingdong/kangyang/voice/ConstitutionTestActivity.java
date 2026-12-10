package com.lingdong.kangyang.voice;

import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.card.MaterialCardView;

import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;

/**
 * 27 题快速体质倾向测评：9 种体质 × 3 题，5 级评分。
 *
 * <p>结果保存到 {@link ConstitutionStore}，在「健康分析」里与穿戴/档案规则分按 70/30 融合。
 * 这不是国家标准量表，只作康养参考，不构成诊断。</p>
 */
public class ConstitutionTestActivity extends BaseActivity {
    private static final String[] OPTIONS = {"没有", "很少", "有时", "经常", "总是"};

    /** 顺序：平和、气虚、阳虚、阴虚、痰湿、湿热、血瘀、气郁、特禀，每种 3 题。 */
    private static final String[] QUESTIONS = {
            "我精力充沛，白天不容易疲惫。",
            "我睡眠质量好，醒来后精神恢复。",
            "我适应环境变化的能力较强，换季或出差不易不适。",

            "我容易疲乏，稍微活动就觉得累。",
            "我说话声音偏低，懒得说话或容易气短。",
            "我容易出汗（稍动就出汗）或容易感冒。",

            "我手脚发凉，比别人怕冷。",
            "我喜欢热饮热食，吃凉的东西容易不舒服。",
            "我的大便偏稀，受凉后容易腹泻。",

            "我手脚心发热，或午后、夜间觉得燥热。",
            "我口干咽燥，喝水也不解渴。",
            "我容易盗汗（夜间出汗）或面部潮热。",

            "我感觉身体沉重、胸闷或容易困倦。",
            "我腹部肥满松软，体重容易增加。",
            "我口中黏腻或舌苔厚腻。",

            "我面部油腻、容易长痘，或口苦口臭。",
            "我大便黏滞不爽或小便偏黄。",
            "我容易烦躁，皮肤易生疮疡或湿疹。",

            "我面色偏暗，或容易出现瘀斑。",
            "我身体有固定位置的刺痛。",
            "我口唇偏暗，或舌下静脉明显。",

            "我容易情绪低落、闷闷不乐。",
            "我容易紧张焦虑，或胸胁胀满。",
            "我爱叹气，情绪不好时胃口或睡眠受影响。",

            "我容易过敏（打喷嚏、流清涕、皮肤痒）。",
            "我的皮肤容易起疹，或划痕后发红。",
            "我对某些食物或药物容易过敏。"
    };

    private final int[] answers = new int[QUESTIONS.length];
    private final TextView[][] optionViews = new TextView[QUESTIONS.length][OPTIONS.length];
    private TextView progress;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        LinearLayout page = NativeUi.column(this);
        page.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        page.addView(buildHeader());

        LinearLayout content = NativeUi.column(this);
        content.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 4),
                NativeUi.dp(this, 18), NativeUi.dp(this, 30));
        content.addView(buildIntro());
        for (int i = 0; i < QUESTIONS.length; i++) {
            content.addView(buildQuestionCard(i));
        }
        content.addView(buildFooter());
        page.addView(NativeUi.scroll(this, content), new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));
        setContentView(page);
        refreshProgress();
    }

    private LinearLayout buildHeader() {
        LinearLayout header = NativeUi.row(this);
        header.setGravity(Gravity.CENTER_VERTICAL);
        header.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 14),
                NativeUi.dp(this, 18), NativeUi.dp(this, 6));
        FrameLayout back = new FrameLayout(this);
        back.setBackground(NativeUi.rounded(this,
                NativeUi.color(this, R.color.care_surface), 21));
        back.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(NativeUi.dp(this, 20),
                        NativeUi.dp(this, 20), Gravity.CENTER));
        back.setContentDescription(UiTranslator.tr(this, "返回"));
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(
                NativeUi.dp(this, 42), NativeUi.dp(this, 42)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(NativeUi.dp(this, 12), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "CONSTITUTION CHECK"));
        titles.addView(NativeUi.title(this, "测体质"));
        header.addView(titles, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        return header;
    }

    private View buildIntro() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(NativeUi.dp(this, 16), NativeUi.dp(this, 14),
                NativeUi.dp(this, 16), NativeUi.dp(this, 14));
        body.addView(NativeUi.text(this, "27 题快速体质倾向测评", 15,
                NativeUi.color(this, R.color.care_ink), true));
        TextView desc = NativeUi.text(this,
                "按最近 3 个月的真实感受选择，没有对错。结果会与可穿戴设备数据和健康档案联合评分，"
                        + "仅作康养参考，不是国家标准量表，也不构成诊断。",
                9, NativeUi.color(this, R.color.care_sub), false);
        desc.setLineSpacing(NativeUi.dp(this, 3), 1f);
        desc.setPadding(0, NativeUi.dp(this, 6), 0, 0);
        body.addView(desc);
        card.addView(body);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = NativeUi.dp(this, 10);
        LinearLayout holder = NativeUi.column(this);
        holder.addView(card, lp);
        return holder;
    }

    private View buildQuestionCard(int index) {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(NativeUi.dp(this, 14), NativeUi.dp(this, 12),
                NativeUi.dp(this, 14), NativeUi.dp(this, 12));
        TextView title = NativeUi.text(this, (index + 1) + ". " + QUESTIONS[index], 11,
                NativeUi.color(this, R.color.care_ink), false);
        title.setLineSpacing(NativeUi.dp(this, 3), 1f);
        body.addView(title);
        LinearLayout row = NativeUi.row(this);
        row.setPadding(0, NativeUi.dp(this, 8), 0, 0);
        for (int option = 0; option < OPTIONS.length; option++) {
            final int questionIndex = index;
            final int value = option + 1;
            TextView chip = NativeUi.text(this, OPTIONS[option], 9,
                    NativeUi.color(this, R.color.care_sub), false);
            chip.setGravity(Gravity.CENTER);
            chip.setPadding(0, NativeUi.dp(this, 7), 0, NativeUi.dp(this, 7));
            chip.setBackground(NativeUi.rounded(this,
                    NativeUi.color(this, R.color.care_surface), 10));
            chip.setOnClickListener(v -> {
                answers[questionIndex] = value;
                refreshOptions(questionIndex);
                refreshProgress();
            });
            optionViews[index][option] = chip;
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
            if (option > 0) lp.leftMargin = NativeUi.dp(this, 4);
            row.addView(chip, lp);
        }
        body.addView(row);
        card.addView(body);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = NativeUi.dp(this, 8);
        LinearLayout holder = NativeUi.column(this);
        holder.addView(card, lp);
        return holder;
    }

    private void refreshOptions(int index) {
        for (int option = 0; option < OPTIONS.length; option++) {
            TextView chip = optionViews[index][option];
            if (chip == null) continue;
            boolean selected = answers[index] == option + 1;
            chip.setTextColor(NativeUi.color(this,
                    selected ? R.color.care_white : R.color.care_sub));
            chip.setBackground(NativeUi.rounded(this,
                    NativeUi.color(this, selected ? R.color.care_purple : R.color.care_surface), 10));
        }
    }

    private View buildFooter() {
        LinearLayout holder = NativeUi.column(this);
        progress = NativeUi.text(this, "", 9,
                NativeUi.color(this, R.color.care_muted), false);
        holder.addView(progress);
        com.google.android.material.button.MaterialButton submit =
                NativeUi.primaryButton(this, "提交测评");
        submit.setOnClickListener(v -> submit());
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(this, 8);
        holder.addView(submit, lp);
        TextView note = NativeUi.text(this,
                "测评结果会与穿戴数据、健康档案一起用于「健康分析」；如有明显不适或用药问题，请咨询医生。", 9, NativeUi.color(this, R.color.care_muted), false);
        note.setPadding(0, NativeUi.dp(this, 8), 0, 0);
        holder.addView(note);
        return holder;
    }

    private void refreshProgress() {
        if (progress == null) return;
        int answered = 0;
        for (int answer : answers) if (answer > 0) answered++;
        progress.setText("已答 " + answered + "/" + QUESTIONS.length);
    }

    private void submit() {
        int answered = 0;
        for (int answer : answers) if (answer > 0) answered++;
        if (answered < QUESTIONS.length) {
            NativeUi.toast(this, "还有 " + (QUESTIONS.length - answered) + " 题未答");
            return;
        }
        int[] sums = new int[ConstitutionStore.TYPES.length];
        for (int i = 0; i < answers.length; i++) {
            sums[i / 3] += answers[i];
        }
        int[] scores = new int[ConstitutionStore.TYPES.length];
        for (int i = 0; i < scores.length; i++) {
            scores[i] = Math.round((sums[i] - 3) * 100f / 12f);
        }
        String memberId = new SessionStore(this).memberId();
        ConstitutionStore.save(this, memberId, scores, System.currentTimeMillis());

        int primary = 0;
        for (int i = 1; i < scores.length; i++) if (scores[i] > scores[primary]) primary = i;
        List<Integer> secondary = new ArrayList<>();
        for (int i = 0; i < scores.length; i++) {
            if (i != primary && scores[i] >= 55) secondary.add(i);
        }
        secondary.sort((a, b) -> scores[b] - scores[a]);
        while (secondary.size() > 2) secondary.remove(secondary.size() - 1);

        StringBuilder message = new StringBuilder();
        message.append("量表结果：").append(ConstitutionStore.TYPES[primary])
                .append("（").append(scores[primary]).append(" 分）");
        for (int index : secondary) {
            message.append("\n兼夹：").append(ConstitutionStore.TYPES[index])
                    .append("（").append(scores[index]).append(" 分）");
        }
        message.append("\n\n已保存。最终倾向会与可穿戴设备数据和健康档案联合计算，在「健康分析」中展示。")
                .append("本量表为快速倾向测评，非国家标准量表，不构成诊断。");

        final String baseMessage = message.toString();
        final android.app.AlertDialog dialog = new android.app.AlertDialog.Builder(this)
                .setTitle("测评结果")
                .setMessage(baseMessage + "\n\n云端档案：同步中…")
                .setPositiveButton("查看分析", (d, which) -> finish())
                .setNegativeButton("重新填写", (d, which) -> {
                    java.util.Arrays.fill(answers, 0);
                    for (int i = 0; i < QUESTIONS.length; i++) refreshOptions(i);
                    refreshProgress();
                })
                .setCancelable(false)
                .create();
        dialog.show();
        syncConstitutionToCloud(memberId, scores, primary, secondary, baseMessage, dialog);
    }

    /**
     * 把量表结果合并进后端档案的 constitution 文本（保留原有体质分析，只替换上一次量表段）。
     * 失败不影响本地结果，页面仍可查看。
     */
    private void syncConstitutionToCloud(String memberId, int[] scores, int primary,
                                         List<Integer> secondary, String baseMessage,
                                         android.app.AlertDialog dialog) {
        if (memberId == null || memberId.isEmpty()) {
            updateCloudStatus(dialog, baseMessage, "未登录，未同步");
            return;
        }
        new ApiClient(this).get("/api/v1/records/members/" + memberId,
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        JSONObject profile = data == null ? null : data.optJSONObject("profile");
                        String current = profile == null ? "" : profile.optString("constitution", "");
                        String merged = mergeConstitution(current, scores, primary, secondary);
                        JSONObject body = new JSONObject();
                        try {
                            body.put("constitution", merged);
                        } catch (Exception ignored) {
                        }
                        new ApiClient(ConstitutionTestActivity.this).patch(
                                "/api/v1/records/members/" + memberId + "/profile", body,
                                new ApiClient.JsonCallback() {
                                    @Override public void onSuccess(JSONObject result) {
                                        updateCloudStatus(dialog, baseMessage, "已同步");
                                    }

                                    @Override public void onError(String message) {
                                        updateCloudStatus(dialog, baseMessage,
                                                "同步失败（本地已保存）");
                                    }
                                });
                    }

                    @Override public void onError(String message) {
                        updateCloudStatus(dialog, baseMessage, "未同步（本地已保存）");
                    }
                });
    }

    private void updateCloudStatus(android.app.AlertDialog dialog, String baseMessage, String status) {
        runOnUiThread(() -> {
            if (dialog != null && dialog.isShowing()) {
                dialog.setMessage(baseMessage + "\n\n云端档案：" + status);
            }
        });
    }

    private String mergeConstitution(String current, int[] scores, int primary, List<Integer> secondary) {
        String marker = "【27题体质量表】";
        String date = new java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.CHINA)
                .format(new java.util.Date());
        StringBuilder line = new StringBuilder(marker).append(date).append(" 主要：")
                .append(ConstitutionStore.TYPES[primary]).append(" ")
                .append(scores[primary]).append(" 分");
        if (!secondary.isEmpty()) {
            line.append("；兼：");
            for (int i = 0; i < secondary.size(); i++) {
                if (i > 0) line.append("、");
                int index = secondary.get(i);
                line.append(ConstitutionStore.TYPES[index]).append(" ")
                        .append(scores[index]).append(" 分");
            }
        }
        String base = current == null ? "" : current.trim();
        int index = base.indexOf(marker);
        if (index >= 0) base = base.substring(0, index).trim();
        return base.isEmpty() ? line.toString() : base + "\n" + line;
    }
}
