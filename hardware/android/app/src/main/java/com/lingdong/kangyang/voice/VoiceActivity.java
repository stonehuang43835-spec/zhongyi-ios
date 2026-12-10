package com.lingdong.kangyang.voice;

import android.Manifest;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.speech.RecognitionListener;
import android.speech.RecognizerIntent;
import android.speech.SpeechRecognizer;
import android.view.View;
import android.view.ViewGroup;
import android.view.Window;
import android.view.WindowManager;
import android.view.animation.AccelerateDecelerateInterpolator;
import android.widget.TextView;
import android.widget.Toast;

import androidx.annotation.NonNull;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;

import org.json.JSONObject;

import java.util.ArrayList;
import java.util.Locale;

/** 全屏语音问询：系统离线 SpeechRecognizer + SSE 文本流 + 本地 TTS。 */
public class VoiceActivity extends BaseActivity {
    private static final int REQ_MIC = 4101;

    private View pulseOuter;
    private View micButton;
    private TextView tvStatus;
    private TextView tvCaption;
    private TextView tvTip;
    private View answerCard;
    private TextView tvAnswer;

    private SpeechRecognizer recognizer;
    private ServerTts tts;
    private VoiceRobotClient client;
    private SessionStore store;
    private String conversationId = "";
    private String memberId = "";
    private boolean listening = false;
    private boolean sending = false;
    private boolean endHandled = false;
    private final Handler main = new Handler(Looper.getMainLooper());

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Window window = getWindow();
        window.addFlags(WindowManager.LayoutParams.FLAG_DRAWS_SYSTEM_BAR_BACKGROUNDS);
        window.setStatusBarColor(ContextCompat.getColor(this, R.color.care_voice_bg));
        window.setNavigationBarColor(ContextCompat.getColor(this, R.color.care_voice_bg));
        setContentView(R.layout.activity_voice);

        store = new SessionStore(this);
        conversationId = store.conversationId();
        memberId = store.memberId();
        client = new VoiceRobotClient();
        client.setBaseUrl(store.server());
        client.setToken(store.token());
        client.setLanguage(store.language());
        client.setRefreshToken(store.refreshToken());
        client.setTokenRefreshListener(token -> {
            store.save(store.server(), store.email(), token, store.displayName());
            store.saveRefreshToken(client.getRefreshToken());
        });
        LocalTts fallback = new LocalTts();
        fallback.init(this, null, null);
        tts = new ServerTts(this, store.server(), store.token(), fallback);

        pulseOuter = findViewById(R.id.pulseOuter);
        micButton = findViewById(R.id.btnVoiceMic);
        tvStatus = findViewById(R.id.tvVoiceStatus);
        tvCaption = findViewById(R.id.tvVoiceCaption);
        tvTip = findViewById(R.id.tvVoiceTip);
        answerCard = findViewById(R.id.voiceAnswerCard);
        tvAnswer = findViewById(R.id.tvVoiceAnswer);

        findViewById(R.id.btnVoiceBack).setOnClickListener(v -> finish());
        View voiceHeader = (View) findViewById(R.id.btnVoiceBack).getParent();
        if (voiceHeader instanceof ViewGroup) {
            VoicePlaybackToggle.attach((ViewGroup) voiceHeader, this,
                    ContextCompat.getColor(this, R.color.care_white),
                    () -> { if (tts != null) tts.stop(); });
        }
        findViewById(R.id.btnVoiceTextMode).setOnClickListener(v -> openTextChat());
        findViewById(R.id.btnVoiceKeyboard).setOnClickListener(v -> openTextChat());
        findViewById(R.id.btnVoiceSos).setOnClickListener(v -> {
            try {
                startActivity(new Intent(Intent.ACTION_DIAL, Uri.parse("tel:120")));
            } catch (Exception e) {
                Toast.makeText(this, getString(R.string.ujt_9e116a9546da), Toast.LENGTH_SHORT).show();
            }
        });
        micButton.setOnClickListener(v -> toggleListening());
        findViewById(R.id.voiceChip1).setOnClickListener(v -> sendText("我有点睡不着，想做一次问询"));
        findViewById(R.id.voiceChip2).setOnClickListener(v -> sendText("今天身体怎么样"));
        findViewById(R.id.voiceChip3).setOnClickListener(v -> sendText("我想做一次问询"));

