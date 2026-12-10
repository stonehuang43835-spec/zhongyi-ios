package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;

import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.widget.NestedScrollView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;

/**
 * 康养目标与日常任务：读取成员目标/任务，创建目标，完成任务、跳过与取消。
 * 接口：/api/v1/records/members/{id}/goals、/tasks、/records/tasks/{id}/{action}。
 */
public class GoalsTasksActivity extends BaseActivity {
    private static final String[] CATEGORY_VALUES = {
            "bp", "glucose", "lipid", "uric", "weight", "sleep",
            "exercise", "diet", "allergy", "emotion", "other"
    };
    private static final String[] CATEGORY_LABELS = {
            "血压管理", "血糖管理", "血脂管理", "尿酸管理", "体重管理", "睡眠改善",
            "运动目标", "饮食调理", "过敏防护", "情绪管理", "其他目标"
    };

    private ApiClient api;
    private LinearLayout contentHost;
    private NestedScrollView scrollView;
    private TextView headerTitle;

    private String memberId = "";
    private String memberName = "";
    private JSONArray goals = new JSONArray();
    private JSONArray tasks = new JSONArray();

    private boolean goalFormVisible = false;
    private boolean posting = false;
    private String category = "other";

    private EditText goalTitleInput;
    private EditText goalTargetInput;
    private EditText goalUnitInput;
    private EditText goalNoteInput;
    private MaterialButton categoryButton;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        api = new ApiClient(this);

        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(color(R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), 0);
        root.addView(buildHeader());

