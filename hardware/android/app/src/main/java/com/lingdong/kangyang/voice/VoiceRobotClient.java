package com.lingdong.kangyang.voice;

import org.json.JSONObject;

import java.io.BufferedReader;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** 后端语音网关客户端（纯 HttpURLConnection，无第三方依赖）。 */
public class VoiceRobotClient {
    public interface JsonCallback {
        void onSuccess(JSONObject data);
        void onError(String message);
    }

    public interface StreamCallback {
        void onSentence(String text);

        /** 兼容旧实现；新实现可据此在段落前插入空行。 */
        default void onSentence(String text, boolean paragraph) {
            onSentence(text);
        }

        void onDone(JSONObject event);
        void onError(String message);
    }

    public interface ArrayCallback {
        void onSuccess(org.json.JSONArray data);
        void onError(String message);
    }

    private final ExecutorService executor = Executors.newSingleThreadExecutor();
    public interface TokenRefreshListener {
        void onTokenRefreshed(String accessToken);
    }

    private String baseUrl = "https://tend.ldityun.com";
    private String token = "";
    private String refreshToken = "";
    private String language = "zh-CN";
    private org.json.JSONObject bpCalibration;
    private TokenRefreshListener tokenRefreshListener;

    public void setBaseUrl(String value) {
        if (value != null && !value.trim().isEmpty()) {
            baseUrl = value.trim().replaceAll("/+$", "");
        }
    }

    public String getBaseUrl() {
        return baseUrl;
    }

    public String getToken() {
        return token;
    }

    public void setToken(String value) {
        token = value == null ? "" : value.trim();
    }

    public void setLanguage(String value) {
        language = value == null || value.trim().isEmpty() ? "zh-CN" : value.trim();
    }

    public String getLanguage() {
        return language;
    }

    public void setRefreshToken(String value) {
        refreshToken = value == null ? "" : value.trim();
    }

    public String getRefreshToken() {
        return refreshToken;
    }

    public void setTokenRefreshListener(TokenRefreshListener listener) {
        tokenRefreshListener = listener;
    }

    public void login(String account, String password, JsonCallback callback) {
        executor.execute(() -> {
            try {
                JSONObject body = new JSONObject();
                // 后端已改为手机号唯一登录；旧账号仍兼容邮箱登录。
                if (account != null && account.contains("@")) {
                    body.put("email", account.trim());
                } else {
                    body.put("phone", account == null ? "" : account.trim());
                }
                body.put("password", password);
                JSONObject envelope = postJson("/api/v1/users/login", body, false);
                JSONObject data = envelope.optJSONObject("Data");
                if (data == null) data = envelope;
                String value = data.optString("access_token", "");
                if (value.isEmpty()) throw new IOException("登录失败：没有 access_token");
                token = value;
                callback.onSuccess(data);
            } catch (Exception e) {
                callback.onError(e.getMessage() == null ? e.toString() : e.getMessage());
            }
        });
    }

    /** 原生注册：手机号唯一，用户名允许重名，家庭模式可带家庭人数。 */
    public void register(org.json.JSONObject body, JsonCallback callback) {
        executor.execute(() -> {
            try {
                JSONObject envelope = postJson("/api/v1/users/register", body, false);
                JSONObject data = envelope.optJSONObject("Data");
                if (data == null) data = envelope;
                callback.onSuccess(data);
            } catch (Exception e) {
                callback.onError(e.getMessage() == null ? e.toString() : e.getMessage());
            }
        });
    }

    /** 登录后拉取当前用户资料（真实姓名/手机号）。 */
    public void fetchMe(JsonCallback callback) {
        executor.execute(() -> {
            try {
                JSONObject envelope = getJson("/api/v1/users/me", true);
                JSONObject data = envelope.optJSONObject("Data");
                callback.onSuccess(data != null ? data : envelope);
            } catch (Exception e) {
                callback.onError(e.getMessage() == null ? e.toString() : e.getMessage());
            }
        });
    }

    public void fetchOfflinePack(JsonCallback callback) {
        executor.execute(() -> {
            try {
                JSONObject envelope = getJson("/api/v1/voice/offline-pack?include_audio=true", true);
                JSONObject data = envelope.optJSONObject("Data");
                callback.onSuccess(data != null ? data : envelope);
            } catch (Exception e) {
                callback.onError(e.getMessage() == null ? e.toString() : e.getMessage());
            }
        });
    }

