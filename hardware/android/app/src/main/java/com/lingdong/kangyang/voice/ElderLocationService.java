package com.lingdong.kangyang.voice;

import android.Manifest;
import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.location.Address;
import android.location.Geocoder;
import android.location.Location;
import android.location.LocationListener;
import android.location.LocationManager;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.util.Log;

import androidx.core.app.NotificationCompat;
import androidx.core.content.ContextCompat;

import org.json.JSONObject;

import java.time.OffsetDateTime;
import java.time.format.DateTimeFormatter;
import java.util.Locale;

/** 老人外出定位：每 30 分钟采样一次，移动时上报后端并触发家庭提醒。 */
public class ElderLocationService extends Service {
    public static final String ACTION_ENABLE = "com.lingdong.kangyang.voice.ELDER_LOCATION_ENABLE";
    public static final String ACTION_DISABLE = "com.lingdong.kangyang.voice.ELDER_LOCATION_DISABLE";
    public static final String ACTION_TICK = "com.lingdong.kangyang.voice.ELDER_LOCATION_TICK";
    private static final String TAG = "ElderLocation";
    private static final String CHANNEL = "elder_location";
    private static final int NOTIFICATION_ID = 7310;
    private static final long INTERVAL_MS = 30L * 60L * 1000L;
    /** 离家庭位置超过该距离才开始记录轨迹（用户 2026-12-06 指定 100 米）。 */
    private static final double TRACK_MIN_DISTANCE_M = 100.0;

    private final Handler timeoutHandler = new Handler(Looper.getMainLooper());
    private boolean sampling = false;

    public static void enable(Context context) {
        if (context == null) return;
        Intent intent = new Intent(context, ElderLocationService.class).setAction(ACTION_ENABLE);
        if (Build.VERSION.SDK_INT >= 26) {
            context.startForegroundService(intent);
        } else {
            context.startService(intent);
        }
        schedule(context);
    }

    public static void disable(Context context) {
        if (context == null) return;
        cancelSchedule(context);
        try {
            context.stopService(new Intent(context, ElderLocationService.class));
        } catch (Throwable ignored) {
        }
        NotificationManager manager = (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
        if (manager != null) manager.cancel(NOTIFICATION_ID);
    }

    public static void ensureScheduled(Context context) {
        if (context != null && ElderLocationStore.isEnabled(context)) {
            schedule(context);
        }
    }

    private static PendingIntent tickIntent(Context context) {
        Intent intent = new Intent(context, ElderLocationAlarmReceiver.class).setAction(ACTION_TICK);
        int flags = PendingIntent.FLAG_UPDATE_CURRENT;
        if (Build.VERSION.SDK_INT >= 23) flags |= PendingIntent.FLAG_IMMUTABLE;
        return PendingIntent.getBroadcast(context, 7311, intent, flags);
    }

    public static void schedule(Context context) {
        AlarmManager alarm = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
        if (alarm == null) return;
        long interval = Math.max(10, ElderLocationStore.intervalMinutes(context)) * 60L * 1000L;
        long triggerAt = android.os.SystemClock.elapsedRealtime() + interval;
        // 一次性闹钟，每次 tick 重新排下一次。不能用 setInexactRepeating：
        // 在 Doze/省电模式下会被长时间推迟，表现为“设置了却一直没有移动记录”。
        // setAndAllowWhileIdle 不需要精确闹钟权限（无 SCHEDULE_EXACT_ALARM 也可用）。
        if (Build.VERSION.SDK_INT >= 23) {
            alarm.setAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, triggerAt, tickIntent(context));
        } else {
            alarm.set(AlarmManager.ELAPSED_REALTIME_WAKEUP, triggerAt, tickIntent(context));
        }
    }

    public static void cancelSchedule(Context context) {
        AlarmManager alarm = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
        if (alarm != null) alarm.cancel(tickIntent(context));
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        String action = intent == null ? ACTION_ENABLE : intent.getAction();
        if (ACTION_DISABLE.equals(action)) {
            disable(this);
            return START_NOT_STICKY;
        }
        startForeground(NOTIFICATION_ID, notification());
        if (!ElderLocationStore.isEnabled(this)) {
            stopSelf();
            return START_NOT_STICKY;
        }
        schedule(this);
        if (ACTION_ENABLE.equals(action) || ACTION_TICK.equals(action)) {
            sampleAndReport();
        }
        return START_STICKY;
    }