        contentHost = NativeUi.column(this);
        contentHost.setPadding(0, dp(12), 0, dp(24));
        scrollView = NativeUi.scroll(this, contentHost);
        root.addView(scrollView, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));

        setContentView(root);
        resolveMember();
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
        titles.addView(NativeUi.eyebrow(this, "PLANS & TASKS"));
        headerTitle = NativeUi.title(this, "计划与任务");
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
    // 成员与数据加载
    // ------------------------------------------------------------------

    private void resolveMember() {
        String extraId = getIntent().getStringExtra("member_id");
        String extraName = getIntent().getStringExtra("member_name");
        if (extraId != null && !extraId.trim().isEmpty()) {
            memberId = extraId.trim();
            memberName = extraName == null ? "" : extraName.trim();
            loadData();
            return;
        }
        renderLoading("正在读取家庭信息…");
        api.get("/api/v1/records/families", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                String id = str(data, "default_member_id");
                String name = "";
                JSONArray items = data.optJSONArray("items");
                if (items != null) {
                    for (int i = 0; i < items.length(); i++) {
                        JSONObject family = items.optJSONObject(i);
                        if (family == null) continue;
                        if (!id.isEmpty() && id.equals(str(family, "default_member_id"))) {
                            name = str(family, "default_member_name");
                        }
                    }
                }
                memberId = id;
                memberName = name;
                if (memberId.isEmpty()) {
                    resolveFromOnboarding();
                    return;
                }
                loadData();
            }

            @Override
            public void onError(String message) {
                renderError(NativeUi.prettyError(message));
            }
        });
    }

    /** 受邀加入家庭的账号可能没有自己名下的家庭，用 onboarding 状态补一次成员信息。 */
    private void resolveFromOnboarding() {
        api.get("/api/v1/onboarding/status", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                String id = str(data, "member_id");
                if (id.isEmpty()) {
                    renderNoMember();
                    return;
                }
                memberId = id;
                String name = str(data, "family_name");
                if (memberName.isEmpty()) memberName = name;
                loadData();
            }

            @Override
            public void onError(String message) {
                renderNoMember();
            }
        });
    }

    private void loadData() {
        if (memberId.isEmpty()) {
            renderNoMember();
            return;
        }
        if (headerTitle != null) headerTitle.setText(R.string.ujx_db0340de7d61);
        renderLoading("正在读取目标与任务…");
        goals = new JSONArray();
        tasks = new JSONArray();
        final int[] pending = {2};
        final String[] failure = {""};

        api.get("/api/v1/records/members/" + memberId + "/goals", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                JSONArray items = data.optJSONArray("items");
                if (items != null) goals = items;
                partDone(pending, failure);
            }

            @Override
            public void onError(String message) {
                if (failure[0].isEmpty()) failure[0] = message;
                partDone(pending, failure);
            }
        });

        api.get("/api/v1/records/members/" + memberId + "/tasks", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                JSONArray items = data.optJSONArray("items");
                if (items != null) tasks = items;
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
        body.addView(NativeUi.iconCircle(this, R.drawable.ic_shield, R.color.care_purple, R.color.care_lavender));
        TextView title = NativeUi.text(this, "计划读取失败", 16, color(R.color.care_ink), true);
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
        retry.setOnClickListener(v -> {
            if (memberId.isEmpty()) {
                resolveMember();
            } else {
                loadData();
            }
        });
        body.addView(retry);
        card.addView(body);
        contentHost.addView(card);
    }

    private void renderNoMember() {
        contentHost.removeAllViews();
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(20);
        body.addView(NativeUi.iconCircle(this, R.drawable.ic_user, R.color.care_purple, R.color.care_lavender));
        TextView title = NativeUi.text(this, "还没有成员档案", 16, color(R.color.care_ink), true);
        title.setPadding(0, dp(12), 0, 0);
        body.addView(title);
        TextView detail = NativeUi.body(this, "完成资料后会自动建立本人档案，之后即可设置康养目标与日常任务。");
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
        retry.setOnClickListener(v -> resolveMember());
        body.addView(retry);

        card.addView(body);
        contentHost.addView(card);
    }

    // ------------------------------------------------------------------
    // 主界面
    // ------------------------------------------------------------------

    private void renderData() {
        contentHost.removeAllViews();
        contentHost.addView(buildSummaryCard(), cardLp());
        contentHost.addView(buildGoalsCard(), cardLp());
        contentHost.addView(buildTasksCard(), cardLp());

        MaterialButton reload = NativeUi.ghostButton(this, "刷新计划");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(4);
        reload.setLayoutParams(lp);
        reload.setOnClickListener(v -> loadData());
        contentHost.addView(reload);
    }

    private MaterialCardView buildSummaryCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);

        LinearLayout head = NativeUi.row(this);
        head.addView(NativeUi.iconCircle(this, R.drawable.ic_sparkle, R.color.care_purple, R.color.care_lavender));
        LinearLayout texts = NativeUi.column(this);
        texts.setPadding(dp(12), 0, 0, 0);
        texts.addView(NativeUi.text(this, memberName.isEmpty() ? "当前成员" : memberName,
                14, color(R.color.care_ink), true));
        TextView sub = NativeUi.body(this, "为这位家人管理康养目标与日常任务。");
        sub.setPadding(0, dp(3), 0, 0);
        texts.addView(sub);
        head.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        body.addView(head);

        body.addView(NativeUi.divider(this));

        int pendingTasks = countTasks("pending");
        int doneTasks = countTasks("done");
        LinearLayout metrics = NativeUi.row(this);
        metrics.addView(metricColumn(String.valueOf(goals.length()), "健康目标"),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        metrics.addView(metricColumn(String.valueOf(pendingTasks), "待完成任务"),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        metrics.addView(metricColumn(String.valueOf(doneTasks), "已完成"),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        body.addView(metrics);

        card.addView(body);
        return card;
    }

    private LinearLayout metricColumn(String value, String label) {
        LinearLayout column = NativeUi.column(this);
        column.setGravity(Gravity.CENTER_HORIZONTAL);
        TextView number = NativeUi.text(this, value, 20, color(R.color.care_purple_deep), true);
        column.addView(number);
        TextView caption = NativeUi.text(this, label, 9, color(R.color.care_sub), false);
        caption.setPadding(0, dp(2), 0, 0);
        column.addView(caption);
        return column;
    }

    private int countTasks(String status) {
        return visibleTasks(status).size();
    }

    /** 隐藏体检元数据误生成的垃圾任务，并按标题+类型去重，避免任务页被"复查采样时间"刷屏。 */
    private List<JSONObject> visibleTasks(String status) {
        List<JSONObject> result = new ArrayList<>();
        Set<String> seen = new HashSet<>();
        for (int i = 0; i < tasks.length(); i++) {
            JSONObject task = tasks.optJSONObject(i);
            if (task == null) continue;
            if (status != null && !status.isEmpty() && !status.equals(str(task, "status"))) continue;
            if (!TaskQuality.isValid(task)) continue;
            String key = TaskQuality.dedupeKey(task);
            if (!seen.add(key)) continue;
            result.add(task);
        }
        return result;
    }

    private MaterialCardView buildGoalsCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);

        LinearLayout head = NativeUi.row(this);
        head.addView(NativeUi.text(this, "健康目标", 15, color(R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        MaterialButton toggle = NativeUi.ghostButton(this, goalFormVisible ? "收起" : "＋ 新建目标");
        toggle.setTextSize(11);
        toggle.setPadding(dp(10), 0, dp(10), 0);
        toggle.setOnClickListener(v -> {
            goalFormVisible = !goalFormVisible;
            renderData();
        });
        head.addView(toggle);
        body.addView(head);

        if (goalFormVisible) {
            body.addView(buildGoalForm());
        }

        if (goals.length() == 0) {
            TextView empty = NativeUi.body(this, "还没有健康目标，可以先新建一个。");
            empty.setPadding(0, dp(10), 0, 0);
            body.addView(empty);
        } else {
            for (int i = 0; i < goals.length(); i++) {
                JSONObject goal = goals.optJSONObject(i);
                if (goal == null) continue;
                body.addView(NativeUi.divider(this));
                body.addView(buildGoalRow(goal));
            }
        }

        card.addView(body);
        return card;
    }

    private LinearLayout buildGoalForm() {
        LinearLayout form = NativeUi.column(this);
        form.setBackground(NativeUi.rounded(this, color(R.color.care_soft), 16));
        form.setPadding(dp(12), dp(10), dp(12), dp(12));

        goalTitleInput = NativeUi.input(this, "目标名称（必填，如 收缩压降到 130）", false);
        form.addView(goalTitleInput);

        category = "other";
        categoryButton = NativeUi.ghostButton(this, "类型 · 其他目标");
        categoryButton.setTextSize(11);
        LinearLayout.LayoutParams clp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        clp.topMargin = dp(8);
        categoryButton.setLayoutParams(clp);
        categoryButton.setOnClickListener(v -> chooseCategory());
        form.addView(categoryButton);

        LinearLayout row = NativeUi.row(this);
        goalTargetInput = NativeUi.input(this, "目标数值（可留空）", false);
        goalTargetInput.setInputType(android.text.InputType.TYPE_CLASS_NUMBER
                | android.text.InputType.TYPE_NUMBER_FLAG_DECIMAL);
        LinearLayout.LayoutParams tlp = new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        tlp.topMargin = dp(8);
        tlp.rightMargin = dp(8);
        goalTargetInput.setLayoutParams(tlp);
        goalUnitInput = NativeUi.input(this, "单位（如 mmHg、kg）", false);
        LinearLayout.LayoutParams ulp = new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        ulp.topMargin = dp(8);
        goalUnitInput.setLayoutParams(ulp);
        row.addView(goalTargetInput);
        row.addView(goalUnitInput);
        form.addView(row);

        goalNoteInput = NativeUi.input(this, "备注（可留空）", true);
        form.addView(goalNoteInput);

        MaterialButton save = NativeUi.primaryButton(this, "保存目标");
        LinearLayout.LayoutParams slp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        slp.topMargin = dp(10);
        save.setLayoutParams(slp);
        save.setEnabled(!posting);
        save.setOnClickListener(v -> createGoal());
        form.addView(save);

        return form;
    }

    private void chooseCategory() {
        new AlertDialog.Builder(this)
                .setTitle(R.string.ujx_c44a4e3da1be)
                .setItems(CATEGORY_LABELS, (dialog, which) -> {
                    category = CATEGORY_VALUES[which];
                    if (categoryButton != null) {
                        categoryButton.setText(R.string.ujx_32280769ac3a + CATEGORY_LABELS[which]);
                    }
                })
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .show();
    }

    private void createGoal() {
        if (posting) return;
        String title = text(goalTitleInput);
        if (title.isEmpty()) {
            NativeUi.toast(this, "请填写目标名称");
            goalTitleInput.requestFocus();
            return;
        }
        JSONObject body = new JSONObject();
        put(body, "title", title);
        put(body, "category", category);
        String unit = text(goalUnitInput);
        if (!unit.isEmpty()) put(body, "unit", unit);
        String targetRaw = text(goalTargetInput);
        if (!targetRaw.isEmpty()) {
            try {
                put(body, "target_value", Double.parseDouble(targetRaw));
            } catch (NumberFormatException e) {
                NativeUi.toast(this, "目标数值请填写数字");
                goalTargetInput.requestFocus();
                return;
            }
        }
        String note = text(goalNoteInput);
        if (!note.isEmpty()) put(body, "note", note);

        posting = true;
        api.post("/api/v1/records/members/" + memberId + "/goals", body,
                new ApiClient.JsonCallback() {
                    @Override
                    public void onSuccess(JSONObject data) {
                        posting = false;
                        goalFormVisible = false;
                        NativeUi.toast(GoalsTasksActivity.this, "目标已创建");
                        loadData();
                    }

                    @Override
                    public void onError(String message) {
                        posting = false;
                        NativeUi.toast(GoalsTasksActivity.this, NativeUi.prettyError(message));
                    }
                });
    }

    private LinearLayout buildGoalRow(JSONObject goal) {
        LinearLayout column = NativeUi.column(this);
        column.setPadding(0, dp(2), 0, dp(4));

        LinearLayout head = NativeUi.row(this);
        head.addView(NativeUi.text(this, str(goal, "title"), 13, color(R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        head.addView(goalStatusChip(str(goal, "status")));
        column.addView(head);

        StringBuilder meta = new StringBuilder(categoryLabel(str(goal, "category")));
        String target = numberText(goal, "target_value");
        if (!target.isEmpty()) {
            meta.append(" · 目标 ").append(target);
            String unit = str(goal, "unit");
            if (!unit.isEmpty()) meta.append(" ").append(unit);
        }
        String current = numberText(goal, "current_value");
        if (!current.isEmpty()) meta.append(" · 当前 ").append(current);
        String due = formatDate(str(goal, "due_date"));
        if (!due.isEmpty()) meta.append(" · 截止 ").append(due);
        int taskTotal = goal.optInt("task_total", 0);
        int taskPending = goal.optInt("task_pending", 0);
        if (taskTotal > 0) meta.append(" · 任务 ").append(taskTotal).append("（待完成 ").append(taskPending).append("）");
        TextView metaView = NativeUi.text(this, meta.toString(), 10, color(R.color.care_sub), false);
        metaView.setPadding(0, dp(3), 0, 0);
        column.addView(metaView);

        String note = str(goal, "note");
        if (!note.isEmpty()) {
            TextView noteView = NativeUi.body(this, note);
            noteView.setPadding(0, dp(4), 0, 0);
            column.addView(noteView);
        }
        return column;
    }

    private MaterialCardView buildTasksCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);

        LinearLayout head = NativeUi.row(this);
        head.addView(NativeUi.text(this, "日常任务", 15, color(R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        List<JSONObject> visible = visibleTasks("");
        head.addView(chip(visible.size() + " 条", R.color.care_purple_deep, R.color.care_lavender));
        body.addView(head);

        if (visible.isEmpty()) {
            TextView empty = NativeUi.body(this, "还没有日常任务。目标建立后，任务会在这里按时间跟进。");
            empty.setPadding(0, dp(10), 0, 0);
            body.addView(empty);
            card.addView(body);
            return card;
        }

        for (JSONObject task : visible) {
            body.addView(NativeUi.divider(this));
            body.addView(buildTaskRow(task));
        }
        card.addView(body);
        return card;
    }

    private LinearLayout buildTaskRow(JSONObject task) {
        final String taskId = str(task, "id");
        final String status = str(task, "status");
        LinearLayout column = NativeUi.column(this);

        LinearLayout head = NativeUi.row(this);
        head.addView(NativeUi.text(this, str(task, "title"), 13, color(R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        head.addView(taskStatusChip(task));
        column.addView(head);

        StringBuilder meta = new StringBuilder(taskTypeLabel(str(task, "task_type")));
        meta.append(" · ").append(frequencyLabel(str(task, "frequency")));
        String due = formatDateTime(str(task, "next_due_at"));
        if (due.isEmpty()) due = formatDateTime(str(task, "due_at"));
        if (!due.isEmpty()) meta.append(" · ").append(due);
        meta.append(" · ").append(priorityLabel(str(task, "priority")));
        TextView metaView = NativeUi.text(this, meta.toString(), 10, color(R.color.care_sub), false);
        metaView.setPadding(0, dp(3), 0, 0);
        column.addView(metaView);

        String notes = str(task, "notes");
        if (!notes.isEmpty()) {
            TextView notesView = NativeUi.body(this, notes);
            notesView.setPadding(0, dp(4), 0, 0);
            column.addView(notesView);
        }

        if ("pending".equals(status) && !taskId.isEmpty()) {
            LinearLayout actions = NativeUi.row(this);
            actions.setPadding(0, dp(10), 0, 0);
            MaterialButton complete = NativeUi.primaryButton(this, "完成");
            complete.setTextSize(11);
            complete.setCornerRadius(dp(18));
            MaterialButton skip = NativeUi.ghostButton(this, "跳过");
            skip.setTextSize(11);
            MaterialButton cancel = NativeUi.ghostButton(this, "取消");
            cancel.setTextSize(11);
            LinearLayout.LayoutParams lp1 = new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
            lp1.rightMargin = dp(6);
            LinearLayout.LayoutParams lp2 = new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
            lp2.rightMargin = dp(6);
            actions.addView(complete, lp1);
            actions.addView(skip, lp2);
            actions.addView(cancel, new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
            complete.setOnClickListener(v -> taskAction(taskId, "complete", "任务已完成"));
            skip.setOnClickListener(v -> taskAction(taskId, "skip", "任务已跳过"));
            cancel.setOnClickListener(v -> taskAction(taskId, "cancel", "任务已取消"));
            column.addView(actions);
        }
        return column;
    }

    private void taskAction(final String taskId, final String action, final String successMessage) {
        api.post("/api/v1/records/tasks/" + taskId + "/" + action, new JSONObject(),
                new ApiClient.JsonCallback() {
                    @Override
                    public void onSuccess(JSONObject data) {
                        NativeUi.toast(GoalsTasksActivity.this, successMessage);
                        loadData();
                    }

                    @Override
                    public void onError(String message) {
                        NativeUi.toast(GoalsTasksActivity.this, NativeUi.prettyError(message));
                    }
                });
    }

    // ------------------------------------------------------------------
    // 状态与标签
    // ------------------------------------------------------------------

    private TextView taskStatusChip(JSONObject task) {
        String status = str(task, "status");
        if (task.optBoolean("overdue", false) && "pending".equals(status)) {
            return chip("已逾期", R.color.care_sos, R.color.care_peach);
        }
        if ("done".equals(status)) return chip("已完成", R.color.care_green, R.color.care_mint);
        if ("skipped".equals(status)) return chip("已跳过", R.color.care_purple_deep, R.color.care_lavender);
        if ("cancelled".equals(status)) return chip("已取消", R.color.care_sub, R.color.care_soft);
        return chip("待完成", R.color.care_warning, R.color.care_peach);
    }

    private TextView goalStatusChip(String status) {
        if ("achieved".equals(status)) return chip("已达成", R.color.care_green, R.color.care_mint);
        if ("archived".equals(status)) return chip("已归档", R.color.care_sub, R.color.care_soft);
        return chip("进行中", R.color.care_purple_deep, R.color.care_lavender);
    }

    private TextView chip(String label, int fg, int bg) {
        TextView view = NativeUi.text(this, label, 9, color(fg), true);
        view.setBackground(NativeUi.rounded(this, color(bg), 10));
        view.setPadding(dp(8), dp(3), dp(8), dp(3));
        return view;
    }

    private static String categoryLabel(String value) {
        for (int i = 0; i < CATEGORY_VALUES.length; i++) {
            if (CATEGORY_VALUES[i].equals(value)) return CATEGORY_LABELS[i];
        }
        return "健康目标";
    }

    private static String taskTypeLabel(String value) {
        if ("monitor".equals(value)) return "监测";
        if ("medication".equals(value)) return "用药提醒";
        if ("exercise".equals(value)) return "运动";
        if ("diet".equals(value)) return "饮食";
        if ("sleep".equals(value)) return "睡眠";
        if ("checkup".equals(value)) return "体检";
        if ("followup".equals(value)) return "回访";
        if ("emotion".equals(value)) return "情绪";
        return "日常";
    }

    private static String frequencyLabel(String value) {
        if ("daily".equals(value)) return "每天";
        if ("weekly".equals(value)) return "每周";
        if ("monthly".equals(value)) return "每月";
        return "单次";
    }

    private static String priorityLabel(String value) {
        if ("high".equals(value)) return "高优";
        if ("low".equals(value)) return "低优";
        return "普通";
    }

    private static String formatDate(String iso) {
        if (iso == null) return "";
        String value = iso.trim();
        if (value.length() >= 10) return value.substring(0, 10);
        return value;
    }

    private static String formatDateTime(String iso) {
        if (iso == null) return "";
        String value = iso.trim().replace('T', ' ');
        if (value.length() >= 16) return value.substring(0, 16);
        return value;
    }

    private static String numberText(JSONObject data, String key) {
        if (data == null || data.isNull(key)) return "";
        double value = data.optDouble(key, Double.NaN);
        if (Double.isNaN(value)) return "";
        if (value == Math.floor(value) && !Double.isInfinite(value)) {
            return String.format(Locale.CHINA, "%.0f", value);
        }
        return String.format(Locale.CHINA, "%.1f", value);
    }

    // ------------------------------------------------------------------
    // 小工具
    // ------------------------------------------------------------------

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
}
