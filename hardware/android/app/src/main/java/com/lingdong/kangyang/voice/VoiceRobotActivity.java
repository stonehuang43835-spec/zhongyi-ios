package com.lingdong.kangyang.voice;

import android.Manifest;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Bundle;
import android.util.Base64;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;

import androidx.appcompat.widget.SwitchCompat;
import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;

import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;

/**
 * 我的 → 语音机器人：性别/年龄/音色选择，只能保留一个声音。
 * 声音复刻：当前只接收样本，不伪造音色（需本人授权 + 声纹服务）。
 */
public class VoiceRobotActivity extends BaseActivity {
    private static final int REQ_SAMPLE = 501;
    private LinearLayout list;
    private TextView current;
    private TextView sampleStatus;
    private TextView packStatus;
    private ProgressBar packProgress;
    private com.google.android.material.button.MaterialButton offlineButton;
    private TextView wakeStatus;
    private com.google.android.material.button.MaterialButton wakeButton;
    private ServerTts previewTts;
    private String selected;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        selected = VoiceRobotStore.voiceId(this);
        setContentView(buildRoot());
        loadFromServer();
    }

    private ViewGroup buildRoot() {
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        LinearLayout content = NativeUi.column(this);
        content.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 14),
                NativeUi.dp(this, 18), NativeUi.dp(this, 24));
        TextView back = NativeUi.ghostButton(this, getString(R.string.voice_robot_back));
        back.setOnClickListener(v -> finish());
        LinearLayout top = NativeUi.row(this);
        top.addView(back);
        android.view.View topSpacer = new android.view.View(this);
        top.addView(topSpacer, new LinearLayout.LayoutParams(0, 1, 1f));
        VoicePlaybackToggle.attach(top, this, () -> {
            if (previewTts != null) previewTts.stop();
        });
        content.addView(top);
        content.addView(NativeUi.eyebrow(this, "VOICE ROBOT"));
        content.addView(NativeUi.title(this, getString(R.string.voice_robot_title)));
        content.addView(NativeUi.body(this,
                "选择性别、年龄和音色，预览满意后保存。整个账号只使用一个声音，"
                        + "不会一句男声、一句女声。语气会跟着感叹号和句读自然起伏。"));
        current = NativeUi.body(this, "");
        current.setPadding(0, NativeUi.dp(this, 10), 0, NativeUi.dp(this, 6));
        content.addView(current);

        // 停止唤醒后，唯一的重新开启入口必须留在 App 里；不能靠语音开启（服务已停听）。
        wakeStatus = NativeUi.body(this, "");
        wakeStatus.setPadding(0, NativeUi.dp(this, 8), 0, NativeUi.dp(this, 4));
        content.addView(wakeStatus);
        wakeButton = NativeUi.ghostButton(this, getString(R.string.ve_wake_stop));
        wakeButton.setOnClickListener(v -> toggleWake());
        content.addView(wakeButton);
        com.google.android.material.button.MaterialButton records = NativeUi.ghostButton(this,
                getString(R.string.ve_title));
        records.setOnClickListener(v -> startActivity(new Intent(this, CloudVoiceActivity.class)));
        content.addView(records);

        list = NativeUi.column(this);
        content.addView(list);
        renderPresets();

        LinearLayout actions = NativeUi.row(this);
        com.google.android.material.button.MaterialButton preview = NativeUi.primaryButton(this, getString(R.string.voice_robot_preview));
        preview.setOnClickListener(v -> preview());
        com.google.android.material.button.MaterialButton sample = NativeUi.ghostButton(this, getString(R.string.voice_robot_upload));
        sample.setOnClickListener(v -> pickSample());
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        lp.rightMargin = NativeUi.dp(this, 8);
        actions.addView(preview, lp);
        actions.addView(sample, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        LinearLayout.LayoutParams actionLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        actionLp.topMargin = NativeUi.dp(this, 12);
        content.addView(actions, actionLp);

        sampleStatus = NativeUi.body(this, getString(R.string.voice_robot_sample_status));
        sampleStatus.setPadding(0, NativeUi.dp(this, 10), 0, 0);
        content.addView(sampleStatus);
        content.addView(NativeUi.body(this,
                getString(R.string.voice_robot_tip)));

        // 提醒到点语音播报开关：关闭后仍发通知，但不播报。
        LinearLayout reminderRow = NativeUi.row(this);
        reminderRow.setGravity(Gravity.CENTER_VERTICAL);
        reminderRow.setPadding(0, NativeUi.dp(this, 16), 0, NativeUi.dp(this, 6));
        LinearLayout reminderTexts = NativeUi.column(this);
        TextView reminderTitle = NativeUi.text(this, "提醒到点语音播报", 14,
                NativeUi.color(this, R.color.care_ink), true);
        reminderTexts.addView(reminderTitle);
        TextView reminderDesc = NativeUi.body(this,
                "开启后到点播报 2 次；关闭只发通知，不播报。");
        reminderTexts.addView(reminderDesc);
        reminderRow.addView(reminderTexts, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        SwitchCompat reminderSwitch = new SwitchCompat(this);
        reminderSwitch.setChecked(VoiceRobotStore.reminderVoiceEnabled(this));
        reminderSwitch.setOnCheckedChangeListener((buttonView, isChecked) -> {
            VoiceRobotStore.setReminderVoiceEnabled(this, isChecked);
            NativeUi.toast(this, isChecked ? "已开启提醒语音" : "已关闭提醒语音");
        });
        reminderRow.addView(reminderSwitch, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        content.addView(reminderRow);

        packStatus = NativeUi.body(this, "");
        packStatus.setPadding(0, NativeUi.dp(this, 12), 0, NativeUi.dp(this, 4));
        content.addView(packStatus);
        packProgress = new ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal);
        packProgress.setMax(100);
        packProgress.setVisibility(ViewGroup.GONE);
        content.addView(packProgress, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, NativeUi.dp(this, 12)));
        com.google.android.material.button.MaterialButton downloadPack = NativeUi.ghostButton(this,
                "下载离线语音包（约 121MB）");
        downloadPack.setOnClickListener(v -> downloadOfflinePack());
        offlineButton = NativeUi.primaryButton(this, "使用离线固定女声");
        offlineButton.setOnClickListener(v -> toggleOffline());
        LinearLayout packRow = NativeUi.row(this);
        LinearLayout.LayoutParams packLp = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        packLp.rightMargin = NativeUi.dp(this, 8);
        packRow.addView(downloadPack, packLp);
        packRow.addView(offlineButton, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        content.addView(packRow);
        refreshOfflineUi();

        root.addView(NativeUi.scroll(this, content), new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));
        return root;
    }

    @Override
    protected void onResume() {
        super.onResume();
        refreshWakeUi();
    }

    private void refreshWakeUi() {
        if (wakeStatus == null || wakeButton == null) return;
        boolean running = WakeWordService.running;
        wakeStatus.setText(running ? getString(R.string.ve_wake_listening)
                : getString(R.string.ve_wake_stopped));
        wakeButton.setText(running ? getString(R.string.ve_wake_stop)
                : getString(R.string.ve_wake_start));
    }

    private void toggleWake() {
        if (WakeWordService.running) {
            startService(new Intent(this, WakeWordService.class).setAction(WakeWordService.ACTION_STOP));
            NativeUi.toast(this, getString(R.string.ve_wake_stopped));
            wakeButton.postDelayed(this::refreshWakeUi, 400);
            return;
        }
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
                != PackageManager.PERMISSION_GRANTED) {
            ActivityCompat.requestPermissions(this,
                    new String[]{Manifest.permission.RECORD_AUDIO}, 601);
            NativeUi.toast(this, getString(R.string.ve_wake_need_mic));
            return;
        }
        try {
            ContextCompat.startForegroundService(this,
                    new Intent(this, WakeWordService.class).setAction(WakeWordService.ACTION_START));
            NativeUi.toast(this, getString(R.string.ve_wake_started));
            requestIgnoreBatteryOptimization();
            wakeButton.postDelayed(this::refreshWakeUi, 800);
        } catch (Exception e) {
            NativeUi.toast(this, getString(R.string.ve_wake_unavailable));
        }
    }

    /** 锁屏/黑屏持续拾音需要用户把 App 从电池优化中放行。 */
    private void requestIgnoreBatteryOptimization() {
        try {
            android.os.PowerManager pm = (android.os.PowerManager) getSystemService(POWER_SERVICE);
            if (pm == null || pm.isIgnoringBatteryOptimizations(getPackageName())) return;
            startActivity(new Intent(android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                    android.net.Uri.parse("package:" + getPackageName())));
        } catch (Throwable ignored) {
        }
    }

    private void renderPresets() {
        list.removeAllViews();
        for (String[] item : VoiceRobotStore.PRESETS) {
            TextView row = NativeUi.body(this,
                    item[1] + "\n" + item[2] + " · " + item[3] + " · " + item[4]);
            row.setTextSize(13);
            row.setPadding(NativeUi.dp(this, 14), NativeUi.dp(this, 10),
                    NativeUi.dp(this, 14), NativeUi.dp(this, 10));
            row.setBackground(NativeUi.rounded(this,
                    item[0].equals(selected) ? NativeUi.color(this, R.color.care_lavender)
                            : NativeUi.color(this, R.color.care_white), 14));
            row.setOnClickListener(v -> {
                selected = item[0];
                VoiceRobotStore.setVoiceId(this, selected);
                current.setText("当前声音：" + VoiceRobotStore.label(this, selected));
                renderPresets();
                saveToServer();
            });
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.bottomMargin = NativeUi.dp(this, 8);
            list.addView(row, lp);
        }
        current.setText("当前声音：" + VoiceRobotStore.label(this, selected));
    }

    private void refreshOfflineUi() {
        boolean ready = OfflineTtsPack.isReady(this);
        boolean offline = VoiceRobotStore.isOffline(this);
        if (offline && !ready) {
            offline = false;
            VoiceRobotStore.setOffline(this, false);
        }
        packStatus.setText(ready
                ? (offline ? "离线语音包已下载并启用：固定女声，不连云端；云端音色列表此时不生效。"
                           : "离线语音包已下载；需要断网使用时再开启。")
                : "离线语音包未下载：主包已去掉 121MB 模型；下载后才使用固定女声。");
        offlineButton.setText(offline ? "关闭离线语音" : "使用离线固定女声");
        offlineButton.setEnabled(ready || offline);
    }

    private void downloadOfflinePack() {
        if (OfflineTtsPack.isReady(this)) {
            NativeUi.toast(this, "离线语音包已下载");
            refreshOfflineUi();
            return;
        }
        packProgress.setVisibility(ViewGroup.VISIBLE);
        packProgress.setProgress(0);
        packStatus.setText("准备下载离线语音包…");
        OfflineTtsPack.download(this, new OfflineTtsPack.Callback() {
            @Override public void onProgress(int percent, String message) {
                packProgress.setVisibility(ViewGroup.VISIBLE);
                packProgress.setProgress(percent);
                packStatus.setText(message);
            }
            @Override public void onDone() {
                packProgress.setVisibility(ViewGroup.GONE);
                NativeUi.toast(VoiceRobotActivity.this, "离线语音包已安装");
                refreshOfflineUi();
            }
            @Override public void onError(String message) {
                packProgress.setVisibility(ViewGroup.GONE);
                packStatus.setText("离线语音包下载失败：" + NativeUi.prettyError(message));
                refreshOfflineUi();
            }
        });
    }

    private void toggleOffline() {
        if (!OfflineTtsPack.isReady(this) && !VoiceRobotStore.isOffline(this)) {
            NativeUi.toast(this, "请先下载离线语音包");
            return;
        }
        boolean next = !VoiceRobotStore.isOffline(this);
        VoiceRobotStore.setOffline(this, next);
        refreshOfflineUi();
        NativeUi.toast(this, next ? "已启用离线固定女声" : "已切回云端自选音色");
    }

    private void loadFromServer() {
        new ApiClient(this).get("/api/v1/voice/robot", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                if (data == null) return;
                String id = data.optString("voice_id", "");
                if (VoiceRobotStore.isKnown(id) && !id.equals(selected)) {
                    selected = id;
                    VoiceRobotStore.setVoiceId(VoiceRobotActivity.this, selected);
                    renderPresets();
                }
            }
            @Override public void onError(String message) { }
        });
    }

    private void saveToServer() {
        try {
            JSONObject body = new JSONObject();
            body.put("voice_id", selected);
            new ApiClient(this).patch("/api/v1/voice/robot", body, new ApiClient.JsonCallback() {
                @Override public void onSuccess(JSONObject data) { }
                @Override public void onError(String message) {
                    runOnUiThread(() -> sampleStatus.setText(getString(R.string.voice_robot_sync_failed) + NativeUi.prettyError(message)));
                }
            });
        } catch (Exception ignored) {
        }
    }

    private void preview() {
        try {
            if (previewTts == null) {
                SessionStore store = new SessionStore(this);
                previewTts = new ServerTts(this, store.server(), store.token(), new LocalTts());
            }
            previewTts.stop();
            previewTts.speak("您好，我是小安。今天感觉怎么样？有哪里不舒服，可以慢慢跟我说。");
        } catch (Exception e) {
            NativeUi.toast(this, getString(R.string.voice_robot_preview_failed) + e.getMessage());
        }
    }

    private void pickSample() {
        Intent intent = new Intent(Intent.ACTION_GET_CONTENT);
        intent.setType("audio/*");
        startActivityForResult(intent, REQ_SAMPLE);
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode != REQ_SAMPLE || resultCode != RESULT_OK || data == null || data.getData() == null) return;
        try {
            Uri uri = data.getData();
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            try (InputStream in = getContentResolver().openInputStream(uri)) {
                byte[] buffer = new byte[8192];
                int read;
                while (in != null && (read = in.read(buffer)) > 0) out.write(buffer, 0, read);
            }
            byte[] bytes = out.toByteArray();
            JSONObject body = new JSONObject();
            body.put("sample_base64", Base64.encodeToString(bytes, Base64.NO_WRAP));
            body.put("filename", "sample.m4a");
            sampleStatus.setText(getString(R.string.voice_robot_uploading));
            new ApiClient(this).post("/api/v1/voice/robot/sample", body, new ApiClient.JsonCallback() {
                @Override public void onSuccess(JSONObject data) {
                    String note = data == null ? "" : data.optString("note", "");
                    sampleStatus.setText(note.isEmpty()
                            ? "样本已保存；复刻服务未开通，当前不会切换成样本声音。"
                            : note);
                }
                @Override public void onError(String message) {
                    sampleStatus.setText(getString(R.string.voice_robot_sample_failed) + NativeUi.prettyError(message));
                }
            });
        } catch (Exception e) {
            sampleStatus.setText(getString(R.string.voice_robot_sample_read_failed) + e.getMessage());
        }
    }

    @Override
    protected void onDestroy() {
        if (previewTts != null) {
            previewTts.stop();
            previewTts.shutdown();
        }
        super.onDestroy();
    }
}