    private Notification notification() {
        NotificationManager manager = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
        if (Build.VERSION.SDK_INT >= 26 && manager != null) {
            NotificationChannel channel = new NotificationChannel(CHANNEL, "老人外出定位",
                    NotificationManager.IMPORTANCE_LOW);
            channel.setDescription("每 30 分钟记录老人外出位置并通知家人");
            manager.createNotificationChannel(channel);
        }
        Intent open = NotificationRouter.forTarget(this, NotificationRouter.TARGET_LOCATION)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        PendingIntent pi = NotificationRouter.pending(this, open, 7312);
        return new NotificationCompat.Builder(this, CHANNEL)
                .setSmallIcon(R.drawable.ic_bell)
                .setContentTitle("老人外出定位已开启")
                .setContentText("按设置间隔记录位置；移动时通知家人")
                .setContentIntent(pi)
                .setOngoing(true)
                .setPriority(NotificationCompat.PRIORITY_LOW)
                .build();
    }

    private void sampleAndReport() {
        if (sampling) return;
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION)
                != PackageManager.PERMISSION_GRANTED) {
            Log.w(TAG, "location permission missing");
            stopSelf();
            return;
        }
        sampling = true;
        LocationManager manager = (LocationManager) getSystemService(Context.LOCATION_SERVICE);
        if (manager == null) {
            sampling = false;
            stopSelf();
            return;
        }
        Location last = bestLast(manager);
        if (last != null && System.currentTimeMillis() - last.getTime() < 20L * 60L * 1000L) {
            report(last);
            return;
        }
        final LocationListener[] listener = new LocationListener[1];
        listener[0] = new LocationListener() {
            @Override public void onLocationChanged(Location location) {
                try {
                    manager.removeUpdates(listener[0]);
                } catch (Throwable ignored) {
                }
                report(location);
            }
            @Override public void onStatusChanged(String provider, int status, Bundle extras) {
            }
            @Override public void onProviderEnabled(String provider) {
            }
            @Override public void onProviderDisabled(String provider) {
            }
        };
        try {
            // 只等 GPS：网络定位常是基站/道路中心点（几百米误差），
            // 会把“港口大道辅路”误当成楼宇。GPS 不可用时才用 lastKnown。
            manager.requestSingleUpdate(LocationManager.GPS_PROVIDER, listener[0], Looper.getMainLooper());
        } catch (Throwable e) {
            Log.w(TAG, "request location failed: " + e.getMessage());
        }
        timeoutHandler.postDelayed(() -> {
            if (!sampling) return;
            try {
                manager.removeUpdates(listener[0]);
            } catch (Throwable ignored) {
            }
            Location fallback = bestLast(manager);
            if (fallback != null) {
                report(fallback);
            } else {
                sampling = false;
                stopSelf();
            }
        }, 20000);
    }

    private Location bestLast(LocationManager manager) {
        Location best = null;
        for (String provider : new String[]{LocationManager.GPS_PROVIDER,
                LocationManager.NETWORK_PROVIDER, LocationManager.PASSIVE_PROVIDER}) {
            try {
                Location location = manager.getLastKnownLocation(provider);
                if (location == null) continue;
                if (location.hasAccuracy() && location.getAccuracy() > MAX_BUILDING_ACCURACY_M) {
                    continue;
                }
                if (best == null
                        || (location.hasAccuracy() && best.hasAccuracy()
                            && location.getAccuracy() < best.getAccuracy())
                        || (!best.hasAccuracy() && location.hasAccuracy())
                        || (location.hasAccuracy() == best.hasAccuracy()
                            && location.getTime() > best.getTime())) {
                    best = location;
                }
            } catch (Throwable ignored) {
            }
        }
        return best;
    }

    /**
     * 在家状态也要上报一次（不展示到轨迹列表）：后端据此知道“已回家”，
     * 下一次离家才能按“在家→离家”状态迁移主动提醒家人。
     * 只发经纬度与 source=home_state，不反查门牌，避免隐私和流量。
     */
    private void reportHomeState(Location location) {
        if (location == null) {
            stopSelf();
            return;
        }
        final String memberId = ElderLocationStore.memberId(this);
        if (memberId.isEmpty()) {
            stopSelf();
            return;
        }
        sampling = false;
        try {
            JSONObject body = new JSONObject();
            body.put("lat", location.getLatitude());
            body.put("lng", location.getLongitude());
            body.put("is_moving", false);
            body.put("source", "home_state");
            body.put("recorded_at", OffsetDateTime.now().format(DateTimeFormatter.ISO_OFFSET_DATE_TIME));
            new ApiClient(this).post("/api/v1/locations/members/" + memberId + "/records", body,
                    new ApiClient.JsonCallback() {
                        @Override public void onSuccess(JSONObject data) {
                            Log.i(TAG, "home state reported");
                            stopSelf();
                        }
                        @Override public void onError(String message) {
                            Log.w(TAG, "home state report failed: " + message);
                            stopSelf();
                        }
                    });
        } catch (Exception exc) {
            Log.w(TAG, "home state build failed: " + exc.getMessage());
            stopSelf();
        }
    }

    private void report(Location location) {
        if (location == null || !sampling) {
            sampling = false;
            stopSelf();
            return;
        }
        // LOC-006：模拟器/伪造坐标/精度过差/跳变不落库，避免出现“离家 1097 万米”。
        if (implausible(location)) {
            sampling = false;
            stopSelf();
            return;
        }
        double homeLat = ElderLocationStore.homeLat(this);
        double homeLng = ElderLocationStore.homeLng(this);
        float[] distance = new float[1];
        Location.distanceBetween(homeLat, homeLng, location.getLatitude(), location.getLongitude(), distance);
        sampling = false;
        // 2026-12-06 用户要求：离开家 100 米才开始采集轨迹（不再看速度，
        // 否则“站在小区门口 20 分钟”会被当成没出门，轨迹断掉）。
        if (distance[0] <= TRACK_MIN_DISTANCE_M) {
            Log.i(TAG, "within " + (int) TRACK_MIN_DISTANCE_M + "m, report home state distance="
                    + Math.round(distance[0]));
            reportHomeState(location);
            return;
        }
        final String memberId = ElderLocationStore.memberId(this);
        if (memberId.isEmpty()) {
            stopSelf();
            return;
        }
        final Location fix = location;
        // 反查门牌/小区名要联网，放到后台线程，避免阻塞主线程；失败仍上报经纬度。
        new Thread(() -> {
            String address = reverseGeocode(fix);
            JSONObject body = new JSONObject();
            try {
                body.put("lat", fix.getLatitude());
                body.put("lng", fix.getLongitude());
                if (fix.hasAccuracy()) body.put("accuracy_m", fix.getAccuracy());
                if (fix.hasSpeed()) body.put("speed_mps", fix.getSpeed());
                body.put("is_moving", true);
                if (address != null && !address.isEmpty()) body.put("address", address);
                body.put("recorded_at", OffsetDateTime.now().format(DateTimeFormatter.ISO_OFFSET_DATE_TIME));
            } catch (Exception ignored) {
            }
            new ApiClient(this).post("/api/v1/locations/members/" + memberId + "/records", body,
                    new ApiClient.JsonCallback() {
                        @Override public void onSuccess(JSONObject data) {
                            Log.i(TAG, "location reported address=" + (address == null ? "" : address));
                            JSONObject payload = data == null ? null : data.optJSONObject("Data");
                            boolean skipped = payload != null && payload.optBoolean("skipped", false);
                            if (!skipped) rememberSent(fix);
                            stopSelf();
                        }
                        @Override public void onError(String message) {
                            Log.w(TAG, "location report failed: " + message);
                            stopSelf();
                        }
                    });
        }, "elder-location-report").start();
    }

    private static final double MAX_ACCURACY_M = 3000.0;
    /** 建筑级地点反查：超过 120 米的点不写入，避免把网络基站/道路中心点当成楼宇。 */
    private static final double MAX_BUILDING_ACCURACY_M = 120.0;
    private static final double MAX_HOME_KM = 300.0;
    private static final double MAX_SPEED_KMH = 200.0;
    private static final String LAST_PREF = "elder_location_last_sent";

    /** 定位可信度检查：模拟位置、精度>3km、离家>300km、与上一条相比速度>200km/h 都丢弃。 */
    private boolean implausible(Location location) {
        try {
            boolean mock = android.os.Build.VERSION.SDK_INT >= 31
                    ? location.isMock() : location.isFromMockProvider();
            if (mock) {
                Log.w(TAG, "skip mock location lat=" + location.getLatitude() + " lng=" + location.getLongitude());
                return true;
            }
        } catch (Throwable ignored) {
        }
        if (location.hasAccuracy() && location.getAccuracy() > MAX_ACCURACY_M) {
            Log.w(TAG, "skip low accuracy=" + location.getAccuracy());
            return true;
        }
        double homeLat = ElderLocationStore.homeLat(this);
        double homeLng = ElderLocationStore.homeLng(this);
        if (homeLat != 0 && homeLng != 0) {
            float[] d = new float[1];
            Location.distanceBetween(homeLat, homeLng, location.getLatitude(), location.getLongitude(), d);
            if (d[0] > MAX_HOME_KM * 1000) {
                Log.w(TAG, "skip too far from home=" + Math.round(d[0]));
                return true;
            }
            android.content.SharedPreferences prefs =
                    getSharedPreferences(LAST_PREF, MODE_PRIVATE);
            long lastAt = prefs.getLong("at", 0L);
            float lastLat = prefs.getFloat("lat", 0f);
            float lastLng = prefs.getFloat("lng", 0f);
            if (lastAt > 0 && lastLat != 0f) {
                float[] moved = new float[1];
                Location.distanceBetween(lastLat, lastLng,
                        location.getLatitude(), location.getLongitude(), moved);
                double hours = Math.max(1.0 / 3600.0,
                        (System.currentTimeMillis() - lastAt) / 3_600_000.0);
                double speed = moved[0] / 1000.0 / hours;
                if (speed > MAX_SPEED_KMH) {
                    Log.w(TAG, "skip teleport speed=" + Math.round(speed) + "km/h");
                    return true;
                }
            }
        }
        return false;
    }

    private void rememberSent(Location location) {
        try {
            getSharedPreferences(LAST_PREF, MODE_PRIVATE).edit()
                    .putLong("at", System.currentTimeMillis())
                    .putFloat("lat", (float) location.getLatitude())
                    .putFloat("lng", (float) location.getLongitude())
                    .apply();
        } catch (Throwable ignored) {
        }
    }

    /** 反查中文地址（小区/街道）；优先后端 POI，失败回退系统 Geocoder。 */
    private String reverseGeocode(Location location) {
        // 后端 POI 名称更具体（万民汇MO CITY / 红星美凯龙），系统 Geocoder 只到道路。
        String poi = LocationReverseClient.label(this,
                location.getLatitude(), location.getLongitude());
        if (poi != null && !poi.isEmpty()) {
            Log.i(TAG, "geocode backend label=" + poi);
            return poi;
        }
        try {
            if (!Geocoder.isPresent()) return "";
            Geocoder geocoder = new Geocoder(this, Locale.getDefault());
            java.util.List<Address> addresses = geocoder.getFromLocation(
                    location.getLatitude(), location.getLongitude(), 5);
            if (addresses == null || addresses.isEmpty()) return "";
            // 多取几个候选，优先带 premises/featureName 的楼宇/小区，
            // 避免系统 Geocoder 第一条永远只是道路名。
            Address best = addresses.get(0);
            for (Address candidate : addresses) {
                String candidatePoi = firstUseful(candidate.getPremises(), candidate.getFeatureName());
                if (candidatePoi != null && !candidatePoi.isEmpty()) {
                    best = candidate;
                    break;
                }
            }
            Log.i(TAG, "geocode fallback candidates=" + addresses.size()
                    + " chosen=" + best.getFeatureName() + "/" + best.getPremises());
            return addressLabel(best);
        } catch (Throwable exc) {
            Log.w(TAG, "reverse geocode failed: " + exc.getMessage());
            return "";
        }
    }

    /**
     * 地址展示：优先「地点名（小区/楼宇）+ 街道」，避免所有记录都只显示同一条路。
     *
     * 系统 Geocoder 的 featureName/premises 在部分机型上就是 POI（如「丽雅花园」），
     * 门牌号（纯数字）不作为地点名。
     */
    static String addressLabel(Address address) {
        if (address == null) return "";
        String line = address.getAddressLine(0);
        if (line == null) line = "";
        line = line.trim();
        String poi = firstUseful(address.getFeatureName(), address.getPremises());
        if (poi == null || poi.isEmpty() || line.contains(poi)) return line;
        return poi + " · " + line;
    }

    private static String firstUseful(String... values) {
        for (String value : values) {
            if (value == null) continue;
            String text = value.trim();
            if (text.isEmpty()) continue;
            boolean numeric = true;
            for (int i = 0; i < text.length(); i++) {
                char c = text.charAt(i);
                if (!Character.isDigit(c) && c != '号' && c != '-' && c != '#') {
                    numeric = false;
                    break;
                }
            }
            if (numeric) continue;
            if (text.length() < 2) continue;
            return text;
        }
        return null;
    }

    @Override
    public void onDestroy() {
        super.onDestroy();
        timeoutHandler.removeCallbacksAndMessages(null);
    }

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }
}
