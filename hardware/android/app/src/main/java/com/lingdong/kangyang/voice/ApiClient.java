package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;
import android.os.Handler;
import android.os.Looper;

import org.json.JSONArray;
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
import java.util.Map;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * 原生 REST API 客户端：GET/POST/PATCH/DELETE、Bearer token、统一 JSON envelope。
 * 所有回调在主线程执行，便于直接更新 View。
 */
public class ApiClient {
    public interface JsonCallback {
        void onSuccess(JSONObject data);
        void onError(String message);
    }

    public interface ArrayCallback {
        void onSuccess(JSONArray data);
        void onError(String message);
    }

    private static final ExecutorService EXECUTOR = Executors.newFixedThreadPool(4);
    private static final Handler MAIN = new Handler(Looper.getMainLooper());
    private final Context appContext;
    private final String baseUrl;
    private String token;
    private int readTimeoutMs = 90000;
    /** 刷新串行化：多个请求同时 401 时只刷新一次，避免 refresh_token 轮换被并发消费。 */
    private static final Object REFRESH_LOCK = new Object();
    private static volatile String cachedToken;

    public ApiClient(Context context) {
        this(context, null);
    }

    public ApiClient(Context context, String overrideToken) {
        this.appContext = context.getApplicationContext();
        SessionStore store = new SessionStore(appContext);
        this.baseUrl = store.server().replaceAll("/+$", "");
        String stored = store.token();
        String cached = cachedToken;
        this.token = overrideToken != null ? overrideToken
                : (cached != null && !cached.isEmpty() ? cached : stored);
    }

    /** 首检等长耗时分析请求，允许服务端处理 5 分钟。 */
    public ApiClient longTimeout(int timeoutMs) {
        this.readTimeoutMs = Math.max(10000, timeoutMs);
        return this;
    }

    public void get(String path, JsonCallback callback) {
        request("GET", path, null, callback, null);
    }

    public void getArray(String path, ArrayCallback callback) {
        request("GET", path, null, null, callback);
    }

    public void post(String path, JSONObject body, JsonCallback callback) {
        request("POST", path, body, callback, null);
    }

    public void patch(String path, JSONObject body, JsonCallback callback) {
        request("PATCH", path, body, callback, null);
    }

    public void put(String path, JSONObject body, JsonCallback callback) {
        request("PUT", path, body, callback, null);
    }

    public void delete(String path, JsonCallback callback) {
        request("DELETE", path, null, callback, null);
    }

    /** 带自定义 header 的 POST（设备侧上报用 X-Device-Token，无登录态）。 */
    public void postWithHeaders(String path, JSONObject body, Map<String, String> headers, JsonCallback callback) {
        executeWithHeaders(baseUrl, "POST", path, body, headers, callback, null, 0);
    }

    /** 无登录态请求 + 自定义 header（例如 pairing_code 换 ingest_token）。 */
    public static void requestWithHeaders(Context context, String method, String path, JSONObject body,
                                          Map<String, String> headers, JsonCallback callback) {
        String base = new SessionStore(context).server().replaceAll("/+$", "");
        new ApiClient(context, "").executeWithHeaders(base, method, path, body, headers, callback, null, 0);
    }

    /** 登录等无需 token 的请求。 */
    public static void request(Context context, String method, String path, JSONObject body, JsonCallback callback) {
        String base = new SessionStore(context).server().replaceAll("/+$", "");
        new ApiClient(context, "").execute(base, method, path, body, callback);
    }

    private void request(String method, String path, JSONObject body, JsonCallback callback, ArrayCallback arrayCallback) {
        execute(baseUrl, method, path, body, callback, arrayCallback, 0);
    }

    private void execute(String base, String method, String path, JSONObject body, JsonCallback callback) {
        execute(base, method, path, body, callback, null);
    }

    private void execute(String base, String method, String path, JSONObject body,
                         JsonCallback callback, ArrayCallback arrayCallback) {
        execute(base, method, path, body, callback, arrayCallback, 0);
    }

    private void execute(String base, String method, String path, JSONObject body,
                         JsonCallback callback, ArrayCallback arrayCallback, int attempt) {
        executeWithHeaders(base, method, path, body, null, callback, arrayCallback, attempt);
    }

