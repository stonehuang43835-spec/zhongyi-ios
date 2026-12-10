package com.lingdong.kangyang.voice;

import android.Manifest;
import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.os.Bundle;
import android.speech.RecognizerIntent;
import android.util.Log;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;

/**
 * 今日情况上报（task-35）：手工/语音录入饮食、活动、康养运动、症状、心情睡眠；
 * 支持编辑今日记录、离线草稿；保存后刷新首页/档案/健康状态。
 */
public class DailyReportActivity extends BaseActivity {
    public static final String ACTION_DAILY_REPORT_SAVED = "com.lingdong.kangyang.voice.DAILY_REPORT_SAVED";
    private static final String TAG = "DailyReport";
    private static final int REQ_SPEECH = 4101;
    private static final int REQ_AUDIO = 4102;

    private final EditText[] meals = new EditText[4];
    private final Set<String> mealTags = new LinkedHashSet<>();
    private final Set<String> activityNames = new LinkedHashSet<>();
    private final Set<String> wellnessNames = new LinkedHashSet<>();
    private final Set<String> symptomNames = new LinkedHashSet<>();
    private String symptomSeverity = "";
    private String mood = "";
    private String sleepFeel = "";
    private EditText durationInput;
    private EditText notesInput;
    private TextView statusView;
    private LinearLayout mealTagRow;
    private LinearLayout activityRow;
    private LinearLayout wellnessRow;
    private LinearLayout symptomRow;
    private LinearLayout severityRow;
    private LinearLayout moodRow;
    private LinearLayout sleepRow;
    private TextView sleepCustom;
    private HealthContext healthContext;
    private TextView mealReview;
    private boolean mealReviewPosted;
    private String memberId = "";
    private JSONObject loadedReport;
    private boolean saving;

    private static final String[] MEAL_FIELDS = {"breakfast", "lunch", "dinner", "snacks"};
    private static final int[] MEAL_LABELS = {R.string.dr_breakfast, R.string.dr_lunch,
            R.string.dr_dinner, R.string.dr_snacks};

