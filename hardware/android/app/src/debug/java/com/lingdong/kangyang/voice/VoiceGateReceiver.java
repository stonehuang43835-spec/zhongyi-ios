package com.lingdong.kangyang.voice;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

import androidx.core.content.ContextCompat;

/**
 * debug-only 语音门禁触发器。
 *
 * <p>发布前由 release_gate_voice.py 发送广播，让手机外放“你好小安”，
 * WakeWordService 通过真实麦克风拾音走完整唤醒链路。release 包不包含此 receiver。</p>
 */
public class VoiceGateReceiver extends BroadcastReceiver {
    public static final String ACTION = "com.lingdong.kangyang.voice.VOICE_GATE";

    @Override
    public void onReceive(Context context, Intent intent) {
        if (context == null || intent == null || !ACTION.equals(intent.getAction())) return;
        String text = intent.getStringExtra("text");
        if (text == null || text.trim().isEmpty()) text = "你好小安";
        Intent service = new Intent(context, WakeWordService.class)
                .setAction("TEST_SPEAK")
                .putExtra("text", text);
        try {
            // 服务已在监听时直接 startService 投递；后台 startForegroundService 可能被
            // Android 12+ 限制而静默失败，导致发布门禁误判。
            context.startService(service);
            android.util.Log.i("VoiceGate", "TEST_SPEAK sent text=" + text);
        } catch (Throwable e) {
            android.util.Log.w("VoiceGate", "startService failed: " + e.getMessage());
            try {
                ContextCompat.startForegroundService(context, service);
            } catch (Throwable ignored) {
            }
        }
    }
}
