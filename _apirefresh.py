import io

p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\ApiClient.java'
s = io.open(p, encoding='utf-8').read()

# imports
s = s.replace(
    'import android.content.Context;\nimport android.os.Handler;',
    'import android.content.Context;\nimport android.content.SharedPreferences;\nimport android.os.Handler;',
    1,
)

# fields / constructor
s = s.replace(
    '''    private final String baseUrl;
    private final String token;

    public ApiClient(Context context) {
        this(context, null);
    }

    public ApiClient(Context context, String overrideToken) {
        SessionStore store = new SessionStore(context);
        this.baseUrl = store.server().replaceAll("/+$", "");
        this.token = overrideToken != null ? overrideToken : store.token();
    }''',
    '''    private final Context appContext;
    private final String baseUrl;
    private final String token;

    public ApiClient(Context context) {
        this(context, null);
    }

    public ApiClient(Context context, String overrideToken) {
        this.appContext = context.getApplicationContext();
        SessionStore store = new SessionStore(appContext);
        this.baseUrl = store.server().replaceAll("/+$", "");
        this.token = overrideToken != null ? overrideToken : store.token();
    }''',
    1,
)

# add attempt overload
s = s.replace(
    '''    private void request(String method, String path, JSONObject body, JsonCallback callback, ArrayCallback arrayCallback) {
        execute(baseUrl, method, path, body, callback, arrayCallback);
    }''',
    '''    private void request(String method, String path, JSONObject body, JsonCallback callback, ArrayCallback arrayCallback) {
        execute(baseUrl, method, path, body, callback, arrayCallback, 0);
    }''',
    1,
)

s = s.replace(
    '''    private void execute(String base, String method, String path, JSONObject body,
                         JsonCallback callback, ArrayCallback arrayCallback) {''',
    '''    private void execute(String base, String method, String path, JSONObject body,
                         JsonCallback callback, ArrayCallback arrayCallback) {
        execute(base, method, path, body, callback, arrayCallback, 0);
    }

    private void execute(String base, String method, String path, JSONObject body,
                         JsonCallback callback, ArrayCallback arrayCallback, int attempt) {''',
    1,
)

# 401 refresh retry before throwing
s = s.replace(
    '''                if (code < 200 || code >= 300) {
                    throw new IOException(readError(code, text));
                }''',
    '''                if (code == 401 && attempt == 0) {
                    String refreshed = refreshAccessToken(appContext, base);
                    if (!refreshed.isEmpty()) {
                        new ApiClient(appContext, refreshed).execute(
                                base, method, path, body, callback, arrayCallback, attempt + 1);
                        return;
                    }
                }
                if (code < 200 || code >= 300) {
                    throw new IOException(readError(code, text));
                }''',
    1,
)

# add refresh helper before unwrap
s = s.replace(
    '''    private static Object unwrap(String text) throws Exception {''',
    '''    /** 用 refresh_token 换新 access_token；失败返回空串，由页面提示重新登录。 */
    private static String refreshAccessToken(Context context, String base) {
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
            return access;
        } catch (Exception ignored) {
            return "";
        } finally {
            if (conn != null) conn.disconnect();
        }
    }

    private static Object unwrap(String text) throws Exception {''',
    1,
)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('api refresh')
