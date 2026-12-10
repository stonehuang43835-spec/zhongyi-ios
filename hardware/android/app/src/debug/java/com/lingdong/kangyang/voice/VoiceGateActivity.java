package com.lingdong.kangyang.voice;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;

import androidx.core.content.ContextCompat;

/**
 * debug-only 语音门禁入口：外放“你好小安”，让 WakeWordService 通过真实麦克风拾音。
 * release 包不包含此 Activity。
 */
public class VoiceGateActivity extends Activity {
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        String text = getIntent() == null ? null : getIntent().getStringExtra("text");
        if (text == null || text.trim().isEmpty()) text = "你好小安";
        String mode = getIntent() == null ? null : getIntent().getStringExtra("mode");
        String action = "text".equals(mode) ? "TEST_WAKE_TEXT" : "TEST_SPEAK";
        try {
            Intent service = new Intent(this, WakeWordService.class)
                    .setAction(action)
                    .putExtra("text", text);
            ContextCompat.startForegroundService(this, service);
            android.util.Log.i("VoiceGate", "TEST_SPEAK requested text=" + text);
        } catch (Throwable e) {
            android.util.Log.w("VoiceGate", "TEST_SPEAK failed: " + e.getMessage());
        }
        finish();
    }
}
