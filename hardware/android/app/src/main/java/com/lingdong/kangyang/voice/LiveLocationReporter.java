package com.lingdong.kangyang.voice;

import android.Manifest;
import android.content.Context;
import android.content.pm.PackageManager;
import android.location.Location;
import android.location.LocationManager;
import android.os.Build;
import android.os.Looper;
import android.util.Log;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.time.OffsetDateTime;
import java.time.format.DateTimeFormatter;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;

/**
 * 实时定位上报（S1 增强）：
 * 家属在「外出记录 → 当前位置查询」发起的请求，会由本机（老人手机）在最长 15 秒内上报一次精确位置。
 * 只在收到 pending 请求时取一次 GPS，不改变平时 10/20 分钟的采样节奏。
 */
public final class LiveLocationReporter {
    private static final String TAG = "LiveLocation";
    private static final long MAX_FRESH_MS = 3 * 60 * 1000L;
    private static final long MAX_FALLBACK_MS = 10 * 60 * 1000L;

    private LiveLocationReporter() {
    }

    /** 由 RealtimeNotifyService 每 ~15 秒调用一次（后台线程）。 */
    public static void pollAndReport(Context context) {
        if (context == null) return;
        try {
            if (context.checkCallingOrSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION)
                    != PackageManager.PERMISSION_GRANTED) {
                return;
            }
        } catch (Throwable ignored) {
            return;
        }
        String pending = httpGet(context, "/api/v1/locations/live-request/pending");
        if (pending == null) return;
        try {
            JSONObject page = new JSONObject(pending).optJSONObject("Data");
            JSONArray items = page == null ? null : page.optJSONArray("items");
            if (items == null || items.length() == 0) return;
            String requestId = items.optJSONObject(0).optString("request_id", "");
            if (requestId.isEmpty()) return;
            Log.i(TAG, "live request received " + requestId);
            Location location = currentLocation(context, true);
            if (location == null) {
                Log.w(TAG, "no location for live request");
                return;
            }
            String memberId = new SessionStore(context).memberId();
            if (memberId == null || memberId.isEmpty()) return;
            JSONObject body = new JSONObject();
            body.put("lat", location.getLatitude());
            body.put("lng", location.getLongitude());
            if (location.hasAccuracy()) body.put("accuracy_m", location.getAccuracy());
            body.put("is_moving", false);
            body.put("source", "live");
            body.put("request_id", requestId);
            body.put("recorded_at", OffsetDateTime.now().format(DateTimeFormatter.ISO_OFFSET_DATE_TIME));
            // 实时结果必须有楼宇/小区名；后端 AMap 反查后再上报。
            String address = LocationReverseClient.label(context,
                    location.getLatitude(), location.getLongitude());
            if (address != null && !address.trim().isEmpty()) {
                body.put("address", address.trim());
            }
            String response = httpPost(context, "/api/v1/locations/members/" + memberId + "/records", body);
            Log.i(TAG, "live location reported: " + (response == null ? "fail" : response.substring(0, Math.min(80, response.length()))));
        } catch (Throwable exc) {
            Log.w(TAG, "live report failed: " + exc.getMessage());
        }
    }

    private static Location currentLocation(Context context, boolean forceFresh) {
        try {
            LocationManager manager = (LocationManager) context.getSystemService(Context.LOCATION_SERVICE);
            if (manager == null) return null;
            Location best = null;
            for (String provider : new String[]{LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER}) {
                try {
                    Location location = manager.getLastKnownLocation(provider);
                    if (location == null || isMock(location)) continue;
                    if (best == null || location.getTime() > best.getTime()) best = location;
                } catch (Throwable ignored) {
                }
            }
            if (best != null && !forceFresh && System.currentTimeMillis() - best.getTime() <= MAX_FRESH_MS) {
                return best;
            }
            // 实时查询必须强制取一次 GPS，不能直接复用 30 米精度的旧缓存点。
            final Location[] result = new Location[1];
            final CountDownLatch latch = new CountDownLatch(1);
            android.location.LocationListener listener = new android.location.LocationListener() {
                @Override public void onLocationChanged(Location location) {
                    if (location != null && !isMock(location)) result[0] = location;
                    latch.countDown();
                }
                @Override public void onStatusChanged(String provider, int status, android.os.Bundle extras) {
                }
                @Override public void onProviderEnabled(String provider) {
                }
                @Override public void onProviderDisabled(String provider) {
                }
            };
            try {
                manager.requestSingleUpdate(LocationManager.GPS_PROVIDER, listener, Looper.getMainLooper());
                manager.requestSingleUpdate(LocationManager.NETWORK_PROVIDER, listener, Looper.getMainLooper());
                latch.await(15, TimeUnit.SECONDS);
            } finally {
                try {
                    manager.removeUpdates(listener);
                } catch (Throwable ignored) {
                }
            }
            if (result[0] != null) return result[0];
            if (best != null && System.currentTimeMillis() - best.getTime() <= MAX_FALLBACK_MS) {
                return best;
            }
        } catch (Throwable exc) {
            Log.w(TAG, "acquire location failed: " + exc.getMessage());
        }
        return null;
    }

    private static boolean isMock(Location location) {
        try {
            return Build.VERSION.SDK_INT >= 31 ? location.isMock() : location.isFromMockProvider();
        } catch (Throwable ignored) {
            return false;
        }
    }

    private static String httpGet(Context context, String path) {
        try {
            return request(context, path, null);
        } catch (Throwable exc) {
            Log.w(TAG, "GET " + path + " failed: " + exc.getMessage());
            return null;
        }
    }

    private static String httpPost(Context context, String path, JSONObject body) {
        try {
            return request(context, path, body);
        } catch (Throwable exc) {
            Log.w(TAG, "POST " + path + " failed: " + exc.getMessage());
            return null;
        }
    }

    private static String request(Context context, String path, JSONObject body) throws Exception {
        SessionStore store = new SessionStore(context);
        String token = store.token();
        if (token == null || token.trim().isEmpty()) return null;
        String base = store.server().replaceAll("/+$", "");
        HttpURLConnection connection = (HttpURLConnection) new URL(base + path).openConnection();
        connection.setConnectTimeout(6000);
        connection.setReadTimeout(8000);
        connection.setRequestProperty("Authorization", "Bearer " + token);
        connection.setRequestProperty("Content-Type", "application/json");
        if (body != null) {
            connection.setRequestMethod("POST");
            connection.setDoOutput(true);
            try (OutputStream out = connection.getOutputStream()) {
                out.write(body.toString().getBytes("UTF-8"));
            }
        }
        if (connection.getResponseCode() >= 400) {
            connection.disconnect();
            return null;
        }
        try (InputStream in = connection.getInputStream()) {
            ByteArrayOutputStream buffer = new ByteArrayOutputStream();
            byte[] chunk = new byte[4096];
            int read;
            while ((read = in.read(chunk)) > 0) buffer.write(chunk, 0, read);
            return buffer.toString("UTF-8");
        } finally {
            connection.disconnect();
        }
    }
}