    public void fetchDailyBrief(JsonCallback callback) {
        executor.execute(() -> {
            try {
                JSONObject envelope = getJson("/api/v1/voice/daily-brief?include_audio=false", true);
                JSONObject data = envelope.optJSONObject("Data");
                callback.onSuccess(data != null ? data : envelope);
            } catch (Exception e) {
                callback.onError(e.getMessage() == null ? e.toString() : e.getMessage());
            }
        });
    }

    /** 手机端血压个人校准；问询上下文使用校准后的血压，后端原始 metric 不改。 */
    public void setBpCalibration(org.json.JSONObject calibration) {
        this.bpCalibration = calibration;
    }

    /** 文本 -> 逐句文本 SSE，交给本地 TTS 播放。 */
    public void streamTurn(String text, StreamCallback callback) {
        streamTurn(text, "", "", callback);
    }

    /** 带持久会话 ID / 档案成员 ID 的流式问询，确保 PC 与移动端同步。 */
    public void streamTurn(String text, String conversationId, String memberId,
                           StreamCallback callback) {
        executor.execute(() -> {
            HttpURLConnection conn = null;
            try {
                URL url = new URL(baseUrl + "/api/v1/voice/turn/text-stream");
                conn = (HttpURLConnection) url.openConnection();
                conn.setRequestMethod("POST");
                conn.setConnectTimeout(15000);
                conn.setReadTimeout(180000);
                conn.setRequestProperty("Content-Type", "application/json; charset=utf-8");
                conn.setRequestProperty("Accept", "text/event-stream");
                if (language != null && !language.isEmpty()) conn.setRequestProperty("Accept-Language", language);
                conn.setRequestProperty("Authorization", "Bearer " + token);
                conn.setDoOutput(true);
                JSONObject body = new JSONObject();
                body.put("text", text);
                if (language != null && !language.isEmpty()) body.put("language", language);
                if (conversationId != null && !conversationId.trim().isEmpty()) {
                    body.put("conversation_id", conversationId.trim());
                }
                if (memberId != null && !memberId.trim().isEmpty()) {
                    body.put("member_id", memberId.trim());
                }
                if (bpCalibration != null) {
                    body.put("bp_calibration", bpCalibration);
                }
                try (OutputStream os = conn.getOutputStream()) {
                    os.write(body.toString().getBytes(StandardCharsets.UTF_8));
                }
                int code = conn.getResponseCode();
                if (code != 200) {
                    callback.onError(readError(conn, code));
                    return;
                }
                try (BufferedReader reader = new BufferedReader(
                        new InputStreamReader(conn.getInputStream(), StandardCharsets.UTF_8))) {
                    String line;
                    while ((line = reader.readLine()) != null) {
                        line = line.trim();
                        if (!line.startsWith("data:")) continue;
                        String payload = line.substring(5).trim();
                        if (payload.equals("[DONE]")) break;
                        try {
                            JSONObject event = new JSONObject(payload);
                            String type = event.optString("type");
                            if ("sentence".equals(type)) {
                                callback.onSentence(
                                        event.optString("text", ""),
                                        event.optBoolean("paragraph", false));
                            } else if ("done".equals(type)) {
                                callback.onDone(event);
                            } else if ("error".equals(type)) {
                                callback.onError(event.optString("message", "语音助手暂时不可用"));
                            }
                        } catch (Exception ignored) {
                            // 跳过无法解析的保活/状态帧
                        }
                    }
                }
            } catch (Exception e) {
                callback.onError(e.getMessage() == null ? e.toString() : e.getMessage());
            } finally {
                if (conn != null) conn.disconnect();
            }
        });
    }