        // task-97：按住说话 · 云端 ASR（不依赖系统语音服务）
        try {
            android.widget.LinearLayout top = findViewById(R.id.btnVoiceBack) == null ? null : null;
            android.view.ViewGroup content = findViewById(android.R.id.content);
            if (content != null && content.getChildCount() > 0
                    && content.getChildAt(0) instanceof android.view.ViewGroup) {
                android.view.ViewGroup page = (android.view.ViewGroup) content.getChildAt(0);
                // WebRTC 作为推荐入口；WebSocket 保留为兼容回退，避免 LiveKit 异常时无法语音对话。
                com.google.android.material.button.MaterialButton livekit = NativeUi.primaryButton(this,
                        getString(R.string.ve_livekit_primary));
                livekit.setTextSize(14);
                android.widget.FrameLayout.LayoutParams lkLp = new android.widget.FrameLayout.LayoutParams(
                        android.view.ViewGroup.LayoutParams.MATCH_PARENT, dp(56));
                lkLp.gravity = android.view.Gravity.BOTTOM;
                lkLp.leftMargin = dp(24);
                lkLp.rightMargin = dp(24);
                lkLp.bottomMargin = dp(96);
                livekit.setOnClickListener(v -> startActivity(
                        new Intent(VoiceActivity.this, LiveKitVoiceActivity.class)));
                page.addView(livekit, lkLp);
                com.google.android.material.button.MaterialButton cloud = NativeUi.ghostButton(this,
                        getString(R.string.ve_voice_fallback));
                cloud.setTextSize(14);
                android.widget.FrameLayout.LayoutParams lp = new android.widget.FrameLayout.LayoutParams(
                        android.view.ViewGroup.LayoutParams.MATCH_PARENT, dp(56));
                lp.gravity = android.view.Gravity.BOTTOM;
                lp.leftMargin = dp(24);
                lp.rightMargin = dp(24);
                lp.bottomMargin = dp(164);
                cloud.setOnClickListener(v -> startActivity(
                        new Intent(VoiceActivity.this, RealtimeVoiceActivity.class)));
                page.addView(cloud, lp);
            }
        } catch (Throwable ignored) {
        }
    }

    private void openTextChat() {
        Intent intent = new Intent(this, MainActivity.class);
        intent.putExtra("tab", 1);
        intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        startActivity(intent);
        finish();
    }

    private void toggleListening() {
        if (listening) {
            stopListening();
            return;
        }
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
                != PackageManager.PERMISSION_GRANTED) {
            ActivityCompat.requestPermissions(this, new String[]{Manifest.permission.RECORD_AUDIO}, REQ_MIC);
            return;
        }
        if (!VoiceFallback.isRecognitionAvailable(this)) {
            // task-58 P0：无系统识别服务时不再只 toast，
            // 弹「语音暂不可用」并引导改用文字提问。
            VoiceFallback.showUnavailable(this, this::openTextChat);
            return;
        }
        startRecognizer();
    }

    private void startRecognizer() {
        if (recognizer == null) {
            recognizer = SpeechRecognizer.createSpeechRecognizer(this);
            recognizer.setRecognitionListener(new RecognitionListener() {
                @Override public void onReadyForSpeech(Bundle params) {
                    setListeningUi(true, "我在听，慢慢说");
                    VoiceProgressHud.updateParsing(VoiceActivity.this, "正在聆听，请说话…");
                }
                @Override public void onBeginningOfSpeech() { setListeningUi(true, "我在听，慢慢说"); }
                @Override public void onRmsChanged(float rmsdB) { }
                @Override public void onBufferReceived(byte[] buffer) { }
                @Override public void onEndOfSpeech() {
                    setListeningUi(false, "正在理解你刚才的话…");
                    VoiceProgressHud.updateParsing(VoiceActivity.this, "正在识别你刚才的话…");
                }
                @Override public void onError(int error) {
                    android.util.Log.w("VoiceActivity", "speech onError=" + error);
                    setListeningUi(false, getString(R.string.voice_error_status));
                    VoiceProgressHud.hideParsing(VoiceActivity.this);
                    tvTip.setText(R.string.voice_error_tip);
                    if (error == SpeechRecognizer.ERROR_NO_MATCH
                            || error == SpeechRecognizer.ERROR_SPEECH_TIMEOUT) {
                        return; // 没听清/超时：保留重试提示，不弹对话框
                    }
                    if (error == SpeechRecognizer.ERROR_CLIENT) {
                        VoiceFallback.showUnavailable(VoiceActivity.this, VoiceActivity.this::openTextChat);
                        return;
                    }
                    VoiceFallback.showError(VoiceActivity.this, error, VoiceActivity.this::openTextChat);
                }
                @Override public void onResults(Bundle results) {
                    setListeningUi(false, "正在理解你刚才的话…");
                    VoiceProgressHud.updateParsing(VoiceActivity.this, "正在理解并生成回答…");
                    ArrayList<String> list = results.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION);
                    if (list != null && !list.isEmpty()) {
                        String text = list.get(0);
                        tvCaption.setText(text);
                        if (VoiceEndPhrase.matches(VoiceActivity.this, text)) {
                            if (endHandled) return;
                            endHandled = true;
                            setListeningUi(false, "本轮已结束");
                            if (tts != null) {
                                tts.stop();
                                tts.speak("好的，我先退下了。需要时再叫我。");
                            }
                            main.postDelayed(VoiceActivity.this::finish, 3000);
                            return;
                        }
                        String reply = VoiceCommandRouter.handle(VoiceActivity.this, text);
                        if (reply != null) {
                            setListeningUi(false, "已执行语音指令");
                            tvAnswer.setText(reply);
                            if (tts != null) tts.speak(reply);
                            main.postDelayed(VoiceActivity.this::finish, 1500);
                            return;
                        }
                        sendText(text);
                    }
                }
                @Override public void onPartialResults(Bundle partialResults) {
                    ArrayList<String> list = partialResults.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION);
                    if (list != null && !list.isEmpty()) tvCaption.setText(list.get(0));
                }
                @Override public void onEvent(int eventType, Bundle params) { }
            });
        }
        Intent intent = new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH);
        intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM);
        intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE, Locale.SIMPLIFIED_CHINESE.toLanguageTag());
        intent.putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true);
        intent.putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true);
        intent.putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1);
        listening = true;
        VoiceProgressHud.showParsing(this, "正在聆听，请说话…");
        tvTip.setText(R.string.ujx_0c9b12e2830e);
        tvStatus.setText(R.string.ujx_0cebd8519fc0);
        recognizer.startListening(intent);
        startPulse();
    }

    private void stopListening() {
        listening = false;
        if (recognizer != null) recognizer.stopListening();
        setListeningUi(false, "轻触开始");
        VoiceProgressHud.hideParsing(this);
        pulseOuter.animate().scaleX(1f).scaleY(1f).alpha(0.32f).setDuration(350).start();
    }

    private void setListeningUi(boolean isListening, String status) {
        listening = isListening;
        tvStatus.setText(status);
        tvTip.setText(isListening ? "再按一下结束" : "轻触开始");
        micButton.setSelected(isListening);
    }

    private void startPulse() {
        pulseOuter.animate().scaleX(1.18f).scaleY(1.18f).alpha(0.42f)
                .setDuration(900).setInterpolator(new AccelerateDecelerateInterpolator())
                .withEndAction(() -> {
                    if (listening) {
                        pulseOuter.animate().scaleX(0.95f).scaleY(0.95f).alpha(0.26f)
                                .setDuration(900).withEndAction(this::startPulse).start();
                    }
                }).start();
    }

    private void sendText(String text) {
        if (sending || text == null || text.trim().isEmpty()) return;
        sending = true;
        VoiceProgressHud.showParsing(this, "正在理解并生成回答…");
        answerCard.setVisibility(View.VISIBLE);
        tvAnswer.setText(R.string.ujx_1a5c20877d08);
        tvStatus.setText(R.string.ujx_3d57d75ada31);
        final StringBuilder answer = new StringBuilder();
        client.streamTurn(text.trim(), conversationId, memberId, new VoiceRobotClient.StreamCallback() {
            @Override public void onSentence(String sentence) {
                onSentence(sentence, false);
            }

            @Override public void onSentence(String sentence, boolean paragraph) {
                if (sentence == null || sentence.isEmpty()) return;
                appendSentence(answer, sentence, paragraph);
                main.post(() -> tvAnswer.setText(answer.toString()));
                if (tts != null) tts.speak(sentence);
            }

            @Override public void onDone(JSONObject event) {
                String cid = event == null ? "" : event.optString("conversation_id", "");
                if (cid != null && !cid.isEmpty()) {
                    conversationId = cid;
                    store.saveConversationId(cid);
                }
                String fullReply = event == null ? "" : event.optString("reply", "").trim();
                if (!fullReply.isEmpty()) {
                    answer.setLength(0);
                    answer.append(fullReply);
                }
                main.post(() -> {
                    sending = false;
                    VoiceProgressHud.hideParsing(VoiceActivity.this);
                    tvStatus.setText(R.string.ujx_8bff33aad50e);
                    tvCaption.setText(R.string.ujx_132897f32b19);
                    if (answer.length() == 0) {
                        tvAnswer.setText(R.string.ujx_87afa662f1fd);
                    } else {
                        tvAnswer.setText(answer.toString());
                    }
                });
            }

            @Override public void onError(String message) {
                main.post(() -> {
                    sending = false;
                    VoiceProgressHud.hideParsing(VoiceActivity.this);
                    if (message != null && (message.contains("HTTP 401") || message.contains("请先登录"))) {
                        Toast.makeText(VoiceActivity.this, getString(R.string.ujt_0e37efff8dad), Toast.LENGTH_LONG).show();
                        startActivity(new Intent(VoiceActivity.this, LoginActivity.class));
                        finish();
                        return;
                    }
                    tvStatus.setText(R.string.ujx_0da6b103728d);
                    tvAnswer.setText(R.string.ujx_61608df458bd);
                });
            }
        });
    }

    private static void appendSentence(StringBuilder answer, String sentence, boolean paragraph) {
        if (answer.length() > 0) {
            if (paragraph) {
                answer.append("\n\n");
            } else {
                char last = answer.charAt(answer.length() - 1);
                char first = sentence.charAt(0);
                if (isLatinWordChar(last) && isLatinWordChar(first)) answer.append(' ');
            }
        }
        answer.append(sentence);
    }

    private static boolean isLatinWordChar(char c) {
        return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9');
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, @NonNull String[] permissions,
                                           @NonNull int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode == REQ_MIC) {
            if (grantResults.length > 0 && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                startRecognizer();
            } else {
                Toast.makeText(this, getString(R.string.ujt_01781bf72cff), Toast.LENGTH_SHORT).show();
            }
        }
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }

    @Override
    protected void onDestroy() {
        listening = false;
        if (recognizer != null) {
            recognizer.destroy();
            recognizer = null;
        }
        if (tts != null) {
            tts.shutdown();
            tts = null;
        }
        super.onDestroy();
    }
}