    private static final String[] ACTIVITY_VALUES = {"walk", "brisk_walk", "jog", "tai_chi",
            "baduanjin", "square_dance", "housework", "cycling", "stretch"};
    private static final int[] ACTIVITY_LABELS = {R.string.dr_act_walk, R.string.dr_act_brisk_walk,
            R.string.dr_act_jog, R.string.dr_act_tai_chi, R.string.dr_act_baduanjin,
            R.string.dr_act_square_dance, R.string.dr_act_housework, R.string.dr_act_cycling,
            R.string.dr_act_stretch};
    private static final String[] WELLNESS_VALUES = {"meditation", "breathing", "foot_soak",
            "stretch"};
    private static final int[] WELLNESS_LABELS = {R.string.dr_well_meditation,
            R.string.dr_well_breathing, R.string.dr_well_foot_soak, R.string.dr_well_stretch};
    private static final String[] SYMPTOM_VALUES = {"fatigue", "dizzy", "poor_sleep",
            "joint_pain", "bloating", "cough", "palpitations", "low_mood", "other"};
    private static final int[] SYMPTOM_LABELS = {R.string.dr_symptom_fatigue,
            R.string.dr_symptom_dizzy, R.string.dr_symptom_poor_sleep,
            R.string.dr_symptom_joint_pain, R.string.dr_symptom_bloating,
            R.string.dr_symptom_cough, R.string.dr_symptom_palpitations,
            R.string.dr_symptom_low_mood, R.string.dr_symptom_other};
    private static final String[] SEVERITY_VALUES = {"light", "moderate", "severe"};
    private static final int[] SEVERITY_LABELS = {R.string.dr_severity_light,
            R.string.dr_severity_moderate, R.string.dr_severity_severe};
    private static final String[] MOOD_VALUES = {"happy", "calm", "irritable", "low", "anxious"};
    private static final int[] MOOD_LABELS = {R.string.dr_mood_happy, R.string.dr_mood_calm,
            R.string.dr_mood_irritable, R.string.dr_mood_low, R.string.dr_mood_anxious};
    private static final String[] SLEEP_VALUES = {"good", "okay", "bad"};
    private static final int[] SLEEP_LABELS = {R.string.dr_sleep_good, R.string.dr_sleep_okay,
            R.string.dr_sleep_bad};

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        memberId = new SessionStore(this).memberId();
        if (memberId == null) memberId = "";
        buildUi();
        loadToday();
        maybeDebugFillMeals(getIntent());
        HealthContext.load(this, ctx -> {
            healthContext = ctx;
            reviewMeals();
        });
    }

    /** debug-only：用中文预填三餐，验证 MealGuard 的档案匹配预警。 */
    private void maybeDebugFillMeals(android.content.Intent intent) {
        if (intent == null) return;
        if ((getApplicationInfo().flags & android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) == 0) return;
        String[] values = {intent.getStringExtra("debug_breakfast"),
                intent.getStringExtra("debug_lunch"), intent.getStringExtra("debug_dinner"),
                intent.getStringExtra("debug_snacks")};
        boolean any = false;
        for (int i = 0; i < values.length && i < meals.length; i++) {
            if (values[i] != null && !values[i].trim().isEmpty()) {
                meals[i].setText(values[i].trim());
                any = true;
            }
        }
        if (any) reviewMeals();
    }

    private void buildUi() {
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), dp(28));

        LinearLayout header = NativeUi.row(this);
        header.setGravity(Gravity.CENTER_VERTICAL);
        MaterialButton back = NativeUi.ghostButton(this, getString(R.string.dr_back));
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(10), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "DAILY REPORT"));
        titles.addView(NativeUi.title(this, getString(R.string.dr_title)));
        header.addView(titles, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        TextView date = NativeUi.body(this, getString(R.string.dr_date_fmt, DailyReportStore.today()));
        date.setPadding(0, dp(6), 0, dp(4));
        root.addView(date);
        statusView = NativeUi.text(this, getString(R.string.dr_loading, 5), 9,
                NativeUi.color(this, R.color.care_hermes_orange), false);
        root.addView(statusView);

        MaterialButton voice = NativeUi.primaryButton(this, getString(R.string.dr_voice));
        LinearLayout.LayoutParams voiceLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        voiceLp.topMargin = dp(8);
        voice.setOnClickListener(v -> startVoice());
        root.addView(voice, voiceLp);
        TextView voiceHint = NativeUi.text(this, getString(R.string.dr_voice_hint), 9, NativeUi.color(this, R.color.care_muted), false);
        voiceHint.setPadding(0, dp(4), 0, dp(8));
        root.addView(voiceHint);

        root.addView(sectionCard(getString(R.string.dr_diet_title), buildDiet()), cardLp());
        root.addView(sectionCard(getString(R.string.dr_activity_title), buildActivity()), cardLp());
        root.addView(sectionCard(getString(R.string.dr_wellness_title), buildWellness()), cardLp());
        root.addView(sectionCard(getString(R.string.dr_symptoms_title), buildSymptoms()), cardLp());
        root.addView(sectionCard(getString(R.string.dr_mood_title), buildMood()), cardLp());
        root.addView(sectionCard(getString(R.string.dr_sleep_title), buildSleep()), cardLp());
        root.addView(sectionCard(getString(R.string.dr_notes_title), buildNotes()), cardLp());

        MaterialButton save = NativeUi.primaryButton(this, getString(R.string.dr_save));
        LinearLayout.LayoutParams saveLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        saveLp.topMargin = dp(16);
        save.setOnClickListener(v -> save());
        root.addView(save, saveLp);

        setContentView(NativeUi.scroll(this, root));
    }

    private MaterialCardView sectionCard(String title, LinearLayout content) {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(14), dp(16), dp(14));
        body.addView(NativeUi.text(this, title, 13, NativeUi.color(this, R.color.care_ink), true));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(8);
        body.addView(content, lp);
        card.addView(body);
        return card;
    }

    private LinearLayout buildDiet() {
        LinearLayout content = NativeUi.column(this);
        for (int i = 0; i < MEAL_FIELDS.length; i++) {
            content.addView(NativeUi.text(this, getString(MEAL_LABELS[i]), 11,
                    NativeUi.color(this, R.color.care_sub), false));
            EditText input = NativeUi.input(this, getString(R.string.dr_meal_hint), false);
            meals[i] = input;
            input.addTextChangedListener(new android.text.TextWatcher() {
                @Override public void beforeTextChanged(CharSequence s, int start, int count, int after) {
                }
                @Override public void onTextChanged(CharSequence s, int start, int before, int count) {
                    scheduleMealReview();
                }
                @Override public void afterTextChanged(android.text.Editable s) {
                }
            });
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = dp(2);
            lp.bottomMargin = dp(6);
            content.addView(input, lp);
        }
        mealTagRow = NativeUi.row(this);
        addFlowTags(mealTagRow, new String[]{getString(R.string.dr_tag_light),
                        getString(R.string.dr_tag_balanced), getString(R.string.dr_tag_eating_out),
                        getString(R.string.dr_tag_low_oil), getString(R.string.dr_tag_skipped)},
                mealTags, this::scheduleMealReview);
        content.addView(mealTagRow);
        mealReview = NativeUi.text(this, "", 10,
                NativeUi.color(this, R.color.care_ink), false);
        mealReview.setPadding(dp(10), dp(8), dp(10), dp(8));
        mealReview.setVisibility(android.view.View.GONE);
        LinearLayout.LayoutParams reviewLp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        reviewLp.topMargin = dp(8);
        content.addView(mealReview, reviewLp);
        return content;
    }

    private LinearLayout buildActivity() {
        LinearLayout content = NativeUi.column(this);
        activityRow = NativeUi.row(this);
        addMultiTags(activityRow, ACTIVITY_VALUES, ACTIVITY_LABELS, activityNames);
        content.addView(activityRow);
        content.addView(NativeUi.text(this, getString(R.string.dr_duration_title), 11,
                NativeUi.color(this, R.color.care_sub), false));
        durationInput = NativeUi.input(this, getString(R.string.dr_duration_hint), false);
        durationInput.setInputType(android.text.InputType.TYPE_CLASS_NUMBER);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(4);
        content.addView(durationInput, lp);
        content.addView(NativeUi.text(this, getString(R.string.dr_activity_hint), 9, NativeUi.color(this, R.color.care_muted), false));
        return content;
    }

    private LinearLayout buildWellness() {
        LinearLayout content = NativeUi.column(this);
        wellnessRow = NativeUi.row(this);
        addMultiTags(wellnessRow, WELLNESS_VALUES, WELLNESS_LABELS, wellnessNames);
        content.addView(wellnessRow);
        return content;
    }

    private LinearLayout buildSymptoms() {
        LinearLayout content = NativeUi.column(this);
        symptomRow = NativeUi.row(this);
        addMultiTags(symptomRow, SYMPTOM_VALUES, SYMPTOM_LABELS, symptomNames);
        content.addView(symptomRow);
        severityRow = NativeUi.row(this);
        addSingleTags(severityRow, SEVERITY_VALUES, SEVERITY_LABELS, value -> symptomSeverity = value);
        content.addView(severityRow);
        return content;
    }

    private LinearLayout buildMood() {
        LinearLayout content = NativeUi.column(this);
        moodRow = NativeUi.row(this);
        addSingleTags(moodRow, MOOD_VALUES, MOOD_LABELS, value -> mood = value);
        content.addView(moodRow);
        return content;
    }

    private LinearLayout buildSleep() {
        LinearLayout content = NativeUi.column(this);
        sleepRow = NativeUi.row(this);
        addSingleTags(sleepRow, SLEEP_VALUES, SLEEP_LABELS, value -> sleepFeel = value);
        content.addView(sleepRow);
        sleepCustom = NativeUi.body(this, "");
        sleepCustom.setPadding(0, dp(6), 0, 0);
        sleepCustom.setVisibility(View.GONE);
        content.addView(sleepCustom);
        return content;
    }

    private LinearLayout buildNotes() {
        LinearLayout content = NativeUi.column(this);
        notesInput = NativeUi.input(this, getString(R.string.dr_notes_hint), true);
        notesInput.setMinLines(2);
        notesInput.setGravity(Gravity.TOP | Gravity.START);
        content.addView(notesInput);
        return content;
    }

    private void addMultiTags(LinearLayout row, String[] values, int[] labels, Set<String> selected) {
        for (int i = 0; i < labels.length; i++) {
            final String value = values[i];
            TextView chip = NativeUi.text(this, getString(labels[i]), 10,
                    NativeUi.color(this, R.color.care_purple_deep), false);
            chip.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_lavender), 14));
            chip.setPadding(dp(10), dp(5), dp(10), dp(5));
            chip.setOnClickListener(v -> {
                if (selected.contains(value)) {
                    selected.remove(value);
                } else {
                    selected.add(value);
                }
                styleChip(chip, selected.contains(value));
            });
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.rightMargin = dp(6);
            lp.topMargin = dp(4);
            row.addView(chip, lp);
        }
    }

    private void addSingleTags(LinearLayout row, String[] values, int[] labels, ValueHandler handler) {
        final List<TextView> chips = new ArrayList<>();
        for (int i = 0; i < labels.length; i++) {
            final String value = values[i];
            TextView chip = NativeUi.text(this, getString(labels[i]), 10,
                    NativeUi.color(this, R.color.care_purple_deep), false);
            chip.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_lavender), 14));
            chip.setPadding(dp(10), dp(5), dp(10), dp(5));
            chip.setOnClickListener(v -> {
                boolean active = !"true".equals(chip.getTag());
                for (TextView other : chips) {
                    other.setTag("false");
                    styleChip(other, false);
                }
                chip.setTag("true");
                styleChip(chip, active);
                handler.onValue(active ? value : "");
            });
            chips.add(chip);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.rightMargin = dp(6);
            lp.topMargin = dp(4);
            row.addView(chip, lp);
        }
    }

    private void addFlowTags(LinearLayout row, String[] labels, Set<String> selected,
                             Runnable onChange) {
        for (String label : labels) {
            final String value = label;
            TextView chip = NativeUi.text(this, label, 10,
                    NativeUi.color(this, R.color.care_purple_deep), false);
            chip.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_lavender), 14));
            chip.setPadding(dp(10), dp(5), dp(10), dp(5));
            chip.setOnClickListener(v -> {
                if (selected.contains(value)) {
                    selected.remove(value);
                } else {
                    selected.add(value);
                }
                styleChip(chip, selected.contains(value));
                if (onChange != null) onChange.run();
            });
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.rightMargin = dp(6);
            lp.topMargin = dp(4);
            row.addView(chip, lp);
        }
    }

    private void styleChip(TextView chip, boolean active) {
        chip.setTextColor(NativeUi.color(this,
                active ? R.color.care_white : R.color.care_purple_deep));
        chip.setBackground(NativeUi.rounded(this,
                NativeUi.color(this, active ? R.color.care_purple : R.color.care_lavender), 14));
    }

    private interface ValueHandler {
        void onValue(String value);
    }

    private void startVoice() {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
                != PackageManager.PERMISSION_GRANTED) {
            ActivityCompat.requestPermissions(this,
                    new String[]{Manifest.permission.RECORD_AUDIO}, REQ_AUDIO);
            return;
        }
        launchSpeech();
    }

    private void launchSpeech() {
        // task-58：每日上报语音与问询页统一检查系统识别服务；不可用时就地引导改用文字输入。
        if (!VoiceFallback.isRecognitionAvailable(this)) {
            VoiceFallback.showUnavailable(this,
                    () -> VoiceFallback.focusInput(this, notesInput));
            return;
        }
        try {
            VoiceProgressHud.showParsing(this, "正在聆听，请说话…");
            Intent intent = new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH);
            intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                    RecognizerIntent.LANGUAGE_MODEL_FREE_FORM);
            String lang = new SessionStore(this).language();
            if (lang == null || lang.isEmpty()) lang = Locale.getDefault().toLanguageTag();
            intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE, lang);
            intent.putExtra(RecognizerIntent.EXTRA_PROMPT, getString(R.string.dr_voice_prompt));
            startActivityForResult(intent, REQ_SPEECH);
        } catch (Exception e) {
            Log.w(TAG, "speech unavailable: " + e.getMessage());
            VoiceFallback.showUnavailable(this,
                    () -> VoiceFallback.focusInput(this, notesInput));
        }
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, String[] permissions, int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode != REQ_AUDIO) return;
        if (grantResults.length > 0 && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
            launchSpeech();
        } else {
            NativeUi.toast(this, getString(R.string.dr_voice_permission));
        }
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode == REQ_SPEECH) VoiceProgressHud.hideParsing(this);
        if (requestCode != REQ_SPEECH || resultCode != Activity.RESULT_OK || data == null) return;
        ArrayList<String> texts = data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS);
        String text = texts == null || texts.isEmpty() ? "" : texts.get(0);
        if (text.isEmpty()) {
            NativeUi.toast(this, getString(R.string.dr_voice_empty));
            return;
        }
        String existing = notesInput.getText().toString().trim();
        notesInput.setText(existing.isEmpty() ? text : existing + "\n" + text);
        NativeUi.toast(this, getString(R.string.dr_voice_filled));
    }

    private void loadToday() {
        if (memberId.isEmpty()) {
            statusView.setText(getString(R.string.dr_login_required));
            return;
        }
        JSONObject draft = DailyReportStore.loadDraft(this);
        if (draft != null) {
            fill(draft);
            statusView.setText(getString(R.string.dr_draft_restored));
        }
        new ApiClient(this).get("/api/v1/records/members/" + memberId + "/daily-reports/today?date="
                        + DailyReportStore.today(),
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        JSONObject report = data == null ? null : data.optJSONObject("report");
                        if (report == null) report = data;
                        if (report == null) return;
                        loadedReport = report;
                        if (draft == null) fill(report);
                        statusView.setText(getString(R.string.dr_editing_today));
                    }

                    @Override public void onError(String message) {
                        if (draft == null) statusView.setText(getString(R.string.dr_new_today));
                        Log.i(TAG, "today load failed: " + message);
                    }
                });
    }

    private void fill(JSONObject report) {
        if (report == null) return;
        JSONObject mealData = report.optJSONObject("meals");
        if (mealData != null) {
            for (int i = 0; i < MEAL_FIELDS.length; i++) {
                String value = mealData.optString(MEAL_FIELDS[i], "");
                if (!value.isEmpty()) meals[i].setText(value);
            }
            JSONArray tags = mealData.optJSONArray("tags");
            if (tags != null) {
                for (int i = 0; i < tags.length(); i++) mealTags.add(tags.optString(i, ""));
            }
        }
        JSONArray activities = report.optJSONArray("activities");
        if (activities != null) {
            int duration = 0;
            for (int i = 0; i < activities.length(); i++) {
                JSONObject item = activities.optJSONObject(i);
                if (item == null) continue;
                activityNames.add(item.optString("name", ""));
                duration = Math.max(duration, item.optInt("duration_min", 0));
            }
            if (duration > 0) durationInput.setText(String.valueOf(duration));
        }
        JSONArray wellness = report.optJSONArray("wellness");
        if (wellness != null) {
            for (int i = 0; i < wellness.length(); i++) wellnessNames.add(wellness.optString(i, ""));
        }
        JSONArray symptoms = report.optJSONArray("symptoms");
        if (symptoms != null) {
            for (int i = 0; i < symptoms.length(); i++) {
                JSONObject item = symptoms.optJSONObject(i);
                if (item == null) continue;
                symptomNames.add(item.optString("name", ""));
                if (symptomSeverity.isEmpty()) symptomSeverity = item.optString("severity", "");
            }
        }
        mood = report.optString("mood", "");
        sleepFeel = report.optString("sleep_feel", "");
        if (sleepCustom != null) {
            boolean standard = "good".equals(sleepFeel) || "okay".equals(sleepFeel) || "bad".equals(sleepFeel);
            if (!sleepFeel.isEmpty() && !standard) {
                sleepCustom.setText(UiTranslator.tr(this, "睡眠感受：") + sleepFeel);
                sleepCustom.setVisibility(View.VISIBLE);
            } else {
                sleepCustom.setVisibility(View.GONE);
            }
        }
        notesInput.setText(report.optString("notes", ""));
        refreshChips();
        reviewMeals();
    }

    /** 输入三餐/标签后稍作防抖，立即对照健康档案提示。 */
    private void scheduleMealReview() {
        if (mealReviewPosted) return;
        mealReviewPosted = true;
        if (mealReview == null) {
            mealReviewPosted = false;
            return;
        }
        mealReview.postDelayed(() -> {
            mealReviewPosted = false;
            reviewMeals();
        }, 180);
    }

    private void reviewMeals() {
        if (mealReview == null) return;
        MealGuard.Result result = MealGuard.analyze(healthContext, buildReport());
        if (!result.hasMeals) {
            mealReview.setVisibility(android.view.View.GONE);
            return;
        }
        mealReview.setVisibility(android.view.View.VISIBLE);
        StringBuilder text = new StringBuilder(result.summary);
        for (String finding : result.findings) {
            text.append("\n• ").append(finding);
        }
        text.append("\n").append(result.advice);
        mealReview.setText(text.toString());
        mealReview.setTextColor(NativeUi.color(this, result.colorRes()));
        mealReview.setBackground(NativeUi.rounded(this,
                NativeUi.color(this, R.color.care_lavender), 12));
    }

    private void refreshChips() {
        // 简化：重建标签行样式（值来自已保存记录时仍可手动调整）
        for (int i = 0; i < mealTagRow.getChildCount(); i++) {
            TextView chip = (TextView) mealTagRow.getChildAt(i);
            styleChip(chip, mealTags.contains(chip.getText().toString()));
        }
    }

    private JSONObject buildReport() {
        JSONObject report = new JSONObject();
        try {
            report.put("report_date", DailyReportStore.today());
            JSONObject mealsJson = new JSONObject();
            for (int i = 0; i < MEAL_FIELDS.length; i++) {
                String value = meals[i] == null ? "" : meals[i].getText().toString().trim();
                if (!value.isEmpty()) mealsJson.put(MEAL_FIELDS[i], value);
            }
            if (!mealTags.isEmpty()) {
                JSONArray tags = new JSONArray();
                for (String tag : mealTags) tags.put(tag);
                mealsJson.put("tags", tags);
            }
            report.put("meals", mealsJson);
            report.put("activities", activitiesJson());
            JSONArray wellness = new JSONArray();
            for (String name : wellnessNames) wellness.put(name);
            report.put("wellness", wellness);
            JSONArray symptoms = new JSONArray();
            for (String name : symptomNames) {
                JSONObject item = new JSONObject();
                item.put("name", name);
                item.put("severity", symptomSeverity);
                symptoms.put(item);
            }
            report.put("symptoms", symptoms);
            report.put("no_discomfort", symptomNames.isEmpty());
            report.put("mood", mood);
            report.put("sleep_feel", sleepFeel);
            report.put("notes", notesInput == null ? "" : notesInput.getText().toString().trim());
            report.put("source", "manual");
        } catch (Exception ignored) {
        }
        return report;
    }

    private JSONArray activitiesJson() {
        JSONArray activities = new JSONArray();
        int duration = 0;
        try {
            String raw = durationInput == null ? "" : durationInput.getText().toString().trim();
            duration = raw.isEmpty() ? 0 : Integer.parseInt(raw);
        } catch (Exception ignored) {
        }
        for (String name : activityNames) {
            JSONObject item = new JSONObject();
            try {
                item.put("name", name);
                item.put("duration_min", duration);
            } catch (Exception ignored) {
            }
            activities.put(item);
        }
        return activities;
    }

    private void save() {
        if (saving) return;
        if (memberId.isEmpty()) {
            NativeUi.toast(this, getString(R.string.dr_login_required));
            return;
        }
        final JSONObject report = buildReport();
        saving = true;
        statusView.setText(getString(R.string.dr_loading, 50));
        new ApiClient(this).post("/api/v1/records/members/" + memberId + "/daily-reports", report,
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        saving = false;
                        JSONObject saved = data == null ? report
                                : (data.optJSONObject("report") == null ? data : data.optJSONObject("report"));
                        DailyReportStore.markSaved(DailyReportActivity.this, saved);
                        DailyReportStore.clearDraft(DailyReportActivity.this);
                        SedentaryReminder.onReportSaved(DailyReportActivity.this);
                        LastKnownStore.clear(DailyReportActivity.this,
                                LastKnownStore.key("health_overview", memberId));
                        LastKnownStore.clear(DailyReportActivity.this,
                                LastKnownStore.key("archive", memberId, "day"));
                        sendBroadcast(new Intent(ACTION_DAILY_REPORT_SAVED)
                                .setPackage(getPackageName()));
                        NativeUi.toast(DailyReportActivity.this, getString(R.string.dr_saved));
                        MealGuard.Result review = MealGuard.analyze(healthContext, saved);
                        MealReviewStore.record(DailyReportActivity.this, review);
                        if (review.needsAttention()) {
                            new androidx.appcompat.app.AlertDialog.Builder(DailyReportActivity.this)
                                    .setTitle("已保存 · 今天饮食提醒")
                                    .setMessage(review.detail)
                                    .setPositiveButton("我知道了", (d, w) -> finish())
                                    .setNegativeButton("看看适合我的三餐", (d, w) -> {
                                        finish();
                                        startActivity(new Intent(DailyReportActivity.this, DailyGuidanceActivity.class));
                                    })
                                    .show();
                        } else {
                            finish();
                        }
                    }

                    @Override public void onError(String message) {
                        saving = false;
                        DailyReportStore.saveDraft(DailyReportActivity.this, report);
                        MealReviewStore.record(DailyReportActivity.this,
                                MealGuard.analyze(healthContext, report));
                        statusView.setText(getString(R.string.dr_offline_saved));
                        NativeUi.toast(DailyReportActivity.this, getString(R.string.dr_offline_saved));
                        Log.w(TAG, "save failed: " + message);
                    }
                });
    }

    @Override
    protected void onPause() {
        super.onPause();
        if (!saving && notesInput != null) {
            DailyReportStore.saveDraft(this, buildReport());
        }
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
