package com.lingdong.kangyang.voice;

import android.content.Context;
import android.util.Log;

import java.util.LinkedHashMap;
import java.util.Map;

/**
 * 设备驱动注册表：profileId → Driver。
 *
 * <p>新 SDK 在这里注册一次；页面/调度/AI 预取通过 {@link #current(Context)} 取驱动，
 * 不再按型号写 if/else。</p>
 */
public final class WearableRegistry {
    private static final String TAG = "WearableRegistry";
    private static final Map<String, WearableDriver> DRIVERS = new LinkedHashMap<>();

    static {
        VeepooWearableDriver veepoo = new VeepooWearableDriver();
        // 同一 Veepoo 协议下的两个型号共用驱动，具体 source/能力由当前 profile 决定。
        DRIVERS.put("veepoo_iz18", veepoo);
        DRIVERS.put("veepoo_c16", veepoo);
        DRIVERS.put("yucheng_ring", new YuchengWearableDriver());
        DRIVERS.put("coolwear_k6", new CoolWearWearableDriver());
    }

    private WearableRegistry() {
    }

    public static synchronized void register(WearableDriver driver) {
        if (driver == null || driver.profileId() == null) return;
        DRIVERS.put(driver.profileId(), driver);
        Log.i(TAG, "registered driver=" + driver.profileId());
    }

    public static synchronized WearableDriver byProfile(String profileId) {
        if (profileId == null) return null;
        return DRIVERS.get(profileId);
    }

    /** 当前账号绑定的设备驱动；未绑定/未知返回 null。 */
    public static WearableDriver current(Context context) {
        if (context == null) return null;
        try {
            WearableProfiles.ensureLoaded(context);
            WearableProfile profile = WearableProfiles.current(context);
            if (profile == null) return null;
            if (profile.generic) {
                // 2026-12-13（REC-035）：后端可能把型号记为 generic_wearable（不认识 V80 等），
                // 此时不能直接判定"未识别驱动"而丢弃整批数据。
                // 只要设备是 Veepoo 协议，就用同一套 Veepoo 驱动兜底读数与上报。
                String mac = "";
                try {
                    mac = new RingDeviceStore(context).mac();
                } catch (Throwable ignored) {
                }
                String platform = "";
                try {
                    platform = DeviceIdentity.platform(context, mac);
                } catch (Throwable ignored) {
                }
                if ("veepoo".equalsIgnoreCase(platform)
                        || "veepoo".equalsIgnoreCase(String.valueOf(profile.protocol))) {
                    Log.i(TAG, "generic profile but veepoo protocol, fallback to veepoo_iz18 driver");
                    WearableDriver fallback = byProfile("veepoo_iz18");
                    if (fallback != null) return fallback;
                }
                // 真·未知设备才返回 null
                return null;
            }
            WearableDriver driver = byProfile(profile.id);
            if (driver != null) return driver;
            return instantiate(profile);
        } catch (Throwable e) {
            Log.w(TAG, "current driver failed: " + e.getMessage());
            return null;
        }
    }

    /** 启动自检：内置 profile 有 driver_class 但未注册时自动实例化，确保新 SDK 无需改注册表。 */
    public static synchronized void ensureDrivers(Context context) {
        if (context == null) return;
        try {
            WearableProfiles.ensureLoaded(context);
            org.json.JSONArray profiles = WearableProfiles.builtinProfilesJson();
            for (int i = 0; i < profiles.length(); i++) {
                org.json.JSONObject item = profiles.optJSONObject(i);
                if (item == null) continue;
                String id = item.optString("id", "");
                if (id.isEmpty() || DRIVERS.containsKey(id)) continue;
                WearableProfile profile = WearableProfiles.byId(id);
                if (profile != null) instantiate(profile);
            }
            Log.i(TAG, "ensureDrivers profiles=" + profiles.length() + " registered=" + DRIVERS.size());
        } catch (Throwable e) {
            Log.w(TAG, "ensureDrivers failed: " + e.getMessage());
        }
    }

    /** profile 声明 driver_class 时自动实例化，新 SDK 不用改注册表。 */
    private static WearableDriver instantiate(WearableProfile profile) {        if (profile == null || profile.driverClass == null || profile.driverClass.isEmpty()) return null;
        try {
            Class<?> cls = Class.forName(profile.driverClass);
            if (!WearableDriver.class.isAssignableFrom(cls)) {
                Log.w(TAG, "driver class not WearableDriver: " + profile.driverClass);
                return null;
            }
            WearableDriver driver = (WearableDriver) cls.getDeclaredConstructor().newInstance();
            DRIVERS.put(profile.id, driver);
            Log.i(TAG, "auto-registered driver=" + profile.id + " class=" + profile.driverClass);
            return driver;
        } catch (Throwable e) {
            Log.w(TAG, "instantiate driver failed " + profile.driverClass + ": " + e.getMessage());
            return null;
        }
    }
}
