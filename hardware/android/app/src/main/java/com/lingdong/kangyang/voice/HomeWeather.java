package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.graphics.drawable.GradientDrawable;
import android.location.Address;
import android.location.Geocoder;
import android.location.Location;
import android.location.LocationListener;
import android.location.LocationManager;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import android.view.View;
import android.widget.FrameLayout;
import android.widget.TextView;

import androidx.core.content.ContextCompat;

import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.util.Calendar;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;

/**
 * 首页天气卡：当前城市 + 体感温度 + 天气描述 + 个性化穿衣建议。
 *
 * <p>数据来源（均无需 API Key）：
 * <ol>
 *   <li>城市：用户档案常居城市 → IP 定位（pconline，GBK）→ 上次缓存；</li>
 *   <li>天气：Open-Meteo forecast（当前温度/体感/湿度/风/降水 + 今日最高最低）；</li>
 *   <li>空气：Open-Meteo air-quality（PM2.5/欧洲 AQI，失败不影响天气卡）。</li>
 * </ol></p>
 *
 * <p>刷新节奏：每天 06:00 后第一次取数（用户要求"每天早上 6 点自动更新"）；
 * 其余时间显示缓存，失败保留旧数据并在 10 分钟后重试。后台由 HealthMonitorService tick 触发，
 * 首页 onResume 也会检查一次。</p>
 */
public final class HomeWeather {
    private static final String TAG = "HomeWeather";
    private static final String PREFS = "home_weather";
    private static final String KEY_SNAPSHOT = "snapshot";
    private static final String KEY_CITY = "city";
    private static final String KEY_LAT = "lat";
    private static final String KEY_LON = "lon";
    private static final String KEY_CITY_AT = "city_at";
    private static final String KEY_LAST_ATTEMPT = "last_attempt";

    /** 城市（IP/档案）每天跟随天气刷新一次，避免频繁请求。 */
    private static final long CITY_TTL_MS = 24 * 60 * 60 * 1000L;
    /** 同一轮失败后的重试间隔。 */
    private static final long RETRY_MS = 10 * 60 * 1000L;
    /** 健康档案缓存，用于个性化穿衣提示。 */
    private static final long HEALTH_TTL_MS = 30 * 60 * 1000L;
    private static final int CONNECT_TIMEOUT_MS = 8000;
    private static final int READ_TIMEOUT_MS = 10000;

    private static final Handler MAIN = new Handler(Looper.getMainLooper());
    private static final ExecutorService EXECUTOR = Executors.newFixedThreadPool(2);
    private static volatile boolean refreshing;
    private static volatile boolean healthLoading;
    private static HealthContext cachedHealth;
    private static long cachedHealthAt;
    private static String cachedHealthMember;

    /** 天气快照（展示所需最小字段集合）。 */
    public static final class Snapshot {
        public String city = "";
        public double temperature;
        public double apparent;
        public double humidity;
        public double windKph;
        public double precipitation;
        public double rainProbability;
        public double tempMax;
        public double tempMin;
        public int weatherCode;
        public double pm25 = -1;
        public double aqi = -1;
        public long fetchedAt;

        public double feelsLike() {
            if (Double.isNaN(apparent) || apparent == 0) return temperature;
            return apparent;
        }
    }

    private HomeWeather() {
    }