    /** 本地直答（天气/日期/时间）也要进入服务端会话记录，避免对话框只存在本机。 */
    public void recordLocalTurn(String text, String reply, String conversationId, String memberId,
                                String channel, String queryType, JsonCallback callback) {
        executor.execute(() -> {
            try {
                JSONObject body = new JSONObject();
                body.put("text", text);
                body.put("reply", reply);
                if (conversationId != null && !conversationId.trim().isEmpty()) {
                    body.put("conversation_id", conversationId.trim());
                }
                if (memberId != null && !memberId.trim().isEmpty()) {
                    body.put("member_id", memberId.trim());
                }
                body.put("channel", channel == null || channel.isEmpty() ? "local_client" : channel);
                body.put("query_type", queryType == null || queryType.isEmpty() ? "local" : queryType);
                JSONObject envelope = postJson("/api/v1/voice/record-turn", body, true);
                JSONObject data = envelope.optJSONObject("Data");
                callback.onSuccess(data != null ? data : envelope);
            } catch (Exception e) {
                callback.onError(e.getMessage() == null ? e.toString() : e.getMessage());
            }
        });
    }

    /** PC 同源会话列表：GET /api/v1/conversations/me。 */
    public void listConversations(ArrayCallback callback) {
        executor.execute(() -> {
            try {
                JSONObject envelope = getJson("/api/v1/conversations/me", true);
                org.json.JSONArray data = envelope.optJSONArray("Data");
                if (data == null) data = envelope.optJSONArray("data");
                callback.onSuccess(data != null ? data : new org.json.JSONArray());
            } catch (Exception e) {
                callback.onError(e.getMessage() == null ? e.toString() : e.getMessage());
            }
        });
    }

    /** PC 同源消息列表：POST /api/v1/conversations/messages。 */
    public void loadMessages(String conversationId, ArrayCallback callback) {
        executor.execute(() -> {
            try {
                JSONObject body = new JSONObject();
                body.put("conversation_id", conversationId);
                JSONObject envelope = postJson("/api/v1/conversations/messages", body, true);
                org.json.JSONArray data = envelope.optJSONArray("Data");
                if (data == null) data = envelope.optJSONArray("data");
                callback.onSuccess(data != null ? data : new org.json.JSONArray());
            } catch (Exception e) {
                callback.onError(e.getMessage() == null ? e.toString() : e.getMessage());
            }
        });
    }

    /** 删除一条对话（PC 同源）：POST /api/v1/conversations/delete。 */
    public void deleteConversation(String conversationId, JsonCallback callback) {
        executor.execute(() -> {
            try {
                JSONObject body = new JSONObject();
                body.put("conversation_id", conversationId);
                JSONObject envelope = postJson("/api/v1/conversations/delete", body, true);
                JSONObject data = envelope.optJSONObject("Data");
                callback.onSuccess(data != null ? data : envelope);
            } catch (Exception e) {
                callback.onError(e.getMessage() == null ? e.toString() : e.getMessage());
            }
        });
    }

    /** 账号级全局语言偏好。 */
    public void fetchPreferences(JsonCallback callback) {
        executor.execute(() -> {
            try {
                JSONObject envelope = getJson("/api/v1/users/preferences", true);
                JSONObject data = envelope.optJSONObject("Data");
                callback.onSuccess(data != null ? data : envelope);
            } catch (Exception e) {
                callback.onError(e.getMessage() == null ? e.toString() : e.getMessage());
            }
        });
    }

    public void updatePreferences(String languageCode, JsonCallback callback) {
        executor.execute(() -> {
            try {
                JSONObject body = new JSONObject();
                body.put("language", languageCode);
                JSONObject envelope = patchJson("/api/v1/users/preferences", body, true);
                JSONObject data = envelope.optJSONObject("Data");
                callback.onSuccess(data != null ? data : envelope);
            } catch (Exception e) {
                callback.onError(e.getMessage() == null ? e.toString() : e.getMessage());
            }
        });
    }

    private JSONObject patchJson(String path, JSONObject body, boolean auth) throws IOException {
        IOException last = null;
        for (int attempt = 0; attempt < 2; attempt++) {
            HttpURLConnection conn = open(path, "PATCH", auth);
            conn.setDoOutput(true);
            try (OutputStream os = conn.getOutputStream()) {
                os.write(body.toString().getBytes(StandardCharsets.UTF_8));
            }
            try {
                return readEnvelope(conn);
            } catch (IOException e) {
                last = e;
                if (!auth || attempt > 0 || !isAuthError(e) || !refreshAccessToken()) throw e;
            }
        }
        throw last == null ? new IOException("请求失败") : last;
    }

