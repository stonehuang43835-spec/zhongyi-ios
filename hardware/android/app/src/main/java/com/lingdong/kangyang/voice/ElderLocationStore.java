package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONObject;

/** 老人外出定位本机配置：成员、家庭位置、开关、30 分钟周期。 */
public final class ElderLocationStore {
    private static final String PREF = "elder_location";
    private static final String KEY_ENABLED = "enabled";
    private static final String KEY_MEMBER = "member_id";
    private static final String KEY_MEMBER_NAME = "member_name";
    private static final String KEY_HOME_LAT = "home_lat";
    private static final String KEY_HOME_LNG = "home_lng";
    private static final String KEY_HOME_ADDRESS = "home_address";
    private static final String KEY_RADIUS = "radius_m";
    private static final String KEY_INTERVAL = "interval_minutes";
    private static final String KEY_MIN_AGE = "min_age";

    private ElderLocationStore() {
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext().getSharedPreferences(PREF, Context.MODE_PRIVATE);
    }

    public static boolean isEnabled(Context context) {
        return prefs(context).getBoolean(KEY_ENABLED, false);
    }

    public static String memberId(Context context) {
        return prefs(context).getString(KEY_MEMBER, "");
    }

    public static String memberName(Context context) {
        return prefs(context).getString(KEY_MEMBER_NAME, "");
    }

    public static double homeLat(Context context) {
        return prefs(context).getFloat(KEY_HOME_LAT, 0f);
    }

    public static double homeLng(Context context) {
        return prefs(context).getFloat(KEY_HOME_LNG, 0f);
    }

    public static String homeAddress(Context context) {
        return prefs(context).getString(KEY_HOME_ADDRESS, "");
    }

    public static int radiusM(Context context) {
        return prefs(context).getInt(KEY_RADIUS, 300);
    }

    public static int intervalMinutes(Context context) {
        return prefs(context).getInt(KEY_INTERVAL, 30);
    }

    public static int minAge(Context context) {
        return prefs(context).getInt(KEY_MIN_AGE, 65);
    }

    public static void save(Context context, String memberId, String memberName, JSONObject setting) {
        double lat = setting == null ? 0 : setting.optDouble("home_lat", 0);
        double lng = setting == null ? 0 : setting.optDouble("home_lng", 0);
        boolean enabled = setting != null && setting.optBoolean("enabled", false);
        prefs(context).edit()
                .putBoolean(KEY_ENABLED, enabled)
                .putString(KEY_MEMBER, memberId == null ? "" : memberId)
                .putString(KEY_MEMBER_NAME, memberName == null ? "" : memberName)
                .putFloat(KEY_HOME_LAT, (float) lat)
                .putFloat(KEY_HOME_LNG, (float) lng)
                .putString(KEY_HOME_ADDRESS, setting == null ? "" : setting.optString("home_address", ""))
                .putInt(KEY_RADIUS, setting == null ? 300 : setting.optInt("radius_m", 300))
                .putInt(KEY_INTERVAL, setting == null ? 30 : setting.optInt("interval_minutes", 30))
                .putInt(KEY_MIN_AGE, setting == null ? 65 : setting.optInt("min_age", 65))
                .apply();
    }

    public static void clear(Context context) {
        prefs(context).edit().clear().apply();
    }

    public static boolean hasHome(Context context) {
        return Math.abs(homeLat(context)) > 0.0001 || Math.abs(homeLng(context)) > 0.0001;
    }

    /** 按服务端设置关闭本机采样（年龄门槛不满足/被创建者关闭时使用）。 */
    public static void setEnabled(Context context, boolean enabled) {
        prefs(context).edit().putBoolean(KEY_ENABLED, enabled).apply();
    }
}
