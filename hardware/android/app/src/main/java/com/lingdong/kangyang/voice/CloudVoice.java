package com.lingdong.kangyang.voice;

import android.Manifest;
import android.content.Context;
import android.content.pm.PackageManager;
import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.MediaRecorder;
import android.util.Log;
import androidx.core.content.ContextCompat;

import org.json.JSONObject;

import java.io.DataOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;

/**
 * 云端语音能力（task-97）：按住说话录音（16k mono）、云端 ASR 转写、语音指令、撤销。
 *
 * <p>不依赖系统 SpeechRecognizer；后端 /api/v1/voice/transcribe|command|utterances 未就绪时
 * 返回明确失败信息，由页面展示专业提示 + 文字兜底。客户端不持有任何厂商密钥。</p>
 */
public final class CloudVoice {
    private static final String TAG = "CloudVoice";
    public static final int SAMPLE_RATE = 16000;

    private static AudioRecord record;
    private static File lastFile;
    private static long startedAt;
    private static volatile boolean recording;

    private CloudVoice() {
    }

    public interface TranscribeCallback {
        void onTranscribed(String text, double seconds);

        void onError(String message);
    }

    public interface JsonCallback {
        void onResult(JSONObject data);

        void onError(String message);
    }

    public static boolean isRecording() {
        return recording;
    }

