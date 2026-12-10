package com.lingdong.kangyang.voice;

import android.Manifest;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.media.MediaPlayer;
import android.util.Base64;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.speech.tts.TextToSpeech;
import android.util.Log;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONObject;

import java.io.File;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/**
 * 云端语音记录/问答（task-97）：按住说话 16k mono → 后端云 ASR → 语音指令。
 *
 * <p>不依赖系统 SpeechRecognizer；后端接口未就绪/断网时显示专业提示 + 文字兜底；
 * 转写结果大字显示时间，支持修改/撤销/存档；TTS 支持重播/打断/慢速，失败回落本地 TTS。</p>
 */
public class CloudVoiceActivity extends BaseActivity {
    private static final int REQ_MIC = 4201;
    private static final String TAG = "CloudVoice";

    private MaterialButton holdButton;
    private MaterialButton wakeButton;
    private TextView statusView;
    private TextView transcriptView;
    private TextView replyView;
    private LinearLayout recordsBox;
    private ServerTts serverTts;
    private boolean endHandled = false;
    private LocalTts localTts;
    private TextToSpeech slowTts;
    private String lastReply = "";
    private String lastTranscript = "";
    private String lastLocalId = "";
    private LinearLayout commandCard;
    private long spokenAtMs;
    private long endedAtMs;
    private MediaPlayer confirmationPlayer;

