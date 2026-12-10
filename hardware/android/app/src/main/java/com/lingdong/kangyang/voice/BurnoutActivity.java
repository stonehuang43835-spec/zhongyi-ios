package com.lingdong.kangyang.voice;

import android.graphics.Color;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.HashMap;
import java.util.Map;

/**
 * C1 照护者倦怠自评：6 题 × 0–4 分，结果只做状态提示，不做诊断。
 */
public class BurnoutActivity extends BaseActivity {
    private final Map<String, Integer> answers = new HashMap<>();
    private final Map<String, MaterialButton[]> buttons = new HashMap<>();
    private LinearLayout questionsBox;
    private LinearLayout resultBox;
    private TextView status;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), dp(28));

        LinearLayout header = NativeUi.row(this);
        header.setGravity(Gravity.CENTER_VERTICAL);
        MaterialButton back = NativeUi.ghostButton(this, "返回");
        back.setOnClickListener(v -> finish());
        header.addView(back);
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(10), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "CAREGIVER CHECK"));
        titles.addView(NativeUi.title(this, "照护者状态"));
        header.addView(titles, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        root.addView(NativeUi.body(this,
                "不是考试，凭直觉选就好：最近两周，这些情况多久出现一次。结果只给您自己看。"));
        status = NativeUi.body(this, "正在读取题目…");
        status.setPadding(0, dp(8), 0, dp(6));
        root.addView(status);

        questionsBox = NativeUi.column(this);
        root.addView(questionsBox);

        MaterialButton submit = NativeUi.primaryButton(this, "看结果");
        submit.setOnClickListener(v -> submit());
        LinearLayout.LayoutParams submitLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        submitLp.topMargin = dp(12);
        root.addView(submit, submitLp);

        resultBox = NativeUi.column(this);
        root.addView(resultBox);

        setContentView(NativeUi.scroll(this, root));
        load();
    }

    private void load() {
        new ApiClient(this).get("/api/v1/care/burnout", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONObject page = data == null ? null : data.optJSONObject("Data");
                if (page == null) page = data;
                if (page == null) {
                    status.setText("题目读取失败，稍后再试。");
                    return;
                }
                status.setText("");
                render(page);
            }

            @Override public void onError(String message) {
                status.setText("题目读取失败：" + NativeUi.prettyError(message));
            }
        });
    }

    private void render(JSONObject page) {
        questionsBox.removeAllViews();
        JSONArray questions = page.optJSONArray("questions");
        JSONArray options = page.optJSONArray("options");
        if (questions == null || options == null) return;
        for (int i = 0; i < questions.length(); i++) {
            JSONObject question = questions.optJSONObject(i);
            if (question == null) continue;
            String id = question.optString("id", "q" + i);
            LinearLayout block = NativeUi.column(this);
            block.setPadding(0, dp(10), 0, dp(4));
            TextView text = NativeUi.body(this, (i + 1) + ". " + question.optString("text", ""));
            text.setTextColor(NativeUi.color(this, R.color.care_ink));
            block.addView(text);
            LinearLayout row = NativeUi.row(this);
            MaterialButton[] group = new MaterialButton[options.length()];
            for (int j = 0; j < options.length(); j++) {
                JSONObject option = options.optJSONObject(j);
                if (option == null) continue;
                int value = option.optInt("value", j);
                String label = option.optString("label", String.valueOf(value));
                MaterialButton button = NativeUi.ghostButton(this, label);
                LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(0,
                        ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
                lp.rightMargin = dp(4);
                button.setLayoutParams(lp);
                button.setOnClickListener(v -> select(id, value, group));
                group[j] = button;
                row.addView(button);
            }
            buttons.put(id, group);
            block.addView(row);
            block.addView(NativeUi.divider(this));
            questionsBox.addView(block);
        }
    }

    private void select(String questionId, int value, MaterialButton[] group) {
        answers.put(questionId, value);
        for (int i = 0; i < group.length; i++) {
            MaterialButton button = group[i];
            if (button == null) continue;
            boolean active = i == value;
            button.setTextColor(active ? Color.WHITE : NativeUi.color(this, R.color.care_sub));
            button.setBackgroundColor(active
                    ? NativeUi.color(this, R.color.care_purple)
                    : Color.TRANSPARENT);
        }
    }

    private void submit() {
        int answered = 0;
        for (String key : buttons.keySet()) if (answers.containsKey(key)) answered++;
        if (answered < buttons.size()) {
            NativeUi.toast(this, "还有题目没选，慢慢来");
            return;
        }
        status.setText("正在计算…");
        JSONObject body = new JSONObject();
        JSONObject payload = new JSONObject();
        try {
            for (Map.Entry<String, Integer> entry : answers.entrySet()) {
                payload.put(entry.getKey(), entry.getValue());
            }
            body.put("answers", payload);
        } catch (Exception ignored) {
        }
        new ApiClient(this).post("/api/v1/care/burnout", body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONObject result = data == null ? null : data.optJSONObject("Data");
                if (result == null) result = data;
                status.setText("");
                renderResult(result);
            }

            @Override public void onError(String message) {
                status.setText("计算失败：" + NativeUi.prettyError(message));
            }
        });
    }

    private void renderResult(JSONObject result) {
        resultBox.removeAllViews();
        if (result == null) return;
        com.google.android.material.card.MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(14), dp(16), dp(14));
        body.addView(NativeUi.text(this,
                result.optInt("score", 0) + " / " + result.optInt("max_score", 24), 26,
                NativeUi.color(this, R.color.care_purple_deep), true));
        body.addView(NativeUi.sectionTitle(this, result.optString("label", "")));
        body.addView(NativeUi.body(this, result.optString("text", "")));
        JSONArray suggestions = result.optJSONArray("suggestions");
        if (suggestions != null) {
            for (int i = 0; i < suggestions.length(); i++) {
                String line = suggestions.optString(i, "").trim();
                if (line.isEmpty()) continue;
                TextView row = NativeUi.body(this, "· " + line);
                row.setPadding(0, dp(3), 0, dp(3));
                body.addView(row);
            }
        }
        TextView boundary = NativeUi.text(this, result.optString("boundary", ""), 9,
                NativeUi.color(this, R.color.care_muted), false);
        boundary.setPadding(0, dp(10), 0, 0);
        body.addView(boundary);
        card.addView(body);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        resultBox.addView(card, lp);
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