    private JSONObject getJson(String path, boolean auth) throws IOException {
        IOException last = null;
        for (int attempt = 0; attempt < 2; attempt++) {
            HttpURLConnection conn = open(path, "GET", auth);
            try {
                return readEnvelope(conn);
            } catch (IOException e) {
                last = e;
                if (!auth || attempt > 0 || !isAuthError(e) || !refreshAccessToken()) throw e;
            }
        }
        throw last == null ? new IOException("请求失败") : last;
    }

    private JSONObject postJson(String path, JSONObject body, boolean auth) throws IOException {
        IOException last = null;
        for (int attempt = 0; attempt < 2; attempt++) {
            HttpURLConnection conn = open(path, "POST", auth);
            conn.setDoOutput(true);
            try (OutputStream os = conn.getOutputStream()) {
                os.write(body.toString().getBytes(StandardCharsets.UTF_8));
            }
            try {
                return readEnvelope(conn);
            } catch (IOException e) {
                last = e;
                if (!auth || attempt > 0 || !isAuthError(e) || !refreshAccessToken()) throw e;
            }
        }
        throw last == null ? new IOException("请求失败") : last;
    }

    private boolean isAuthError(Exception error) {
        String message = error.getMessage() == null ? "" : error.getMessage();
        return message.contains("HTTP 401") || message.contains("请先登录");
    }

    /** 用 refresh_token 换新 access_token；失败返回 false，由页面引导重新登录。 */
    private boolean refreshAccessToken() {
        if (refreshToken == null || refreshToken.trim().isEmpty()) return false;
        HttpURLConnection conn = null;
        try {
            JSONObject body = new JSONObject();
            body.put("refresh_token", refreshToken);
            conn = open("/api/v1/users/refresh", "POST", false);
            conn.setDoOutput(true);
            try (OutputStream os = conn.getOutputStream()) {
                os.write(body.toString().getBytes(StandardCharsets.UTF_8));
            }
            JSONObject envelope = readEnvelope(conn);
            JSONObject data = envelope.optJSONObject("Data");
            if (data == null) data = envelope.optJSONObject("data");
            String value = data == null ? "" : data.optString("access_token", "");
            String newRefresh = data == null ? "" : data.optString("refresh_token", "");
            if (value == null || value.isEmpty()) return false;
            token = value.trim();
            if (newRefresh != null && !newRefresh.isEmpty()) refreshToken = newRefresh.trim();
            if (tokenRefreshListener != null) tokenRefreshListener.onTokenRefreshed(token);
            return true;
        } catch (Exception e) {
            return false;
        } finally {
            if (conn != null) conn.disconnect();
        }
    }

    private HttpURLConnection open(String path, String method, boolean auth) throws IOException {
        URL url = new URL(baseUrl + path);
        HttpURLConnection conn = (HttpURLConnection) url.openConnection();
        conn.setRequestMethod(method);
        conn.setConnectTimeout(15000);
        conn.setReadTimeout(180000);
        conn.setRequestProperty("Accept", "application/json");
        if (language != null && !language.isEmpty()) conn.setRequestProperty("Accept-Language", language);
        if (auth) conn.setRequestProperty("Authorization", "Bearer " + token);
        if ("POST".equals(method) || "PATCH".equals(method)) {
            conn.setRequestProperty("Content-Type", "application/json; charset=utf-8");
        }
        return conn;
    }

    private JSONObject readEnvelope(HttpURLConnection conn) throws IOException {
        int code = conn.getResponseCode();
        InputStream stream = code >= 200 && code < 300 ? conn.getInputStream() : conn.getErrorStream();
        String text = readAll(stream);
        if (code < 200 || code >= 300) {
            throw new IOException("HTTP " + code + ": " + text);
        }
        try {
            return new JSONObject(text);
        } catch (Exception e) {
            throw new IOException("返回不是 JSON: " + text.substring(0, Math.min(200, text.length())));
        }
    }

    private String readError(HttpURLConnection conn, int code) {
        try {
            return "HTTP " + code + ": " + readAll(conn.getErrorStream());
        } catch (Exception e) {
            return "HTTP " + code;
        }
    }

    private String readAll(InputStream stream) throws IOException {
        if (stream == null) return "";
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        byte[] buffer = new byte[4096];
        int read;
        while ((read = stream.read(buffer)) > 0) out.write(buffer, 0, read);
        return out.toString("UTF-8");
    }
}