    private final Handler main = new Handler(Looper.getMainLooper());
    private final Handler timer = new Handler(Looper.getMainLooper());
    private long recordStartedAt;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), dp(28));

        LinearLayout header = NativeUi.row(this);
        header.setGravity(Gravity.CENTER_VERTICAL);
        MaterialButton back = NativeUi.ghostButton(this, getString(R.string.ve_close));
        back.setOnClickListener(v -> finish());
        header.addView(back);
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(10), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "VOICE · CLOUD"));
        titles.addView(NativeUi.title(this, getString(R.string.ve_title)));
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        VoicePlaybackToggle.attach(header, this, NativeUi.color(this, R.color.care_ink),
                () -> {
                    if (serverTts != null) serverTts.stop();
                    if (slowTts != null) slowTts.stop();
                });
        root.addView(header);

        TextView privacy = NativeUi.text(this, getString(R.string.ve_privacy), 10,
                NativeUi.color(this, R.color.care_sub), false);
        privacy.setPadding(0, dp(8), 0, dp(10));
        root.addView(privacy);

        statusView = NativeUi.text(this, getString(R.string.ve_idle), 12,
                NativeUi.color(this, R.color.care_ink), true);
        root.addView(statusView);

        commandCard = NativeUi.column(this);
        commandCard.setPadding(0, dp(8), 0, 0);
        root.addView(commandCard);

        holdButton = NativeUi.primaryButton(this, getString(R.string.ve_hold_to_talk));
        holdButton.setTextSize(16);
        LinearLayout.LayoutParams holdLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(84));
        holdLp.topMargin = dp(10);
        root.addView(holdButton, holdLp);
        holdButton.setOnTouchListener((v, event) -> {
            if (event.getAction() == MotionEvent.ACTION_DOWN) {
                startRecording();
                return true;
            }
            if (event.getAction() == MotionEvent.ACTION_UP
                    || event.getAction() == MotionEvent.ACTION_CANCEL) {
                stopRecordingAndTranscribe();
                return true;
            }
            return false;
        });

        transcriptView = NativeUi.body(this, "");
        transcriptView.setPadding(0, dp(10), 0, 0);
        root.addView(transcriptView);
        replyView = NativeUi.body(this, "");
        replyView.setPadding(0, dp(6), 0, 0);
        root.addView(replyView);

        LinearLayout actions = NativeUi.row(this);
        actions.setPadding(0, dp(10), 0, 0);
        MaterialButton edit = NativeUi.ghostButton(this, getString(R.string.ve_edit));
        MaterialButton undo = NativeUi.ghostButton(this, getString(R.string.ve_undo));
        MaterialButton archive = NativeUi.ghostButton(this, getString(R.string.ve_archive));
        edit.setOnClickListener(v -> editTranscript());
        undo.setOnClickListener(v -> undoLast());
        archive.setOnClickListener(v -> archiveLast());
        actions.addView(edit, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        LinearLayout.LayoutParams l2 = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        l2.leftMargin = dp(6);
        actions.addView(undo, l2);
        LinearLayout.LayoutParams l3 = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        l3.leftMargin = dp(6);
        actions.addView(archive, l3);
        root.addView(actions);

        LinearLayout ttsActions = NativeUi.row(this);
        ttsActions.setPadding(0, dp(8), 0, 0);
        MaterialButton replay = NativeUi.softButton(this, getString(R.string.ve_replay));
        MaterialButton stop = NativeUi.softButton(this, getString(R.string.ve_stop));
        MaterialButton slow = NativeUi.softButton(this, getString(R.string.ve_slow));
        replay.setOnClickListener(v -> speak(lastReply));
        stop.setOnClickListener(v -> interrupt());
        slow.setOnClickListener(v -> speakSlow(lastReply));
        ttsActions.addView(replay, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        LinearLayout.LayoutParams t2 = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        t2.leftMargin = dp(6);
        ttsActions.addView(stop, t2);
        LinearLayout.LayoutParams t3 = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        t3.leftMargin = dp(6);
        ttsActions.addView(slow, t3);
        root.addView(ttsActions);

        MaterialButton statusQuestion = NativeUi.primaryButton(this,
                getString(R.string.ve_status_question));
        LinearLayout.LayoutParams sqLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        sqLp.topMargin = dp(12);
        statusQuestion.setOnClickListener(v -> command(getString(R.string.ve_status_question_text)));
        root.addView(statusQuestion, sqLp);

        wakeButton = NativeUi.ghostButton(this, getString(R.string.ve_wake_start));
        LinearLayout.LayoutParams wakeLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        wakeLp.topMargin = dp(8);
        wakeButton.setOnClickListener(v -> toggleWake());
        root.addView(wakeButton, wakeLp);

        MaterialButton history = NativeUi.ghostButton(this, "语音记录");
        LinearLayout.LayoutParams historyLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        historyLp.topMargin = dp(6);
        history.setOnClickListener(v -> startActivity(new Intent(this, VoiceHistoryActivity.class)));
        root.addView(history, historyLp);

        recordsBox = NativeUi.column(this);
        recordsBox.setPadding(0, dp(10), 0, 0);
        root.addView(recordsBox);
        renderRecords();

        setContentView(NativeUi.scroll(this, root));

        localTts = new LocalTts();
        localTts.init(this, null, null);
        serverTts = new ServerTts(this, new SessionStore(this).server(),
                new SessionStore(this).token(), localTts);
        slowTts = new TextToSpeech(this, status -> {
            if (status == TextToSpeech.SUCCESS) {
                slowTts.setLanguage(Locale.SIMPLIFIED_CHINESE);
            }
        });
        if (getIntent().getBooleanExtra("debug_mock", false)) {
            try {
                Class<?> clazz = Class.forName("com.lingdong.kangyang.voice.DebugVoiceMock");
                String mock = (String) clazz.getMethod("commandJson").invoke(null);
                renderCommand(new JSONObject(mock));
            } catch (Exception ignored) {
            }
        }
    }

    private void startRecording() {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
                != PackageManager.PERMISSION_GRANTED) {
            ActivityCompat.requestPermissions(this,
                    new String[]{Manifest.permission.RECORD_AUDIO}, REQ_MIC);
            return;
        }
        spokenAtMs = System.currentTimeMillis();
        if (CloudVoice.start(this)) {
            recordStartedAt = spokenAtMs;
            VoiceProgressHud.showParsing(this, "正在录音，松开结束…");
            statusView.setText(getString(R.string.ve_recording, 0));
            holdButton.setText(getString(R.string.ve_release_to_stop));
            timer.postDelayed(updateTimer, 200);
        } else {
            statusView.setText(getString(R.string.ve_mic_unavailable));
        }
    }

    private final Runnable updateTimer = new Runnable() {
        @Override public void run() {
            if (!CloudVoice.isRecording()) return;
            int seconds = (int) ((System.currentTimeMillis() - recordStartedAt) / 1000);
            statusView.setText(getString(R.string.ve_recording, seconds));
            VoiceProgressHud.updateParsing(CloudVoiceActivity.this, "正在聆听，" + seconds + " 秒…松开结束");
            timer.postDelayed(this, 500);
        }
    };

    private void stopRecordingAndTranscribe() {
        timer.removeCallbacks(updateTimer);
        holdButton.setText(getString(R.string.ve_hold_to_talk));
        endedAtMs = System.currentTimeMillis();
        File wav = CloudVoice.stop();
        if (wav == null || wav.length() <= 44) {
            statusView.setText(getString(R.string.ve_record_too_short));
            VoiceProgressHud.hideParsing(this);
            return;
        }
        statusView.setText(getString(R.string.ve_transcribing));
        VoiceProgressHud.updateParsing(this, "录音完成，正在识别…");
        CloudVoice.transcribe(this, wav, new CloudVoice.TranscribeCallback() {
            @Override public void onTranscribed(String text, double seconds) {
                main.post(() -> {
                    if (VoiceStopPhrase.matches(text)) {
                        // 语音“停止”只结束本轮，不允许关闭常驻唤醒；关闭只走通知/设置页。
                        speak("好的，本轮结束。需要时再叫我。");
                        updateWakeButton();
                        VoiceProgressHud.hideParsing(CloudVoiceActivity.this);
                        main.postDelayed(CloudVoiceActivity.this::finish, 2600);
                        return;
                    }
                    if (VoiceEndPhrase.matches(CloudVoiceActivity.this, text)) {
                        if (endHandled) return;
                        endHandled = true;
                        if (serverTts != null) {
                            serverTts.stop();
                            serverTts.speak("好的，我先退下了。需要时再叫我。");
                        }
                        VoiceProgressHud.hideParsing(CloudVoiceActivity.this);
                        statusView.setText("本轮已结束");
                        main.postDelayed(CloudVoiceActivity.this::finish, 3000);
                        return;
                    }
                    lastTranscript = text;
                    VoiceProgressHud.updateParsing(CloudVoiceActivity.this, "识别完成，正在理解…");
                    transcriptView.setText(getString(R.string.ve_transcript,
                            nowText(), text, Math.round(seconds)));
                    statusView.setText(getString(R.string.ve_transcribed));
                    lastLocalId = VoiceUtteranceStore.save(CloudVoiceActivity.this, text, "", "");
                    renderRecords();
                    command(text);
                });
            }

            @Override public void onError(String message) {
                main.post(() -> {
                    statusView.setText(getString(R.string.ve_transcribe_failed));
                    VoiceProgressHud.hideParsing(CloudVoiceActivity.this);
                    TextView fallback = transcriptView;
                    fallback.setText(getString(R.string.ve_cloud_unavailable));
                });
            }
        });
    }

    private void command(final String text) {
        if (text == null || text.trim().isEmpty()) return;
        statusView.setText(getString(R.string.ve_parsing));
        VoiceProgressHud.updateParsing(this, "正在解析语音指令…");
        CloudVoice.command(this, text, null, iso(spokenAtMs), iso(endedAtMs),
                new CloudVoice.JsonCallback() {
            @Override public void onResult(JSONObject data) {
                main.post(() -> {
                    lastTranscript = text;
                    VoiceProgressHud.hideParsing(CloudVoiceActivity.this);
                    statusView.setText(getString(R.string.ve_result));
                    renderCommand(data);
                    VoiceUtteranceStore.save(CloudVoiceActivity.this, lastTranscript,
                            data == null ? "" : data.optString("intent", ""),
                            data == null ? "" : data.optString("utterance_id", ""));
                    renderRecords();
                });
            }

            @Override public void onError(String message) {
                main.post(() -> {
                    statusView.setText(getString(R.string.ve_command_failed));
                    VoiceProgressHud.hideParsing(CloudVoiceActivity.this);
                    renderCommandFailure();
                });
            }
        });
    }

    private String iso(long millis) {
        long value = millis <= 0 ? System.currentTimeMillis() : millis;
        return java.time.Instant.ofEpochMilli(value).atZone(java.time.ZoneId.systemDefault())
                .format(java.time.format.DateTimeFormatter.ISO_OFFSET_DATE_TIME);
    }

    private void renderCommand(JSONObject data) {
        if (data == null) data = new JSONObject();
        commandCard.removeAllViews();
        String intent = data.optString("intent", "");
        boolean statusQuery = "query_status".equals(intent) || "query_plan".equals(intent)
                || "emergency".equals(intent) || "family_call".equals(intent);
        String reply = firstText(data, "reply_text", "answer", "confirmation_text", "message", "text");
        boolean saved = data.optBoolean("saved", false);
        String confidence = data.optString("time_confidence", "high");
        boolean lowConfidence = "low".equals(confidence) || data.optBoolean("needs_confirmation", false);

        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(12), dp(16), dp(12));
        body.addView(NativeUi.text(this, statusQuery ? getString(R.string.ve_status_answer)
                        : getString(R.string.ve_parse_title), 14,
                NativeUi.color(this, R.color.care_ink), true));

        String occurred = formatOccurred(data.optString("occurred_at", ""));
        if (!occurred.isEmpty()) {
            body.addView(NativeUi.text(this, getString(R.string.ve_parse_when, occurred), 11,
                    NativeUi.color(this, R.color.care_sub), false));
        }
        String meal = mealLabel(data.optString("meal_label", ""),
                data.optString("meal_period", ""));
        if (!meal.isEmpty()) {
            body.addView(NativeUi.text(this, getString(R.string.ve_parse_meal, meal), 11,
                    NativeUi.color(this, R.color.care_sub), false));
        }
        String items = itemsText(data.optJSONArray("items"));
        if (!items.isEmpty()) {
            body.addView(NativeUi.text(this, getString(R.string.ve_parse_items, items), 12,
                    NativeUi.color(this, R.color.care_ink), false));
        }
        String symptoms = joinArray(data.optJSONArray("symptoms"));
        if (symptoms.isEmpty()) symptoms = joinArray(data.optJSONArray("medications"));
        if (!symptoms.isEmpty()) {
            body.addView(NativeUi.text(this, getString(R.string.ve_parse_symptoms, symptoms), 11,
                    NativeUi.color(this, R.color.care_sub), false));
        }
        if (saved) {
            body.addView(NativeUi.text(this, getString(R.string.ve_saved_ok), 14,
                    NativeUi.color(this, R.color.care_green), true));
            body.addView(NativeUi.text(this, getString(R.string.ve_saved_auto), 9,
                    NativeUi.color(this, R.color.care_sub), false));
        } else if (lowConfidence) {
            body.addView(NativeUi.text(this, getString(R.string.ve_low_confidence), 12,
                    NativeUi.color(this, R.color.care_hermes_orange), true));
        } else if (!reply.isEmpty()) {
            body.addView(NativeUi.text(this, reply, 12,
                    NativeUi.color(this, R.color.care_ink), false));
        }

        if (lowConfidence && !saved) {
            LinearLayout retryRow = NativeUi.row(this);
            retryRow.setPadding(0, dp(8), 0, 0);
            MaterialButton retry = NativeUi.ghostButton(this, getString(R.string.ve_retry_speak));
            retry.setOnClickListener(v -> statusView.setText(getString(R.string.ve_hold_to_talk)));
            MaterialButton useText = NativeUi.ghostButton(this, getString(R.string.ve_use_text));
            useText.setOnClickListener(v -> startActivity(
                    new android.content.Intent(this, MainActivity.class).putExtra("tab", 1)));
            MaterialButton confirm = NativeUi.primaryButton(this, getString(R.string.ve_go_confirm));
            confirm.setOnClickListener(v -> startActivity(
                    new android.content.Intent(this, DailyReportActivity.class)));
            retryRow.addView(retry, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
            LinearLayout.LayoutParams l2 = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
            l2.leftMargin = dp(6);
            retryRow.addView(useText, l2);
            LinearLayout.LayoutParams l3 = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
            l3.leftMargin = dp(6);
            retryRow.addView(confirm, l3);
            body.addView(retryRow);
        }

        MaterialButton undoButton = NativeUi.ghostButton(this, getString(R.string.ve_undo_last));
        undoButton.setOnClickListener(v -> undoLast());
        LinearLayout.LayoutParams undoLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        undoLp.topMargin = dp(8);
        body.addView(undoButton, undoLp);

        card.addView(body);
        commandCard.addView(card);

        String confirmText = data.optString("confirmation_text", reply);
        if (!statusQuery) replyView.setText(getString(R.string.ve_reply, confirmText));
        lastReply = confirmText;
        playConfirmation(data.optString("audio_base64", ""), confirmText);
    }

    private void renderCommandFailure() {
        commandCard.removeAllViews();
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(12), dp(16), dp(12));
        body.addView(NativeUi.text(this, getString(R.string.ve_low_confidence), 12,
                NativeUi.color(this, R.color.care_hermes_orange), true));
        LinearLayout row = NativeUi.row(this);
        row.setPadding(0, dp(8), 0, 0);
        MaterialButton retry = NativeUi.ghostButton(this, getString(R.string.ve_retry_speak));
        retry.setOnClickListener(v -> statusView.setText(getString(R.string.ve_hold_to_talk)));
        MaterialButton useText = NativeUi.primaryButton(this, getString(R.string.ve_use_text));
        useText.setOnClickListener(v -> startActivity(
                new android.content.Intent(this, MainActivity.class).putExtra("tab", 1)));
        row.addView(retry, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        LinearLayout.LayoutParams l2 = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        l2.leftMargin = dp(6);
        row.addView(useText, l2);
        body.addView(row);
        card.addView(body);
        commandCard.addView(card);
        replyView.setText(getString(R.string.ve_text_fallback));
    }

    private String formatOccurred(String raw) {
        if (raw == null || raw.trim().isEmpty()) return "";
        try {
            return java.time.OffsetDateTime.parse(raw.trim()).format(
                    java.time.format.DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm"));
        } catch (Exception e) {
            return raw.trim();
        }
    }

    private String mealLabel(String label, String period) {
        if (label != null && !label.trim().isEmpty()) return label.trim();
        String key = period == null ? "" : period.trim().toLowerCase(java.util.Locale.ROOT);
        if ("breakfast".equals(key)) return getString(R.string.dr_breakfast);
        if ("lunch".equals(key)) return getString(R.string.dr_lunch);
        if ("dinner".equals(key)) return getString(R.string.dr_dinner);
        if ("snack".equals(key) || "snacks".equals(key)) return getString(R.string.dr_snacks);
        return key;
    }

    private String itemsText(org.json.JSONArray array) {
        if (array == null) return "";
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < array.length(); i++) {
            JSONObject item = array.optJSONObject(i);
            if (item == null) continue;
            String name = item.optString("name", "").trim();
            if (name.isEmpty()) continue;
            if (sb.length() > 0) sb.append("、");
            sb.append(name);
            String quantity = item.optString("quantity", "").trim();
            if (!quantity.isEmpty()) sb.append(quantity);
        }
        return sb.toString();
    }

    private String joinArray(org.json.JSONArray array) {
        if (array == null) return "";
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < array.length(); i++) {
            Object value = array.opt(i);
            String text = value == null ? "" : String.valueOf(value).trim();
            if (text.isEmpty()) continue;
            if (sb.length() > 0) sb.append("、");
            sb.append(text);
        }
        return sb.toString();
    }

    private void playConfirmation(String audioBase64, String text) {
        if (audioBase64 != null && !audioBase64.isEmpty()) {
            try {
                byte[] bytes = Base64.decode(audioBase64, Base64.DEFAULT);
                java.io.File file = new java.io.File(getCacheDir(),
                        "voice_confirm_" + System.currentTimeMillis() + ".mp3");
                try (java.io.FileOutputStream out = new java.io.FileOutputStream(file)) {
                    out.write(bytes);
                }
                if (confirmationPlayer != null) {
                    confirmationPlayer.release();
                    confirmationPlayer = null;
                }
                confirmationPlayer = new MediaPlayer();
                confirmationPlayer.setDataSource(file.getAbsolutePath());
                confirmationPlayer.setOnPreparedListener(MediaPlayer::start);
                confirmationPlayer.setOnErrorListener((mp, what, extra) -> {
                    speak(text);
                    return true;
                });
                confirmationPlayer.prepareAsync();
                return;
            } catch (Exception e) {
                NativeUi.toast(this, getString(R.string.ve_audio_failed));
            }
        }
        speak(text);
    }

    private void editTranscript() {
        if (lastTranscript.isEmpty()) return;
        EditText input = NativeUi.input(this, lastTranscript, true);
        input.setText(lastTranscript);
        new androidx.appcompat.app.AlertDialog.Builder(this)
                .setTitle(getString(R.string.ve_edit))
                .setView(input)
                .setPositiveButton(android.R.string.ok, (d, w) -> {
                    lastTranscript = input.getText().toString().trim();
                    transcriptView.setText(getString(R.string.ve_transcript,
                            nowText(), lastTranscript, 0));
                    command(lastTranscript);
                })
                .setNegativeButton(android.R.string.cancel, null)
                .show();
    }

    private void undoLast() {
        JSONObject latest = VoiceUtteranceStore.latest(this);
        String localId = latest == null ? "" : latest.optString("id", "");
        String utteranceId = latest == null ? "" : latest.optString("utterance_id", "");
        if (localId.isEmpty()) {
            NativeUi.toast(this, getString(R.string.ve_nothing_to_undo));
            return;
        }
        if (utteranceId.isEmpty()) {
            VoiceUtteranceStore.markUndone(this, localId);
            renderRecords();
            NativeUi.toast(this, getString(R.string.ve_undone));
            return;
        }
        CloudVoice.undo(this, utteranceId, new CloudVoice.JsonCallback() {
            @Override public void onResult(JSONObject data) {
                VoiceUtteranceStore.markUndone(CloudVoiceActivity.this, localId);
                main.post(() -> {
                    renderRecords();
                    NativeUi.toast(CloudVoiceActivity.this, getString(R.string.ve_undone));
                });
            }

            @Override public void onError(String message) {
                main.post(() -> NativeUi.toast(CloudVoiceActivity.this,
                        getString(R.string.ve_undo_failed)));
            }
        });
    }

    private void archiveLast() {
        JSONObject latest = VoiceUtteranceStore.latest(this);
        String localId = latest == null ? "" : latest.optString("id", "");
        if (localId.isEmpty()) {
            NativeUi.toast(this, getString(R.string.ve_nothing_to_archive));
            return;
        }
        VoiceUtteranceStore.markArchived(this, localId);
        renderRecords();
        NativeUi.toast(this, getString(R.string.ve_archived));
    }

    private void renderRecords() {
        if (recordsBox == null) return;
        recordsBox.removeAllViews();
        org.json.JSONArray list = VoiceUtteranceStore.list(this);
        int shown = 0;
        for (int i = list.length() - 1; i >= 0 && shown < 3; i--) {
            JSONObject item = list.optJSONObject(i);
            if (item == null) continue;
            MaterialCardView card = NativeUi.card(this);
            LinearLayout body = NativeUi.column(this);
            body.setPadding(dp(14), dp(10), dp(14), dp(10));
            body.addView(NativeUi.text(this, item.optString("time", "") + " · "
                            + item.optString("intent", getString(R.string.ve_record_item)), 9,
                    NativeUi.color(this, R.color.care_muted), false));
            body.addView(NativeUi.text(this, item.optString("text", ""), 12,
                    NativeUi.color(this, R.color.care_ink), false));
            String status = item.optString("status", "processed");
            body.addView(NativeUi.text(this, getString(R.string.ve_record_status, status), 9, NativeUi.color(this, R.color.care_sub), false));
            card.addView(body);
            recordsBox.addView(card);
            shown++;
        }
    }

    private void speak(String text) {
        if (text == null || text.isEmpty()) return;
        if (serverTts != null) serverTts.speak(text);
    }

    private void interrupt() {
        if (serverTts != null) serverTts.stop();
        if (localTts != null) localTts.stop();
        if (slowTts != null) slowTts.stop();
    }

    private void speakSlow(String text) {
        // 单一音色：慢速朗读也走同一个账号音色，不切换系统 TTS。
        speak(text);
    }

    private void toggleWake() {
        if (WakeWordService.running) {
            startService(new Intent(this, WakeWordService.class).setAction(WakeWordService.ACTION_STOP));
            NativeUi.toast(this, getString(R.string.ve_wake_stopped));
            updateWakeButton();
            return;
        }
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
                != PackageManager.PERMISSION_GRANTED) {
            ActivityCompat.requestPermissions(this,
                    new String[]{Manifest.permission.RECORD_AUDIO}, REQ_MIC);
            NativeUi.toast(this, getString(R.string.ve_wake_need_mic));
            return;
        }
        try {
            ContextCompat.startForegroundService(this, new Intent(this, WakeWordService.class));
            NativeUi.toast(this, getString(R.string.ve_wake_started));
            statusView.setText(getString(R.string.ve_wake_listening_hint));
            requestIgnoreBatteryOptimization();
            Log.i(TAG, "wake word listener start requested");
        } catch (Exception e) {
            NativeUi.toast(this, getString(R.string.ve_wake_unavailable));
            Log.w(TAG, "start wake failed: " + e.getMessage());
        }
        updateWakeButton();
    }

    /** 黑屏/锁屏保活必需：引导用户把 App 加入“不受电池优化”白名单。 */
    private void requestIgnoreBatteryOptimization() {
        try {
            android.os.PowerManager pm =
                    (android.os.PowerManager) getSystemService(android.content.Context.POWER_SERVICE);
            if (pm == null || pm.isIgnoringBatteryOptimizations(getPackageName())) return;
            android.content.Intent intent = new android.content.Intent(
                    android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                    android.net.Uri.parse("package:" + getPackageName()));
            startActivity(intent);
        } catch (Throwable ignored) {
        }
    }

    private void updateWakeButton() {
        if (wakeButton == null) return;
        wakeButton.setText(WakeWordService.running
                ? getString(R.string.ve_wake_stop) : getString(R.string.ve_wake_start));
    }

    @Override
    protected void onResume() {
        super.onResume();
        updateWakeButton();
    }

    private static String firstText(JSONObject data, String... keys) {
        if (data == null) return "";
        for (String key : keys) {
            String value = data.optString(key, "").trim();
            if (!value.isEmpty()) return value;
        }
        return "";
    }

    private String nowText() {
        return new SimpleDateFormat("MM-dd HH:mm", Locale.getDefault()).format(new Date());
    }

    @Override
    protected void onDestroy() {
        timer.removeCallbacks(updateTimer);
        if (CloudVoice.isRecording()) CloudVoice.stop();
        if (serverTts != null) serverTts.shutdown();
        if (localTts != null) localTts.shutdown();
        if (slowTts != null) slowTts.shutdown();
        if (confirmationPlayer != null) {
            confirmationPlayer.release();
            confirmationPlayer = null;
        }
        super.onDestroy();
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