    private void executeWithHeaders(String base, String method, String path, JSONObject body,
                                    Map<String, String> headers, JsonCallback callback,
                                    ArrayCallback arrayCallback, int attempt) {
        EXECUTOR.execute(() -> {
            HttpURLConnection conn = null;
            try {
                URL url = new URL(base + path);
                conn = (HttpURLConnection) url.openConnection();
                conn.setRequestMethod(method);
                conn.setConnectTimeout(15000);
                conn.setReadTimeout(readTimeoutMs);
                conn.setRequestProperty("Accept", "application/json");
                if (token != null && !token.isEmpty()) {
                    conn.setRequestProperty("Authorization", "Bearer " + token);
                }
                if (headers != null) {
                    for (Map.Entry<String, String> header : headers.entrySet()) {
                        if (header.getKey() != null && header.getValue() != null) {
                            conn.setRequestProperty(header.getKey(), header.getValue());
                        }
                    }
                }
                if (body != null) {
                    conn.setRequestProperty("Content-Type", "application/json; charset=utf-8");
                    conn.setDoOutput(true);
                    try (OutputStream os = conn.getOutputStream()) {
                        os.write(body.toString().getBytes(StandardCharsets.UTF_8));
                    }
                }
                int code = conn.getResponseCode();
                InputStream stream = code >= 200 && code < 300 ? conn.getInputStream() : conn.getErrorStream();
                String text = readAll(stream);
                if (code == 401 && attempt == 0) {
                    String refreshed = "";
                    synchronized (REFRESH_LOCK) {
                        // 同一时刻只允许一个请求刷新；其他请求直接复用已刷新的 token。
                        String storedToken = new SessionStore(appContext).token();
                        if (storedToken != null && !storedToken.isEmpty() && !storedToken.equals(token)) {
                            refreshed = storedToken;
                        } else {
                            refreshed = refreshAccessToken(appContext, base);
                        }
                        if (refreshed != null && !refreshed.isEmpty()) {
                            cachedToken = refreshed;
                            token = refreshed;
                        }
                    }
                    if (refreshed != null && !refreshed.isEmpty()) {
                        new ApiClient(appContext, refreshed).executeWithHeaders(
                                base, method, path, body, headers, callback, arrayCallback, attempt + 1);
                        return;
                    }
                }
                if (code < 200 || code >= 300) {
                    throw new IOException(readError(code, text));
                }
                Object data = unwrap(text);
                MAIN.post(() -> {
                    try {
                        if (arrayCallback != null) {
                            JSONArray array = data instanceof JSONArray
                                    ? (JSONArray) data
                                    : (data instanceof JSONObject
                                    ? ((JSONObject) data).optJSONArray("items")
                                    : new JSONArray());
                            arrayCallback.onSuccess(array == null ? new JSONArray() : array);
                        } else if (callback != null) {
                            JSONObject object = data instanceof JSONObject ? (JSONObject) data : new JSONObject();
                            callback.onSuccess(object);
                        }
                    } catch (Exception e) {
                        if (callback != null) callback.onError("数据格式异常");
                    }
                });
            } catch (Exception e) {
                String raw = e.getMessage() == null ? "" : e.getMessage();
                String message;
                if (e instanceof java.net.UnknownHostException
                        || e instanceof java.net.ConnectException
                        || e instanceof java.net.SocketTimeoutException
                        || e instanceof javax.net.ssl.SSLException
                        || raw.contains("Unable to resolve host")
                        || raw.contains("Failed to connect")
                        || raw.contains("timeout")) {
                    // 网络类异常不把 Java/OkHttp 英文原文暴露给用户。
                    message = appContext.getString(R.string.net_error_retry);
                } else if (raw.isEmpty()) {
                    message = appContext.getString(R.string.net_error_retry);
                } else {
                    message = raw;
                }
                String finalMessage = message;
                MAIN.post(() -> {
                    if (arrayCallback != null) arrayCallback.onError(finalMessage);
                    else if (callback != null) callback.onError(finalMessage);
                });
            } finally {
                if (conn != null) conn.disconnect();
            }
        });
    }

    /** 用 refresh_token 换新 access_token；失败返回空串，由页面提示重新登录。 */
    static String refreshAccessToken(Context context, String base) {
        SessionStore store = new SessionStore(context);
        String refresh = store.refreshToken();
        if (refresh == null || refresh.trim().isEmpty()) return "";
        HttpURLConnection conn = null;
        try {
            java.net.URL url = new java.net.URL(base + "/api/v1/users/refresh");
            conn = (HttpURLConnection) url.openConnection();
            conn.setRequestMethod("POST");
            conn.setConnectTimeout(15000);
            conn.setReadTimeout(20000);
            conn.setDoOutput(true);
            conn.setRequestProperty("Content-Type", "application/json; charset=utf-8");
            org.json.JSONObject body = new org.json.JSONObject();
            body.put("refresh_token", refresh.trim());
            try (OutputStream os = conn.getOutputStream()) {
                os.write(body.toString().getBytes(StandardCharsets.UTF_8));
            }
            if (conn.getResponseCode() < 200 || conn.getResponseCode() >= 300) return "";
            Object parsed = unwrap(readAll(conn.getInputStream()));
            if (!(parsed instanceof org.json.JSONObject)) return "";
            org.json.JSONObject data = (org.json.JSONObject) parsed;
            String access = data.optString("access_token", "");
            String nextRefresh = data.optString("refresh_token", "");
            if (access.isEmpty()) return "";
            store.saveRefreshToken(nextRefresh.isEmpty() ? refresh : nextRefresh);
            store.save(store.server(), store.email(), access, store.displayName());
            cachedToken = access;
            return access;
        } catch (Exception ignored) {
            return "";
        } finally {
            if (conn != null) conn.disconnect();
        }
    }

    private static Object unwrap(String text) throws Exception {
        if (text == null || text.trim().isEmpty()) return new JSONObject();
        String trimmed = text.trim();
        if (trimmed.startsWith("[")) return new JSONArray(trimmed);
        JSONObject envelope = new JSONObject(trimmed);
        Object data = envelope.opt("Data");
        if (data == null) data = envelope.opt("data");
        if (data == null) return envelope;
        if (data instanceof JSONObject) return data;
        if (data instanceof JSONArray) return data;
        return new JSONObject().put("value", data);
    }

    private static String readError(int code, String text) {
        try {
            JSONObject obj = new JSONObject(text);
            String message = obj.optString("message", obj.optString("Message", ""));
            if (!message.isEmpty()) return "HTTP " + code + ": " + message;
        } catch (Exception ignored) {
        }
        return "HTTP " + code;
    }

    private static String readAll(InputStream stream) throws IOException {
        if (stream == null) return "";
        BufferedReader reader = new BufferedReader(new InputStreamReader(stream, StandardCharsets.UTF_8));
        StringBuilder builder = new StringBuilder();
        String line;
        while ((line = reader.readLine()) != null) builder.append(line);
        return builder.toString();
    }
}