    /** 时段：清晨 5–8、上午 9–11、午间 12–13、午后 14–17、傍晚 18–20、夜间 21–4。 */
    public static int currentPeriod() {
        int hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY);
        if (hour >= 5 && hour < 9) return WeatherSceneView.PERIOD_DAWN;
        if (hour >= 9 && hour < 12) return WeatherSceneView.PERIOD_MORNING;
        if (hour >= 12 && hour < 14) return WeatherSceneView.PERIOD_NOON;
        if (hour >= 14 && hour < 18) return WeatherSceneView.PERIOD_AFTERNOON;
        if (hour >= 18 && hour < 21) return WeatherSceneView.PERIOD_DUSK;
        return WeatherSceneView.PERIOD_NIGHT;
    }

    /** 时段变化时重绘（首页 15 秒 ticker 调用），不改缓存/不重复请求。 */
    public static boolean refreshPeriod(Context context, View root) {
        if (context == null || root == null) return false;
        FrameLayout panel = root.findViewById(R.id.weatherPanel);
        if (panel == null) return false;
        int period = currentPeriod();
        if (panel.getTag() instanceof Integer && ((Integer) panel.getTag()) == period) return false;
        Snapshot snapshot = loadSnapshot(context.getApplicationContext());
        if (snapshot == null) {
            if (root.findViewById(R.id.cardHomeWeather) != null
                    && root.findViewById(R.id.cardHomeWeather).getVisibility() == View.VISIBLE) {
                renderLoading(context.getApplicationContext(), root);
            }
        } else {
            render(context.getApplicationContext(), root, snapshot);
        }
        return true;
    }

    private static final class Theme {
        final int bgStart;
        final int bgEnd;
        final int ink;
        final int sub;
        final int muted;
        final int accent;
        final int scene;

        Theme(int bgStart, int bgEnd, int ink, int sub, int muted, int accent, int scene) {
            this.bgStart = bgStart;
            this.bgEnd = bgEnd;
            this.ink = ink;
            this.sub = sub;
            this.muted = muted;
            this.accent = accent;
            this.scene = scene;
        }
    }

    private static Theme theme(int period) {
        switch (period) {
            case WeatherSceneView.PERIOD_DAWN:
                return new Theme(0xFFFFF3E6, 0xFFFFE0C2, 0xFF3A2A1E, 0xFF7A5A44,
                        0xFFA5846A, 0xFFC96A32, 0xFFF2A24A);
            case WeatherSceneView.PERIOD_NOON:
                return new Theme(0xFFFFF9E6, 0xFFFFEDC2, 0xFF3A2E12, 0xFF7A6335,
                        0xFFA38C5A, 0xFFD08A00, 0xFFFFC247);
            case WeatherSceneView.PERIOD_AFTERNOON:
                return new Theme(0xFFEAF7F2, 0xFFD6EFE5, 0xFF163A32, 0xFF4C6F63,
                        0xFF87A398, 0xFF1F8A70, 0xFFF2B544);
            case WeatherSceneView.PERIOD_DUSK:
                return new Theme(0xFFFFF0E8, 0xFFF3D6E6, 0xFF3A2230, 0xFF7A4A60,
                        0xFFA77C8E, 0xFFC24B7A, 0xFFE8845E);
            case WeatherSceneView.PERIOD_NIGHT:
                return new Theme(0xFF1F2747, 0xFF342C57, 0xFFF7F4FF, 0xFFC9C2E6,
                        0xFF9F98C0, 0xFFB9A6FF, 0xFFF5E8C8);
            case WeatherSceneView.PERIOD_MORNING:
            default:
                return new Theme(0xFFEAF6FF, 0xFFD6ECFF, 0xFF16324A, 0xFF4F6B82,
                        0xFF8296A8, 0xFF2D7DD2, 0xFFF6B23E);
        }
    }

    private static String periodLabel(Context context, int period) {
        switch (period) {
            case WeatherSceneView.PERIOD_DAWN:
                return UiTranslator.tr(context, "清晨");
            case WeatherSceneView.PERIOD_NOON:
                return UiTranslator.tr(context, "午间");
            case WeatherSceneView.PERIOD_AFTERNOON:
                return UiTranslator.tr(context, "午后");
            case WeatherSceneView.PERIOD_DUSK:
                return UiTranslator.tr(context, "傍晚");
            case WeatherSceneView.PERIOD_NIGHT:
                return UiTranslator.tr(context, "夜间");
            case WeatherSceneView.PERIOD_MORNING:
            default:
                return UiTranslator.tr(context, "上午");
        }
    }

    private static String periodLine(Context context, int period) {
        switch (period) {
            case WeatherSceneView.PERIOD_DAWN:
                return UiTranslator.tr(context, "清晨先看天气，再安排今天第一件事。");
            case WeatherSceneView.PERIOD_NOON:
                return UiTranslator.tr(context, "午间注意补水，饭后慢走十分钟。");
            case WeatherSceneView.PERIOD_AFTERNOON:
                return UiTranslator.tr(context, "午后容易犯困，起身活动一下，别久坐。");
            case WeatherSceneView.PERIOD_DUSK:
                return UiTranslator.tr(context, "傍晚温差开始变大，出门带件薄外套。");
            case WeatherSceneView.PERIOD_NIGHT:
                return UiTranslator.tr(context, "夜间关好窗，睡前少看屏幕。");
            case WeatherSceneView.PERIOD_MORNING:
            default:
                return UiTranslator.tr(context, "上午精力好，把要紧的事先做。");
        }
    }

    private static void applyTheme(Context context, View root, int period, int weatherCode) {
        Theme t = theme(period);
        FrameLayout panel = root.findViewById(R.id.weatherPanel);
        if (panel != null) {
            GradientDrawable bg = new GradientDrawable(
                    GradientDrawable.Orientation.TL_BR, new int[]{t.bgStart, t.bgEnd});
            bg.setCornerRadius(dp(context, 24));
            panel.setBackground(bg);
            panel.setTag(period);
        }
        MaterialCardView card = root.findViewById(R.id.cardHomeWeather);
        if (card != null) {
            card.setCardBackgroundColor(Color.TRANSPARENT);
            card.setStrokeWidth(0);
        }
        tint(root, R.id.tvWeatherEyebrow, t.accent);
        tint(root, R.id.tvWeatherCity, t.ink);
        tint(root, R.id.tvWeatherDesc, t.sub);
        tint(root, R.id.tvWeatherMeta, t.muted);
        tint(root, R.id.tvWeatherTemp, t.ink);
        tint(root, R.id.tvWeatherRhythm, t.sub);
        tint(root, R.id.tvWeatherDress, t.ink);
        tint(root, R.id.tvWeatherPersonal, t.accent);
        tint(root, R.id.tvWeatherUpdated, t.muted);
        View divider = root.findViewById(R.id.weatherDivider);
        if (divider != null) divider.setBackgroundColor(period == WeatherSceneView.PERIOD_NIGHT
                ? 0x22FFFFFF : 0x18000000);
        WeatherSceneView scene = root.findViewById(R.id.weatherScene);
        if (scene != null) {
            scene.setWeather(weatherCode, period, t.scene, t.bgStart);
        }
        setText(root, R.id.tvWeatherEyebrow,
                periodLabel(context, period) + " · " + UiTranslator.tr(context, "天气与穿衣"), true);
        TextView rhythm = root.findViewById(R.id.tvWeatherRhythm);
        if (rhythm != null) rhythm.setText(periodLine(context, period));
    }

    private static void tint(View root, int id, int color) {
        TextView view = root.findViewById(id);
        if (view != null) view.setTextColor(color);
    }

    private static int dp(Context context, int value) {
        return Math.round(value * context.getResources().getDisplayMetrics().density);
    }

    /** 语音问天气：只读本地缓存，答案与首页展示同源，避免大模型答非所问。 */
    public static String voiceSummary(Context context) {
        Snapshot s = context == null ? null : loadSnapshot(context.getApplicationContext());
        if (s == null || s.fetchedAt <= 0) {
            return "今天天气还没获取到，稍后再问我一次。";
        }
        StringBuilder sb = new StringBuilder("今天");
        if (s.city != null && !s.city.isEmpty()) sb.append(s.city);
        sb.append("现在").append(Math.round(s.temperature)).append("度");
        if (Math.abs(s.apparent - s.temperature) >= 2) {
            sb.append("，体感").append(Math.round(s.apparent)).append("度");
        }
        if (s.tempMax > s.tempMin) {
            sb.append("，最高").append(Math.round(s.tempMax)).append("度、最低").append(Math.round(s.tempMin)).append("度");
        }
        if (s.rainProbability >= 40 || s.precipitation > 0) sb.append("，可能有雨");
        String air = airLabel(context, s.aqi, s.pm25);
        if (!air.isEmpty()) sb.append("，空气质量").append(air);
        WeatherAdvice.Advice advice = WeatherAdvice.build(context, s, currentHealth());
        if (!advice.dress.isEmpty()) {
            String dress = advice.dress.trim();
            while (dress.endsWith("。") || dress.endsWith("，")) {
                dress = dress.substring(0, dress.length() - 1);
            }
            if (!dress.isEmpty()) sb.append(" ").append(dress);
        }
        String result = sb.toString();
        while (result.contains("。。")) result = result.replace("。。", "。");
        return result.endsWith("。") ? result : result + "。";
    }

    private static String aqiLabel(double aqi) {
        if (aqi <= 50) return "优";
        if (aqi <= 100) return "良";
        if (aqi <= 150) return "轻度污染";
        if (aqi <= 200) return "中度污染";
        return "重度污染";
    }

    /** 首页每次显示时调用：先渲染缓存，再按当前定位刷新（城市/天气跟随人走）。 */
    public static void bind(Context context, View root) {
        if (context == null || root == null) return;
        Context app = context.getApplicationContext();
        Snapshot cached = loadSnapshot(app);
        if (cached != null) {
            render(app, root, cached);
            refreshIfDue(app, root, true);
            return;
        }
        // 没有缓存：先显示“正在获取”；强制刷新一次，定位城市变化时立即纠正。
        boolean started = refreshIfDue(app, root, true);
        if (started) {
            renderLoading(app, root);
        } else {
            renderUnavailable(app, root);
        }
    }

    /**
     * 每天 06:00 后第一次调用会刷新；force=true 忽略缓存与重试间隔（调试/手动刷新用）。
     * root 为空表示后台刷新（如 HealthMonitorService），只更新缓存不渲染。
     *
     * @return true 表示本次已启动刷新。
     */
    public static boolean refreshIfDue(Context context, View root, boolean force) {
        if (context == null) return false;
        final Context app = context.getApplicationContext();
        long now = System.currentTimeMillis();
        if (refreshing) return false;
        SharedPreferences prefs = prefs(app);
        long lastAttempt = prefs.getLong(KEY_LAST_ATTEMPT, 0L);
        if (!force && lastAttempt > 0 && now - lastAttempt < RETRY_MS) return false;
        if (!force && !isStale(app, now)) return false;
        refreshing = true;
        prefs.edit().putLong(KEY_LAST_ATTEMPT, now).apply();
        final View target = root;
        EXECUTOR.execute(() -> {
            Snapshot snapshot = null;
            try {
                snapshot = fetch(app);
            } catch (Throwable e) {
                Log.w(TAG, "weather refresh failed: " + e.getMessage());
            } finally {
                refreshing = false;
            }
            if (snapshot == null) {
                MAIN.post(() -> {
                    if (target != null && target.isAttachedToWindow()
                            && loadSnapshot(app) == null) {
                        renderUnavailable(app, target);
                    }
                });
                return;
            }
            saveSnapshot(app, snapshot);
            final Snapshot result = snapshot;
            MAIN.post(() -> {
                if (target != null && target.isAttachedToWindow()) {
                    render(app, target, result);
                }
            });
            Log.i(TAG, "weather updated city=" + result.city
                    + " temp=" + Math.round(result.temperature)
                    + " feels=" + Math.round(result.feelsLike())
                    + " code=" + result.weatherCode + " aqi=" + result.aqi);
        });
        return true;
    }

    // ------------------------------------------------------------------
    // 缓存与判定
    // ------------------------------------------------------------------

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext().getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }

    private static boolean isStale(Context context, long now) {
        Snapshot snapshot = loadSnapshot(context);
        if (snapshot == null || snapshot.fetchedAt <= 0) return true;
        long six = sixAmToday(now);
        long boundary = now >= six ? six : six - 24 * 60 * 60 * 1000L;
        return snapshot.fetchedAt < boundary;
    }

    /** 今天 06:00 的本地时间戳（毫秒）。 */
    static long sixAmToday(long now) {
        Calendar cal = Calendar.getInstance();
        cal.setTimeInMillis(now);
        cal.set(Calendar.HOUR_OF_DAY, 6);
        cal.set(Calendar.MINUTE, 0);
        cal.set(Calendar.SECOND, 0);
        cal.set(Calendar.MILLISECOND, 0);
        return cal.getTimeInMillis();
    }

    private static Snapshot loadSnapshot(Context context) {
        try {
            String raw = prefs(context).getString(KEY_SNAPSHOT, "");
            if (raw == null || raw.isEmpty()) return null;
            JSONObject json = new JSONObject(raw);
            Snapshot s = new Snapshot();
            s.city = json.optString("city", "");
            s.temperature = json.optDouble("temperature", 0);
            s.apparent = json.optDouble("apparent", s.temperature);
            s.humidity = json.optDouble("humidity", -1);
            s.windKph = json.optDouble("wind", -1);
            s.precipitation = json.optDouble("precipitation", 0);
            s.rainProbability = json.optDouble("rain_probability", -1);
            s.tempMax = json.optDouble("temp_max", s.temperature);
            s.tempMin = json.optDouble("temp_min", s.temperature);
            s.weatherCode = json.optInt("code", 2);
            s.pm25 = json.optDouble("pm25", -1);
            s.aqi = json.optDouble("aqi", -1);
            s.fetchedAt = json.optLong("at", 0);
            if (s.city.isEmpty() || s.fetchedAt <= 0) return null;
            return s;
        } catch (Throwable e) {
            return null;
        }
    }

    private static void saveSnapshot(Context context, Snapshot s) {
        try {
            JSONObject json = new JSONObject();
            json.put("city", s.city);
            json.put("temperature", s.temperature);
            json.put("apparent", s.apparent);
            json.put("humidity", s.humidity);
            json.put("wind", s.windKph);
            json.put("precipitation", s.precipitation);
            json.put("rain_probability", s.rainProbability);
            json.put("temp_max", s.tempMax);
            json.put("temp_min", s.tempMin);
            json.put("code", s.weatherCode);
            json.put("pm25", s.pm25);
            json.put("aqi", s.aqi);
            json.put("at", s.fetchedAt);
            prefs(context).edit().putString(KEY_SNAPSHOT, json.toString()).apply();
        } catch (Throwable e) {
            Log.w(TAG, "save snapshot failed: " + e.getMessage());
        }
    }

    // ------------------------------------------------------------------
    // 取数
    // ------------------------------------------------------------------

    private static Snapshot fetch(Context app) throws Exception {
        SharedPreferences prefs = prefs(app);
        String city = prefs.getString(KEY_CITY, "");
        double lat = parseDouble(prefs.getString(KEY_LAT, "0"), 0);
        double lon = parseDouble(prefs.getString(KEY_LON, "0"), 0);
        long cityAt = prefs.getLong(KEY_CITY_AT, 0L);

        // 天气按“手机当前所在地”显示：设备定位优先，IP 兜底；
        // 档案常居城市可能仍是老家（如东莞），不能覆盖当前所在的中山。
        String currentCity = deviceCity(app);
        boolean locationChanged = !currentCity.isEmpty() && !currentCity.equals(city);
        if (locationChanged) {
            city = currentCity;
            lat = 0;
            lon = 0;
        }
        boolean needCity = locationChanged || city.isEmpty() || lat == 0 || lon == 0
                || System.currentTimeMillis() - cityAt > CITY_TTL_MS;
        if (needCity) {
            String resolved = resolveCityName(app);
            if (!resolved.isEmpty()) {
                if (!resolved.equals(city) || lat == 0 || lon == 0) {
                    double[] geo = geocode(app, resolved);
                    if (geo != null) {
                        lat = geo[0];
                        lon = geo[1];
                    }
                }
                if (lat != 0 && lon != 0) {
                    city = resolved;
                    prefs.edit().putString(KEY_CITY, city)
                            .putString(KEY_LAT, String.valueOf(lat))
                            .putString(KEY_LON, String.valueOf(lon))
                            .putLong(KEY_CITY_AT, System.currentTimeMillis()).apply();
                }
            }
        }
        if (city.isEmpty() || lat == 0 || lon == 0) {
            Log.i(TAG, "no city/coordinate, skip weather");
            return null;
        }

        String url = "https://api.open-meteo.com/v1/forecast?latitude=" + lat
                + "&longitude=" + lon
                + "&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m,precipitation"
                + "&daily=temperature_2m_max,temperature_2m_min,precipitation_probability_max,weather_code"
                + "&timezone=auto&forecast_days=2";
        JSONObject data = httpGetJson(url);
        JSONObject current = data.optJSONObject("current");
        if (current == null) {
            Log.w(TAG, "weather response missing current");
            return null;
        }
        Snapshot s = new Snapshot();
        s.city = city;
        s.temperature = current.optDouble("temperature_2m", 0);
        s.apparent = current.optDouble("apparent_temperature", s.temperature);
        s.humidity = current.optDouble("relative_humidity_2m", -1);
        s.windKph = current.optDouble("wind_speed_10m", -1);
        s.precipitation = current.optDouble("precipitation", 0);
        s.weatherCode = current.optInt("weather_code", 2);
        JSONObject daily = data.optJSONObject("daily");
        if (daily != null) {
            s.tempMax = firstDouble(daily.optJSONArray("temperature_2m_max"), s.temperature);
            s.tempMin = firstDouble(daily.optJSONArray("temperature_2m_min"), s.temperature);
            s.rainProbability = firstDouble(daily.optJSONArray("precipitation_probability_max"), -1);
        } else {
            s.tempMax = s.temperature;
            s.tempMin = s.temperature;
        }
        s.fetchedAt = System.currentTimeMillis();

        // 空气质量是可选增强：失败时只显示天气与穿衣，不影响主卡片。
        try {
            String airUrl = "https://air-quality-api.open-meteo.com/v1/air-quality?latitude=" + lat
                    + "&longitude=" + lon + "&current=pm2_5,european_aqi&timezone=auto";
            JSONObject air = httpGetJson(airUrl, 4000);
            JSONObject airCurrent = air.optJSONObject("current");
            if (airCurrent != null) {
                s.pm25 = airCurrent.optDouble("pm2_5", -1);
                s.aqi = airCurrent.optDouble("european_aqi", -1);
            }
        } catch (Throwable e) {
            Log.i(TAG, "air quality unavailable: " + e.getMessage());
        }
        return s;
    }

    /**
     * 城市解析：手机当前定位（真实现场，最高优先）→ IP 定位 → 上次缓存。
     * 档案常居城市不参与天气；用户可能在中山，而档案仍写东莞。
     */
    private static String resolveCityName(Context app) {
        String deviceCity = deviceCity(app);
        if (!deviceCity.isEmpty()) {
            Log.i(TAG, "city from device=" + deviceCity);
            return deviceCity;
        }
        try {
            String text = httpGetText("https://whois.pconline.com.cn/ipJson.jsp?json=true");
            JSONObject ip = new JSONObject(text.trim());
            String city = cleanCity(ip.optString("city", ""));
            if (!city.isEmpty()) {
                Log.i(TAG, "city from ip=" + city);
                return city;
            }
        } catch (Throwable e) {
            Log.i(TAG, "ip city unavailable: " + e.getMessage());
        }
        String cached = prefs(app).getString(KEY_CITY, "");
        return cached == null ? "" : cached;
    }

    /**
     * 手机当前城市：优先最近 30 分钟缓存，否则请求一次网络/GPS 单次定位；
     * 没有定位权限或定位服务关闭时返回空，让 IP 兜底。
     */
    private static String deviceCity(Context app) {
        if (ContextCompat.checkSelfPermission(app, android.Manifest.permission.ACCESS_COARSE_LOCATION)
                != PackageManager.PERMISSION_GRANTED) {
            return "";
        }
        LocationManager manager = (LocationManager) app.getSystemService(Context.LOCATION_SERVICE);
        if (manager == null) return "";
        Location best = null;
        try {
            for (String provider : new String[]{LocationManager.NETWORK_PROVIDER,
                    LocationManager.GPS_PROVIDER, LocationManager.PASSIVE_PROVIDER}) {
                if (!manager.isProviderEnabled(provider)) continue;
                Location location = manager.getLastKnownLocation(provider);
                if (location == null) continue;
                if (best == null || location.getTime() > best.getTime()) best = location;
            }
        } catch (Throwable ignored) {
        }
        if (best == null || System.currentTimeMillis() - best.getTime() > 30 * 60 * 1000L) {
            best = requestFreshLocation(manager, best);
        }
        if (best == null) return "";
        try {
            Geocoder geocoder = new Geocoder(app, Locale.getDefault());
            List<Address> addresses = geocoder.getFromLocation(best.getLatitude(), best.getLongitude(), 1);
            if (addresses == null || addresses.isEmpty()) return "";
            Address address = addresses.get(0);
            String city = cleanCity(address.getLocality());
            if (city.isEmpty()) city = cleanCity(address.getSubAdminArea());
            if (city.isEmpty()) city = cleanCity(address.getAdminArea());
            return city;
        } catch (Throwable e) {
            Log.i(TAG, "geocoder unavailable: " + e.getMessage());
            return "";
        }
    }

    private static Location requestFreshLocation(LocationManager manager, Location fallback) {
        final CountDownLatch latch = new CountDownLatch(1);
        final Location[] result = {fallback};
        LocationListener listener = new LocationListener() {
            @Override public void onLocationChanged(Location location) {
                if (location != null) result[0] = location;
                latch.countDown();
            }

            @Override public void onStatusChanged(String provider, int status, Bundle extras) {
            }

            @Override public void onProviderEnabled(String provider) {
            }

            @Override public void onProviderDisabled(String provider) {
            }
        };
        try {
            String provider = manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
                    ? LocationManager.NETWORK_PROVIDER : LocationManager.GPS_PROVIDER;
            manager.requestSingleUpdate(provider, listener, Looper.getMainLooper());
            latch.await(5, TimeUnit.SECONDS);
            manager.removeUpdates(listener);
        } catch (Throwable ignored) {
        }
        return result[0];
    }

    private static double[] geocode(Context app, String city) {
        // 先去掉"市/地区"后缀：Open-Meteo 对"中山市"会命中湛江下辖的同名村庄，
        // 对"中山"才返回地级市；再按 population 排序取最大，避免落到同名小地方。
        String[] candidates = {stripCitySuffix(city), city};
        for (String name : candidates) {
            if (name == null || name.isEmpty()) continue;
            try {
                String url = "https://geocoding-api.open-meteo.com/v1/search?name="
                        + URLEncoder.encode(name, "UTF-8")
                        + "&count=5&language=zh&format=json";
                JSONObject data = httpGetJson(url);
                JSONArray results = data.optJSONArray("results");
                if (results == null || results.length() == 0) continue;
                JSONObject best = null;
                double bestPopulation = -1;
                for (int i = 0; i < results.length(); i++) {
                    JSONObject item = results.optJSONObject(i);
                    if (item == null) continue;
                    double population = item.optDouble("population", 0);
                    if (best == null || population > bestPopulation) {
                        best = item;
                        bestPopulation = population;
                    }
                }
                if (best == null) continue;
                double lat = best.optDouble("latitude", 0);
                double lon = best.optDouble("longitude", 0);
                if (lat != 0 && lon != 0) {
                    Log.i(TAG, "geocode city=" + name + " -> " + lat + "," + lon
                            + " matched=" + best.optString("name", "")
                            + " admin=" + best.optString("admin2", ""));
                    return new double[]{lat, lon};
                }
            } catch (Throwable e) {
                Log.i(TAG, "geocode failed for " + name + ": " + e.getMessage());
            }
        }
        return null;
    }

    private static String cleanCity(String raw) {
        String city = raw == null ? "" : raw.trim();
        if (city.isEmpty() || "null".equalsIgnoreCase(city)) return "";
        // "广东省中山市" → "中山市"；"中山市" 原样保留（geocode 对中文城市名有效）。
        int province = city.indexOf('省');
        if (province >= 0 && province < city.length() - 1) {
            city = city.substring(province + 1);
        }
        int region = city.indexOf("自治区");
        if (region >= 0 && region < city.length() - 3) {
            city = city.substring(region + 3);
        }
        return city;
    }

    private static String stripCitySuffix(String city) {
        if (city == null) return "";
        String value = city.trim();
        while (value.endsWith("市") || value.endsWith("地区") || value.endsWith("盟")) {
            value = value.substring(0, value.length() - 1);
        }
        return value;
    }

    // ------------------------------------------------------------------
    // 渲染
    // ------------------------------------------------------------------

    private static void renderLoading(Context context, View root) {
        MaterialCardView card = root.findViewById(R.id.cardHomeWeather);
        if (card == null) return;
        card.setVisibility(View.VISIBLE);
        setText(root, R.id.tvWeatherEyebrow, UiTranslator.tr(context, "天气与穿衣"), true);
        setText(root, R.id.tvWeatherCity, "", true);
        setText(root, R.id.tvWeatherDesc, "", false);
        setText(root, R.id.tvWeatherTemp, "--", true);
        setText(root, R.id.tvWeatherMeta, UiTranslator.tr(context, "正在获取天气…"), false);
        setText(root, R.id.tvWeatherDress, "", false);
        setText(root, R.id.tvWeatherPersonal, "", false);
        View personal = root.findViewById(R.id.tvWeatherPersonal);
        if (personal != null) personal.setVisibility(View.GONE);
        View updated = root.findViewById(R.id.tvWeatherUpdated);
        if (updated != null) updated.setVisibility(View.GONE);
        applyTheme(context, root, currentPeriod(), 0);
        TextView rhythm = root.findViewById(R.id.tvWeatherRhythm);
        if (rhythm != null) rhythm.setText(UiTranslator.tr(context, "正在获取天气…"));
    }

    private static void renderUnavailable(Context context, View root) {
        MaterialCardView card = root.findViewById(R.id.cardHomeWeather);
        if (card != null) card.setVisibility(View.GONE);
    }

    private static void render(Context context, View root, Snapshot s) {
        MaterialCardView card = root.findViewById(R.id.cardHomeWeather);
        if (card == null || s == null) return;
        card.setVisibility(View.VISIBLE);
        setText(root, R.id.tvWeatherEyebrow, UiTranslator.tr(context, "天气与穿衣"), true);
        setText(root, R.id.tvWeatherCity, s.city, true);
        setText(root, R.id.tvWeatherDesc, description(context, s.weatherCode), false);
        setText(root, R.id.tvWeatherTemp, Math.round(s.temperature) + "°", true);
        setText(root, R.id.tvWeatherMeta, metaText(context, s), false);

        HealthContext health = currentHealth();
        WeatherAdvice.Advice advice = WeatherAdvice.build(context, s, health);
        setText(root, R.id.tvWeatherDress, advice.dress, false);
        TextView personal = root.findViewById(R.id.tvWeatherPersonal);
        if (personal != null) {
            if (advice.personal.isEmpty()) {
                personal.setVisibility(View.GONE);
            } else {
                personal.setVisibility(View.VISIBLE);
                personal.setText(advice.personal);
            }
        }
        TextView updated = root.findViewById(R.id.tvWeatherUpdated);
        if (updated != null) {
            updated.setVisibility(View.VISIBLE);
            updated.setText(String.format(Locale.CHINA,
                    UiTranslator.tr(context, "更新于 %1$s"),
                    WearableFreshness.format(s.fetchedAt)));
        }
        applyTheme(context, root, currentPeriod(), s.weatherCode);
        ensureHealth(context, root, s);
    }

    private static void setText(View root, int id, String text, boolean bold) {
        TextView view = root.findViewById(id);
        if (view == null) return;
        view.setVisibility(View.VISIBLE);
        view.setText(text == null ? "" : text);
    }

    private static String metaText(Context context, Snapshot s) {
        StringBuilder builder = new StringBuilder();
        builder.append(String.format(Locale.CHINA,
                UiTranslator.tr(context, "体感 %1$d°C"), Math.round(s.feelsLike())));
        builder.append(" · ").append(String.format(Locale.CHINA,
                UiTranslator.tr(context, "最高 %1$d° / 最低 %2$d°"),
                Math.round(s.tempMax), Math.round(s.tempMin)));
        String air = airLabel(context, s.aqi, s.pm25);
        if (!air.isEmpty()) {
            builder.append(" · ").append(String.format(Locale.CHINA,
                    UiTranslator.tr(context, "空气 %1$s"), air));
        }
        return builder.toString();
    }

    private static String description(Context context, int code) {
        String text;
        if (code == 0) text = "晴";
        else if (code == 1) text = "大致晴朗";
        else if (code == 2) text = "多云";
        else if (code == 3) text = "阴";
        else if (code == 45 || code == 48) text = "雾";
        else if (code >= 51 && code <= 57) text = "毛毛雨";
        else if (code >= 61 && code <= 67) text = "雨";
        else if (code >= 71 && code <= 77) text = "雪";
        else if (code >= 80 && code <= 82) text = "阵雨";
        else if (code >= 85 && code <= 86) text = "阵雪";
        else if (code == 95) text = "雷雨";
        else if (code == 96 || code == 99) text = "雷暴冰雹";
        else text = "多云";
        return UiTranslator.tr(context, text);
    }

    private static String airLabel(Context context, double aqi, double pm25) {
        int level;
        if (aqi >= 0) {
            if (aqi <= 20) level = 0;
            else if (aqi <= 40) level = 1;
            else if (aqi <= 60) level = 2;
            else level = 3;
        } else if (pm25 >= 0) {
            if (pm25 <= 15) level = 0;
            else if (pm25 <= 35) level = 1;
            else if (pm25 <= 75) level = 2;
            else level = 3;
        } else {
            return "";
        }
        String label;
        if (level == 0) label = "优";
        else if (level == 1) label = "良";
        else if (level == 2) label = "轻度污染";
        else label = "中重度污染";
        return UiTranslator.tr(context, label);
    }

    // ------------------------------------------------------------------
    // 健康档案（个性化穿衣提示）
    // ------------------------------------------------------------------

    private static HealthContext currentHealth() {
        if (cachedHealth == null) return HealthContext.empty();
        if (System.currentTimeMillis() - cachedHealthAt > HEALTH_TTL_MS) return HealthContext.empty();
        return cachedHealth;
    }

    /** 档案异步加载完成后重渲染一次穿衣提示；同成员 30 分钟内不重复请求。 */
    private static void ensureHealth(final Context app, final View root, final Snapshot snapshot) {
        final String memberId = new SessionStore(app).memberId();
        if (cachedHealth != null && System.currentTimeMillis() - cachedHealthAt < HEALTH_TTL_MS
                && (memberId == null || memberId.equals(cachedHealthMember))) {
            return;
        }
        if (healthLoading) return;
        healthLoading = true;
        HealthContext.load(app, ctx -> {
            cachedHealth = ctx;
            cachedHealthAt = System.currentTimeMillis();
            cachedHealthMember = memberId;
            healthLoading = false;
            if (root == null || !root.isAttachedToWindow() || snapshot == null) return;
            render(app, root, snapshot);
        });
    }

    // ------------------------------------------------------------------
    // HTTP（外部公开接口，不走 ApiClient 的 baseUrl/token）
    // ------------------------------------------------------------------

    private static JSONObject httpGetJson(String url) throws Exception {
        return httpGetJson(url, READ_TIMEOUT_MS);
    }

    private static JSONObject httpGetJson(String url, int readTimeoutMs) throws Exception {
        return new JSONObject(httpGetText(url, readTimeoutMs).trim());
    }

    private static JSONObject httpGetApiJson(Context app, String path) throws Exception {
        SessionStore session = new SessionStore(app);
        String base = session.server().replaceAll("/+$", "");
        HttpURLConnection conn = null;
        try {
            URL url = new URL(base + path);
            conn = (HttpURLConnection) url.openConnection();
            conn.setRequestMethod("GET");
            conn.setConnectTimeout(CONNECT_TIMEOUT_MS);
            conn.setReadTimeout(READ_TIMEOUT_MS);
            conn.setRequestProperty("Accept", "application/json");
            String token = session.token();
            if (token != null && !token.isEmpty()) {
                conn.setRequestProperty("Authorization", "Bearer " + token);
            }
            int code = conn.getResponseCode();
            if (code < 200 || code >= 300) throw new IOException("HTTP " + code);
            String text = readText(conn, "UTF-8");
            JSONObject envelope = new JSONObject(text.trim());
            Object data = envelope.opt("Data");
            if (data == null || data == JSONObject.NULL) data = envelope.opt("data");
            if (data instanceof JSONObject) return (JSONObject) data;
            return envelope;
        } finally {
            if (conn != null) conn.disconnect();
        }
    }

    private static String httpGetText(String url) throws Exception {
        return httpGetText(url, READ_TIMEOUT_MS);
    }

    private static String httpGetText(String url, int readTimeoutMs) throws Exception {
        HttpURLConnection conn = null;
        try {
            conn = (HttpURLConnection) new URL(url).openConnection();
            conn.setRequestMethod("GET");
            conn.setConnectTimeout(CONNECT_TIMEOUT_MS);
            conn.setReadTimeout(readTimeoutMs);
            conn.setRequestProperty("Accept", "application/json,text/plain,*/*");
            conn.setRequestProperty("User-Agent", "LingdongKangyang/1.0");
            int code = conn.getResponseCode();
            if (code < 200 || code >= 300) throw new IOException("HTTP " + code);
            String contentType = conn.getContentType();
            String charset = "UTF-8";
            if (contentType != null) {
                int idx = contentType.toLowerCase(Locale.US).indexOf("charset=");
                if (idx >= 0) charset = contentType.substring(idx + 8).trim();
            }
            return readText(conn, charset);
        } finally {
            if (conn != null) conn.disconnect();
        }
    }

    private static String readText(HttpURLConnection conn, String charset) throws IOException {
        InputStream stream = conn.getInputStream();
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        byte[] buffer = new byte[4096];
        int read;
        while ((read = stream.read(buffer)) != -1) out.write(buffer, 0, read);
        stream.close();
        byte[] bytes = out.toByteArray();
        String text;
        try {
            text = new String(bytes, charset);
        } catch (Exception e) {
            text = new String(bytes, StandardCharsets.UTF_8);
        }
        // pconline 返回 GBK；若声明/探测不一致，用替换字符兜底改按 GBK 解码。
        if (text.contains("\uFFFD")) {
            try {
                String gbk = new String(bytes, "GBK");
                if (!gbk.contains("\uFFFD")) text = gbk;
            } catch (Throwable ignored) {
            }
        }
        return text;
    }

    private static double firstDouble(JSONArray array, double fallback) {
        if (array == null || array.length() == 0) return fallback;
        double value = array.optDouble(0, fallback);
        return Double.isNaN(value) ? fallback : value;
    }

    private static double parseDouble(String value, double fallback) {
        try {
            return Double.parseDouble(value);
        } catch (Throwable ignored) {
            return fallback;
        }
    }
}