    /** 开始录音（16k mono PCM）。返回 false 表示麦克风不可用/被占用/无权限。 */
    public static synchronized boolean start(Context context) {
        if (recording) return true;
        if (ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO)
                != PackageManager.PERMISSION_GRANTED) {
            Log.w(TAG, "start denied: RECORD_AUDIO not granted");
            return false;
        }
        try {
            int min = AudioRecord.getMinBufferSize(SAMPLE_RATE,
                    AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT);
            int bufferSize = Math.max(min, SAMPLE_RATE * 2);
            record = new AudioRecord(MediaRecorder.AudioSource.MIC, SAMPLE_RATE,
                    AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, bufferSize);
            if (record.getState() != AudioRecord.STATE_INITIALIZED) {
                release();
                return false;
            }
            lastFile = new File(context.getCacheDir(), "voice_hold_" + System.currentTimeMillis() + ".wav");
            startedAt = System.currentTimeMillis();
            recording = true;
            record.startRecording();
            new Thread(() -> writeWav(context, record, lastFile), "cloud-voice-rec").start();
            return true;
        } catch (Exception e) {
            Log.w(TAG, "start failed: " + e.getMessage());
            release();
            return false;
        }
    }

    /** 停止录音，返回 WAV 文件（可能为 null）。 */
    public static synchronized File stop() {
        if (!recording) return null;
        recording = false;
        try {
            if (record != null) record.stop();
        } catch (Exception ignored) {
        }
        try {
            if (record != null) record.release();
        } catch (Exception ignored) {
        }
        record = null;
        File file = lastFile;
        Log.i(TAG, "recorded " + (System.currentTimeMillis() - startedAt) + "ms file="
                + (file == null ? "-" : file.length() + "B"));
        return file;
    }

    private static void writeWav(Context context, AudioRecord record, File file) {
        if (record == null || file == null) return;
        try (java.io.FileOutputStream out = new java.io.FileOutputStream(file)) {
            byte[] data = new byte[2048];
            long total = 0;
            // 先写 44 字节占位头，录音结束后回填大小
            out.write(new byte[44]);
            while (recording) {
                int read = record.read(data, 0, data.length);
                if (read > 0) {
                    out.write(data, 0, read);
                    total += read;
                }
            }
            out.write(new byte[Math.max(0, 0)]);
            out.flush();
            byte[] header = wavHeader(total);
            try (java.io.RandomAccessFile raf = new java.io.RandomAccessFile(file, "rw")) {
                raf.seek(0);
                raf.write(header);
            }
        } catch (Exception e) {
            Log.w(TAG, "writeWav failed: " + e.getMessage());
        }
    }

    private static byte[] wavHeader(long dataLen) {
        int byteRate = SAMPLE_RATE * 2;
        ByteBuffer buffer = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN);
        buffer.put("RIFF".getBytes(StandardCharsets.US_ASCII));
        buffer.putInt((int) (36 + dataLen));
        buffer.put("WAVE".getBytes(StandardCharsets.US_ASCII));
        buffer.put("fmt ".getBytes(StandardCharsets.US_ASCII));
        buffer.putInt(16);
        buffer.putShort((short) 1);
        buffer.putShort((short) 1);
        buffer.putInt(SAMPLE_RATE);
        buffer.putInt(byteRate);
        buffer.putShort((short) 2);
        buffer.putShort((short) 16);
        buffer.put("data".getBytes(StandardCharsets.US_ASCII));
        buffer.putInt((int) dataLen);
        return buffer.array();
    }

    private static void release() {
        recording = false;
        try {
            if (record != null) record.release();
        } catch (Exception ignored) {
        }
        record = null;
    }

    /** 上传音频到后端云端 ASR（multipart/form-data）。 */
    public static void transcribe(Context context, File wav, TranscribeCallback callback) {
        if (context == null || wav == null || callback == null) return;
        SessionStore store = new SessionStore(context);
        String base = store.server().replaceAll("/+$", "");
        String initial = store.token();
        new Thread(() -> {
            String token = freshToken(context, base, initial);
            for (int attempt = 0; attempt < 2; attempt++) {
                HttpURLConnection conn = null;
                try {
                    String boundary = "----lingdong" + System.currentTimeMillis();
                    conn = (HttpURLConnection) new URL(base + "/api/v1/voice/transcribe").openConnection();
                    conn.setConnectTimeout(6000);
                    conn.setReadTimeout(10000);
                    conn.setRequestMethod("POST");
                    conn.setDoOutput(true);
                    conn.setRequestProperty("Content-Type", "multipart/form-data; boundary=" + boundary);
                    if (!token.isEmpty()) conn.setRequestProperty("Authorization", "Bearer " + token);
                    try (DataOutputStream out = new DataOutputStream(conn.getOutputStream())) {
                        out.writeBytes("--" + boundary + "\r\n");
                        out.writeBytes("Content-Disposition: form-data; name=\"file\"; filename=\"voice.wav\"\r\n");
                        out.writeBytes("Content-Type: audio/wav\r\n\r\n");
                        try (FileInputStream in = new FileInputStream(wav)) {
                            byte[] buf = new byte[8192];
                            int read;
                            while ((read = in.read(buf)) > 0) out.write(buf, 0, read);
                        }
                        out.writeBytes("\r\n--" + boundary + "\r\n");
                        out.writeBytes("Content-Disposition: form-data; name=\"language\"\r\n\r\n");
                        out.writeBytes(store.language() == null ? "zh-CN" : store.language());
                        out.writeBytes("\r\n--" + boundary + "--\r\n");
                    }
                    int code = conn.getResponseCode();
                    InputStream input = code >= 200 && code < 300 ? conn.getInputStream() : conn.getErrorStream();
                    String body = readAll(input);
                    Log.i(TAG, "transcribe http=" + code + " body=" + (body == null ? "null" : body.substring(0, Math.min(300, body.length()))));
                    // 常驻唤醒服务可能连续跑几天，access_token 过期后旧实现会一直 401/403，
                    // 看起来就是“怎么喊都不应”。401/403 刷新一次 token 后重试，仍失败才报错。
                    if ((code == 401 || code == 403) && attempt == 0) {
                        String renewed = ApiClient.refreshAccessToken(context, base);
                        if (renewed != null && !renewed.isEmpty()) {
                            Log.i(TAG, "transcribe token refreshed after HTTP " + code);
                            token = renewed;
                            continue;
                        }
                    }
                    // 静音/没听清时腾讯云返回 503 纯文本，这是“无语音”而不是服务不可用；
                    // 必须按空转写处理，不能把页面标成云端识别不可用。
                    // 503 既可能是静音（腾讯返回“未识别到语音”），也可能是后端/ASR 暂时不可用。
                    // 两者都不能当成 JSON 解析崩溃反复刷日志；按“本轮没听清”处理，让唤醒服务继续聆听。
                    if (code == 503) {
                        Log.w(TAG, "transcribe unavailable/empty: " + body);
                        callback.onTranscribed("", 0);
                        return;
                    }
                    JSONObject json;
                    try {
                        json = new JSONObject(body == null || body.trim().isEmpty() ? "{}" : body);
                    } catch (org.json.JSONException jsonError) {
                        Log.w(TAG, "transcribe non-json code=" + code + " body=" + body);
                        throw jsonError;
                    }
                    if (code >= 200 && code < 300) {
                        // 后端统一 envelope 为大写 Data；之前只读小写 data，导致转写文本永远取不到、
                        // 页面误报「云端识别暂不可用」。兼容 Data/data/裸对象三种形态。
                        JSONObject data = json.optJSONObject("Data");
                        if (data == null) data = json.optJSONObject("data");
                        if (data == null) data = json;
                        String text = data.optString("text", data.optString("transcript", "")).trim();
                        double seconds = data.optDouble("duration_seconds", data.optDouble("seconds", 0));
                        if (text.isEmpty()) {
                            // 静音/没听清是正常空转写，不是错误；唤醒服务继续听。
                            callback.onTranscribed("", 0);
                        } else {
                            callback.onTranscribed(text, seconds);
                        }
                    } else {
                        callback.onError("HTTP " + code);
                    }
                    return;
                } catch (Exception e) {
                    callback.onError(e.getClass().getSimpleName());
                    return;
                } finally {
                    if (conn != null) conn.disconnect();
                }
            }
        }).start();
    }

    /** token 过期前 2 分钟主动刷新，避免常驻唤醒在 token 失效后“喊不应”。 */
    private static String freshToken(Context context, String base, String token) {
        if (token == null || token.trim().isEmpty() || !jwtExpired(token)) return token;
        String renewed = ApiClient.refreshAccessToken(context, base);
        return renewed == null || renewed.isEmpty() ? token : renewed;
    }

    private static boolean jwtExpired(String token) {
        try {
            String[] parts = token.split("\\.");
            if (parts.length < 2) return false;
            byte[] raw = android.util.Base64.decode(parts[1],
                    android.util.Base64.URL_SAFE | android.util.Base64.NO_PADDING | android.util.Base64.NO_WRAP);
            JSONObject claims = new JSONObject(new String(raw, StandardCharsets.UTF_8));
            long exp = claims.optLong("exp", 0);
            return exp > 0 && exp <= System.currentTimeMillis() / 1000 + 120;
        } catch (Exception ignored) {
            return false;
        }
    }

    /** 文本 → 语音指令（饮食/症状/活动/用药/问答）。 */
    public static void command(Context context, String text, JsonCallback callback) {
        command(context, text, context == null ? null : new SessionStore(context).memberId(),
                null, null, callback);
    }

    /** 按后端契约：text/member_id/language/spoken_at/ended_at。 */
    public static void command(Context context, String text, String memberId,
                               String spokenAt, String endedAt, JsonCallback callback) {
        if (context == null || text == null || text.trim().isEmpty() || callback == null) return;
        SessionStore store = new SessionStore(context);
        JSONObject body = new JSONObject();
        try {
            String iso = java.time.OffsetDateTime.now().format(
                    java.time.format.DateTimeFormatter.ISO_OFFSET_DATE_TIME);
            body.put("text", text.trim());
            body.put("transcript", text.trim());
            body.put("member_id", memberId == null ? store.memberId() : memberId);
            body.put("language", store.language() == null ? "zh-CN" : store.language());
            body.put("spoken_at", spokenAt == null || spokenAt.isEmpty() ? iso : spokenAt);
            body.put("ended_at", endedAt == null || endedAt.isEmpty() ? iso : endedAt);
        } catch (Exception ignored) {
        }
        new ApiClient(context).post("/api/v1/voice/command", body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONObject inner = data == null ? null : data.optJSONObject("data");
                callback.onResult(inner == null ? (data == null ? new JSONObject() : data) : inner);
            }

            @Override public void onError(String message) {
                callback.onError(message);
            }
        });
    }

    public static void undo(Context context, String utteranceId, JsonCallback callback) {
        if (utteranceId == null || utteranceId.isEmpty()) {
            if (callback != null) callback.onError("no utterance id");
            return;
        }
        new ApiClient(context).post("/api/v1/voice/utterances/"
                + android.net.Uri.encode(utteranceId) + "/undo", new JSONObject(),
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        callback.onResult(data == null ? new JSONObject() : data);
                    }

                    @Override public void onError(String message) {
                        callback.onError(message);
                    }
                });
    }

    private static String readAll(InputStream input) {
        if (input == null) return "";
        try (InputStream in = input; java.io.ByteArrayOutputStream out = new java.io.ByteArrayOutputStream()) {
            byte[] buf = new byte[4096];
            int read;
            while ((read = in.read(buf)) > 0) out.write(buf, 0, read);
            return out.toString("UTF-8");
        } catch (Exception e) {
            return "";
        }
    }
}
