package com.lingdong.kangyang.voice;

import android.content.Context;
import android.util.Log;

import org.json.JSONArray;
import org.json.JSONObject;

/**
 * 启动自检：把内置 profile → driver → 能力位 打到日志，便于确认新 SDK 是否自动接入。
 */
public final class WearableFrameworkSelfCheck {
    private static final String TAG = "WearableFramework";

    private WearableFrameworkSelfCheck() {
    }

    public static void log(Context context) {
        if (context == null) return;
        Log.i(TAG, "start");
        try {
            WearableProfiles.ensureLoaded(context);
            JSONArray profiles = WearableProfiles.builtinProfilesJson();
            int drivers = 0;
            for (int i = 0; i < profiles.length(); i++) {
                JSONObject item = profiles.optJSONObject(i);
                if (item == null) continue;
                String id = item.optString("id", "");
                WearableDriver driver = WearableRegistry.byProfile(id);
                if (driver != null) drivers++;
                WearableProfile profile = WearableProfiles.byId(id);
                StringBuilder caps = new StringBuilder();
                if (profile != null) {
                    for (String metric : new String[]{"heart_rate", "blood_pressure", "spo2",
                            "hrv", "stress", "temperature", "sleep", "steps"}) {
                        if (profile.supports(metric)) {
                            if (caps.length() > 0) caps.append(',');
                            caps.append(metric);
                        }
                    }
                }
                Log.i(TAG, "profile=" + id
                        + " driver=" + (driver == null ? "MISSING" : driver.getClass().getSimpleName())
                        + " caps=" + caps);
            }
            Log.i(TAG, "summary profiles=" + profiles.length() + " drivers=" + drivers
                    + " cadence=front5m/db10m/ai2h contract=" + MetricContract.selfTest());
            String active = WearableDeviceList.activeMac(context);
            Log.i(TAG, "active=" + (active == null ? "" : active)
                    + " savedDevices=" + WearableDeviceList.list(context).length());
        } catch (Throwable e) {
            Log.w(TAG, "self-check failed: " + e.getMessage());
        }
    }
}
